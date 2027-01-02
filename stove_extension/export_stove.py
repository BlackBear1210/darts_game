"""스토브판을 내보낸다: 구매 확인(스토브 SDK) + 인터넷 방(EOS). 결과 = stove_extension/build/game/

인터넷 방은 eos_test/export_game.py 의 build() 가 게임 복사본에 넣어 내보내고, 여기서 스토브 연결 파일을 exe 옆 stove 폴더에 넣는다.
"""

import argparse
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT.parent / "eos_test"))
from export_game import NOTICES, build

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
    if re.search(r'^environment\s*=\s*"LIVE"', (project / "app/stove_keys.cfg").read_text(encoding="utf-8"), re.M) and not any(NOTICES.rglob("*")):
        sys.exit("출시판에는 에픽 SDK 의 고지가 있어야 합니다. eos_test/사용법.md 를 봐 주세요.\n" + str(NOTICES))
    # 게임 폴더 안에 두면 에디터가 연결 파일을 찾아 평소 개발 때도 읽는다.
    output = ROOT / "build/game"
    (output / "stove").mkdir(parents=True, exist_ok=True)
    build(godot, "Stove Client", output / "DARTY.exe")
    for name in LIBRARY_FILES:
        shutil.copy2(ROOT / "bin" / name, output / "stove")
    print(f"PASS: {output}")


if __name__ == "__main__":
    main()
