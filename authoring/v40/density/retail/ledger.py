"""Publish the as-built register without omitting tenants unable to fit another cabinet."""
import csv,json,sys,math
from collections import Counter,defaultdict
from pathlib import Path
from showcases import ROOT, DEPARTMENTS
from workshops import THEMES
def read(p):return json.loads(Path(p).read_text())
def indexed(p):return {r['id']:r for r in read(ROOT/p)}
def build(work,out):
    work=Path(work);out=Path(out);out.mkdir(exist_ok=True,parents=True)
    v37=indexed('source/v37/departments.json');v36=indexed('source/v36/store-studios.json');v38=indexed('source/v38/room-plan.json')
    one={r['id']:r for r in read(ROOT/'source/v32/sales-design.json')['stores']}
    stations=defaultdict(list)
    for s in read(ROOT/'source/v39retail/stations.json'):stations[s['id']].append(s)
    cabinets=defaultdict(list)
    for row in read(work/'models/sites.json'):cabinets[row['id']].append(row)
    tests={r['id']:r['sites'] for r in read(work/'physical-final.json')['results']}
    candidate={r['id']:r['sites'] for r in read(work/'candidates.json')}
    legacy=read(work/'three-proof.json');mesh=read(work/'audit-mesh.json');counts=Counter(); floors=defaultdict(Counter);results=Counter()
    failures=[]
    columns=['店舗ID','館','階','店名','設計上の業種','売場面積㎡','既存1階什器数(v32)','既存V36店舗展示数','既存V37部門配置数','既存V38室内展示数','今回の床置き売場数','床置き追加判断','既存サービス改装数','施工した商品設備','既存レジ個別改装','閲覧位置の床/接近/衝突','美術確認範囲']
    with (out/'店舗施工台帳_480店.csv').open('w',encoding='utf-8-sig',newline='') as f:
        csvout=csv.writer(f);csvout.writerow(columns)
        for sid,r in v37.items():
            entry=cabinets[sid];services=stations[sid];test=tests[sid]; islegacy=sid in legacy
            if not (entry or services or islegacy):raise ValueError(sid)
            result='対象の床置き増設なし'
            if entry:
                tested=0
                for j,t in enumerate(test):
                    ok=all(t[k] for k in ['floor','approach_18cm','visible_cabinet_stops_capsule'])
                    results['試験数']+=1;results['3条件合格']+=int(ok);tested+=ok
                    if not ok:failures.append([sid,j,t])
                result=f'{tested}/{len(entry)}'
            if len(test)!=len(entry):raise RuntimeError(sid)
            module=' / '.join(sorted({s['program'] for s in services}))
            desc=DEPARTMENTS[r['category']][0] if entry else ''
            if services:desc+=('、' if desc else '')+THEMES[r['category']]+' ('+module+')'
            if islegacy:desc+=('、' if desc else '')+'専用設計の会計台'
            if entry:verdict='売場内の壁際に増設。入口・保護通路・既存什器・NPC経路を除外'
            elif not candidate[sid]:verdict='入口・既存什器・保護動線と両立する壁際の閲覧面が不足。既存什器を改装'
            else:verdict='候補の床支持/占有/閲覧スペースの物理検査で不採用。既存什器を改装'
            csvout.writerow([sid,r['wing'],r['floor'],r['brand'],r['sector'],r['area'],len(one.get(sid,{}).get('placements',[])),len(v36[sid]['placements']),len(r['sites']),len(v38[sid]['suites']),len(entry),verdict,len(services),desc,'1台' if islegacy else '',result,'代表地点の同一視点比較。全480店の人手採点は未実施'])
            group=floors[r['wing']+r['floor']]
            for key,b in [('店舗数',1),('壁際施工店舗数',bool(entry)),('壁際売場数',len(entry)),('サービス改装店舗数',bool(services)),('サービス改装数',len(services)),('専用レジ施工店舗数',islegacy)]:
                counts[key]+=b;group[key]+=b
    if counts['店舗数']!=480:raise RuntimeError(counts)
    data={'counts':counts,'by_floor':floors,'capsule':results,'capsule_exceptions':failures,'baked_geometry':mesh,'existing_checkout_proof':legacy,'limitations':['接近試験は各閲覧位置での既存プレイヤー寸法の物理カプセル0.18m前進と什器前面での停止。店舗入口からの人間による全経路踏破ではない。','製作物の総LOD0三角形数は全館の合計。フレームごとの描画負荷ではない。','設計上の候補外は新しい床を占有せず、対話・会計設備を既存区画内で更新。']}
    (out/'as-built.json').write_text(json.dumps(data,ensure_ascii=False,indent=2))
    print(dict(counts),dict(results),'exceptions',len(failures))
if __name__=='__main__':build(*sys.argv[1:])
