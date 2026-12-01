# v37 制作データ

Godot 4.6.3。通常起動・Windowsプレイヤーは焼成済みのデータを使用します。制作時に使ったPythonやBlenderのインストールはプレイに必要ありません。

- `source/v37/departments.json` は480店舗の売場輪郭、既存ブランド、入口、用途、売場面積を保持しています。再配置は `authoring/v37/fit_departments.py` が行います。歩行経路、バックヤード、既存什器、NPCの行動範囲などを除いてから、陳列を置く場所を選びます。建築の元データはv36から継承しています。
- `support.json` は候補の中心と四隅をGodotで調べた結果です。支持床が安定している地点に什器を置きます。`wall-bays.json` の壁面売場は下地の物理検査と平面上の離隔検査を併用しています。
- 商品と什器は `build_collections.py`、`wall_collections.py`、`bake_collections.gd`、売場床は `sales_floor.py`、共用部の素材は `quarry.py`、`court_art.py`。写真風イラストの元データと素材の出自は `licenses/V37-ASSETS.md` に記載しています。制作時の依存はPython、Shapely 2.2、Pillow、NumPy、zstdです。
- `bake_districts.gd` で32m四方の売場シーンへ焼き込み、`district_stream_v37.gd` が近隣区画を読み込みます。入口照明はプレイヤー周辺の最大4灯を再利用します。移動床・階段・EVは既存の建築側で管理しています。
- 探訪記録は `user://mall-exploration-v37.cfg` に保存されます。座標の丸めで面積がゼロになった売場境界の断片は含めていません。未承認の構造案は通常版へ取り込んでいません。
