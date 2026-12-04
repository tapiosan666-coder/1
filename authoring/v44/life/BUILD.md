# v44 来館者の生成

Godot 4.6.3、Python 3、NumPy、Pillow で作成します。すべてプロジェクトのルートから実行します。ゲームの起動時には生成作業は発生しません。

```sh
stage=/tmp/fy-visitor-build
mkdir -p "$stage"
python authoring/v44/life/atelier.py "$stage"
godot --headless --script res://authoring/v44/life/bake_cast.gd -- "$stage"
python authoring/v44/life/links.py "$stage"
godot --headless --script res://authoring/v44/life/connector_survey.gd -- "$stage/links.json" "$stage/clear-links.json"
godot --headless --script res://authoring/v44/life/portal_survey.gd -- "$stage/groups.json" "$stage/approaches.json"
python authoring/v44/life/entrances_lobbies.py "$stage"
godot --headless --script res://authoring/v44/life/connector_survey.gd -- "$stage/extras.json" "$stage/extra-clear.json"
godot --headless --script res://authoring/v44/life/portal_survey.gd -- "$stage/extra-groups.json" "$stage/extra-approaches.json"
python authoring/v44/life/make_schedule.py "$stage"
godot --headless --fixed-fps 60 --script res://authoring/v44/life/verify_people.gd -- "$stage/trips-test.json"
godot --headless --fixed-fps 60 --script res://authoring/v43/life/check_runtime.gd -- "$stage/main-test.json"
```

同じ来館者は自宅側の店舗を起点に外出ごとに行先を選びます。描画範囲外の中間階や橋上の移動も時刻とIDから復元します。近くの来館者間でのすれ違いは実際の床・衝突に合わせ、カメラの近傍だけで計算します。階段は接続先の店舗または案内設備まで経路が成立した場合のみ使用します。昇降機の乗客運用は含みません。F12の既存切替と5,000人の探索対象は元のシステムを使います。
