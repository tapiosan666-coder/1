"""Fit escalator arrows to actual boarding landings using the public-floor plan.
Bake-time only (Pillow, NumPy and SciPy). Godot uses the resulting normal PNGs.
"""
import json
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_erosion
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra

ROOT=Path(__file__).resolve().parents[3]
def read(name):
    return json.loads((ROOT/name).read_text())
context=read('assets/v30/world/context.json')
flights=context['manifest']['escalators']
moves=read('source/v40_stream/movement_es.json')['moves']
before={r['id']:r['before'] for r in moves}
signs_path=ROOT/'source/v32/signs.json'
boards=json.loads(signs_path.read_text())
mounts=read('source/v34/sign-mounts.json')
receipt=[]
DIRECTIONS='↑↗→↘↓↙←↖'
def wing(e):
    return 'A' if e['id'].startswith('A-') else ('C' if e['id'].startswith('C') else 'B')
def foot(e,upper):
    # The roller/comb is part of the mechanism. The target point is on the stationary floor.
    x,y,z=e['c'];ux,uz=e['u']
    reach=(e['run_m']/2+2.5)*(1 if upper else -1)
    return (x+ux*reach,z+uz*reach)
def apply(f):
    signs=[b for b in boards if b['wing']==f['wing'] and b['floor']==f['label'] and
           any(r['kind']=='ES' for r in b['rows']) and not b['id'].startswith('V22-TRANSFER')]
    if not signs:return
    machines=[e for e in flights if wing(e)==f['wing']]
    destinations=[e for e in machines if abs(e['low_y' if e['direction']=='UP' else 'high_y']-f['height'])<.02]
    if not destinations:raise ValueError(f['label'])
    b=f['bounds']; origin=np.array([math.floor(b[0]+429)-4,math.floor(b[1]-46)-4])
    size=(math.ceil(b[2]-b[0])+10,math.ceil(b[3]-b[1])+10)
    mask=Image.new('L',size,0); draw=ImageDraw.Draw(mask)
    def pixel(p):
        x,z=p; return (round(x-origin[0]),round(z-origin[1]))
    for poly in f['public']:
        for i,ring in enumerate(poly):draw.polygon([pixel((p[0]+429,p[1]-46)) for p in ring],fill=int(not i))
    # Restore original slot only inside its deliberately bounded machine footprint.
    def footprint(e, width,reach,value):
        x,_,z=e['c'];ux,uz=e['u']
        draw.polygon([pixel((x+ux*s-uz*n,z+uz*s+ux*n)) for s,n in
                      [(-reach,-width),(-reach,width),(reach,width),(reach,-width)]],fill=value)
    for id,e in before.items():
        if wing(e)==f['wing'] and any(abs(f['height']-e[k])<.02 for k in ['low_y','high_y']):
            footprint(e,1.24,7.45,1)
    for e in machines:
        if any(abs(f['height']-e[k])<.02 for k in ['low_y','high_y']):
            footprint(e,.98,6.95,0)
    walk=np.asarray(mask).astype(bool)
    H,W=walk.shape; ids=np.arange(H*W,dtype='int32').reshape(H,W)
    ii=[];jj=[];dd=[]
    for dx,dz in [(1,0),(0,1),(1,1),(-1,1)]:
        xs=np.arange(max(0,-dx),min(W,W-dx)); zs=np.arange(0,H-dz)
        za,xa=np.meshgrid(zs,xs,indexing='ij')
        valid=walk[za,xa]&walk[za+dz,xa+dx]
        if dx and dz:valid &= walk[za,xa+dx] & walk[za+dz,xa]
        lhs=ids[za[valid],xa[valid]];rhs=ids[za[valid]+dz,xa[valid]+dx]
        ii.extend([lhs,rhs]);jj.extend([rhs,lhs]);dd.extend([np.full(len(lhs),math.hypot(dx,dz))]*2)
    graph=csr_matrix((np.concatenate(dd),(np.concatenate(ii),np.concatenate(jj))),shape=(H*W,H*W))
    def closest(p):
        x,z=pixel(p);x0=max(0,x-5);z0=max(0,z-5)
        zc,xc=np.where(walk[z0:z+6,x0:x+6])
        if not len(xc):raise ValueError((p,'no public floor',f['wing'],f['label']))
        i=np.argmin((xc+x0-x)**2+(zc+z0-z)**2)
        return int(ids[zc[i]+z0,xc[i]+x0])
    entries=[foot(e,e['direction']=='DOWN') for e in destinations]
    roots=[closest(p) for p in entries]
    distances,pred,winner=dijkstra(graph,indices=roots,return_predecessors=True,min_only=True)
    def coords(idx):return [int(origin[0]+idx%W),int(origin[1]+idx//W)]
    for board in signs:
        sign_pos=mounts.get(board['id'],{}).get('p',board['p']);start=sign_pos[::2]
        i=closest(start)
        if not np.isfinite(distances[i]):
            print('NO_PUBLIC_ROUTE',board['id']);continue
        goal=roots.index(winner[i]);e=destinations[goal]
        trail=[start];last_delta=None
        while pred[i]>=0:
            j=pred[i];a=np.array(coords(i));b=np.array(coords(j))
            delta=tuple(b-a)
            if last_delta is not None and delta!=last_delta:trail.append(a.tolist())
            i=j;last_delta=delta
        trail.extend([coords(i),list(entries[goal])]);y=f['height']
        points=[[round(x,3),y,round(z,3)] for x,z in trail]
        forward=next((np.array(p[::2])-start for p in points[1:] if math.dist(p[::2],start)>=3),np.array(entries[goal])-start)
        n=np.array(board['n'])
        def direction(n):
            angle=math.atan2(forward@np.array([n[1],-n[0]]),forward@(-n))
            return DIRECTIONS[round(angle/(math.pi/4))%8]
        idx=next(i for i,row in enumerate(board['rows']) if row['kind']=='ES')
        row=board['rows'][idx];old=row['target']
        for face,normal in [('front',n),('back',-n)]:
            arrow=direction(normal);old_arrow=row[face+'_arrow']
            if arrow!=old_arrow:
                paint_arrow(ROOT/board['textures'][face].removeprefix('res://'),idx,len(board['rows']),arrow)
            row[face+'_arrow']=arrow
        row.update(target=e['id']+'-boarding',actual_path=points,distance_m=round(sum(math.dist(a,b) for a,b in zip(points,points[1:])),1),
                   pass_v40_plan=True,physical_walk_verified=False,reason='v40 public-floor route to operating boarding comb')
        row['pass']=False  # v32 pass referred to a different physically walked path.
        receipt.append({'board':board['id'],'previous_target':old,'boarding':e['id'],'length_m':row['distance_m'],'front':row['front_arrow'],'back':row['back_arrow']})

def paint_arrow(path,idx,count,arrow):
    im=Image.open(path).convert('RGB');a=np.array(im)
    w,h=im.size; x0=round(w*idx/count); stop=round(w*(idx+1)/count)
    sec=a[:,x0:stop]; red=(sec[:,:,0].astype(int)-sec[:,:,1]>70)&(sec[:,:,0].astype(int)-sec[:,:,2]>70)
    ys,xs=np.where(red)
    if len(xs)==0:raise ValueError((path,idx,'missing directional graphic'))
    # Each segment begins with a single printed arrow. Keep pictograms, type,
    # destination order and the other three signs on the same board pixel-exact.
    cx=int((xs.min()+xs.max())/2)+x0;cy=int((ys.min()+ys.max())/2)
    draw=ImageDraw.Draw(im)
    draw.rectangle((xs.min()+x0-3,ys.min()-3,xs.max()+x0+3,ys.max()+3),fill=(255,253,247))
    d=DIRECTIONS.index(arrow)*math.pi/4; ux=math.sin(d);uy=-math.cos(d)
    pts=[]
    for along,off in [(-32,-5),(6,-5),(6,-17),(35,0),(6,17),(6,5),(-32,5)]:
        pts.append((cx+ux*along-uy*off,cy+uy*along+ux*off))
    draw.polygon(pts,fill=(177,38,18));im.save(path,optimize=True)

if __name__=='__main__':
    for f in read('source/v32/map-data.json'):
        if f['wing'] in ('A','B','C'):apply(f)
    signs_path.write_text(json.dumps(boards,ensure_ascii=False,separators=(',',':')))
    print('Updated boards',len(receipt))
    print(json.dumps(receipt,ensure_ascii=False))
