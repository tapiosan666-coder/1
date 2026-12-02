"""Create indexed, normal-bearing surfaces in fixture space with clockwise Godot triangles."""
import math
import numpy as np
from collections import defaultdict

def unit(v):return v/max(1e-12,np.linalg.norm(v))
def V(v):return np.array(v,dtype=float)
def rgb(c):
    if not isinstance(c,str):return c
    return [int(c[i:i+2],16) for i in (0,2,4)]
class Mesh:
    def __init__(self):
        self.surfaces={};self.collision=[]
    def facet(self,pts,colour,finish="paint",normals=None,uvs=None):
        p=np.array(pts,dtype=float); geom=np.cross(p[1]-p[0],p[2]-p[0])
        if np.linalg.norm(geom)<1.e-9:return
        ns=np.array(normals if normals is not None else [unit(geom)]*len(p));us=uvs if uvs is not None else [(0,0)]*len(p)
        data=self.surfaces.setdefault(finish,([ ],[ ],{},))
        verts,indices,seen=data; local=[];c=rgb(colour)
        for v,n,u in zip(p,ns,us):
            key=tuple(round(float(o),4) for o in list(v)+list(n)+list(u))+tuple(c)
            if key not in seen:
                seen[key]=len(verts);verts.append(key)
            local.append(seen[key])
        reverse=np.dot(geom,ns[0])>=0
        for j in range(1,len(local)-1):indices.extend([local[0],local[j+1],local[j]] if reverse else [local[0],local[j],local[j+1]])
    def box(self,c,size,colour,finish="paint",a=0):
        c=V(c);s=V(size)*.5;co,si=math.cos(a),math.sin(a);M=np.array([[co,0,si],[0,1,0],[-si,0,co]])
        for axis in range(3):
            for side in (-1,1):
                n=np.eye(3)[axis]*side;u=np.eye(3)[(axis+1)%3];v=np.eye(3)[(axis+2)%3]
                self.facet([c+M@((n+u*i+v*j)*s) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],colour,finish,[M@n]*4)
    def lathe(self,c,rings,colour,finish="glaze",N=36):
        """Cross section runs from the foot to outer lip, then returns down inside open vessels."""
        c=V(c)
        for i in range(len(rings)-1):
            r,y=rings[i];rr,yy=rings[i+1];d=V([yy-y,r-rr])
            if np.linalg.norm(d)<1e-7:continue
            d=unit(d)
            for k in range(N):
                a=math.tau*k/N;b=math.tau*(k+1)/N
                def vert(a,rr,hh):return c+V([math.cos(a)*rr,hh,math.sin(a)*rr])
                def norm(a):return V([math.cos(a)*d[0],d[1],math.sin(a)*d[0]])
                self.facet([vert(a,r,y),vert(b,r,y),vert(b,rr,yy),vert(a,rr,yy)],colour,finish,[norm(a),norm(b),norm(b),norm(a)])
    def pipe(self,points,r,colour,finish="metal",N=10):
        ps=np.array(points,dtype=float);rings=[]
        for i,p in enumerate(ps):
            t=unit(ps[min(len(ps)-1,i+1)]-ps[max(0,i-1)])
            base=V([1,0,0]) if abs(t[0])<.8 else V([0,0,1])
            u=unit(np.cross(t,base));v=unit(np.cross(t,u))
            ring=[]
            for j in range(N):
                n=u*math.cos(j*math.tau/N)+v*math.sin(j*math.tau/N);ring.append((p+r*n,n))
            rings.append(ring)
        for u,v in zip(rings,rings[1:]):
            for j in range(N):
                k=(j+1)%N;qs=[u[j],v[j],v[k],u[k]];self.facet([q[0] for q in qs],colour,finish,[q[1] for q in qs])
    def bar(self,a,b,r,c,finish="metal",N=10):self.pipe([a,b],r,c,finish,N)
    def ring(self,x,y,z,r,thick,c,finish="metal",N=52):
        self.pipe([(x+r*math.cos(j*math.tau/N),y+r*math.sin(j*math.tau/N),z) for j in range(N+1)],thick,c,finish,8)
    def gear(self,x,y,z,r,thick,teeth,c,phase=0):
        points=[(x+r*rad*math.cos((i+a)*math.tau/teeth+phase),y+r*rad*math.sin((i+a)*math.tau/teeth+phase)) for i in range(teeth) for a,rad in [(-.5,.87),(-.28,.87),(-.20,1),(.16,1),(.27,.87)]]
        inn=[]
        for px,py in points:
            d=unit(V([px-x,py-y]));inn.append((x+r*.73*d[0],y+r*.73*d[1]))
        for j,p in enumerate(points):
            k=(j+1)%len(points);q=points[k];a=inn[j];b=inn[k]
            for s,normal in [(z,[0,0,-1]),(z+thick,[0,0,1])]:
                self.facet([(*p,s),(*q,s),(*b,s),(*a,s)],c,"metal",[normal]*4)
            d=unit(V([q[1]-p[1],p[0]-q[0],0]));self.facet([(*p,z),(*q,z),(*q,z+thick),(*p,z+thick)],c,"metal",[d]*4)
        for i in range(5):
            a=phase+i*math.tau/5;self.bar((x,y,z+thick/2),(x+r*.78*math.cos(a),y+r*.78*math.sin(a),z+thick/2),max(.012,r*.035),c)
        self.bar((x,y,z-.04),(x,y,z+thick+.052),max(.021,r*.088),c)
    def print(self,x,y,z,w,h,tile,back=False):
        s=.002;u=(tile%4)/4;v=(tile//4)/2
        coords=[(u+s,v+.5-s),(u+.25-s,v+.5-s),(u+.25-s,v+s),(u+s,v+s)]
        pts=[(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)]
        if back:pts.reverse();coords=[(u+.25-s,v+s),(u+s,v+s),(u+s,v+.5-s),(u+.25-s,v+.5-s)]
        self.facet(pts,"ffffff","print",[[0,0,-1 if back else 1]]*4,coords)
    def collider(self,c,size):self.collision.append([c,size])
