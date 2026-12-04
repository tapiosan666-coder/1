"""Associate the baked mesh and actual asset paths with individual live tenants."""
from pathlib import Path
from collections import Counter,defaultdict
import json,math,csv,sys
from programs import PROGRAMS
ROOT=Path(__file__).resolve().parents[3]
def read(p):return json.loads(Path(p).read_bytes())
def build(scratch,out):
    sites=read(ROOT/'authoring/v42/retail/sites.json')
    facades=read(Path(__file__).parent/'surveyed-boards.json')
    programs=read(ROOT/'source/v37/departments.json')
    by_id={r['id']:r for r in programs};assert len(by_id)==len(sites)==480
    camera=read(scratch/'catalogue.json');models=read(scratch/'models-baked.json')
    cold=read(ROOT/'authoring/v42/retail/chilled.json')
    kstore=Counter(r['store']for r in cold)
    services=read(ROOT/'source/v39retail/stations.json')
    register=read(ROOT/'assets/v40/density/retail/workshops/programs.json')
    checkouts={r['id']:r['program']for r in services if r['kind']=='checkout'}
    assert all(register[k].startswith('res://assets/v43/retail/tills/')for k in checkouts.values())
    refits=read(ROOT/'assets/v42/retail/existing-islands.json')
    floors=defaultdict(Counter);area=Counter();wide=[];photos=Counter()
    cells=read(ROOT/'assets/v43/retail/index.json')
    calibrated=read(scratch/'fronts.json')
    extents=[r[2]for r in calibrated];counter=Counter()
    with (out/'store-coverage.csv').open('w',newline='',encoding='utf-8-sig')as f:
        writer=csv.writer(f)
        writer.writerow(['店舗ID','館','階','ブランド','業種','売場㎡','床置き展示','壁付展示','共用部からの店頭の軒','既存什器入替','冷蔵ケース外装','接客端末','入口から最遠の新売場直線距離m','新しい売場メッシュ','既存商品との関係'])
        for r in sites:
            id=r['id'];d=by_id[id];cat=r['category'];floor=r['wing']+'/'+r['floor'];counts=floors[floor];counts['shops']+=1
            islands=r['islands'];walls=r['wall_bays'];used=[]
            for kind,placements in [('floor',islands),('rail',walls)]:
                for i,p in enumerate(placements):
                    edition=i%3 if id in ('AB1-001','B1-AE1','B1-AW1') and kind=='floor' else (d['seed']+i)%3
                    key=f'{cat}_{edition}_{kind}'
                    assert key in models
                    used.append(key)
            fit=r['refit']
            if fit:
                key=Path(refits[fit]['mesh']).stem
                assert refits[fit]['id']==id and key in models
                used.append(key)
            assert used
            for key in used:photos.update(camera[key]['scans'])
            counter.update(used)
            depths=[math.dist(r['entry'],(p[0],p[2]))for p in islands+walls]
            if not depths:
                st=next(i for i in services if str(i['index'])==str(fit));depths=[math.dist(r['entry'],[st['p'][0],st['p'][2]])]
            approach=max(depths)
            counts.update(floor_fixtures=len(islands),wall_bays=len(walls),fitted_host=int(bool(fit)),native_canopy=int(id in facades),case_cladding=kstore[id],cash_desk=int(id in checkouts))
            if d['area']>=1000:wide.append((id,d['area'],round(approach,2),len(used)))
            writer.writerow([id,r['wing'],r['floor'],d['brand'],cat,round(d['area'],1),len(islands),len(walls),id in facades,fit,kstore[id],checkouts.get(id,''),round(approach,2),' '.join(used),'施工単位は当該什器。その他の既存売場も残る'])
    proof=read(out/'native-geometry.json')
    result={'shop_ids':len(sites),'sectors':len(set(s['category']for s in sites)),'floors':{key:dict(value)for key,value in sorted(floors.items())},'native_display_mesh_programs':len(counter),'placements_across_editions':sum(counter.values()),'scanned_sku_count':len(photos),'baked_scan_objects_by_sku':photos,'case_models_full_and_distance':10,'reclad_cases':len(cold),'case_stores':len(kstore),'native_storefronts':len(calibrated),'storefront_districts':len(set(r[1]for r in calibrated)),'canopy_lowest_above_floor_m':min(extents),'cash_desk_equipment':len(checkouts),'cash_desk_programs':len(set(checkouts.values())),'spatial_cells':len(cells),'reboxed_separate_v43_cells':sum('v43/retail/cells/'in r[0]for r in cells),'resource_inspection':{'device':proof['renderer'],'failures':proof['errors'],'meshes_installed_in_cells':proof['fixtures'],'multi_mesh_batches':proof['multimesh_batches']},'floor_display_only':sum(bool(q['islands']) and not q['wall_bays']for q in sites),'wall_display_only':sum(bool(q['wall_bays']) and not q['islands']for q in sites),'above_1000_sqm':[dict(id=s,area_m2=a,farthest_fitout_straight_line_m=d,number_of_fitouts=n)for s,a,d,n in wide],'limits':['距離は店舗入口からの平面直線。敷地歩行距離や奥までの通行証明ではない。','既存の区画・入店経路を基に特製の什器を再施工した。480店の全床が個別の美術承認を受けたものではない。','既存のブランド面が矩形として実測できなかった95店には新しい軒を設けていない。','109店舗は壁付展示のみを更新した売場構成。全売場の什器更新や全店の美術審査は未了。','客用端末はレジ本体のカウンターにある実物寸法の接客設備で、新しい決済機能はない。']}
    if (scratch/'jolt.json').exists():
        jolt=read(scratch/'jolt.json')
        if len(jolt)==480:
            fails=[];soil=wall=fitout=0
            for r in jolt:
                for i,f in enumerate(r['islands']):
                    soil+=1
                    if not all(f.get(k)for k in ['support','contact','approach']):fails.append([r['id'],'island',i,f])
                for i,f in enumerate(r['wall_bays']):
                    wall+=1
                    if not f.get('visible'):fails.append([r['id'],'wall',i,f])
                if r['refit']:
                    fitout+=1
                    if not all(r['refit'].get(k)for k in ['support','contact','approach']):fails.append([r['id'],'existing',r['refit']])
            result['jolt']={'shops':len(jolt),'floor_fixture_approach_and_contact':soil,'wall_sightline_and_standing_space':wall,'refits':fitout,'failures':fails,'scope':'isolated normal-mode static spatial cells and v43 resort available in scratch World3D. CharacterBody3D.test_move, ray and shape probes. Does not simulate human operation or all shop trips.'}
    (out/'retail-summary.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
if __name__=='__main__':build(Path(sys.argv[1]),Path(sys.argv[2]))
