"""인터넷 방(EOS)이 든 시험용 게임을 내보낸다. 결과 = eos_test/build/game/
스토브에 올릴 판은 stove_extension/export_stove.py 가 이 파일의 build() 로 만든다.

게임 폴더에는 플러그인을 넣지 않는다. 복사본(eos_test/build/project)에만 플러그인 · 키를 넣고 거기서 내보낸다.
그래서 플러그인이 없는 팀원의 게임 폴더는 전과 똑같이 열린다.
"""

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PLUGIN = "addons/epic-online-services-godot"
KEYS = ROOT / "build/eos_keys.cfg"
# 에픽 SDK 에 든 다른 회사 프로그램의 고지. SDK 압축 파일의 ThirdPartyNotices 폴더를 그대로 넣는다(사용법.md).
NOTICES = ROOT / "ThirdPartyNotices"
PRESET = "Windows Client"
SKIPPED = ["output", "docs", "작업기록", "backend", "__pycache__"]


def section(text, name):
    found = re.search(rf"^\[{name}\]\n.*?(?=^\[|\Z)", text, re.M | re.S)
    return found.group(0) if found else sys.exit(f"[{name}] 칸을 찾지 못했습니다.")


def prepare(game, copy):
    """게임을 복사하고(바뀐 파일만) 플러그인과 키를 넣는다."""
    copy.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(["robocopy", game, copy, "/MIR", "/MT:8", "/XD", *[game / name for name in SKIPPED], copy / "addons",
                             "/NFL", "/NDL", "/NJH", "/NJS", "/NP"])
    if result.returncode >= 8:
        sys.exit("게임 폴더를 복사하지 못했습니다.")
    shutil.copytree(ROOT / PLUGIN, copy / PLUGIN, dirs_exist_ok=True)
    shutil.copy2(KEYS, copy / "app/eos_keys.cfg")
    add_notices(copy / "app/eos_notices")
    ours = (ROOT / "project.godot").read_text(encoding="utf-8")
    project = (game / "project.godot").read_text(encoding="utf-8")
    if "[autoload]" in project or "[editor_plugins]" in project:
        sys.exit("게임의 project.godot 에 자동 실행이 생겼습니다. 이 스크립트에서 합치는 법을 고쳐야 합니다.")
    extra = "\n".join(section(ours, name) for name in ["autoload", "editor_plugins", "eosg"])
    (copy / "project.godot").write_text(project.rstrip() + "\n\n" + extra, encoding="utf-8", newline="\n")
    presets = (game / "export_presets.cfg").read_text(encoding="utf-8")
    (copy / "export_presets.cfg").write_text(
        presets.replace('include_filter="', 'include_filter="app/eos_keys.cfg,app/eos_notices/*,'), encoding="utf-8", newline="\n")


def add_notices(target):
    """크레딧의 라이선스 전문(lobby/credits.gd)이 읽을 고지를 넣는다."""
    shutil.rmtree(target, ignore_errors=True)
    files = sorted(path for path in NOTICES.rglob("*") if path.is_file())
    if not files:
        print("WARNING: 에픽 SDK 의 고지(eos_test/ThirdPartyNotices)가 없습니다. 시험판만 되고, 팔거나 나눠 줄 판에는 꼭 넣어야 합니다.")
        return
    target.mkdir(parents=True)
    for path in files:
        raw = path.read_bytes()
        try:
            text = raw.decode("utf-8-sig")
        except UnicodeDecodeError:
            text = raw.decode("cp1252", errors="replace")
        name = "_".join(path.relative_to(NOTICES).with_suffix("").parts)
        (target / f"{name}.txt").write_text(text, encoding="utf-8", newline="\n")


def import_copy(godot):
    """복사본을 만들고 Godot 이 읽게 한다. 복사본의 위치를 돌려준다."""
    game = next(ROOT.parent.glob("*/network/eos_room.gd")).parents[1]
    missing = [str(path) for path in [ROOT / PLUGIN / "plugin.cfg", KEYS] if not path.is_file()]
    if missing:
        sys.exit("없는 파일이 있습니다. 사용법.md 를 봐 주세요.\n" + "\n".join(missing))
    copy = ROOT / "build/project"
    prepare(game, copy)
    # 플러그인의 스크립트 이름과 DLL 을 Godot 이 먼저 알아야 내보낸 게임에서 찾는다.
    subprocess.run([godot, "--headless", "--path", copy, "--import"], check=True)
    return copy


def build(godot, preset, exe):
    """인터넷 방이 든 게임을 preset 으로 exe 에 내보낸다. 플러그인의 DLL 도 exe 옆에 놓인다."""
    copy = import_copy(godot)
    exe.parent.mkdir(parents=True, exist_ok=True)
    # 내보내기가 실패했을 때 예전 exe 를 새 것으로 착각하지 않게 먼저 지운다.
    exe.unlink(missing_ok=True)
    # --headless 를 붙이지 않는다. 화면 없이 내보내면 셰이더 미리 굽기가 빠져, 처음 켠 사람이 메뉴까지 16~18초를 기다린다(구우면 11초).
    # 만드는 동안 잠깐 편집기 창이 떴다 꺼진다.
    subprocess.run([godot, "--path", copy, "--export-release", preset, exe], check=True)
    if not exe.is_file():
        sys.exit("내보내지 못했습니다. Godot 4.8 내보내기 템플릿이 있는지 확인해 주세요.")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--prepare-only", action="store_true", help="복사본만 만든다(시험용)")
    args = parser.parse_args()
    if args.prepare_only:
        import_copy(args.godot)
        return
    exe = ROOT / "build/game/DARTY.exe"
    build(args.godot, PRESET, exe)
    print(f"PASS: {exe.parent}")


if __name__ == "__main__":
    main()
