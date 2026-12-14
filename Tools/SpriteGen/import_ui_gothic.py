#!/usr/bin/env python3
"""ゴシックUIキット(PixelLab create_ui_asset で生成)を 9-slice 素材として取り込む。

    cd Tools/SpriteGen && ../AssetPipeline/.venv/bin/python import_ui_gothic.py

- 元絵: ui/gothic_kit.png(256x256。PixelLab の UI アセット caba8a67-cdd0-443c-8c21-624e3302407e)
- 各部品を「四隅 + 中央から取った細い帯」に詰め直す。引き伸ばすのは帯だけになるので、
  辺の鋲や傷・ボタンの仮文字が伸びて汚れない
- 1ドット = 1pt(@1x)で書き出す。cap はここの値がそのまま Palette.swift の UIPack.gothic* になる
- 出力: Shared/Sprites.xcassets/ui_gothic_<名前>.imageset
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageEnhance

from import_sprite import write_imageset

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parent.parent / "Shared" / "Sprites.xcassets"
KIT = HERE / "ui" / "gothic_kit.png"

# 名前: (元絵での範囲, 横cap, 縦cap, 帯を取る位置x, 帯を取る位置y) 位置 None = 中央
# ボタンは仮文字「BUTTON」と左右中央の鋲を避けるため、帯を x=81 / y=12 から取る
PIECES = {
    "panel": ((1, 1, 165, 115), 28, 28, None, 40),
    "card": ((165, 3, 250, 113), 12, 12, None, None),
    "button": ((5, 117, 121, 158), 18, 12, 81, 12),
    "slot": ((126, 116, 184, 174), 13, 13, 14, 14),
    "bar_bg": ((5, 167, 126, 191), 15, 10, None, None),
    "tabbar": ((5, 197, 251, 251), 26, 24, None, None),
}
BAND = 2  # 伸ばす帯の太さ(px)


def compact(im: Image.Image, cap: int, capy: int, mx: int | None, my: int | None) -> Image.Image:
    w, h = im.size
    mx = w // 2 if mx is None else mx
    my = h // 2 if my is None else my
    xs = list(range(cap)) + list(range(mx, mx + BAND)) + list(range(w - cap, w))
    ys = list(range(capy)) + list(range(my, my + BAND)) + list(range(h - capy, h))
    out = Image.new("RGBA", (len(xs), len(ys)))
    src = im.load()
    dst = out.load()
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            dst[i, j] = src[x, y]
    return out


def main() -> None:
    kit = Image.open(KIT).convert("RGBA")
    made = {}
    for name, (box, cap, capy, mx, my) in PIECES.items():
        piece = kit.crop(box)
        piece = piece.crop(piece.getbbox())
        out = compact(piece, cap, capy, mx, my)
        made[name] = out
        write_imageset(out, ASSETS, f"ui_gothic_{name}")
        print(name, out.size, "cap", cap, capy)

    # 押下中のボタン: 暗く沈める
    pressed = ImageEnhance.Brightness(made["button"]).enhance(0.65)
    write_imageset(pressed, ASSETS, "ui_gothic_button_pressed")

    # 選択枠: カードの内側を抜き、金を明るくして重ねても下地が見えるようにする
    frame = ImageEnhance.Brightness(made["card"]).enhance(1.45)
    px = frame.load()
    inset = 5
    for y in range(inset, frame.height - inset):
        for x in range(inset, frame.width - inset):
            px[x, y] = (0, 0, 0, 0)
    write_imageset(frame, ASSETS, "ui_gothic_slot_frame")
    print("button_pressed / slot_frame")

    # 星: 購入パックの星(シアン3階調)を金の3階調に置き換える。空の星はそのまま流用
    gold = {(0, 93, 255): (150, 100, 40), (0, 172, 255): (210, 160, 70), (0, 220, 255): (245, 215, 130)}
    star = Image.open(ASSETS / "ui_pack_star_full.imageset" / "ui_pack_star_full.png").convert("RGBA")
    sp = star.load()
    for y in range(star.height):
        for x in range(star.width):
            r, g, b, a = sp[x, y]
            if a and (r, g, b) in gold:
                sp[x, y] = (*gold[(r, g, b)], a)
    write_imageset(star, ASSETS, "ui_gothic_star_full")
    print("star_full")


if __name__ == "__main__":
    main()
