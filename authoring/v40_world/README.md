# v40 建築データの再生成

Godot 4.6.3 のプロジェクトルートで実行する。下記の入出力ディレクトリは空の作業ディレクトリを指定する。完成したパッケージには生成済みのデータが含まれる。

- 遮蔽形状は `occlusion_io.gd -- dump <原形>` で出力する。`compact_occlusion.py <原形> <再三角形化先> <結果JSON>` を実行し、`occlusion_io.gd -- apply <再三角形化先>` で保存する。比較には NumPy と Shapely 2.1 以降を使う。
- 建築メッシュは `index_surfaces.gd -- dump <作業先> <対象パスJSON>` で書き出す。対象パスJSONは `res://` で始まる ArrayMesh の配列とする。`index_surfaces.py <作業先> <結果JSON>` で完全一致する頂点レコードを共有し、`index_surfaces.gd -- apply <作業先>` で保存する。`verify_vertices.gd -- <作業先>/apply.json` はGodotが展開した頂点属性の比較用ハッシュを出力する。
- 躯体の描画統合には `authoring/v39_stream/select_shells.py <採用シーンJSON>` で現行のシーンを選び、実レンダラーで `batch_shell.gd -- <採用シーンJSON> <結果JSON>` を実行する。
- 広場・駐車場・植栽は実レンダラーで `bake_public.gd -- <結果JSON>` を実行する。店頭の設備・壁面展示は `bake_programs.gd -- <結果JSON>` で保存する。元の配置・素材・衝突形状は各世代の設計スクリプトから取得する。

GDScript のバッチ処理には `godot --path . --script res://authoring/v40_world/スクリプト名.gd -- 引数` を使用する。MultiMesh を保存するときには Vulkan を使用する。
