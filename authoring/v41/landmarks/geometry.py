"""Indexed, flat/faceted modelling tools. All dimensions are metres in local object space."""
import math
import struct
from collections import defaultdict
from pathlib import Path
import numpy as np

def v(x,y,z): return np.array([x,y,z],dtype=float)
UP=v(0,1,0)
def unit(x): return x/max(1.e-10,np.linalg.norm(x))
def rgb(value): return tuple(bytes.fromhex(value))
def ring_point(angle): return v(math.cos(angle),math.sin(angle),0)

class Builder:
    def __init__(self,work,code,pos,yaw=0.0,reach=0.0):
        self.work=Path(work); self.code=code; self.pos=list(pos); self.yaw=yaw; self.reach=reach
        self.surfaces=defaultdict(lambda: [[],[],{}])
        self.points=[]; self.clock=False; self.provenance={}; self.ground=[]
    def face(self,points,col,mat='enamel',normal=None,uv=None):
        points=np.asarray(points)
        n=unit(np.cross(points[1]-points[0],points[2]-points[0]))
        if np.sum(n*n)<.01:return
        indices=[]
        verts,tri,table=self.surfaces[mat]
        if normal is not None:n=normal
        for i,q in enumerate(points):
            u,w=(float(q[0])+float(q[2]),float(q[1])) if uv is None else uv[i]
            tint=col[i] if isinstance(col,list) else col
            data=struct.pack('<8f4B',*q,*n,u,w,*rgb(tint),255)
            idx=table.get(data)
            if idx is None:idx=len(verts);table[data]=idx;verts.append(data)
            indices.append(idx)
        self.points.extend(points)
        # Godot's front faces wind clockwise.
        for i in range(1,len(points)-1):tri.extend([indices[0],indices[i+1],indices[i]])
    def beam(self,a,b,r1,r2,col,mat='enamel',sides=8):
        a,b=np.asarray(a),np.asarray(b)
        if np.linalg.norm(b-a)<.0001:return
        axis=unit(b-a);u=unit(np.cross(axis,UP if abs(axis[1])<.92 else v(1,0,0)));w=unit(np.cross(axis,u))
        ns=[u*math.cos(i*math.tau/sides)+w*math.sin(i*math.tau/sides) for i in range(sides)]
        for i in range(sides):
            j=(i+1)%sides
            self.face([a+r1*ns[j],b+r2*ns[j],b+r2*ns[i],a+r1*ns[i]],col,mat)
        self.face([b+n*r2 for n in ns],col,mat)
        self.face([a+n*r1 for n in reversed(ns)],col,mat)
    def path(self,pts,r,col,mat='enamel',sides=7):
        for a,b in zip(pts,pts[1:]):self.beam(a,b,r,r,col,mat,sides)
    def blade(self,pts,col,mat='enamel',thick=.06):
        pts=np.asarray(pts);n=unit(np.cross(pts[1]-pts[0],pts[2]-pts[0]))
        if np.linalg.norm(n)<.01:return
        front=pts+n*thick*.5;back=pts-n*thick*.5
        self.face(front,col,mat);self.face(back[::-1],col,mat)
        for i in range(len(front)):
            j=(i+1)%len(front)
            self.face([back[i],back[j],front[j],front[i]],col,mat)
    def ring(self,c,axis,r,w,d,col,segments=80,mat='metal'):
        c=np.asarray(c);axis=unit(np.asarray(axis));u=unit(np.cross(UP if abs(axis[1])<.94 else v(0,0,1),axis));vertical=np.cross(axis,u)
        rim=[math.cos(a)*u+math.sin(a)*vertical for a in np.linspace(0,math.tau,segments+1)]
        for a,b in zip(rim,rim[1:]):
            for depth,lo,hi in [(d,r-w,r),(-d,r,r-w)]:
                self.face([c+axis*depth+a*lo,c+axis*depth+a*hi,c+axis*depth+b*hi,c+axis*depth+b*lo],col,mat)
            self.face([c+a*r-axis*d,c+b*r-axis*d,c+b*r+axis*d,c+a*r+axis*d],col,mat)
            self.face([c+b*(r-w)-axis*d,c+a*(r-w)-axis*d,c+a*(r-w)+axis*d,c+b*(r-w)+axis*d],col,mat)
    def write(self):
        surfaces=[]
        for mat,(vs,ix,_) in self.surfaces.items():
            name=self.code+'-'+mat+'.bin'
            (self.work/name).write_bytes(struct.pack('<II',len(vs),len(ix))+b''.join(vs)+np.asarray(ix,dtype='<u4').tobytes())
            surfaces.append([mat,name])
        a=np.array(self.points)
        return dict(id=self.code,pos=self.pos,yaw=self.yaw,surfaces=surfaces,reach=self.reach,clock=self.clock,
                    ground=self.ground,triangles=sum(len(s[1])//3 for s in self.surfaces.values()),bounds=[a.min(0).tolist(),a.max(0).tolist()],notes=self.provenance)
