"""Fit three working wardrobes to the licensed, skinned FY-F-01. Bake portable multi-LOD geometry."""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
root=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(root/'authoring/v41/character'))
from mesh_io import RigModel, DTYPES
stage=Path(sys.argv[1]); stage.mkdir(exist_ok=True,parents=True)
source=root/'assets/v20/character/FY-F-01.glb'
rig=RigModel(source); doc=rig.scene
names=['marche','barley','gallery']
colors=[[(39,89,79),(48,50,52),(238,224,192),(148,83,41)],[(100,54,49),(70,63,62),(225,207,180),(60,65,107)],[(69,72,103),(73,69,83),(222,207,163),(150,87,50)]]
hair=[(69,47,42),(120,72,47),(43,45,55)]
skin=[(1.00,.98,.955),(.97,.91,.86),(.94,.89,.84)]
def sparse(idx):
    acc=doc['accessors'][idx]
    base=rig.array(idx) if 'bufferView' in acc else np.zeros((acc['count'],3),np.float32)
    if 'sparse' in acc:
        s=acc['sparse'];a=s['indices'];b=s['values'];av=doc['bufferViews'][a['bufferView']];bv=doc['bufferViews'][b['bufferView']]
        ids=np.frombuffer(rig.binary,DTYPES[a['componentType']],s['count'],av.get('byteOffset',0)+a.get('byteOffset',0))
        base[ids]=np.frombuffer(rig.binary,'<f4',s['count']*3,bv.get('byteOffset',0)+b.get('byteOffset',0)).reshape(-1,3)
    return base
def panel_geometry(grid,mat,bones):
    """A shaped fabric pattern from horizontal slices, with surface tangents at the selvages."""
    grid=np.array(grid,float); h,w,_=grid.shape
    ns=np.cross(np.gradient(grid,axis=1),np.gradient(grid,axis=0))
    ns/=np.maximum(1e-6,np.linalg.norm(ns,axis=2,keepdims=True))
    idx=[]
    for i in range(h-1):
        for j in range(w-1):
            a=i*w+j;idx.extend([[a,a+1,a+w],[a+1,a+w+1,a+w]])
    uv=np.stack(np.meshgrid(np.linspace(0,1,w),np.linspace(0,1,h)),axis=2)
    joints=np.array([[rig.joints.index(bones[min(i,len(bones)-1)]),0] for i in range(h) for j in range(w)])
    return [grid.reshape(-1,3),ns.reshape(-1,3),uv.reshape(-1,2),joints,np.zeros(h*w),np.zeros((h*w,3)),np.zeros((h*w,3)),np.array(idx),mat]
