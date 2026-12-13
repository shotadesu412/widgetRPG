#!/usr/bin/env python3
"""Retro Diffusion でスプライトを一括生成する(予算の上限つき)。

    python3 gen.py --dry-run                    # 無料の見積りだけ(課金なし)
    python3 gen.py --only archer,ninja --budget 0.5
    python3 gen.py --kind otomo --missing --budget 3.0
    python3 gen.py --only swordsman --draft --budget 0.3   # 下書き(Lite・out/draft/)
    python3 gen.py --only swordsman --seed 123 --budget 0.2 # seed 固定

- APIキーは ~/.config/retrodiffusion/key から読む(リポジトリに入れない)
- 出力は out/<id>_v<N>.png。既存を上書きせず、版番号を進める
- --budget を超える前に止まる。失敗は自動返金されるので、課金額は残高の差分で数える
"""

from __future__ import annotations

import argparse
import base64
import json
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
KEY_PATH = Path.home() / ".config" / "retrodiffusion" / "key"
API = "https://api.retrodiffusion.ai/v2"


def load_key() -> str:
    if not KEY_PATH.exists():
        sys.exit(f"APIキーがありません: {KEY_PATH}")
    return KEY_PATH.read_text().strip()


def call(key: str, method: str, path: str, body: dict | None = None) -> dict:
    req = urllib.request.Request(
        API + path,
        method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"X-RD-Token": key, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:  # 本文にキーは含まれない
        raise RuntimeError(f"HTTP {e.code}: {e.read().decode()[:300]}") from None


def request_body(entry: dict, model: str, check: bool, seed: int | None = None) -> dict:
    prompt = entry["prompt"]
    if entry.get("traits"):  # roll_traits.py で保存した特徴を末尾に足す
        prompt += ", " + ", ".join(entry["traits"].values())
    body = {
        "prompt": prompt,
        "prompt_style": model,
        "width": entry["size"],
        "height": entry["size"],
        "num_images": 1,
        "remove_bg": True,
    }
    if seed is not None:
        body["seed"] = seed  # 同じ seed + 少しだけ違う説明文で、構図を保ったまま試せる
    if check:
        body["check_cost"] = True
    return body


def next_version(out: Path, eid: str) -> int:
    n = 1
    while (out / f"{eid}_v{n}.png").exists():
        n += 1
    return n


def generate(key: str, entry: dict, model: str, out: Path, seed: int | None = None) -> tuple[Path, float]:
    task = call(key, "POST", "/inferences", request_body(entry, model, False, seed))["task_id"]
    for _ in range(60):
        time.sleep(4)
        t = call(key, "GET", f"/inferences/tasks/{task}")
        if t["status"] == "succeeded":
            res = t["result"]
            path = out / f"{entry['id']}_v{next_version(out, entry['id'])}.png"
            path.write_bytes(base64.b64decode(res["base64_images"][0]))
            return path, float(res.get("balance_cost") or 0)
        if t["status"] == "failed":
            raise RuntimeError("生成に失敗(自動返金されます)")
    raise RuntimeError("タイムアウト")


def select(entries: list[dict], args, out: Path) -> list[dict]:
    chosen = entries
    if args.only:
        ids = set(args.only.split(","))
        unknown = ids - {e["id"] for e in entries}
        if unknown:
            sys.exit(f"レジストリにないID: {sorted(unknown)}")
        chosen = [e for e in chosen if e["id"] in ids]
    if args.kind:
        chosen = [e for e in chosen if e["kind"] == args.kind]
    if args.missing:
        chosen = [e for e in chosen if not list(out.glob(f"{e['id']}_v*.png"))]
    return chosen


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("--only", help="カンマ区切りのID")
    ap.add_argument("--kind", choices=["job", "otomo", "enemy"])
    ap.add_argument("--missing", action="store_true", help="out/ に1枚もないものだけ")
    ap.add_argument("--budget", type=float, default=0.0, help="使ってよい上限(USD)。dry-run以外は必須")
    ap.add_argument("--dry-run", action="store_true", help="無料の見積りだけ(課金なし)")
    ap.add_argument("--out", default=str(HERE / "out"))
    ap.add_argument("--seed", type=int, help="seed を固定(小さな修正で、構図を保ちたいとき)")
    ap.add_argument("--draft", action="store_true",
                    help="下書き: 安い rd_lite__default($0.05)で out/draft/ に出す。良いものだけ本番で作り直す")
    ap.add_argument("--model", help="registry の既定モデルを上書き(例: rd_pro__default)")
    args = ap.parse_args()

    reg = json.loads((HERE / "registry.json").read_text())
    model = args.model or ("rd_lite__default" if args.draft else reg["defaults"]["model"])
    out = Path(args.out) / "draft" if args.draft else Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    targets = select(reg["entries"], args, out)
    if not targets:
        sys.exit("対象がありません")

    key = load_key()
    balance = call(key, "GET", "/inferences/credits")["balance"]
    print(f"残高 ${balance:.2f} / 対象 {len(targets)} 体")

    if args.dry_run:
        total = 0.0
        for e in targets:
            r = call(key, "POST", "/inferences", request_body(e, model, True, args.seed))
            total += r["balance_cost"]
        print(f"見積り合計 ${total:.2f}(1回ずつ生成した場合。無料の確認のみで課金なし)")
        return

    if args.budget <= 0:
        sys.exit("--budget を指定してください(例: --budget 1.0)")
    spent = 0.0
    for i, e in enumerate(targets, 1):
        est = call(key, "POST", "/inferences", request_body(e, model, True, args.seed))["balance_cost"]
        if spent + est > args.budget + 1e-9:
            print(f"予算上限のため停止(使用 ${spent:.2f} / 上限 ${args.budget:.2f})")
            break
        try:
            path, cost = generate(key, e, model, out, args.seed)
        except RuntimeError as err:
            print(f"[{i}/{len(targets)}] {e['id']}: {err}")
            continue
        spent += cost
        print(f"[{i}/{len(targets)}] {e['id']} -> {path.name}  (${cost:.2f}, 累計 ${spent:.2f})", flush=True)
    print(f"完了。使用 ${spent:.2f}")


if __name__ == "__main__":
    main()
