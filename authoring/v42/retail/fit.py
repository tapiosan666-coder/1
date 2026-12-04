"""Fit fabrication assemblies to surveyed shells. No retail program invents tradeable prices."""
from pathlib import Path
from collections import defaultdict,Counter
import sys,json,math,csv
from PIL import Image,ImageDraw,ImageFont
ROOT=Path(__file__).resolve().parents[3]
TARGET=ROOT/'assets/v42/retail'
MODULE=ROOT/'authoring/v42/retail'
def read(path):
    return json.loads(Path(path).read_text())
def put(path,data):
    Path(path).write_text(json.dumps(data,ensure_ascii=False,separators=(',',':')))
COLS,ROWS=16,64
TILEW,TILEH=224,64
def font(sz,bold=False):
    return ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-'+('Bold' if bold else 'Regular')+'.ttc', sz)
CAT_TITLE={
'food':['旬の青果','鮮魚・惣菜','焼きたて工房'],'apparel':['シルエットと素材','今季の装い','スタイリングサロン'],'beauty':['光と色のサンプル','肌に合わせる','カラーアトリエ'],'electronics':['キッチンと家電','暮らしの機器','映像と音響'],'cafe':['豆と焙煎','パティスリー','カフェカウンター'],'restaurant':['本日の料理','季節の献立','料理サンプル'],'book':['新刊と話題作','選書の書棚','編集者のおすすめ'],'shoes':['レザーと木型','歩き心地の研究','シーズンセレクト'],'arcade':['プライズコーナー','クレーンゲーム','アーケードラウンジ']}
GOODS_TITLES={
'food':[['柑橘','りんご','彩り野菜'],['惣菜','寿司','鮮魚'],['パン','クロワッサン','サンド']],
'electronics':[['冷蔵庫','ノートPC','ヘッドホン'],['洗濯機','ノートPC','スピーカー'],['テレビ','試聴','PC']],
'beauty':[['テスター','香水','リップ']]*3,'apparel':[['ブラウス','アウター','ニット']]*3,
'book':[['単行本','文庫','大判画集']]*3,'cafe':[['コーヒー','焼き菓子','サンド']]*3,
'restaurant':[['試食見本','温菜','厨房']]*3}
def make_atlas(rows,scratch,tiles):
    page=Image.new('RGB',(TILEW*COLS,TILEH*ROWS),'#eee5ce')
    picks=read(ROOT/'source/v39retail/shop-cards.json')
    colors=['#334e51','#63513c','#354451','#684749','#374b3c']
    inkfont=font(16,True);small=font(11);brand=font(12,True)
    by_id={row['id']:row for row in rows}
    for (id,variant),num in tiles.items():
        row=by_id[id]
        x=num%COLS*TILEW;y=num//COLS*TILEH
        seed=row['seed'];d=ImageDraw.Draw(page);dark=colors[seed%len(colors)]
        d.rectangle((x+1,y+1,x+TILEW-2,y+TILEH-2),fill='#f3e9d7')
        d.rectangle((x+2,y+2,x+TILEW-3,y+19),fill=dark)
        d.text((x+7,y+1),row['brand'],font=brand,fill='#fbf4d9')
        title=CAT_TITLE.get(row['category'],[row['sector']]*3)[variant]
        d.text((x+7,y+19),title,font=inkfont,fill=dark)
        d.line((x+7,y+43,x+TILEW-9,y+43),fill='#b29570')
        d.text((x+7,y+44),' ・ '.join(GOODS_TITLES.get(row['category'],[picks.get(row['id'],'').split('・')[:3]]*3)[variant]),font=small,fill=dark)
    page.save(scratch/'identities.png')
