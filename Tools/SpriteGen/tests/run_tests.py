"""取り込み処理のスモークテスト(pytest不要)。

    Tools/AssetPipeline/.venv/bin/python Tools/SpriteGen/tests/run_tests.py
"""

from __future__ import annotations

import json
import sys
import tempfile
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import import_sprite as imp  # noqa: E402

fails = 0


def check(name: str, cond: bool) -> None:
    global fails
    print(("OK   " if cond else "FAIL ") + name)
    fails += 0 if cond else 1


def figure(bg=(0, 0, 0, 0), x0=20, y0=10, w=16, h=30, color=(200, 40, 40, 255)) -> Image.Image:
    im = Image.new("RGBA", (64, 64), bg)
    for x in range(x0, x0 + w):
        for y in range(y0, y0 + h):
            im.putpixel((x, y), color)
    return im


# 1. 不透明な背景が透過になる(絵の色は残る)
im = imp.remove_background(figure(bg=(10, 120, 130, 255)))
check("不透明背景を透過にする", im.getpixel((0, 0))[3] == 0 and im.getpixel((25, 20))[3] == 255)

# 2. 背景と同じ色が絵の内側にあっても、外側から塗るので内側は残る
inner = figure(bg=(10, 120, 130, 255))
for x in range(26, 30):
    for y in range(20, 24):
        inner.putpixel((x, y), (10, 120, 130, 255))
res = imp.remove_background(inner)
check("絵の内側の同色は消さない", res.getpixel((27, 21))[3] == 255)

# 3. 四隅が揃わなければ背景とみなさない
mixed = figure(bg=(255, 255, 255, 255))
mixed.putpixel((0, 0), (0, 0, 0, 255))
check("四隅が不揃いなら何もしない", imp.remove_background(mixed).getpixel((5, 5))[3] == 255)

# 4. 孤立した小さなゴミを消し、本体は残す
noisy = figure()
noisy.putpixel((3, 3), (255, 255, 255, 255))
noisy.putpixel((60, 60), (255, 255, 255, 255))
clean = imp.remove_specks(noisy)
check("孤立ドットを消す", clean.getpixel((3, 3))[3] == 0 and clean.getpixel((60, 60))[3] == 0)
check("本体は消さない", clean.getpixel((25, 20))[3] == 255)

# 5. 足元と中央の位置合わせ
placed = imp.place_on_canvas(figure(x0=2, y0=5, w=10, h=20))
bb = placed.getbbox()
check("足元が下端から余白ぶん上", bb[3] == imp.CANVAS - imp.BASELINE_MARGIN)
check("横が中央", abs((bb[0] + bb[2]) / 2 - imp.CANVAS / 2) <= 1)
check("サイズは変えない", (bb[2] - bb[0], bb[3] - bb[1]) == (10, 20))

# 6. 大きすぎる絵は拒否、空の絵も拒否
try:
    imp.place_on_canvas(figure(x0=0, y0=0, w=64, h=64))
    check("大きすぎる絵を拒否", False)
except ValueError:
    check("大きすぎる絵を拒否", True)
try:
    imp.place_on_canvas(Image.new("RGBA", (64, 64), (0, 0, 0, 0)))
    check("空の絵を拒否", False)
except ValueError:
    check("空の絵を拒否", True)

# 7. imageset の書き出し(Contents.json の形がXcodeと同じ)
with tempfile.TemporaryDirectory() as tmp:
    d = imp.write_imageset(imp.process(figure(bg=(1, 2, 3, 255))), Path(tmp), "test_idle_0")
    meta = json.loads((d / "Contents.json").read_text())
    check("imageset を書く", (d / "test_idle_0.png").exists()
          and meta["images"][0]["filename"] == "test_idle_0.png")
    check("書き出した画像が64x64", Image.open(d / "test_idle_0.png").size == (64, 64))

# 8. レジストリの整合性
reg = json.loads((Path(__file__).resolve().parent.parent / "registry.json").read_text())
ids = [e["id"] for e in reg["entries"]]
check("IDが重複しない", len(ids) == len(set(ids)))
check("全エントリに説明文とサイズがある", all(e.get("prompt") and e.get("size") == 64 for e in reg["entries"]))
check("職22+オトモ42", sum(e["kind"] == "job" for e in reg["entries"]) == 22
      and sum(e["kind"] == "otomo" for e in reg["entries"]) == 42)

print(f"\n{'全て成功' if not fails else str(fails) + ' 件失敗'}")
sys.exit(1 if fails else 0)
