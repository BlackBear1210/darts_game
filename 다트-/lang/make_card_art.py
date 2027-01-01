"""카드 그림의 한국어 제목을 영어로 바꿔 art/cards/en/ 에 저장한다(2027-01-02).

한국어 원본(art/cards/card_*.webp)은 건드리지 않는다. 카드 이름의 영어는 lang/en.po 에서 읽는다.
카드 그림이나 영어 이름을 바꿨으면 다시 실행한다. 게임 폴더(다트-/)에서:
    python lang/make_card_art.py
전단지 카드는 그림 속 전단지에도 글자가 있어 먼저 게임에서 영어 전단지를 그린다(창이 잠깐 뜬다):
    Godot --path . -s tests/render_flyers.gd -- --language en --out <빈 폴더>
    python lang/make_card_art.py <그 폴더>
필요한 것: Pillow, numpy.
"""
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
CARDS = ROOT / "art/cards"
FONT = ROOT / "art/fonts/DARTYSignGothic-ExtraBold.ttf"
# 제목 자리(분류 표시 오른쪽 ~ 테두리 안쪽, 그림 원 위)와 가장 큰 글자 크기.
TITLE = (91, 14, 389, 87)
TITLE_CENTER_Y = 53
TITLE_SIZE = 50
# 그림 안에 작은 글이 있는 카드: 글 자리 → 영어.
PLATES = {"card_all_dizzy.webp": ((146, 430, 250, 484), "ALL"), "card_retry.webp": ((124, 392, 275, 444), "+1 TURN")}
# 전단지 카드에 겹친 전단지 셋: 이름, 왼쪽 위 · 오른쪽 위 · 왼쪽 아래(카드 안 px). 뒤에 있는 것부터.
FLYERS = [("menu", (32, 213), (183.8, 178), (81, 427.5)), ("lesson", (214.5, 187.5), (368.8, 220), (175.7, 372.5)), ("beer", (105, 235.5), (286, 223), (118.8, 432.5))]


def card_titles() -> dict[str, str]:
    table = dict(re.findall(r'msgid "(.*)"\nmsgstr "(.*)"', (ROOT / "lang/en.po").read_text(encoding="utf-8")))
    source = (ROOT / "game/card_round/rules/card_catalog.gd").read_text(encoding="utf-8")
    pairs = re.findall(r'"name": "([^"]+)"(?:(?!"name": ).)*?"art": "res://art/cards/([^"]+)"', source, re.S)
    return {file: table[name] for name, file in pairs}


def blur(values: np.ndarray, radius: int) -> np.ndarray:
    kernel = np.exp(-0.5 * (np.arange(-radius, radius + 1) / (radius / 2.5)) ** 2)
    for axis in (0, 1):
        values = np.apply_along_axis(lambda line: np.convolve(line, kernel, mode="same"), axis, values)
    return values


def wipe(pixels: np.ndarray, box: tuple[int, int, int, int], seed: int) -> tuple[int, int, int]:
    """box 안의 글자를 지우고 둘레 종이색으로 메운다. 지운 글자의 색을 돌려준다."""
    x0, y0, x1, y1 = box
    area = pixels[y0:y1, x0:x1, :3].astype(float)
    light = area.sum(axis=2)
    paper = np.median(area[light >= np.percentile(light, 55)], axis=0)
    away = np.abs(area - paper).sum(axis=2)
    color = np.median(area[away > away.max() * 0.8], axis=0)
    ink = away > 48
    for _ in range(4):  # 글자 가장자리의 흐린 점까지.
        grown = ink.copy()
        grown[1:] |= ink[:-1]; grown[:-1] |= ink[1:]; grown[:, 1:] |= ink[:, :-1]; grown[:, :-1] |= ink[:, 1:]
        ink = grown
    clean = (~ink).astype(float)
    weight = blur(clean, 24) + 1e-6
    smooth = np.stack([blur(area[:, :, c] * clean, 24) / weight for c in range(3)], axis=2)
    grain = (area - smooth).mean(axis=2)[~ink].std()
    noise = np.random.default_rng(seed).normal(0, grain * 0.7, ink.shape)[:, :, None]
    area[ink] = (smooth + noise)[ink]
    pixels[y0:y1, x0:x1, :3] = np.clip(area, 0, 255)
    return tuple(int(v) for v in color)


def write(image: Image.Image, text: str, left: float, width: float, center_y: float, size: int, color, centered: bool) -> None:
    """글자를 4배로 그려 줄인다(가장자리가 매끈하게). 폭을 넘으면 글자를 줄인다."""
    while ImageFont.truetype(str(FONT), size).getlength(text) > width:
        size -= 1
    font = ImageFont.truetype(str(FONT), size * 4)
    layer = Image.new("L", (image.width * 4, image.height * 4), 0)
    x = (left + (width - font.getlength(text) / 4) / 2 if centered else left) * 4
    ImageDraw.Draw(layer).text((x, center_y * 4 + size * 4 * 0.36), text, font=font, fill=255, anchor="ls")
    image.paste(Image.new("RGBA", image.size, (*color, 255)), (0, 0), layer.resize(image.size, Image.LANCZOS))


def paste_flyers(image: Image.Image, folder: Path) -> None:
    for name, top_left, top_right, bottom_left in FLYERS:
        flyer = Image.open(folder / f"{name}.png").convert("RGBA")
        across, down = np.subtract(top_right, top_left), np.subtract(bottom_left, top_left)
        to_card = np.array([across / flyer.width, down / flyer.height]).T
        back = np.linalg.inv(to_card)
        shift = -back @ np.array(top_left)
        big = 3  # 크게 옮긴 뒤 줄여서 계단을 없앤다.
        flyer_big = flyer.transform((image.width * big, image.height * big), Image.AFFINE,
            (back[0, 0] / big, back[0, 1] / big, shift[0], back[1, 0] / big, back[1, 1] / big, shift[1]), Image.BICUBIC)
        image.alpha_composite(flyer_big.resize(image.size, Image.LANCZOS))


def make(job: tuple) -> None:
    seed, file, title, flyers = job
    pixels = np.array(Image.open(CARDS / file).convert("RGBA"))
    color = wipe(pixels, TITLE, seed)
    plate = PLATES.get(file)
    plate_color = wipe(pixels, plate[0], seed) if plate else None
    image = Image.fromarray(pixels)
    write(image, title, 98, TITLE[2] - 98 - 6, TITLE_CENTER_Y, TITLE_SIZE, color, False)
    if plate:
        x0, y0, x1, y1 = plate[0]
        write(image, plate[1], x0, x1 - x0, (y0 + y1) / 2, 40, plate_color, True)
    if file == "card_flyers.webp":
        paste_flyers(image, flyers)
    image.save(CARDS / "en" / file, quality=92, method=6)


def main() -> None:
    flyers = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    (CARDS / "en").mkdir(exist_ok=True)
    jobs = [(seed, file, title, flyers) for seed, (file, title) in enumerate(card_titles().items())]
    if flyers is None:
        jobs = [job for job in jobs if job[1] != "card_flyers.webp"]
        print("card_flyers.webp 는 전단지 폴더를 주지 않아 그대로 두었습니다.")
    with ProcessPoolExecutor(max_workers=4) as pool:
        list(pool.map(make, jobs))


if __name__ == "__main__":
    main()
