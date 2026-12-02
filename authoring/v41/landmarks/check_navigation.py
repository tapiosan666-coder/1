from pathlib import Path
import json,struct,sys
import numpy as np
import shapely
from shapely.geometry import Polygon
from shapely.ops import unary_union
root=Path(__file__).resolve().parents[3];qa=Path(sys.argv[1])
r=lambda p:json.loads(p.read_text())
nav=r(root/'source/v30/navigation/index.json')
results=[]; nav_areas={}
for code,path in nav.items():
 if not code.startswith('normal-'):continue
 d=r(root/path[6:]);polys=unary_union([Polygon(a[0],a[1:]) for a in d['walk_polygons']]).buffer(-.28);shapely.prepare(polys)
 nav_areas[code]=[d['height'],polys]
for m in r(qa/'geometry.json'):
 if m['id'][0]not in 'ABC':continue
 pos=m['pos'];si=np.sin(m['yaw']);co=np.cos(m['yaw']);R=np.array([[co,0,si],[0,1,0],[-si,0,co]])
 chunks=[]
 for _,path in m['surfaces']:
  data=(qa/path).read_bytes();nv,ni=struct.unpack_from('<II',data);v=np.frombuffer(data,'<f4',count=nv*9,offset=8).reshape((-1,9))[:,:3];i=np.frombuffer(data,'<i4',count=ni,offset=8+36*nv).reshape(-1,3)
  chunks.append(np.concatenate((v,v[i].mean(axis=1)),0)@R.T+pos)
 pts=np.unique(np.round(np.concatenate(chunks,0),2),axis=0)
 hits={}
 for floor in ['B1','1F','2F','3F','RF']:
  fy,polys=nav_areas['normal-'+m['id'][0]+'-'+floor]
  near=pts[(pts[:,1]>fy+.07)&(pts[:,1]<fy+1.98)]
  if not len(near):continue
  mask=shapely.contains_xy(polys,near[:,0],near[:,2]);inside=near[mask]
  if len(inside):hits[floor]={'n':len(inside),'example':inside[::max(1,len(inside)//2)].tolist()[:2]}
 results.append({'id':m['id'],'distinct_vertices_and_face_centres':len(pts),'intrusions':hits})
(qa/'navigation-samples.json').write_text(json.dumps({'method':'Original public navigable polygons eroded by 0.28 m player radius; test geometry vertices and triangle centroids between feet +0.07 m and head +1.98 m. This samples rendered geometry; not a player-operated walkthrough.','cells':results,'failing_cells':sum(bool(q['intrusions']) for q in results)}))
print('NAVIGATION FOOTPRINTS',len(results),'cells',sum(bool(q['intrusions']) for q in results),'conflicts')
