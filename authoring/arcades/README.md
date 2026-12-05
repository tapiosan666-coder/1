# 通常版の書店、時の広場、青果窓

A館1Fの開始地点から専門店街を見ると、折り紙のような吊り照明が書店入口へ続きます。ORIENNE BOOKS（A1F-051）の入口は木の積層リブ、奥は紙と装丁を扱う選書展示です。B館「時の広場」では動く四面時計の両側に折板と吊り材があります。C館1F南東棟（C1F-CSE-3）の外側からは、日よけの下に二段の青果箱が見えます。店舗入口は窓のある面を回った先です。

## データと再生成

通常起動では assets/arcades のネイティブSCN・索引・テクスチャを使います。制作ツールはゲーム起動時に実行されません。5つの制作物を個別に距離読み込みし、時計まわりは吹き抜けの上下から見える範囲を登録しています。棚照明は距離で減衰します。建築部材、果実、書影、売場ポスターはこの版のためのオリジナルです。印刷面の日本語書体は既存プロジェクト同梱のNoto Sans CJK JPです。

プロジェクトのルートで Python、NumPy、Pillow および Godot 4.6.3 を使います。

```sh
python3 authoring/arcades/prints.py
python3 authoring/arcades/model.py /tmp/fy-arcade-work
godot --editor --import
godot --script res://authoring/arcades/bake.gd -- /tmp/fy-arcade-work
godot --script res://authoring/arcades/align_returns.gd
python3 authoring/arcades/market_layout.py
godot --script res://authoring/arcades/bake_market.gd
godot --headless --script res://authoring/arcades/verify.gd -- /tmp/fy-arcade-verification.json
```

C館の窓の躯体と室内仕上げは別々のアセットです。窓の改修では元の室内仕上げから派生シーンを生成し、躯体と同じ変形を適用します。以前の仕上げと派生シーンを重ねて読み込むと窓から商品が見えなくなります。索引の差し替えは district_stream_v37.gd で行います。

verify.gd は通常のプレイヤーの移動入力で書店入口、青果店入口、窓へ近づく通路、冷蔵什器と食品台の間の売場通路を確認します。6枚の窓ごとに内装面への20本の視線を元の仕上げと比較します。起点はガラス面から店内側へ5 cm、距離の単位はmです。頭上の構造や店舗の造形の印象は別途実画面で判断してください。

C1F-CSE-3の壁側4台と中央食品台3台には market-plan.json の位置を使います。編集用平面・什器の占有範囲・Zstdキャッシュ・通常描画用のMultiMesh・衝突形状を同時に更新します。保冷什器の背面が窓に出るのを防ぎ、店内には約1.41 mの通行幅を確保しました。
