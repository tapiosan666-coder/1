"""Print only departments and stock actually modelled in the selected tenant."""
from pathlib import Path
import json

root = Path(__file__).resolve().parents[2] / 'source/v39retail'
names = dict(line.split(' ', 1) for line in """watch 腕時計
necklace ネックレス
bangles バングル
blouse ブラウス
dress ワンピース
jacket ジャケット
bag バッグ
scarf スカーフ
hat 帽子
trainer スニーカー
boot ブーツ
satchel サッチェルバッグ
sandal サンダル
baguettes バゲット
croissants クロワッサン
citrus 柑橘
fish 鮮魚
bento お弁当
peppers パプリカ
espresso エスプレッソマシン
grinder コーヒーミル
cups カップ
cake ケーキ
coffee コーヒー豆
sandwich サンドイッチ
ramen ラーメン
sushi 寿司
curry カレー
tea ティーポット
carafe カラフェ
bowls ボウル
pan フライパン
pot 鍋
perfume 香水
lipstick リップカラー
compact コンパクト
brushes メイクブラシ
cream クリーム
care ケア用品
balm バーム
speaker スピーカー
turntable ターンテーブル
laptop ノートパソコン
camera カメラ
headphones ヘッドホン
folio 大判画集
openbook 見本誌
hardbacks 単行本
paperbacks 文庫
rucksack バックパック
bottle スポーツボトル
ball ボール
helmet ヘルメット
terminal 案内端末
folder 資料ファイル
tablet タブレット
brochures パンフレット
arcade ゲーム筐体
joystick ゲームスティック
gamepad ゲームパッド
stereo オーディオ
robot ロボット
train 鉄道模型
hoops 輪投げ
records レコード
guitar ギター
lamp テーブルライト
swatches 生地見本
fabric ファブリック
vase 花器
fern 観葉植物
herbs ハーブ苗
sprayer 霧吹き
poster ポスター
popcorn ポップコーン
pencils 色鉛筆
notebooks ノート
ink インク
sculpture 彫刻作品
glasses 眼鏡フレーム
mirror ミラー
phone スマートフォン""".splitlines())
def load(name):
    return json.loads((root / (name + '.json')).read_text())
shops, stations, programs, cases = map(load, ('construction', 'stations', 'service-programs', 'display-programs'))
cards = {}
for key, shop in shops.items():
    if not shop['services']:
        continue
    goods = []
    for bay in shop['rebuilt_displays']:
        goods.extend(cases[bay['model']]['merchandise'])
    for station in shop['services']:
        goods.extend(programs[stations[station]['program']])
    cards[key] = '・'.join(dict.fromkeys(names[sku] for sku in goods))
(root / 'shop-cards.json').write_text(json.dumps(cards, ensure_ascii=False, separators=(',', ':')))
print(len(cards), 'physical store guides')
