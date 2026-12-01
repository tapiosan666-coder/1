# v38 環境アートの再生成

配布プロジェクトは生成済みです。遊ぶ際の追加作業はありません。

- 素材の出典と取得時のハッシュは licenses/V38-Poly-Haven-sources.json にあります。CC0の原本を再取得するときは fetch_assets.py を使います。
- Blender 4.3.2で process_models.py を実行し、原本GLTFがある親ディレクトリ、出力 assets/v38/models、台帳 source/v38/models.json を順に渡します。元データにはテクスチャとバイナリが必要です。build_surfaces.py が実測用の色・法線・粗さの画像を作ります。
- print_atlas.py と display_media.py が装丁・メニュー・筐体画面を作ります。Blender の fabricate.py に出力先 assets/v38/millwork を渡すと、什器・カウンター・屋外の休憩席が生成されます。tree_impostors.py は樹木の遠景用画像を出力します。
- PythonとShapely 2で plan_rooms.py、plan_galleries.py、lay_out_public_seating.py、greenbelt.py を実行すると、既存区画と経路から配置候補を作れます。変更前の建築に対して survey.gd、survey_public.gd、survey_fronts.gd、survey_seating.gd、survey_greenbelt.gd で床や天井を計測します。survey.gd の最後の引数には support.json の絶対出力先を指定します。同一条件の再生成には同梱の測定データを使えます。
- すべての入力をインポートしてから、プロジェクト直下で `godot --disable-render-loop --script authoring/v38/bake.gd` を実行します。MultiMeshの変換行列を保存するため、この工程には実際のレンダラーが必要です。区画は assets/v38/districts、集計は source/v38/production.json と commons.json に書き出されます。
- 最後に project.godot を開いてF5で起動します。Mキーの地図で店舗IDを検索できます。
