"""Join shop and actual fit-out ID ledgers. Proof of installation and human art approval are separate."""
from pathlib import Path
from collections import Counter,defaultdict
import csv,json,sys
from interiors import ROOT
def read(p):return json.loads(Path(p).read_bytes())
def run(scratch,out):
    out.mkdir(parents=True,exist_ok=True)
    rooms=read(scratch/'all-ledger.json')
    shops={q['id']:q for q in read(ROOT/'source/v37/departments.json')}
    sites=read(ROOT/'authoring/v42/retail/sites.json')
    refits=read(ROOT/'assets/v42/retail/existing-islands.json')
    native=[k.replace('V44 ','') for k in read(scratch/'stock-baked.json')]
    market=Counter();stock_rows=defaultdict(set)
    if (scratch/'produce-proof.json').exists():market.update(q[0] for q in read(scratch/'produce-proof.json'))
    if (scratch/'kit-shops.json').exists():
        for tid,ids in read(scratch/'kit-shops.json').items():
            stock_rows[tid].update(ids)
    totals=Counter();byfloor=defaultdict(Counter)
    with (out/'store-coverage.csv').open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.writer(f);w.writerow(['店舗ID','館','階','ブランド','業種','売場面積㎡','施工した実測壁面区画','施工した支持天井区画','新しい独立展示什器','入替対象の旧棚・商品キット','再陳列した旧青果平台','施工範囲','美術判定'])
        for s in sites:
            id=s['id'];r=rooms[id];shop=shops[id];cat=s['category'];models=[]
            for role,key in [('floor','islands'),('rail','wall_bays')]:
                for i,at in enumerate(s[key]):
                    edition=i%3 if id in ('AB1-001','B1-AE1','B1-AW1') and role=='floor' else (shop['seed']+i)%3
                    name=f'{cat}_{edition}_{role}'
                    if name in native:models.append(name)
            if s['refit']:
                name=Path(refits[s['refit']]['mesh']).stem
                if name in native:models.append(name)
            count=r['surveyed_wall_bays']+r['supported_ceiling_bays']+len(models)+len(stock_rows[id])+market[id]
            if not count:raise RuntimeError('no work detected '+id)
            scope=[]
            if r['surveyed_wall_bays']:scope.append('既存壁面の造作')
            if r['supported_ceiling_bays']:scope.append('支持確認済み天井の造作')
            if models:scope.append('展示・接客什器')
            if stock_rows[id]:scope.append('従来の陳列什器に残った商品群の入替')
            if market[id]:scope.append('青果平台の上下段')
            w.writerow([id,r['wing'],r['floor'],shop['brand'],cat,r['sqm'],r['surveyed_wall_bays'],r['supported_ceiling_bays'],' / '.join(models),' / '.join(sorted(stock_rows[id])),market[id],'、'.join(scope),'全方向・人による美術承認は未実施'])
            c=Counter(stores=1,wall_bays=r['surveyed_wall_bays'],supported_ceilings=r['supported_ceiling_bays'],replacement_fixtures=len(models),shops_with_replaced_fixtures=int(bool(models)),older_stock_kits=len(stock_rows[id]),produce_tables=market[id])
            byfloor[r['wing']+r['floor']].update(c);totals.update(c)
    index=read(ROOT/'assets/v44/retail/index.json')
    sizes=[(ROOT/q[0][6:]).stat().st_size for q in index]
    stats={'totals':dict(totals),'floors':dict(byfloor),'native_cells':len(index),'baked_room_bytes':sum(sizes),'largest_compressed_cell_bytes':max(sizes),'departments':sorted(set(s['category']for s in sites)),'source_rollup':'Sales geometry level and mounted gallery equipment; commissioned physical shells and shop IDs stay intact. Actual in-game cinematography is a separate review.'}
    if (scratch/'jolt.json').exists():
        tests=read(scratch/'jolt.json');bad=[];checks=Counter()
        for x in tests:
            for key in ['islands','wall_bays']:
                for i,v in enumerate(x[key]):
                    checks[key]+=1
                    if not (v.get('visible') if key=='wall_bays' else all(v.get(k)for k in ['contact','approach','support'])):bad.append([x['id'],key,i,v])
            if x['refit']:
                checks['refits']+=1
                if not all(x['refit'].get(k)for k in ['contact','approach','support']):bad.append([x['id'],'refit',x['refit']])
        stats['physics']={'shops':len(tests),'checks':dict(checks),'failed':bad,'mode':'Godot/Jolt, automated collision and support survey in isolated groups at 15 levels; no human operation.'}
    (out/'summary.json').write_text(json.dumps(stats,ensure_ascii=False,indent=2))
    print(totals,stats.get('physics',{}).get('shops'))
if __name__=='__main__':run(Path(sys.argv[1]),Path(sys.argv[2]))
