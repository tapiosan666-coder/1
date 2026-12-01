"""Download the licensed Poly Haven source art for offline fabrication."""
import argparse, concurrent.futures, hashlib, json, subprocess
from pathlib import Path
from urllib.parse import urlparse
ASSETS = ['potted_plant_01','potted_plant_04','modern_arm_chair_01','dining_chair_02','mid_century_lounge_chair','modern_coffee_table_01','outdoor_table_chair_set_01','modern_ceiling_lamp_01','book_encyclopedia_set_01','food_apple_01','food_avocado_01','food_pears_asian_01','food_lime_01','ceramic_vase_01','ceramic_vase_03','gamepad','portable_cassette_player','television_02','desk_lamp_arm_01','fishermans_hat','sofa_02','tree_small_02','carrot_cake','strawberry_chocolate_cake','long_life_food','rubber_duck_toy','american_football','baseball_01','football','wooden_bowl_01','brass_pan_01','carved_wooden_plate','wine_bottles_01']
SURFACES=['marble_01','terrazzo_tiles','herringbone_pavement','wood_floor','grey_plaster_02']
def urlget(url,path):
    assert urlparse(url).scheme=='https' and urlparse(url).hostname in {'api.polyhaven.com','dl.polyhaven.org','polyhaven.com'}
    path.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run(['curl','--disable','-fsSL','--retry','2','--max-time','180',url,'-o',str(path)],check=True)
def checked(entry,path):
    if not path.exists() or hashlib.md5(path.read_bytes()).hexdigest()!=entry['md5']:urlget(entry['url'],path)
    if hashlib.md5(path.read_bytes()).hexdigest()!=entry['md5']:raise ValueError(path)
    return {'source':entry['url'],'md5':entry['md5'],'bytes':path.stat().st_size}
def fetch(name):
    output=stage/name; output.mkdir(exist_ok=True)
    meta=output/'files.json';urlget('https://api.polyhaven.com/files/'+name,meta)
    data=json.loads(meta.read_text());records=[]
    if name in ASSETS:
        top=data['gltf']['1k']['gltf'];records.append(checked(top,output/(name+'.gltf')))
        for rel,entry in top['include'].items():
            assert '..' not in Path(rel).parts and not Path(rel).is_absolute()
            records.append(checked(entry,output/rel))
    elif name in SURFACES:
        for chan in ['Diffuse','nor_gl','arm']:
            e=data[chan]['1k']['jpg']; records.append(checked(e,output/(chan+'.jpg')))
    else:
        e=data['hdri']['1k']['hdr'];records.append(checked(e,output/(name+'.hdr')))
    print(name,len(records),flush=True)
    return {'id':name,'page':'https://polyhaven.com/a/'+name,'license':'CC0 1.0','files':records}
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('stage',type=Path);parser.add_argument('receipt',type=Path);args=parser.parse_args()
    stage=args.stage;stage.mkdir(parents=True,exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
        jobs={ex.submit(fetch,n):n for n in ASSETS+SURFACES+['kloofendal_48d_partly_cloudy_puresky']}
        rows=[]
        for job in concurrent.futures.as_completed(jobs):
            try:rows.append(job.result())
            except Exception as err:print('SKIPPED',jobs[job],repr(err),flush=True)
    args.receipt.write_text(json.dumps(sorted(rows,key=lambda r:r['id']),indent=1))
