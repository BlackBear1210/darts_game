"""스토브판을 내보내고 연결 파일을 exe 옆 stove 폴더에 넣는다. 결과 = 다트-/output/builds/stove/"""

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
LIBRARY_FILES = ["darty_stove.gdextension", "darty_stove.dll", "BaseSDK.dll"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", type=Path, required=True)
    godot = parser.parse_args().godot.resolve()
    project = next(ROOT.parent.glob("*/app/stove_gate.gd")).parents[1]
    needed = [ROOT / "bin" / name for name in LIBRARY_FILES] + [project / "app/stove_keys.cfg"]
    missing = [str(path) for path in needed if not path.is_file()]
    if missing:
        sys.exit("없는 파일이 있습니다. README.md 를 봐 주세요.\n" + "\n".join(missing))
    output = project / "output/builds/stove"
    (output / "stove").mkdir(parents=True, exist_ok=True)
    game = output / "DartyStove.exe"
    # 내보내기가 실패했을 때 예전 exe 를 새 것으로 착각하지 않게 먼저 지운다.
    game.unlink(missing_ok=True)
    subprocess.run([godot, "--headless", "--path", project, "--export-release", "Stove Client", game], check=True)
    if not game.is_file():
        sys.exit("내보내지 못했습니다. Godot 4.8 내보내기 템플릿이 있는지 확인해 주세요.")
    for name in LIBRARY_FILES:
        shutil.copy2(ROOT / "bin" / name, output / "stove")
    print(f"PASS: {output}")


if __name__ == "__main__":
    main()
