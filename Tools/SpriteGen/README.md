# SpriteGen — 64×64スプライトの生成と取り込み

基準は `CLAUDE.md` §6「アセットの基準」。生成は Retro Diffusion(Core、1枚 $0.10)。

| ファイル | 役割 |
|---|---|
| `registry.json` | 全64体(職22+オトモ42)の説明文。ここを直して再生成する |
| `gen.py` | 一括生成。**`--budget` 必須**、`--dry-run` は無料の見積り |
| `import_sprite.py` | 背景・ノイズ除去 → 足元合わせ → アセットカタログへ書き出し |
| `tests/run_tests.py` | 取り込み処理とレジストリのテスト |

```bash
python3 gen.py --dry-run                         # 全体の見積り(無料)
python3 gen.py --only archer,ninja --budget 0.5  # 指定の体だけ
python3 gen.py --kind job --missing --budget 2.5 # 未生成の職だけ
python3 import_sprite.py out/archer_v1.png --key archer   # 取り込み(xcodegen generate も必要)
Tools/AssetPipeline/.venv/bin/python Tools/SpriteGen/tests/run_tests.py
```

- APIキーは `~/.config/retrodiffusion/key`(chmod 600)。リポジトリに入れない
- 生成物は `out/`(gitignore)。気に入ったものだけ `import_sprite.py` で取り込む
- 取り込み後は `xcodegen generate` が必要(アセットを足したとき)
- 説明文は被写体だけ。人間は顔を隠す・モンスターは光る目(`CLAUDE.md` §6)
- 敵13体は未登録(定義が別の場所にあるため、次の対応)
