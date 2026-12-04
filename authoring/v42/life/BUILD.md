# 来館者・スタッフの再生成

Godot 4.6.3 をプロジェクトのルートで起動します。以下の `$stage` は書き込み可能な一時ディレクトリで、`activities.json` は同梱の `authoring/v42/commons/fabricate.py` の出力です。

```sh
python authoring/v42/life/portrait.py
godot --headless --script res://authoring/v42/life/full_sources.gd -- "$stage/wardrobe"
godot --headless --script res://authoring/v42/life/bake_people.gd -- "$stage/wardrobe"
python authoring/v42/life/plan.py "$stage/proposals.json" "$stage/activities.json"
godot --headless --script res://authoring/v42/life/survey.gd -- "$stage/proposals.json" "$stage/accepted.json"
python authoring/v42/life/catalog.py "$stage/accepted.json" "$stage/counts.json" "$stage/activities.json"
godot --headless --fixed-fps 60 --script res://authoring/v42/life/verify.gd -- "$stage/activity-test.json"
```

`survey.gd` は店舗の売場・床・設備のコライダーをJoltで組み立て、立位経路に幅64 cm・高さ177 cmのカプセルが通るか調べます。既存の買い物客と探索対象の利用領域を予約してから、席の座面・足元・上体の空間を別に検査します。各店舗の独立した既存の購買・スキャン・セーブ状態は従来のコントローラーが管理します。
