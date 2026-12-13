#!/usr/bin/env python3
"""スプライトを黒塗りのシルエットにして並べ、似すぎている組を洗い出す。

    python3 silhouette.py                    # registry の approved を対象
    python3 silhouette.py out/a_v1.png out/b_v2.png   # 画像を直接指定
    python3 silhouette.py --out sheet.png --top 5

出力: シルエット一覧の画像と、似ている組のランキング(輪郭が重なる割合 IoU)。
個性の確認用。IoU が高い(0.6以上目安)組は、輪郭で見分けにくい。
"""

from __future__ import annotations

import argparse
import json
from itertools import combinations
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"


def mask(im: Image.Image) -> set[tuple[int, int]]:
    """不透明な点の集合。足元と中心を揃えて、位置のずれを無視する。"""
    im = im.convert("RGBA")
    bbox = im.getbbox()
    if bbox is None:
        return set()
    cx, base = (bbox[0] + bbox[2]) // 2, bbox[3]
    px = im.load()
    return {(x - cx, y - base) for y in range(im.height) for x in range(im.width) if px[x, y][3] > 0}


def iou(a: set, b: set) -> float:
    union = len(a | b)
    return len(a & b) / union if union else 0.0


def sheet(items: list[tuple[str, Image.Image]], scale: int = 3, cols: int = 6) -> Image.Image:
    rows = (len(items) + cols - 1) // cols
    cell = 64 * scale
    out = Image.new("RGB", (cols * cell, rows * (cell + 14)), (255, 255, 255))
    d = ImageDraw.Draw(out)
    for i, (name, im) in enumerate(items):
        im = im.convert("RGBA")
        sil = Image.new("RGBA", im.size, (0, 0, 0, 255))
        sil.putalpha(im.getchannel("A"))
        sil = sil.resize((cell, cell), Image.NEAREST)
        x, y = (i % cols) * cell, (i // cols) * (cell + 14)
        out.paste(sil, (x, y + 14), sil)
        d.text((x + 2, y + 1), name, fill=(0, 0, 0))
    return out


def load_targets(paths: list[str]) -> list[tuple[str, Image.Image]]:
    if paths:
        return [(Path(p).stem, Image.open(p)) for p in paths]
    reg = json.loads((HERE / "registry.json").read_text())
    return [(eid, Image.open(OUT / f"{stem}.png")) for eid, stem in reg.get("approved", {}).items()]


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("images", nargs="*")
    ap.add_argument("--out", default=str(OUT / "silhouettes.png"))
    ap.add_argument("--top", type=int, default=5)
    args = ap.parse_args()
    items = load_targets(args.images)
    if len(items) < 2:
        raise SystemExit("2枚以上必要です")
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    sheet(items).save(args.out)
    print("一覧:", args.out)
    masks = {n: mask(im) for n, im in items}
    pairs = sorted(((iou(masks[a], masks[b]), a, b) for a, b in combinations(masks, 2)), reverse=True)
    print(f"似ている組(輪郭の重なり IoU の上位{args.top})")
    for v, a, b in pairs[: args.top]:
        print(f"  {v:.2f}  {a} / {b}")


if __name__ == "__main__":
    main()
