#!/usr/bin/env python3
"""生成した64×64のスプライトを、アセットカタログへ取り込む。

    python3 import_sprite.py out/archer_v1.png --key archer --dry-run
    python3 import_sprite.py out/archer_v1.png --key archer --state idle --frame 0

処理(ドットは拡縮しない。位置合わせと掃除だけ):
  1. 背景が不透明なら、四隅の色から塗りつぶして透過にする
  2. 孤立した小さなゴミ(ノイズ)を消す
  3. 外形(bbox)を切り出し、横は中央・足元は下端から BASELINE_MARGIN 空けて 64×64 に置く
  4. Shared/Sprites.xcassets/<key>_<state>_<frame>.imageset を書き出す

高さ(bbox)は絵ごとに違ってよい(伝説の大型オトモなど)。極端な値は警告だけ出す。
"""

from __future__ import annotations

import argparse
import json
import sys
from collections import deque
from pathlib import Path

from PIL import Image

CANVAS = 64
ALLOWED_CANVAS = (64, 96)  # 96 は大型(ボス・伝説オトモ)のみ
BASELINE_MARGIN = 2  # 足元と画像の下端の間のドット数
MIN_BLOB_FRACTION = 0.02  # 最大の塊に対して、これ未満の孤立した塊はノイズとして消す
HERE = Path(__file__).resolve().parent
DEFAULT_ASSETS = HERE.parent.parent / "Shared" / "Sprites.xcassets"


def remove_background(im: Image.Image, tol: int = 24) -> Image.Image:
    """四隅がほぼ同じ不透明色なら、その色を外側から塗りつぶして透過にする。"""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    if any(c[3] < 255 for c in corners):
        return im  # すでに透過あり

    def close(a, b):
        return all(abs(a[i] - b[i]) <= tol for i in range(3))

    base = corners[0]
    if not all(close(base, c) for c in corners):
        return im  # 四隅が揃わない=背景と判断しない
    seen = [[False] * w for _ in range(h)]
    q = deque()
    for x, y in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        q.append((x, y))
    while q:
        x, y = q.popleft()
        if not (0 <= x < w and 0 <= y < h) or seen[y][x]:
            continue
        if not close(px[x, y], base):
            continue
        seen[y][x] = True
        px[x, y] = (0, 0, 0, 0)
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return im


def remove_specks(im: Image.Image) -> Image.Image:
    """最大の塊に対して極端に小さい孤立ドットの塊を消す(8近傍で連結)。"""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    label = [[0] * w for _ in range(h)]
    blobs: list[list[tuple[int, int]]] = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0 or label[y][x]:
                continue
            blobs.append([])
            idx = len(blobs)
            q = deque([(x, y)])
            label[y][x] = idx
            while q:
                cx, cy = q.popleft()
                blobs[-1].append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] and not label[ny][nx]:
                            label[ny][nx] = idx
                            q.append((nx, ny))
    if not blobs:
        return im
    biggest = max(len(b) for b in blobs)
    for b in blobs:
        if len(b) < biggest * MIN_BLOB_FRACTION and len(b) <= 6:
            for x, y in b:
                px[x, y] = (0, 0, 0, 0)
    return im


def place_on_canvas(im: Image.Image, size: int = CANVAS) -> Image.Image:
    CANVAS = size  # noqa: N806(以下の計算は渡されたキャンバス寸法で行う)
    bbox = im.getbbox()
    if bbox is None:
        raise ValueError("透明な画像です(何も描かれていません)")
    sprite = im.crop(bbox)
    w, h = sprite.size
    if w > CANVAS or h > CANVAS - BASELINE_MARGIN:
        raise ValueError(f"絵が大きすぎます: {w}x{h}(上限 {CANVAS}x{CANVAS - BASELINE_MARGIN})")
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    canvas.paste(sprite, ((CANVAS - w) // 2, CANVAS - BASELINE_MARGIN - h), sprite)
    return canvas


def place_sequence(frames: list[Image.Image], size: int = CANVAS) -> list[Image.Image]:
    CANVAS = size  # noqa: N806
    """アニメ用。全コマの外形(和集合)を基準に、同じ位置ずれで置く(コマごとに揃えると動きが消える)。"""
    boxes = [f.getbbox() for f in frames]
    if any(b is None for b in boxes):
        raise ValueError("透明なコマがあります")
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    w, h = x1 - x0, y1 - y0
    if w > CANVAS or h > CANVAS - BASELINE_MARGIN:
        raise ValueError(f"動きの範囲が大きすぎます: {w}x{h}(上限 {CANVAS}x{CANVAS - BASELINE_MARGIN})")
    ox, oy = (CANVAS - w) // 2, CANVAS - BASELINE_MARGIN - h
    out = []
    for f in frames:
        canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        piece = f.crop((x0, y0, x1, y1))
        canvas.paste(piece, (ox, oy), piece)
        out.append(canvas)
    return out


def process_sequence(frames: list[Image.Image], size: int = CANVAS) -> list[Image.Image]:
    return place_sequence([remove_specks(remove_background(f)) for f in frames], size)


def pick_frames(available: int, want: int) -> list[int]:
    """available コマから want コマを等間隔で選ぶ(先頭を含む)。"""
    if want >= available:
        return list(range(available))
    if want == 1:
        return [0]
    return [round(i * (available - 1) / (want - 1)) for i in range(want)]


def process(im: Image.Image) -> Image.Image:
    return place_on_canvas(remove_specks(remove_background(im)), im.size[0])


def write_imageset(im: Image.Image, assets: Path, name: str) -> Path:
    d = assets / f"{name}.imageset"
    d.mkdir(parents=True, exist_ok=True)
    im.save(d / f"{name}.png")
    (d / "Contents.json").write_text(
        json.dumps(
            {"images": [{"idiom": "universal", "filename": f"{name}.png"}],
             "info": {"author": "xcode", "version": 1}},
            indent=2,
        )
        + "\n"
    )
    return d


def metrics(im: Image.Image) -> dict:
    bbox = im.getbbox()
    colors = {p for p in im.get_flattened_data() if p[3] > 0} if hasattr(im, "get_flattened_data") else {p for p in im.getdata() if p[3] > 0}
    return {"bbox_w": bbox[2] - bbox[0], "bbox_h": bbox[3] - bbox[1], "colors": len(colors)}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("input")
    ap.add_argument("--key", required=True, help="spriteKey(職ID / オトモ種族ID / 敵ID)")
    ap.add_argument("--state", default="idle")
    ap.add_argument("--frame", type=int, default=0)
    ap.add_argument("--assets", default=str(DEFAULT_ASSETS))
    ap.add_argument("--dry-run", action="store_true", help="書き出さずに結果だけ表示")
    args = ap.parse_args()

    src = Image.open(args.input)
    if src.size[0] != src.size[1] or src.size[0] not in ALLOWED_CANVAS:
        sys.exit(f"64x64 か 96x96 の画像のみ対応です(実際: {src.size[0]}x{src.size[1]})")
    out = process(src)
    m = metrics(out)
    name = f"{args.key}_{args.state}_{args.frame}"
    print(f"{name}: 外形 {m['bbox_w']}x{m['bbox_h']} / {m['colors']}色")
    if m["bbox_h"] < 24:
        print("  警告: 高さが小さすぎます(24未満)。意図したものか確認してください")
    if args.dry_run:
        return
    print("  書き出し:", write_imageset(out, Path(args.assets), name))


if __name__ == "__main__":
    main()
