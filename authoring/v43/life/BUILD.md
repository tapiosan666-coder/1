# v43 来館者の再生成

プロジェクト直下で実行します。Pythonには Pillow と zstandard を使用します。Godot は4.6.3です。作業用の `$stage` に書き込めるディレクトリを指定します。

```sh
python authoring/v43/life/portraits.py
godot --headless --script res://authoring/v43/life/wardrobe.gd
python authoring/v43/life/plan_tours.py "$stage/sites.json"
godot --headless --script res://authoring/v43/life/survey_tours.gd -- "$stage/sites.json" "$stage/raw.json"
godot --headless --script res://authoring/v43/life/check_additions.gd -- "$stage/raw.json" "$stage/clear.json" "$stage/obstacles.json"
python authoring/v43/life/align_workstations.py prepare "$stage/obstacles.json" "$stage/worksites.json"
godot --headless --script res://authoring/v43/life/workstations.gd -- "$stage/worksites.json" "$stage/workpositions.json"
python authoring/v43/life/align_workstations.py apply "$stage/workpositions.json"
godot --headless --script res://authoring/v43/life/check_additions.gd -- "$stage/raw.json" "$stage/clear.json" "$stage/final-obstacles.json" res://assets/v43/life/visits.json
python authoring/v43/life/schedule.py "$stage/clear.json"
godot --headless --script res://authoring/v43/life/verify_schedule.gd -- "$stage/travel.json"
godot --headless --fixed-fps 60 --script res://authoring/v43/life/check_runtime.gd -- "$stage/runtime.json"
```

各店舗の来客入口及び既存広場・テラス・案内設備を出発点と目的地にしています。幅64 cm、高さ177 cmのカプセルと0.5 m間隔の床支持で確認した地上経路を組み合わせます。B館の地下と屋上、C館の屋上には、増築後の公共施設に沿った歩行候補も加えます。撮影用の瞬間移動は行いません。視野外では個別の骨・経路ノードを作らず、再表示時に同じ人物・同じ外出回の時刻から位置を復元します。

近距離は最大5人の詳細衣装、中距離と遠距離は各衣装に対応した別メッシュです。各材質・衣装・LODを共有しMultiMesh単位で描画します。上限52人はこの一般来館者・店員層に適用します。旧43人と探索対象5,000人は独立したシステムに属します。F12で一般来館者を切り替えても保存済みの探索対象やスキャン進捗には触れません。
