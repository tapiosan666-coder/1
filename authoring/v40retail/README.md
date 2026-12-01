# 店舗ストリーミングの再生成

Godot 4.6.3 でプロジェクトを一度インポートしてから、プロジェクトのルートで次の順に実行します。最初の2工程は描画可能な環境で実行します。

```sh
godot --script res://authoring/v40retail/bake.gd -- --v36-dynamic-shops
godot --script res://authoring/v40retail/canonicalize.gd
python authoring/v40retail/index_inputs.py
```

対象は既存1階売場139店舗です。元の什器位置、商品、衝突面、売場名は元データで編集します。開発プロジェクトでは該当店舗の元データの変更を読み込み時に検出して再生成前でも動的配置に戻ります。出荷用データの更新時は上記3工程を実施します。

残りの階の店舗は既存の街区ストリームが扱います。1,188か所の案内カウンターと売場設備は独立した距離・階別ストリームで管理します。
