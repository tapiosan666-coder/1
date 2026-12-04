# v43 売場の再生成

実行時に外部ソフトは不要。Godot 4.6.3の通常起動で新しい三次元売場を表示する。店舗座標や衝突は既存の各館のデータに属する。

制作をやり直す場合はプロジェクトのコピーを使用する。以下の各工程の末尾には同じ作業用フォルダーの絶対パスを指定する。

1. Blender 4.3.2のバックグラウンドモードで `simplify_scans.py` を実行する。コマンド末尾は `-- 作業用フォルダー`。21品をUV付きで軽量化する。
2. Pythonで順に `scan_library.py`、`finishes.py`、`showrooms.py`、`casework.py`、`fronts.py`、`tills.py` を実行する。各コマンドの引数は作業用フォルダー。NumPy、Pillow、SciPyを使用する。元の食品ケース制作コードを読み込む工程にはShapelyも必要。文字組みにNoto Sans CJKとDejaVuを使用する。
3. Godotの `--headless --path . --script` で `bake.gd`、`bake_fronts.gd`、`bake_tills.gd` を順番に実行する。スクリプトパスの直後に `-- 作業用フォルダー` を渡す。最後の工程が作業用フォルダーに生成する `programs.json` は店舗接客設備の索引であり、プロジェクトの適用先は `assets/v40/density/retail/workshops/programs.json`。
4. Vulkan描画環境で `refit_bounds.gd` を実行する。これはv43の区画索引と必要な区画コピーを出力する。旧版の台帳は保持し、通常実行時には `assets/v43/retail/index.json` を参照する。
5. v42の制作記録がある場合、`verify.gd` で実描画デバイス上の座標・資源を照合できる。引数はv42の `cells.json` と結果JSONの出力先。 `survey.gd` はv42の候補点台帳・出力先・`installed` の3引数で、実際の静的衝突形状への接近と壁面展示の見通しを再検査する。

`surveyed-boards.json` は385件の既存看板の実測矩形。`cold-layouts.json` は229台の既存冷蔵ケース内の配置を5通りに共有した棚位置。原資料、改変方法、再配布条件は `licenses/V43-Retail.json` に記録している。
