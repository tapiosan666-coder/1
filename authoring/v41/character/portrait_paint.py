"""Bake original painted colours in the model's UV layout; facial expressions keep their native topology."""
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

def gauss(x,y,x0,y0,wx,wy):
    return np.exp(-((x-x0)/wx)**2-((y-y0)/wy)**2)

def blend(base, ink, a):
    a=np.clip(a,0,1)[...,None]
    return base*(1-a)+np.array(ink)*a

def face(x,y,z,base):
    ax=abs(x)
    front=np.clip((z-.019)/.025,0,1)
    def mark(cx,cy,wx,wy):
        return gauss(ax,y,cx,cy,wx,wy)*front
    col=base[...,:3]
    col=blend(col,(229,181,167),.17+.07*np.clip((1.49-y)/.1,0,1))
    col=blend(col,(219,126,125),.35*mark(.053,1.448,.025,.012)+.22*mark(0,1.436,.013,.008))
    col=blend(col,(192,119,124),.25*mark(.048,1.490,.024,.009))
    col=blend(col,(246,155,140),.15*mark(.023,1.454,.016,.021))
    lip_line=1.4146+.0014*(ax/.024)**2
    lip_mask=np.exp(-(ax/.021)**4)
    col=blend(col,(187,104,110),.54*front*lip_mask*np.exp(-((y-lip_line-.0018)/.0018)**2))
    col=blend(col,(210,125,127),.51*front*lip_mask*np.exp(-((y-lip_line+.0022)/.0024)**2))
    col=blend(col,(167,96,96),.66*front*lip_mask*np.exp(-((y-lip_line)/.0007)**2))
    col=blend(col,(255,214,195),.85*mark(.006,1.412,.006,.0008))
    col=blend(col,(177,106,106),.38*mark(.0065,1.435,.0025,.0012))
    col=blend(col,(255,228,207),.7*mark(.001,1.441,.003,.002))
    # Asymmetrical, sparse freckles over the upper cheeks.
    rng=np.random.default_rng(292)
    for sign in [-1,1]:
        for k in range(13):
            cx=sign*rng.uniform(.019,.066)
            cy=1.449+rng.normal(0,.0025)-abs(cx-.043*sign)*.11
            radius=rng.uniform(.00027,.0008)
            col=blend(col,(153,96,94),rng.uniform(.22,.45)*front*gauss(x,y,cx,cy,radius,radius*.81))
    return col

def iris(x,y,z,base):
    u=(abs(x)-.0413)/.0136
    v=(y-1.4718)/.0124
    radius=np.sqrt(u*u+v*v);theta=np.arctan2(v,u)
    low=np.clip(.56-.65*v,0,1)
    out=np.zeros((*u.shape,3))
    out[:]=[34,71,72]
    out=blend(out,(84,149,135),low)
    collar=np.exp(-((radius-.55)/.20)**2)*(.55+.22*np.cos(theta*18+radius*3))
    out=blend(out,(183,148,98),collar*low)
    rays=(np.sin(41*theta+radius*5)*np.cos(7*theta-radius*4)*.5+.5)**3
    out=blend(out,(229,214,147),rays*.48*np.exp(-((radius-.68)/.20)**2)*low)
    out=blend(out,(30,46,55),np.clip((v-.18)/.55,0,1)*.70)
    out=blend(out,(36,45,57),np.clip((radius-.78)/.20,0,1)*.88)
    pupil=np.sqrt(u*u+(v-.045)**2*.72)
    out=blend(out,(29,42,49),np.clip((.48-pupil)*20,0,1))
    glint=gauss(u,v,.33,.44,.17,.13)+.85*gauss(u,v,-.4,-.43,.07,.045)
    return blend(out,(255,242,214),np.clip(glint,0,1))

def bake_projection(model,primitive,src_path,out_path,paint,width):
    tex=Image.open(src_path).convert('RGB')
    height=round(width*tex.height/tex.width)
    old=np.array(tex.resize((width,height),Image.Resampling.LANCZOS),float)
    pos=model.array(primitive['attributes']['POSITION'])
    uv=model.array(primitive['attributes']['TEXCOORD_0'])*[width,height]
    idx=model.array(primitive['indices']).reshape(-1,3)
    coords=np.zeros((height,width,3));mask=np.zeros((height,width),bool)
    for face_idx in idx:
        s,t,q=uv[face_idx]
        x0,y0=np.maximum(np.floor(np.min([s,t,q],axis=0)).astype(int),0)
        x1,y1=np.minimum(np.ceil(np.max([s,t,q],axis=0)).astype(int)+1,[width,height])
        if x0>=x1 or y0>=y1:continue
        ay,ax=np.mgrid[y0:y1,x0:x1];ux=ax+.5-s[0];uy=ay+.5-s[1]
        a=t-s;b=q-s;det=a[0]*b[1]-a[1]*b[0]
        if abs(det)<1.e-9:continue
        wb=(ux*b[1]-uy*b[0])/det;wc=(a[0]*uy-a[1]*ux)/det;wa=1-wb-wc
        inside=(wa>=-.0001)&(wb>=-.0001)&(wc>=-.0001)
        local=pos[face_idx]
        out=wa[...,None]*local[0]+wb[...,None]*local[1]+wc[...,None]*local[2]
        coords[y0:y1,x0:x1][inside]=out[inside]
        mask[y0:y1,x0:x1]|=inside
    # Feather texels beyond UV seams to prevent mip bleeding.
    near,inds=distance_transform_edt(~mask,return_indices=True)
    coords=coords[tuple(inds)]
    use=near<6
    x,y,z=coords[use].T
    old[use]=paint(x,y,z,old[use])
    Image.fromarray(np.uint8(np.clip(old,0,255))).save(out_path)
