# 館内の人物モデルとモーション

Godot 4.6.3で直接使える人物・衣装・髪・表情・動作を収録しています。Linen、Denim、Terraceはそれぞれ別の体形と服装で制作しました。近距離の人物は骨格・表情を持ち、中距離と遠距離は同じモデルから焼き出したメッシュとポーズを使います。

| 素材・ツール | 出典と利用条件 | 使用箇所 |
|---|---|---|
| Blender 4.3.2 | [公式](https://www.blender.org/) | 体形調整、衣服のフィット、表情のベイク、リターゲットとGLB出力 |
| MakeHuman・MPFB2 v2.0.18 | [MPFB](https://static.makehumancommunity.org/mpfb/)・[ソース](https://github.com/makehumancommunity/mpfb2/tree/v2.0.18)・[MakeHumanのライセンス](https://static.makehumancommunity.org/about/license.html) | CC0の人体とゲーム骨格から人物を制作 |
| MakeHuman Community system assets | [公式CC0パック](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) | 肌・目・眉・まつ毛・髪・私服・靴。CC0パックから使用。衣料の一部を再配色・再印刷 |
| MakeHuman 1.3.0 face pose units | [公式ソース](https://github.com/makehumancommunity/makehuman/tree/1.3.0/makehuman/data/poseunits) | CC0の顔ポーズを各人の顔と眉にベイク |
| Universal Animation Library, Standard / Quaternius | [作者の配布ページ](https://quaternius.com/packs/universalanimationlibrary.html)・[FBX取得先](https://github.com/IAFahim/quaternius.universalAnimationLibrary.standard) | CC0。待機・歩行2種・会話・商品を見る／取る・着座・着席待機・起立の9クリップ |
| Mixamo | [Adobeの利用FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html) | 比較検討のみ。公開プロジェクトでの素材再配布用に採用したのは上記のCC0クリップ |

CC0素材は商用利用・改変・ソースZIPおよび公開リポジトリへの再配布が可能です。体形、衣装の組み合わせ、フィット、歩行の速度合わせ、目のシェーダー、地形に合わせた足置き、距離別モデルは本作向けに設定しました。旋回と階段では歩行クリップを速度・進行方向・実際の段の高さに合わせています。

## 再生成

ゲームを開く際はGodotのみ必要です。再制作に使用したものはBlender 4.3.2、MPFB2 v2.0.18、PythonとPillowです。

1. BlenderにMPFBを有効化し、公式CC0パックを展開します。clothes、skins、hair等があるフォルダーを `ASSETS`、MakeHuman 1.3.0の `makehuman/data/poseunits` を `FACE_UNITS`、UAL StandardのFBXを `UAL_FBX` とします。
2. Terraceの衣装は、作業用のCC0パックのコピーに一度 `python3 tools/characters/print_fabric.py "$ASSETS/clothes/female_casualsuit01/female_casualsuit01_diffuse.png"` を実行して模様を調整します。
3. 下記をプロジェクト直下で実行します。距離別メッシュは人体と同じ9動作から生成しています。

```sh
for style in linen denim terrace; do
  blender -b --python-exit-code 1 -P tools/characters/build_cast.py -- \
    --assets "$ASSETS" --face-units "$FACE_UNITS" --fbx "$UAL_FBX" \
    --style "$style" --output "$PWD/assets/characters/$style.glb"
  python3 tools/characters/pack_skin.py "assets/characters/$style.glb"
  blender -b --python-exit-code 1 -P tools/characters/bake_distance.py -- \
    "$PWD/assets/characters/$style.glb" "$BAKE_PATH/$style"
done
godot --headless --editor --import
godot --headless --script res://tools/characters/pack_distance.gd -- "$BAKE_PATH"
```

CC0パックのSHA-256は `b542127a8e25547c7c29c19f2d1d2adb9a664c80396ecd694095dbc8028a0107`、制作に使用したUAL Standard FBXは `05b7912f6926eb023b3bf5133012dca1ee27e41f453909857e1d471e9eacef12` です。

## 階段の足置き

A・B・C館の一般階段では連続した歩行用衝突面と、16段の踏板を描くメッシュを使います。上から見えていた斜面を踏板の下面へ移し、近くの階段利用者の靴底は踏板の実際の高さに合わせます。階段位置を変えた場合は、プロジェクト直下で `python3 tools/characters/bake_stair_surfaces.py` を実行して描画用の座標表を更新してください。
