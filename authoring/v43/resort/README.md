# C館の建築と雨庭

Godot 4.6.3 の通常版は `assets/v43/resort/index.json` から完成済みの空間区画を読み込む。ゲーム起動に制作用Python環境は不要。

地下の窯場と菓子窓は、既存の贈答品売場と同じ擁壁を使う。屋外市場の2店は、青果と苗を別々に扱う。雨庭の浅瀬は旧L-2の川床に沿い、既存の園路・催事・ドッグランの面積を除外している。短い展望デッキは木陰のテラスに取り付き、既存園路へ引き返せる。先端と側面の手すり、段差のない床は表示形状に合わせて梱包される。

2Fの回廊と3Fのテラスは各6棟の歩行床上にある。屋上は南西カフェの展望パーゴラと北東カフェの休憩席を施工した。他の4棟の屋上候補は足元、設備または前面通路の条件から見送った。既存の屋上庭園と棟間の移動はそのまま利用できる。

## 再生成

Godotプロジェクトのルートで実行する。Python 3にNumPy、Shapely 2.1以降、Pillow、Noto Sans CJK JPが必要。既存の検査済み配置は `prospects.json` で確認できる。

```sh
python authoring/v43/resort/build.py /tmp/fy-resort
godot --headless --path . --script authoring/v43/resort/bake.gd -- /tmp/fy-resort
python authoring/v43/resort/check_identity_paths.py /tmp/fy-resort /tmp/fy-resort/identity-clearance.json
godot --headless --fixed-fps 60 --path . --script authoring/v43/resort/check_walk.gd -- /tmp/fy-resort/walk.json
godot --headless --fixed-fps 60 --path . --script authoring/v43/resort/check_overlook.gd -- /tmp/fy-resort/guards.json
```

前面歩道の寸法、既存の躯体や店を変更した場合は `prospect_sites.py` と `survey_prospects.gd` で配置候補と支持床を再検査する。`check_walk.gd` はW入力と旋回で実際のプレイヤーを動かす。各経路を個別の開始点に配置してから検査する。

## 素材

門、庇、窯、食品、水鉢、植物、家具、舗装、テクスチャ、印刷図案と水のシェーダーを本作向けに作成した。絵柄は原寸の面をアトラス化し、活字の描画にNoto Sans CJKを使用した。Notoフォント本体はこの追加ディレクトリに収録していない。金属・木目などの共有仕上げには既存v42の自作素材を使用した。画像とモデルに実在店舗の広告は使用していない。