def shaped_cut(variant):
    items=[]
    def bib(y,width,depth,sag=.010):
        return [[float(t*width),y-.007*(1-t*t),depth-.044*t*t+sag*math.cos(3*math.pi*t)] for t in np.linspace(-1,1,15)]
    if variant<2:
        # Work apron: cross-back shoulder tapes, linen bib and flared half skirt,
        # isolated pockets with raised hems, hardware and woven maker label.
        cuts=[(.69,.161,.141),(.76,.156,.145),(.94,.152,.156),(1.04,.149,.160),(1.10,.122,.155),(1.22,.096,.159),(1.27,.081,.152)]
        items.append(panel_geometry([bib(y,w,z) for y,w,z in cuts],15,['hips','hips','hips','spine','chest','chest','upperChest']))
        for sign in [-1,1]:
            rows=[[[sign*x+dx,y,z] for dx in [-.0095,.0095]] for x,y,z in [(.078,1.256,.150),(.105,1.311,.115),(.111,1.348,.061),(.112,1.362,.006),(.107,1.35,-.055),(.059,1.224,-.112),(.012,1.134,-.118)]]
            items.append(panel_geometry(rows,15,['chest','upperChest','upperChest','upperChest','upperChest','chest','chest']))
        for xc in [-.072,.062]:
            p=[[[(xc+t*.046),y,z-.014*abs(t)]for t in np.linspace(-1,1,7)]for y,z in [(.84,.166),(.855,.17),(.958,.178),(.965,.175)]]
            items.append(panel_geometry(p,12,['hips','hips','hips','hips']))
    else:
        # Curved chest strap and a gusseted shoulder bag ride on chest/hips.
        p=[[[x-.013,y,z],[x+.013,y,z]] for x,y,z in [(.149,.90,.106),(.113,1.03,.153),(.023,1.12,.158),(-.056,1.238,.155),(-.116,1.34,.085),(-.119,1.356,.013),(-.113,1.34,-.079)]]
        items.append(panel_geometry(p,15,['hips','spine','chest','chest','upperChest','upperChest','upperChest']))
        for z in [.102,.170]:
            p=[[[.139+t*.095,y,z-.025*t*t]for t in np.linspace(-1,1,11)]for y in [.767,.784,.873,.891]]
            items.append(panel_geometry(p,15,['hips']*4))
        for x in [.047,.231]:
            items.append(panel_geometry([[[x,y,z]for z in [.078,.148]] for y in [.772,.89]],15,['hips']*2))
        items.append(panel_geometry([[[.137+t*.100,y,z-.024*t*t]for t in np.linspace(-1,1,10)]for y,z in [(.841,.178),(.874,.181),(.899,.163),(.896,.105)]],12,['hips']*4))
    if variant==1:
        # Soft six-panel bakery cap with a rolled band and a curved visor.
        rings=[]
        for y,rx,rz in [(1.574,.111,.113),(1.584,.118,.121),(1.603,.131,.129),(1.637,.119,.116),(1.666,.081,.078),(1.681,.004,.004)]:
            rings.append([[rx*math.cos(t),y-.005*math.cos(2*t),-.013+rz*math.sin(t)] for t in np.linspace(0,math.tau,49)])
        items.append(panel_geometry(rings,15,['head']*len(rings)))
        visor=[[[.113*t,y-.011*t*t,z-.047*t*t]for t in np.linspace(-1,1,29)]for y,z in [(1.581,.084),(1.579,.115),(1.567,.157),(1.564,.154)]]
        items.append(panel_geometry(visor,15,['head']*4))
    if variant==0:
        # Stud-and-drop earrings occupy the actual lobe on both sides.
        for side in (-1,1):
            rings=[[[side*.096+r*math.cos(t),y,-.005+r*math.sin(t)]for t in np.linspace(0,math.tau,13)]for y,r in [(1.425,.002),(1.432,.004),(1.441,.002),(1.447,.003)]]
            items.append(panel_geometry(rings,1,['head']*4))
    if variant==2:
        # A tablespoon sits between the finger and thumb, skinned to the
        # guest's wrist. Its triangles are culled except during the eating clip.
        rings=[[[x,y+r*math.cos(t),z+w*math.sin(t)]for t in np.linspace(0,math.tau,13)]for x,y,z,r,w in [(-.580,1.292,.020,.003,.002),(-.655,1.299,.015,.003,.002),(-.690,1.304,.013,.003,.004),(-.707,1.307,.013,.003,.012),(-.726,1.311,.012,.003,.008),(-.733,1.312,.012,.001,.002)]]
        items.append(panel_geometry(rings,17,['rightHand']*len(rings)))
    return items
