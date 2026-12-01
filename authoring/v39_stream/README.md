# 室内什器と日射

固定の不透明な構造床に対し、太陽に投影した什器の外接箱が全面で覆われる場合に、方向光のシャドウパスを省略します。描画、物理、店舗照明は通常どおり有効です。太陽が設計角度から動いた場合は方向光の全レイヤーを復元します。

外郭・床・開口・固定照明を編集したときは、Godotプロジェクトのルートで以下を実行します。Python 3、NumPy、Shapely 2とGodot 4.6.3を使います。

```sh
python authoring/v39_stream/select_shells.py /tmp/fy-shells.json
godot --headless --script authoring/v39_stream/export_shadow_roofs.gd -- /tmp/fy-shells.json /tmp/fy-roofs.bin
python authoring/v39_stream/bake_cover.py /tmp/fy-roofs.bin source/v39_stream/opaque-roofs.json
```

対象は実際の通常版シェルが参照する描画メッシュです。透明面・変形面・上向きでない面・短距離専用面・B館のエスカレーター改築領域を除きます。2 m四方がすべて床実体の内側に入るセルのみ使用します。天窓、床開口、外壁沿いの不確定な領域は従来の影を維持します。
