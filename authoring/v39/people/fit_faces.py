"""Fit licensed stylized facial topology and original expression targets to each outfit rig."""
import numpy as np,copy,os

def fit_face(a,Asset,P,kind):
 src=Asset(P/'assets/v20/character/FY-F-01.glb')
 skins=a.dest['skins'][0]['joints'];joint_names=[a.dest['nodes'][i]['name'] for i in skins]
 head=joint_names.index('head');neck=joint_names.index('neck03');face_style=['field','harbor','atelier'].index(kind)
 mat_cache={};tex_cache={}
 def material(source):
  if source in mat_cache:return mat_cache[source]
  m=copy.deepcopy(src.src['materials'][source]);m.pop('extensions',None);fac=m['pbrMetallicRoughness'];m['name']='Studio_'+m['name']
  if fac.get('baseColorTexture'):
   ti=fac['baseColorTexture']['index']
   if ti not in tex_cache:
    tex=src.src['textures'][ti];im=tex.get('source',tex.get('extensions',{}).get('EXT_texture_webp',{}).get('source'))
    img=copy.deepcopy(src.src['images'][im]);img['uri']='../../v20/textures/'+img['uri'].split('/')[-1]
    new_im=len(a.dest['images']);a.dest['images'].append(img);new_tex={'source':new_im}
    a.dest['textures'].append(new_tex);tex_cache[ti]=len(a.dest['textures'])-1
   fac['baseColorTexture']['index']=tex_cache[ti]
  mat_cache[source]=len(a.dest['materials']);a.dest['materials'].append(m)
  return mat_cache[source]
 def fit(p,tag):
  p=p.astype(np.float32).copy();x,y,z=p.T.copy()
  lower=np.clip((1.52-y)/.14,0,1)
  p[:,0]*=(.91+.018*face_style)*(1+(.07 if face_style==1 else -.042 if face_style==0 else .0)*lower)
  # Lift the reference head into its new collar, progressing from neck base to cheek.
  p[:,1]+=np.clip((y-1.295)/.10,0,1)*(.080 if face_style!=1 else .076)
  p[:,2]+=np.clip((y-1.305)/.11,0,1)*.054
  if tag=='hair':
   low=np.clip(1.50-y,0,.26)
   if kind=='field':
    p[:,1]+=low*.25;p[:,0]+=np.clip((y-1.50)/.14,0,1)*.012
   elif kind=='harbor':
    p[:,1]+=low*.49;p[:,0]*=.91;p[:,2]+=low*.033
   else:
    p[:,1]-=low*.27;p[:,0]*=1.04
  return p
 # Cropped, rigged lower-neck vertices from the v20 torso meet the v19 source collar.
 def part(source_name,dest_id,label,role):
  mesh=next(m for m in src.src['meshes'] if m['name']==source_name);out={'name':label,'primitives':[]}
  if role=='face':
   names=mesh['extras']['targetNames']
   which=[next(i for i,n in enumerate(names) if n.endswith(t))for t in ['Fcl_EYE_Close','Fcl_ALL_Fun','Fcl_MTH_A']]
   out['extras']={'targetNames':['Blink','WarmSmile','Talk']};out['weights']=[0.,0.,0.]
  for prim in mesh['primitives']:
   at=prim['attributes'];pos=src.read(at['POSITION']);normal=src.read(at['NORMAL']);uv=src.read(at['TEXCOORD_0'])
   idx=src.read(prim['indices']).ravel().astype(np.int64);keep=np.arange(len(pos))
   if role=='neck':
    tri=idx.reshape(-1,3);inside=(pos[:,1]>1.29)&(pos[:,1]<1.470)&(abs(pos[:,0])<.082)
    idx=tri[np.all(inside[tri],axis=1)].ravel();keep,idx=np.unique(idx,return_inverse=True)
   p0=pos[keep];p=fit(p0,role);j=np.zeros((len(p),4),dtype=np.uint16);w=np.zeros((len(p),4),dtype='<f4');j[:,0]=head;w[:,0]=1.
   if role=='neck':
    j[:,1]=neck;w[:,0]=np.clip((p0[:,1]-1.34)/.085,0,1);w[:,1]=1-w[:,0]
   attrs={'POSITION':a.add(p.astype('<f4'),bounds=True),'NORMAL':a.add(normal[keep].astype('<f4')),'TEXCOORD_0':a.add(uv[keep].astype('<f4')),'JOINTS_0':a.add(j),'WEIGHTS_0':a.add(w)}
   q={'attributes':attrs,'indices':a.add(idx.astype('<u4').reshape(-1,1)),'material':material(prim['material'])}
   if role=='face':
    q['targets']=[]
    for target_id in which:
     t=prim['targets'][target_id]
     delta=src.read(t['POSITION'])[keep];d=fit(p0+delta,role)-p
     target={'POSITION':a.add(d.astype('<f4'),bounds=True)}
     if 'NORMAL' in t:target['NORMAL']=a.add(src.read(t['NORMAL'])[keep].astype('<f4'))
     q['targets'].append(target)
   out['primitives'].append(q)
  a.dest['meshes'][dest_id]=out
  nd=next(n for n in a.dest['nodes'] if n.get('mesh')==dest_id);nd['name']=label
 def index(name):return next(i for i,m in enumerate(a.dest['meshes'])if m['name']==name)
 part('Face',index('Face_neck_ears'),'StudioFace','face')
 part('Hair',index('Sculpted_hair_scalp'),'StudioHair','hair')
 part('Body.006',index('Corneal_eye_L'),'StudioScalp','hair')
 part('Body.001',index('Fine_upper_lash'),'StudioNeck','neck')
 for key in ['Corneal_eye_R','Soft_brow_L','Soft_brow_R']:
  old=index(key);nd=next(n for n in a.dest['nodes']if n.get('mesh')==old);nd.pop('mesh');nd.pop('skin',None)
