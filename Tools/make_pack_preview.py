"""購入アセットパックの中身をカテゴリごとの一覧画像にする(閲覧用)。

パックは点数が多くて Finder では追えないので、フォルダ単位で
「全スプライト+ファイル名+実寸」を並べたコンタクトシートを作る。

    Tools/AssetPipeline/.venv/bin/python Tools/make_pack_preview.py

出力: Tools/AssetPacks/_Preview/<カテゴリ>.png
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent / "AssetPacks" / "Pixel UI & HUD" / "Sprites"
OUT = Path(__file__).resolve().parent / "AssetPacks" / "_Preview"

CELL = 150          # 1マスの一辺(px)
MAX_ART = 116       # マス内でスプライトが占める最大辺
COLS = 10
BG = (26, 26, 34)
FG = (232, 224, 200)
SUB = (150, 150, 168)


def fit(im: Image.Image) -> tuple[Image.Image, int]:
    """1ドット=整数px を保ったまま、マスに収まる最大倍率で拡大する。
    1倍でも収まらない大きいスプライトだけ縮小にフォールバックする。"""
    k = max(1, min(MAX_ART // max(1, im.width), MAX_ART // max(1, im.height)))
    if im.width * k > MAX_ART or im.height * k > MAX_ART:
        r = min(MAX_ART / im.width, MAX_ART / im.height)
        return im.resize((max(1, int(im.width * r)), max(1, int(im.height * r))),
                         Image.Resampling.NEAREST), 0
    return im.resize((im.width * k, im.height * k), Image.Resampling.NEAREST), k


def sheet(pngs: list[Path], base: Path, title: str, out: Path) -> None:
    rows = (len(pngs) + COLS - 1) // COLS
    W, H = COLS * CELL, rows * CELL + 46
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.text((12, 12), f"{title}  —  {len(pngs)}点", fill=FG)
    d.line([(0, 38), (W, 38)], fill=(70, 70, 90))

    for i, p in enumerate(pngs):
        try:
            src = Image.open(p).convert("RGBA")
        except Exception:
            continue
        art, k = fit(src)
        cx = (i % COLS) * CELL
        cy = (i // COLS) * CELL + 46
        # 市松模様の下敷き(透明部分が分かるように)
        for by in range(0, CELL - 34, 8):
            for bx in range(0, CELL - 8, 8):
                if (bx // 8 + by // 8) % 2 == 0:
                    d.rectangle([cx + 4 + bx, cy + 4 + by,
                                 cx + 11 + bx, cy + 11 + by], fill=(38, 38, 48))
        img.paste(art, (cx + (CELL - art.width) // 2,
                        cy + (CELL - 34 - art.height) // 2), art)
        rel = p.relative_to(base).as_posix()
        label = rel if len(rel) <= 22 else "…" + rel[-21:]
        d.text((cx + 5, cy + CELL - 30), label, fill=FG)
        d.text((cx + 5, cy + CELL - 17),
               f"{src.width}x{src.height}" + (f" x{k}" if k else " (縮小)"), fill=SUB)
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print(f"  {out.name:28s} {len(pngs):4d}点  {img.size[0]}x{img.size[1]}")


def main() -> None:
    if not ROOT.exists():
        raise SystemExit(f"パックが見つかりません: {ROOT}\n"
                         "先に zip を Tools/AssetPacks/ へ展開してください。")
    OUT.mkdir(parents=True, exist_ok=True)
    print("一覧シートを生成:")
    for cat in sorted(p for p in ROOT.iterdir() if p.is_dir()):
        pngs = sorted(q for q in cat.rglob("*.png") if q.name != "All.png")
        if not pngs:
            continue
        # 点数が多いカテゴリは分割する(1枚が巨大になると開けない)
        per = COLS * 12
        chunks = [pngs[i:i + per] for i in range(0, len(pngs), per)]
        for n, chunk in enumerate(chunks, 1):
            suffix = "" if len(chunks) == 1 else f"_{n}"
            sheet(chunk, cat, f"{cat.name}{suffix}", OUT / f"{cat.name}{suffix}.png")
    print(f"\n出力先: {OUT}")


if __name__ == "__main__":
    main()
