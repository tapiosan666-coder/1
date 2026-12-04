"""Pre-bake returnable trays onto measured legacy produce tables without covering stocked portions.
The observed lower deck is at 377.5 mm, 547.5 mm below the four raised crate shelves.
"""
from pathlib import Path
import json,math,sys
from collections import defaultdict
from shapely.geometry import Polygon,box,Point
from shapely.ops import unary_union
from interiors import Goods,ROOT,write_mesh,section,VENEER,METAL,BRASS
from stock import packed_bed,vegetable
from rooms import placed,ident
sys.path.insert(0,str(ROOT/'authoring/v36/retail'))
from lay_out import read
from struct import unpack
import numpy as np
def raised_tops():
    # Directly read the real GLB's rectangular horizontal surfaces (no AABB guessed for a shelf).
    with (ROOT/'assets/v21/models/fixture_produce_bin.glb').open('rb') as f:
        f.seek(12);l,_=unpack('<II',f.read(8));doc=json.loads(f.read(l));f.read(8);raw=f.read()
    def attr(i):
        acc=doc['accessors'][i];v=doc['bufferViews'][acc['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4'}[acc['componentType']];dims={'SCALAR':1,'VEC3':3}[acc['type']]
        return np.frombuffer(raw,dtype=dt,count=acc['count']*dims,offset=v.get('byteOffset',0)+acc.get('byteOffset',0)).reshape((-1,dims))
    surfaces=defaultdict(list)
    for node in doc['nodes']:
        for prim in doc['meshes'][node['mesh']]['primitives']:
            pts=attr(prim['attributes']['POSITION'])+np.array(node.get('translation',[0,0,0]));ids=attr(prim['indices']).flatten()
            for tri in pts[ids].reshape((-1,3,3)):
                if np.ptp(tri[:,1])>.0015:continue
                height=round(tri[0,1],4)
                if height not in (.3775,.925):continue
                p=Polygon(tri[:,[0,2]])
                if p.area>.00001:surfaces[height].append(p)
    return {height:unary_union(polys).buffer(-.003) for height,polys in surfaces.items()}
def produce_boxes(g,low,variant):
    # A filled lipped box on each side and a smaller stack, visible from either long approach.
    for j,x in enumerate((-.679,0,.679)):
        w=.566;d=.588
        if not low.covers(box(x-w/2,-d/2,x+w/2,d/2)):continue
        h=(.205,.295,.252)[(j+variant)%3];y=.3775
        g.box(x,y+.012,0,w,.024,d,'#897054',VENEER)
        for sign in (-1,1):
            for row in range(3):
                g.box(x,y+.035+row*(h-.053)*.5,sign*(d/2-.007),w,.052,.014,['#ad8761','#b57150','#99775d'][(j+variant)%3],VENEER)
            g.box(x+sign*(w/2-.013),y+h*.50,0,.027,h,d,'#bc9970',VENEER)
            for side in (-1,1):
                g.box(x+side*(w/2-.023),y+h*.5,sign*(d*.5-.028),.038,h,.026,'#967b5e',VENEER)
        # Interior loading shelf creates a real contact surface below the fruit.
        g.box(x,y+h-.066,0,w-.048,.018,d-.033,'#9a8062',VENEER)
        packed_bed(g,x,y+h-.056,0,w-.057,d-.052,['carrot','pepper','cabbage','aubergine'][(variant+j)%4],variant*5+j,False)
        section(g,x,y+h*.5,d/2+.002,w*.74,.115,23)
def make(scratch):
    d=read('source/v294/retail-plan.json.zst')
    original=[h for h in d['fixtures'] if h['model']=='fixture_produce_bin']
    (scratch/'produce-stands.json').write_text(json.dumps([dict(id=h['id'],p=h['p'],n=h['n'],sx=h['scale_x'],s=h['scale'],store=h['store_id'],wing=h['wing'],floor=h['floor'],level=h['level'])for h in original],separators=(',',':')))
    if not (scratch/'produce-live.json').exists():return
    fitted=set(json.loads((scratch/'produce-live.json').read_text())['found'])
    if not fitted:return
    occupied=defaultdict(list);lookup={h['id']:h for h in original}
    bounds={}
    for version in ['v21','v23','v24','v25','v29','v291','v292','v293','v294']:
        p=ROOT/f'source/{version}/model-bounds.json'
        if p.exists():bounds.update(json.loads(p.read_text()))
    for prod in d['products']:
        if prod['host'] not in fitted:continue
        h=lookup[prod['host']];n=h['n'];dx,dz=prod['p'][0]-h['p'][0],prod['p'][2]-h['p'][2]
        x,z=(dx*n[1]-dz*n[0])/h['scale_x'],(dx*n[0]+dz*n[1])/h['scale']
        b=bounds.get(prod['model']);radius=max(math.hypot(px,pz)for px in (b['min'][0],b['max'][0]) for pz in (b['min'][2],b['max'][2]))*prod['scale'] if b else .31
        occupied[h['id']].append(Point(x,z).buffer(radius+.013))
    supports=raised_tops()
    tiles=defaultdict(lambda:defaultdict(bytearray));origin={};summ=[];furniture=defaultdict(list)
    library=scratch/'produce-library';library.mkdir(exist_ok=True)
    for variation in range(4):
        design=Goods('food',variation%3);produce_boxes(design,supports[.3775],variation)
        write_mesh(library/f'produce-case-{variation}.bin',design.data)
    for h in original:
        if h['id'] not in fitted:continue
        seed=ident(h['id'])%23;g=Goods('food',seed%3)
        blocked=unary_union(occupied[h['id']])
        count=0
        for row,z in enumerate([-.299,-.188,.188,.299]):
            for ix in range(12):
                x=(ix-5.5)*.147+.007*math.sin(row+ix)
                foot=Point(x,z).buffer(.065)
                if not supports[.925].covers(foot) or foot.intersects(blocked):continue
                vegetable(g,['pepper','carrot','cabbage','aubergine'][(ix//3+seed)%4],x,.926,z,seed+row+ix,.095);count+=1
        # Assets use +Z toward the customer and one authored local datum for both tiers.
        x,y,z=h['p'];yaw=math.atan2(h['n'][0],h['n'][1]);cell=(h['wing'],h['floor'],math.floor(x/32),math.floor(z/32))
        origin[cell]=np.array(((cell[2]+.5)*32,y,(cell[3]+.5)*32))
        furniture['crop_%s_%s_%s_%s'%cell].append([seed%4,x,y,z,yaw,h['scale_x'],h['scale']])
        for arr in g.data.values():
            from interiors import DT
            a=np.frombuffer(arr,DT);a['p']*=np.array((h['scale_x'],h['scale'],h['scale']))
        for mat,arr in placed(g.data,x,y,z,yaw,origin[cell]):tiles[cell][mat].extend(arr)
        summ.append([h['store_id'],h['id'],count])
    folder=scratch/'produce-rooms';folder.mkdir(exist_ok=True);rows=[]
    for cell,parts in tiles.items():
        name='crop_%s_%s_%s_%s'%cell;write_mesh(folder/(name+'.bin'),parts);rows.append([name,*origin[cell]])
    (scratch/'produce-cells.json').write_text(json.dumps(rows))
    (scratch/'produce-proof.json').write_text(json.dumps(summ))
    (scratch/'produce-instances.json').write_text(json.dumps(furniture))
if __name__=='__main__':make(Path(sys.argv[1]))
