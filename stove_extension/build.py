"""스토브 연결 DLL 을 만들어 bin/ 에 넣는다. C++ 도구가 있는 PC 한 대에서만 돌린다(README.md)."""

import os
import shutil
import subprocess
import sys
import venv
from pathlib import Path

ROOT = Path(__file__).resolve().parent
GODOT_CPP_TAG = "10.0.1-stable"
SCONS = "scons==4.11.1"
VSWHERE = Path(os.environ["ProgramFiles(x86)"]) / "Microsoft Visual Studio/Installer/vswhere.exe"


def compiler_environment():
    """C++ 컴파일러가 실제로 깔린 Visual Studio 의 환경 변수. SCons 는 컴파일러가 없는 설치본을 먼저 고를 때가 있다."""
    found = []
    if VSWHERE.is_file():
        found = subprocess.run([VSWHERE, "-latest", "-products", "*", "-version", "[17,18)", "-requires",
                                "Microsoft.VisualStudio.Component.VC.Tools.x86.x64", "-property", "installationPath", "-utf8"],
                               capture_output=True, encoding="utf-8", check=True).stdout.split("\n")
    if not found or not found[0].strip():
        sys.exit("Visual Studio 2022 C++ 빌드 도구가 없습니다. README.md 의 1번을 먼저 해 주세요.")
    script = Path(found[0].strip()) / "VC/Auxiliary/Build/vcvars64.bat"
    # /u = 한글이 든 경로가 깨지지 않게 UTF-16 으로 받는다.
    output = subprocess.run(f'cmd /u /s /c ""{script}" >nul && set"', capture_output=True, check=True).stdout
    return dict(line.split("=", 1) for line in output.decode("utf-16-le").splitlines() if "=" in line[1:])


def main():
    if not (ROOT / "sdk/Include/stove_api.h").is_file():
        sys.exit("sdk/ 폴더에 스토브 SDK 가 없습니다. README.md 의 1번을 먼저 해 주세요.")
    if not (ROOT / "godot-cpp/SConstruct").is_file():
        subprocess.run(["git", "clone", "--depth", "1", "--branch", GODOT_CPP_TAG,
                        "https://github.com/godotengine/godot-cpp", "godot-cpp"], cwd=ROOT, check=True)
    scons = ROOT / ".venv/Scripts/scons.exe"
    if not scons.is_file():
        venv.create(ROOT / ".venv", with_pip=True)
        subprocess.run([ROOT / ".venv/Scripts/python.exe", "-m", "pip", "install", SCONS], check=True)
    subprocess.run([scons, "platform=windows", "arch=x86_64", "target=template_release",
                    "build_profile=" + str(ROOT / "build_profile.json"), "-j8"], cwd=ROOT, check=True, env=compiler_environment())
    shutil.copy2(ROOT / "build/darty_stove.dll", ROOT / "bin")
    shutil.copy2(ROOT / "sdk/dll/x64/BaseSDK.dll", ROOT / "bin")
    print("PASS: bin/darty_stove.dll")


if __name__ == "__main__":
    main()
