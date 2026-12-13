#!/usr/bin/env python3
"""特徴表(traits.json)から、固定 seed で組み合わせを引く。矛盾する組は引き直す。

    python3 roll_traits.py swordsman --n 4 --seed 1          # 候補を表示
    python3 roll_traits.py swordsman --pick 2 --n 4 --seed 1 --apply   # 候補2を registry に保存

registry の entry に "traits": {軸: 値} を保存すると、gen.py が説明文の末尾に足して生成する。
(顔のルール・向き・頭身は、元の説明文(prompt)側で持つ)
"""

from __future__ import annotations

import argparse
import json
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def roll(table: dict, rng: random.Random, axes: list[str] | None = None, tries: int = 50) -> dict[str, str]:
    names = axes or list(table["axes"])
    banned = [set(p) for p in table.get("exclude", [])]
    for _ in range(tries):
        pick = {a: rng.choice(table["axes"][a]) for a in names}
        values = set(pick.values())
        if not any(b <= values for b in banned):
            return pick
    raise RuntimeError("矛盾しない組み合わせが見つかりません(exclude を見直してください)")


def roll_many(table: dict, n: int, seed: int, axes: list[str] | None = None) -> list[dict[str, str]]:
    rng = random.Random(seed)
    out: list[dict[str, str]] = []
    while len(out) < n:
        c = roll(table, rng, axes)
        if c not in out:
            out.append(c)
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("id")
    ap.add_argument("--n", type=int, default=4)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--axes", help="使う軸をカンマ区切りで(既定は全て)")
    ap.add_argument("--pick", type=int, help="保存する候補の番号(1始まり)")
    ap.add_argument("--apply", action="store_true", help="registry.json に保存")
    args = ap.parse_args()

    table = json.loads((HERE / "traits.json").read_text())
    cands = roll_many(table, args.n, args.seed, args.axes.split(",") if args.axes else None)
    for i, c in enumerate(cands, 1):
        print(f"[{i}] " + " / ".join(c.values()))
    if args.apply:
        if not args.pick:
            sys.exit("--apply には --pick が必要です")
        p = HERE / "registry.json"
        reg = json.loads(p.read_text())
        entry = next((e for e in reg["entries"] if e["id"] == args.id), None)
        if entry is None:
            sys.exit(f"レジストリにないID: {args.id}")
        entry["traits"] = cands[args.pick - 1]
        p.write_text(json.dumps(reg, ensure_ascii=False, indent=2) + "\n")
        print(f"{args.id} に候補{args.pick}を保存しました")


if __name__ == "__main__":
    main()
