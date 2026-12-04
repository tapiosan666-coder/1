# C館の水辺と回廊

C館1Fの雨庭と南側の専門店街を桟道で結んだ。桟道は6個の距離制御区画に分け、歩行面の継ぎ目、勾配、側面手すりの衝突形状を中心線から生成する。既存桟橋の手すりには東側だけに出入口を設けた。2F・3Fは6棟18区間で回廊の床と端部を後退させた。各棟の共用通路に面した1F店舗側壁では、壁、衝突、遮蔽に共通の断面を用い、6業種に合わせた商品の展示窓を設けた。

B1南東の工房街とRF夕凪テラスも通常の距離制御に含まれる。屋上のテラスは陸側の2本の支柱から屋根を張り出し、中央の眺望を開いた。支持の検査はゲームの既存屋上床への接触を対象とする。

## 再生成

Godot 4.6.3と、NumPy、Pillow、Shapely 2.1を使う。平面の差分算出と区画の選定にはGitのv43確定コミット `6155a6ef` の原データを使用する。ゲームの起動には制作ツールは不要。

```sh
python authoring/v44/resort/bays.py
python authoring/v44/resort/returns.py
python authoring/v44/resort/quarter.py /tmp/fy44-resort-build
godot --script authoring/v44/resort/warp.gd -- /tmp/fy44-resort-build
godot --script authoring/v44/resort/bake_return_seam.gd
godot --script authoring/v44/resort/bake.gd -- /tmp/fy44-resort-build
python authoring/v44/resort/map_changes.py /tmp/fy44-resort-build
godot --headless --script authoring/v40/performance/bake_atlas.gd
```

メッシュ加工・比較には実レンダラーが必要。生成時の継承シーンを展開した状態で書き出し、階層をフレーム単位に追加するストリーミング処理に渡す。空間区画の索引は `assets/v44/resort/shell-index.json`、作成した小区画の索引は `assets/v44/resort/index.json` にある。

## 検証

`check_walk.gd` は通常版のプレイヤーにW入力を送り、`stores` は各店舗の入口、`waterfront` は桟道の往復を検査する。出力JSONの絶対パスと分類名を `--` の後ろに指定する。店舗ごとに入口の通路から個別に開始する。全館巡回の連続撮影は別の検証である。RF店舗では既存の店頭歩行台帳と物理床で支持が確認された幅内から開始する。

`check_barriers.gd` は桟道で3断面の両側手すりに押し当て、屋上テラスの2本の支柱下に既存の支持床を確認する。`check_display.gd` は元のシーンと改築後のシーンそれぞれで、実際に描画される三角形に対する光線交差を調べる。地形による視線の遮蔽を除き、展示商品の後ろにある元の壁に奥行きが生まれたかを判定する。

## 素材

桟道、屋上の膜屋根、店舗工房、展示商品のメッシュはこのプロジェクトで制作。木、金属、石、布などには既存のプロジェクト内素材を使用した。ウィンドウの低反射ガラスはGodotのStandardMaterial3Dを使用した。