def atlas(k):
    # Rectangular UV subregions have a replicated gutter to retain hair/lash alpha in mips.
    n=384;pad=3;sheet=Image.new('RGBA',(n*4,n*4))
    for i in range(16):
        p=doc['materials'][i].get('pbrMetallicRoughness',{}) if i<15 else {}
        t=p.get('baseColorTexture',{}).get('index')
        if t is not None:
            f=doc['images'][doc['textures'][t]['extensions']['EXT_texture_webp']['source']]['uri']
            tex=Image.open(source.parent/f).convert('RGBA')
            if i in (4,5):
                filename=['hazel.png','complexion.png'][i-4]
                tex=Image.open(root/'assets/v41/people/shoppers'/filename).convert('RGBA')
            a=np.array(tex.resize((n-2*pad,)*2,Image.Resampling.LANCZOS)).astype(float)
            if i in (10,11):
                bright=np.clip(np.mean(a[:,:,:3],axis=2)/140.,.45,1.65)
                a[:,:,:3]=np.array(hair[k])*bright[...,None]
            if i in (0,5):a[:,:,:3]*=skin[k]
            if i==4 and k!=1:a[:,:,:3]*=[.87,.91,1.06] if k==2 else [1.10,.92,.72]
            if i==14:
                luma=np.mean(a[:,:,:3],axis=2);a[:,:,:3]=np.array(colors[k][2])*np.maximum(.26,luma[...,None]/232)
            tex=Image.fromarray(np.uint8(np.clip(a,0,255)))
        else:
            col={1:(206,169,105),12:colors[k][0],13:colors[k][1],15:colors[k][3]}[i]
            yy,xx=np.indices((n-pad*2,n-pad*2))
            weave=.99+.023*np.sin((xx+yy)*1.7)+.021*np.cos((xx-yy)*.91)
            if i==15:
                weave+=.029*np.cos(xx*1.4)
                if k==1:weave-=.24*((xx%34)<2)
            tex=Image.fromarray(np.uint8(np.clip(np.array(col)*weave[...,None],0,255))).convert('RGBA')
            if i==15:
                draw=ImageDraw.Draw(tex);ink=tuple(min(255,int(c*1.37)) for c in col)
                for x in (6,10,tex.width-6,tex.width-10):
                    for y in range(4,tex.height,10):draw.line((x,y,x,y+5),fill=ink,width=1)
                draw.rounded_rectangle((207,81,266,104),3,fill=(224,201,151))
                draw.text((211,83),['N O R I','M E L','I L O'][k],fill=(47,55,52))
        tile=np.pad(np.array(tex),((pad,pad),(pad,pad),(0,0)),mode='edge')
        sheet.paste(Image.fromarray(tile),((i%4)*n,(i//4)*n))
    sheet.save(stage/(names[k]+'.png'),optimize=True)
def shape_vertex(v,n,name,k):
    v=v.copy();x,y,z=v.T.copy()
    if name in ['Face','Hair','ShortHairScalp'] or name=='AnatomicalBodyAndHands':
        h=np.clip((y-1.345)/.051,0,1)
        v[:,0]*=1+h*[.036,-.028,.064][k]
        v[:,1]+=h*(y-1.48)*[.00,.047,-.031][k]
        v[:,2]+=h*np.exp(-((y-1.426)/.045)**2)*[.004,.009,-.003][k]
    if name=='Hair':
        # Cropped, swept-under service cuts; gallery visitor has one longer side.
        bob=np.clip((1.55-y)/.22,0,1)
        crown=np.clip((y-1.55)/.081,0.,1.)
        v[:,1]+=crown*.0038;v[:,0]*=1+crown*.014
        v[:,1]+=bob*[.067,.035,-.049][k]+bob*np.clip(-x/.12,0,1)*[.004,.014,.044][k]
        v[:,0]*=1-bob*[.19,.10,.04][k]
        v[:,2]-=np.exp(-((y-1.49)/.12)**2)*np.clip((.125-z)/.22,0,1)*[.012,.004,.021][k]
    if name=='ShortOpenCardigan':
        a=np.clip((1.22-y)/.19,0,1)
        v[:,1]-=a*[.005,.022,.067][k]; v[:,0]*=1+a*[.035,.045,.075][k]
    return v
def export(k):
    atlas(k);parts=[]
    for name,part in rig.primitives():
        q=part['attributes']; v=rig.array(q['POSITION']);norm=rig.array(q['NORMAL']);n=len(v); t=part['material']
        uv=rig.array(q['TEXCOORD_0']) if 'TEXCOORD_0' in q else np.full((n,2),.5)
        w=rig.array(q['WEIGHTS_0']);j=rig.array(q['JOINTS_0']);order=np.argsort(-w,axis=1,kind='stable')[:,:2]
        j=np.take_along_axis(j,order,axis=1);w=np.take_along_axis(w,order,axis=1);mix=w[:,1]/np.maximum(.001,w.sum(1))
        morph=part.get('targets');bs=[sparse(morph[i]['POSITION']) if morph and 'POSITION' in morph[i] else np.zeros_like(v) for i in (12,36)]
        parts.append([shape_vertex(v,norm,name,k),norm,uv,j,mix,*bs,rig.array(part['indices']).reshape(-1,3),t])
    parts+=shaped_cut(k)
    for lod,spacing in [('near',0),('mid',.032),('far',.067)]:
        vertices=[];triangles=[];off=0
        for v,n,uv,j,mix,blink,mouth,idx,mat in parts:
            # Clustering within a material and the same primary bone preserves joints, clothing seams and alpha layers.
            if spacing and len(idx)>140:
                keys=np.column_stack([np.round(v/spacing).astype(int),j[:,0]])
                unique,pick,remap=np.unique(keys,axis=0,return_index=True,return_inverse=True)
                idx=remap[idx];idx=idx[(idx[:,0]!=idx[:,1])&(idx[:,1]!=idx[:,2])&(idx[:,2]!=idx[:,0])]
                v,n,uv,j,mix,blink,mouth=[a[pick] for a in (v,n,uv,j,mix,blink,mouth)]
            if not len(idx):continue
            uv=np.clip(uv,0,1)*((384-6)/384)+3/384
            tile=1 if mat==17 else mat
            uv=(uv+[tile%4,tile//4])/4.
            vertices.append(np.column_stack([v,n,j,mix,np.full(len(v),mat),uv,blink,mouth]))
            # glTF front faces are counter-clockwise. Godot uses clockwise.
            # Our fitted fabric has two usable sides; same shader and double sided shadows.
            triangles.append(idx[:,[0,2,1]]+off);off+=len(v)
        base=stage/(names[k]+'-'+lod); np.concatenate(vertices).astype('<f4').tofile(str(base)+'.vb')
        np.concatenate(triangles).astype('<i4').tofile(str(base)+'.ib')
        print(names[k],lod,sum(len(i) for i in triangles))
for k in range(3):export(k)
(stage/'joints.json').write_text(json.dumps(rig.joints))
