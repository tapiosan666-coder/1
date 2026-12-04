"""Regenerate map and clearance grid from the approved v43 source and the constructed C district."""
from collections import Counter
import json, math, subprocess, sys
from pathlib import Path
import numpy as np
from shapely import affinity,contains_xy
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
ROOT=Path(__file__).resolve().parents[3]
ref='6155a6ef1f1234814bdabcaa60ee97e114670101'
def baseline(path):return json.loads(subprocess.check_output(['git','-C',str(ROOT),'show',ref+':'+path]))
def read(path):return json.loads((ROOT/path).read_text())
def save(path,data):
    p=ROOT/path;t=p.with_suffix('.v44new');t.write_text(json.dumps(data,ensure_ascii=False,separators=(',',':')));t.replace(p)
def geometry(rings):return unary_union([Polygon(row[0],row[1:]).buffer(0) for row in rings])
def as_rings(g):
    rows=[g] if g.geom_type=='Polygon' else list(g.geoms)
    return [[[[round(x,6),round(z,6)] for x,z in ring.coords] for ring in [p.exterior,*p.interiors]] for p in rows if p.geom_type=='Polygon' and p.area>.000001]
def cutbacks(g,idx):
    old_area=g.area
    for b in bays:
        centre=np.array(b['centre']);n=np.array(b['normal']);t=np.array([n[1],-n[0]]);u0=b['start']
        def p(u,d):return (centre+u*t+d*n).tolist()
        def rim(shift):
            ln=g.intersection(LineString([p(u0+4,2.91),p(u0+4,8.62)]))
            pieces=[ln] if ln.geom_type=='LineString' else getattr(ln,'geoms',[])
            for part in pieces:
                if part.geom_type!='LineString' or part.is_empty:continue
                dd=sorted((np.array(c)-centre).dot(n) for c in part.coords)
                if dd[0]<=3.12 and 3.4<dd[-1]<7.54:return dd[-1]
            return None
        edge=rim(0)
        if edge is None:continue
        amp=b['cut'][idx]*max(0,min(1,(edge-2.91)/3.1,(7.53-edge)/.58))
        if amp<.025:continue
        g=g.difference(Polygon([p(u0,edge+.20),p(u0+8,edge+.20),p(u0+8,edge),p(u0+6.20,edge-amp),p(u0+1.80,edge-amp),p(u0,edge)]))
    return g,round(old_area-g.area,2)
out=Path(sys.argv[1]);data=json.loads((out/'crossing.json').read_text());bridge=Polygon(data['footprint'])
bays=read('authoring/v44/resort/bays.json')
plan_path='assets/v42/gardens/plan.json';plan=baseline(plan_path)
pier=Polygon([(42.49,-330.295),(44.61,-330.295),(44.61,-327.31),(45.46,-326.15),(45.46,-324.18),(41.64,-324.18),(41.64,-326.15),(42.49,-327.31)])
legacy_garden=unary_union([Polygon(plan['terraces'][0]),*[LineString(line).buffer(w) for line,w in zip(plan['paths'],[1.58,1.53,1.45])],pier])
waterfront=unary_union([legacy_garden,bridge])
guide_path=[[43.55,-332.6],[43.55,-325.84],*[[p[0],p[2]] for p in data['points']]]
plan['paths'].append(guide_path);plan['destinations'].append({'id':'C1-ESTUARY-CROSSING','label':'汐の小径・南商店街','xz':[52.6,-320.7]});save(plan_path,plan)
fpath='source/v32/map-data.json';maps=baseline(fpath)
navindex=read('source/v32/navigation-index.json')
report={'physical_crossing_length_m':round(data['length'],2),'cuts':{},'grids':{}}
for f in maps:
    if f['wing']!='C' or f['label'] not in ['1F','2F','3F','RF']:continue
    name=f['label'];npth=navindex['normal-C-'+name][6:]
    nav=baseline(npth);base_nav=geometry(nav['walk_polygons'])
    if name=='1F':
        new_nav=base_nav.union(waterfront.buffer(-.37))
        old_public=geometry(f['public'])
        # An unassigned landscape is not itself public floor. Add the surveyed constructed sidewalks.
        for key in ['floor','public']:f[key]=as_rings(geometry(f[key]).union(affinity.translate(waterfront,-429,46)))
        fp=affinity.translate(bridge,-429,46)
        f['items'].append({'id':'汐の小径・南商店街','kind':'庭園','geometry':as_rings(fp),'point':[52.6-429,-320.7+46],'implemented':True})
    else:
        idx=['2F','3F','RF'].index(name)
        new_nav,nav_cut=cutbacks(base_nav,idx);stat={'centerline_clearance_grid_cut_m2':nav_cut}
        for key in ['floor','public']:
            world=affinity.translate(geometry(f[key]),429,-46);revised,area=cutbacks(world,idx);stat[key+'_cut_m2']=area
            f[key]=as_rings(affinity.translate(revised,-429,46))
        report['cuts'][name]=stat
    # C/combined are the sky-open architecture used by the current integrated scene.
    # Separate older layout IDs can point at a different outer roof; preserve their own base.
    paths={path[6:] for key,path in navindex.items() if key.endswith('-C-'+name)}
    for npth in sorted(paths):
        nav=baseline(npth);current=geometry(nav['walk_polygons'])
        if name=='1F':new_nav=current.union(waterfront.buffer(-.37))
        else:new_nav,_=cutbacks(current,['2F','3F','RF'].index(name))
        nav['walk_polygons']=as_rings(new_nav)
        ox,oz=nav['origin'];step=nav['step_m'];xmin,zmin,xmax,zmax=new_nav.bounds
        xx,zz=np.meshgrid(np.arange(math.floor((xmin-ox)/step),math.ceil((xmax-ox)/step)+1),np.arange(math.floor((zmin-oz)/step),math.ceil((zmax-oz)/step)+1),indexing='ij')
        mask=contains_xy(new_nav,xx*step+ox,zz*step+oz);cells=np.stack([xx[mask],zz[mask]],axis=1).tolist()
        report['grids'][name+'-'+Path(npth).stem]={'before':len(nav['cells']),'after':len(cells)};nav['cells']=cells;save(npth,nav)
save(fpath,maps);(out/'plan-measurements.json').write_text(json.dumps(report,indent=1))
