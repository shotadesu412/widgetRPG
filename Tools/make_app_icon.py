from PIL import Image, ImageDraw, ImageFilter
from pathlib import Path
import math

SPR = Path("/Users/shota/Projects/WidgetRPG_new/Shared/Sprites.xcassets")
OUT = Path("/Users/shota/Projects/WidgetRPG_new/WidgetRPG/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
S = 1024

# 背景: UIのシアン(#00DCFF)に合わせた青→紺の放射グラデーション。
# 剣士が暗色なので、中央を明るくしてシルエットを浮かせる
CENTER, EDGE = (28, 92, 150), (9, 16, 32)
icon = Image.new("RGB", (S, S))
px = icon.load()
cx = cy = (S - 1) / 2
maxd = math.hypot(cx, cy)
for y in range(S):
    for x in range(S):
        t = min(1.0, (math.hypot(x - cx, y - cy) / maxd) ** 0.85)
        px[x, y] = tuple(round(CENTER[i] + (EDGE[i] - CENTER[i]) * t) for i in range(3))

# 剣士を大きく置く(1ドット=整数px を守る)
src = Image.open(SPR / "swordsman_idle_0.imageset/swordsman_idle_0.png").convert("RGBA")
src = src.crop(src.getbbox())
k = (S * 82 // 100) // src.height
sprite = src.resize((src.width * k, src.height * k), Image.Resampling.NEAREST)

# 足元の影で地に着いた感じを出す
sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(sh).ellipse(
    [S//2 - sprite.width//2, S//2 + sprite.height//2 - S//14,
     S//2 + sprite.width//2, S//2 + sprite.height//2 + S//28], fill=(0, 0, 0, 120))
icon.paste(sh.filter(ImageFilter.GaussianBlur(S//55)), (0, 0), sh.filter(ImageFilter.GaussianBlur(S//55)))

icon.paste(sprite, ((S - sprite.width) // 2, (S - sprite.height) // 2), sprite)

# 金の内枠(iOS の角丸マスクに食われないよう内側へ)
ACCENT = (0, 220, 255)   # UI の枠線と同じシアン
inset, thick = S // 13, max(4, S // 128)
ov = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(ov).rectangle([inset, inset, S - 1 - inset, S - 1 - inset],
                             outline=ACCENT + (255,), width=thick)
icon.paste(ov, (0, 0), ov)

OUT.parent.mkdir(parents=True, exist_ok=True)
icon.save(OUT)
print("saved", icon.size, icon.mode, "sprite x%d = %dx%d" % (k, sprite.width, sprite.height))
# ホーム画面サイズでの見え方を確認用に出す
icon.resize((180, 180), Image.Resampling.LANCZOS).save("/private/tmp/claude-501/-Users-shota-Projects-WidgetRPG-new/a742db2d-fdbf-45b3-9080-5baf1ed5e473/scratchpad/icon_small.png")
