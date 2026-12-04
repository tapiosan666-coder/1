from pathlib import Path
import json
p=Path(__file__).resolve().parents[3]
sites={s['id']:s for s in json.load((p/'authoring/v42/commons/installations.json').open())}
entries=[
('A_B1_001','地下の小市場','地下の通路に品物がせり出す。カウンター前から両側の売場を眺められる。'),
('A_1F_023','専門店街の手仕事市','ショーウィンドウを抜けると、手に取れる高さの展示台が現れる。'),
('A_2F_045','西広場・うつわと布の市','展示台の低い器から吊り布まで、少し下がると高さの違いがよく見える。'),
('A_2F_046','西広場・小出版の棚','一冊ずつ面を見せた本から奥の専門店街へ視線が抜ける。'),
('A_2F_047','西広場・読書ラウンジ','売場から少し離れて、本と吹き抜けを眺められる一角。'),
('A_3F_073','上階の読書席','歩く人の流れから一歩外れたところで本を開く。'),
('A_RF_090','西庭園・日よけの茶席','日よけの下と屋上のひらけた空で、光の色が変わる。'),
('B_B1_109','中央市場・季節の焼菓子台','売場の縁を歩くと、低い商品越しに次の店が見えてくる。'),
('B_1F_110','広場の植物売場','葉の向こうに広場を行き交う人を眺められる。'),
('B_2F_130','回廊の小さな書棚','回廊の途中に、本の表紙を正面から眺められる場所がある。'),
('B_3F_149','時の広場・時計機構の工房','手元の歯車と広場の大時計を見比べられる。大時計の鐘は5分おき。'),
('B_RF_172','屋上の茶席','空の下で、通路から外れてお茶を楽しむ席。'),
('C_B1_175','地下回廊の読書コーナー','外の庭から下りると、落ち着いて本を選べる場所がある。'),
('C_2F_204','デッキのティースタンド','隣の棟へ渡る途中、通りから一歩入った場所でひと息つける。'),
('C_3F_206','上階の小さな茶店','上の回廊にも、歩幅をゆるめる小さな店がある。'),
('C_RF_209','南西屋上・植木と茶席','店の外で立ち止まると、休憩席から屋上の景色が開ける。')]
out=[]
for id,name,note in entries:
 s=sites[id];out.append(dict(id=id,name=name,note=note,stand=s['stand'],look=[s['x'],round(s['y']+1.38,3),s['z']],wing=s['wing'],floor=s['floor']))
gift=json.loads((p/'authoring/v42/commons/gift-stop.json').read_text())
out.append(dict(gift,name='贈りもの仕立て・紙と結び',note='お茶と器の見本を過ぎると、包装紙とリボンを選ぶ仕立て台がある。受け取りはもう少し先。'))
terrace=json.loads((p/'assets/v42/gardens/plan.json').read_text())['destinations'][0]['xz']
out.append(dict(id='C1-RAINCOURT',name='雨庭の木陰テラス',note='三方からの園路がテラスで合流する。振り返ると、植え込み越しに歩いてきた道が見える。',stand=[terrace[0],.795,terrace[1]],look=[46,1.32,-333],wing='C',floor='1F'))
(p/'assets/v42/walks/stops.json').write_text(json.dumps(out,ensure_ascii=False,separators=(',',':'))+'\n')