def solids(cat,v):
    if cat=='apparel':return [[0,.05,0,2.57,.10,.99],[-.565,.91,-.19,1.31,1.38,.30],[.69,.32,.03,1.03,.64,.82]]
    if cat in ('home','furniture','garden','toy','sports'):
        return [[-.33,.347,-.08,1.83,.695,.77],[.91,.226,.115,.64,.452,.62]]
    if cat=='electronics':
        return [[0,.055,0,2.58,.11,.995],[-.82, .92 if v==0 else .55, -.035,.74,1.77 if v==0 else .99,.78],[.56,.395,.03,1.30,.79,.83]]
    if cat=='book':return [[0,.245,0,2.57,.49,.984],[0,.40,-.19,2.49,.80,.55]]
    h={'food':[.55,.69,.60][v],'beauty':.81,'cafe':.88,'restaurant':.88,'arcade':.61}.get(cat,.62)
    res=[[0,h/2,0,2.57,h,.984]]
    if cat=='arcade':res.append([-.44,1.03,-.035,1.49,1.05,.69])
    return res
def prep(cand,survey,scratch,proof):
    scratch.mkdir(exist_ok=True,parents=True);proof.mkdir(exist_ok=True,parents=True)
    rows=read(cand);built={s['id']:s for s in read(survey)}
    assert len(rows)==len(built)==480
    stations=read(ROOT/'source/v39retail/stations.json')
    cells=defaultdict(list);fallback={};ledger=[];results=[];types=set();brands=Counter()
    tiles={}
    for num,row in enumerate(rows):
        id=row['id'];entry=built[id];cat=row['category'];seed=row['seed'];ground=entry['floor_sites'];walls=entry['wall_sites']
        cellcount=0
        for role,sites in [('floor',ground),('rail',walls)]:
            for idx,p in enumerate(sites):
                # Stroll through a food anchor from produce to chilled and bakery. Smaller shops have one specialty.
                v=(seed+idx)%3
                if id in ('AB1-001','B1-AE1','B1-AW1') and role=='floor': v=idx%3
                k=f'{cat}_{v}_{role}';types.add(k)
                tile=tiles.setdefault((id,v),len(tiles))
                cell=(row['wing'],row['floor'],math.floor(p[0]/32),math.floor(p[2]/32))
                cells[cell].append(dict(store=id,model=k,category=cat,v=v,p=p,rail=role=='rail',ticket=tile,solids=solids(cat,v)if role=='floor' else []));cellcount+=1
        replacement=''
        if not cellcount:
            s=next(s for s in stations if s['id']==id and s['kind']=='floor')
            v=seed%3;key=f'{cat}_{v}_floor'
            fallback[str(s['index'])]=dict(id=id,mesh=f'res://assets/v42/retail/models/{key}.res',width=2.64,depth=1.02,shapes=solids(cat,v))
            replacement=str(s['index']);types.add(key)
        brands[row['floor']]+=1
        ledger.append([id,row['wing'],row['floor'],row['brand'],cat,row['sector'],row['area'],row['aisle_m2'],len(ground),len(walls),replacement,'既存サービス什器を同位置で更新' if replacement else '売場内の余地に施工'])
        results.append({'id':id,'wing':row['wing'],'floor':row['floor'],'area':row['area'],'category':cat,'entry':row['entry'],'islands':ground,'wall_bays':walls,'refit':replacement})
    assert len(tiles)<=COLS*ROWS
    make_atlas(rows,scratch,tiles)
    put(MODULE/'sites.json',results)
    put(TARGET/'existing-islands.json',fallback)
    put(scratch/'cells.json',[dict(wing=k[0],floor=k[1],name=f'{k[0]}_{k[1]}_{k[2]}_{k[3]}',rows=sites) for k,sites in sorted(cells.items())])
    with (proof/'retail-480.csv').open('w',encoding='utf-8-sig',newline='')as f:
        w=csv.writer(f);w.writerow(['店舗ID','館','階','ブランド','業種','部門','売場㎡','従来の保護通路㎡（重複部を除く）','新設売場島','壁付け商品棚','更新した既存什器ID','施工方法']);w.writerows(ledger)
    print('scenes',len(cells),'islands',sum(r[8] for r in ledger),'wall bays',sum(r[9] for r in ledger),'existing islands',len(fallback),'used models',len(types))
if __name__=='__main__':prep(*[Path(p) for p in sys.argv[1:]])
