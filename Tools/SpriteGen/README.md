# SpriteGen — 64×64スプライトの生成と取り込み

基準は `CLAUDE.md` §6「アセットの基準」。生成は Retro Diffusion(Core、1枚 $0.10)。

| ファイル | 役割 |
|---|---|
| `registry.json` | 職22+オトモ42+敵7(下書き印つき)の説明文と、`approved`(確定した版)。ここを直して再生成する |
| `gen.py` | 一括生成。**`--budget` 必須**、`--dry-run` は無料の見積り |
| `import_sprite.py` | 背景・ノイズ除去 → 足元合わせ → アセットカタログへ書き出し |
| `import_anim.py` | アニメ(GIF/連番PNG)を状態ごとに取り込む。全コマ共通の位置合わせで動きを残す |
| `preview.py` | コマから確認用GIFと index.html を作る(複数並べて比較) |
| `silhouette.py` | 黒塗りのシルエット一覧と、輪郭が似すぎている組のランキング |
| `traits.json` / `roll_traits.py` | 特徴表から固定 seed で組み合わせを引く(値は仮の例。shota が決める) |
| `ASSET_PLAN.md` | 必要なアセットの全体像・費用・未決事項 |
| `tests/run_tests.py` | 取り込み処理・特徴抽選・レジストリのテスト |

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
- 敵は、オトモと ID が重なるもの(dragon / cthulhu / azathoth / nyarlathotep)はオトモ側の絵を共用。残り7体を下書きとして登録済み
- 下書き: `gen.py --draft`(Lite、$0.05、`out/draft/`)。小さな修正は `--seed` を固定する
