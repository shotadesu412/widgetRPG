"""購入UIパックから、使う素材だけを Sprites.xcassets へ取り込む。

    Tools/AssetPipeline/.venv/bin/python Tools/import_ui_pack.py

## なぜスクリプトにするか
手で cp すると (1) どの素材を使っているか分からなくなる (2) cap を測り直せない
(3) テーマを差し替えるたびに全部やり直しになる。ここに一覧を持たせて再実行可能にする。

## プリスケール(scale)
パックは 1px = 1ドット。そのまま置くと 1ドット = 1pt となり、
枠が1pxの素材は画面上で 1pt(3画面px)の細い線にしかならない。
**整数倍で先に拡大してから取り込む**ことで 1ドット = N pt になり、枠が太く見える。
拡大は NEAREST なのでドットは崩れない。cap も同じ倍率を掛ける。

## cap
9-slice の固定幅。実測値を持たせる(目分量だと角が引き伸ばされて潰れる)。
ここの cap は**元素材に対する値**で、scale は自動で掛かる。
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent
SRC = ROOT / "AssetPacks" / "Pixel UI & HUD" / "Sprites"
DST = ROOT.parent / "Shared" / "Sprites.xcassets"

THEME = "Blue"

# (アセット名, パック内のパス, 元素材のcap, プリスケール倍率)
# cap は「中央行/列を端から走査して枠の厚みを測った値 + 角丸のぶん」
ASSETS: list[tuple[str, str, int, int]] = [
    # パネル: PanelLarge は 2px のシアン枠。x2 で 4pt になり、細さが気にならない
    ("ui_pack_panel",          f"Panels/{THEME}/PanelLarge.png",          3, 2),
    # 細めが欲しくなったときの差し替え先(1px黒縁 + 1pxシアン線)
    ("ui_pack_panel_thin",     f"Panels/{THEME}/PanelOutlined.png",       3, 2),
    ("ui_pack_card",           f"Panels/{THEME}/Card.png",                3, 2),
    ("ui_pack_slot",           f"Panels/{THEME}/GridPanelInner.png",      2, 2),
    ("ui_pack_slot_frame",     f"Panels/{THEME}/GridPanelFrame.png",      4, 2),
    # ボタン: Unpressed/Pressed は全テーマ共通のグレーで、色が乗るのは
    # Highlighted/Press だけ。素の状態に Highlighted、押下に Pressed を使う
    ("ui_pack_button",         f"Buttons/{THEME}/ButtonA_Highlighted.png", 3, 2),
    ("ui_pack_button_pressed", f"Buttons/{THEME}/ButtonA_Pressed.png",     3, 2),
    # タブ素材(TabTop/TabInactiveTop)は上向き専用で下辺が開いており、
    # 横並びの切り替えには使えなかったので取り込まない。
    # PixelSegmentedControl は panel_thin の不透明度で選択を表す。
    # バー(HP/経験値)。背景(溝)の上に色付きの塗りを敷く2層で使う。
    # 高さ8pxしかないので cap は横方向の実測値(4)だけを効かせる
    ("ui_pack_bar_bg",         f"ValueBars/{THEME}/BossBarABackground.png", 5, 2),
    # 星(オトモ・装備のレア度)
    ("ui_pack_star_full",      f"Stars/{THEME}/Star_Full.png",            0, 2),
    ("ui_pack_star_empty",     f"Stars/{THEME}/Star_Empty.png",           0, 2),
    # トグル(武器/防具の切り替えなど)
    ("ui_pack_switch_on",      f"FormElements/{THEME}/SwitchOn.png",      0, 2),
    ("ui_pack_switch_off",     f"FormElements/{THEME}/SwitchOff.png",     0, 2),
]


def imageset(name: str, rel: str, cap: int, scale: int) -> str:
    src = SRC / rel
    if not src.exists():
        return f"  なし   {name:24s} {rel}"
    im = Image.open(src).convert("RGBA")
    w0, h0 = im.size
    if scale > 1:
        im = im.resize((w0 * scale, h0 * scale), Image.Resampling.NEAREST)
    d = DST / f"{name}.imageset"
    d.mkdir(parents=True, exist_ok=True)
    for old in d.glob("*.png"):
        old.unlink()
    im.save(d / f"{name}.png")
    (d / "Contents.json").write_text(json.dumps({
        "images": [{"idiom": "universal", "filename": f"{name}.png"}],
        "info": {"author": "xcode", "version": 1},
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return (f"  取込   {name:24s} {w0}x{h0} x{scale} → {im.width}x{im.height}"
            f"  cap {cap * scale}  ({rel})")


def main() -> None:
    if not SRC.exists():
        raise SystemExit(f"パックが見つかりません: {SRC}\n"
                         "zip を Tools/AssetPacks/ へ展開してください。")
    print(f"テーマ: {THEME}")
    for name, rel, cap, scale in ASSETS:
        print(imageset(name, rel, cap, scale))
    print("\nSwift 側の cap は Shared/UI/Palette.swift の UIPack を参照。"
          "\nここで scale を変えたら cap も同じ倍率に直すこと。")


if __name__ == "__main__":
    main()
