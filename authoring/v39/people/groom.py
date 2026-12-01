"""Layered combed grooms for the native crowd head in its measured bone-local coordinates."""
import math,random,struct,sys
from pathlib import Path
import numpy as np
from math import sin,cos,pi
tmp=Path(sys.argv[1]);styles=['sidepart','crop','curtains']
for style,cut in enumerate(styles):
 rng=random.Random(613+style)
 P=[];C=[];F=[]
 # world space before moving to the hair attachment, Y up, negative Z is face
 def point(t,u,swell=0.):
  front=(cos(t)+1)*.5;side=abs(sin(t));phi=1.76+(1-front)*.70+.18*side
  if cut=='curtains':phi+=.13*side
  if cut=='crop':phi-=.12
  phi*=u
  return np.array([(.113+swell)*sin(phi)*sin(t),1.748+(.140+swell)*cos(phi),.005-(.124+swell)*sin(phi)*cos(t)])
 def loft(rows,cols,orient=False):
  off=len(P);n=len(rows);m=len(rows[0]);P.extend(np.array(rows).reshape(-1,3));C.extend(np.array(cols).reshape(-1,3))
  for a in range(n-1):
   for b in range(m):
    i=off+a*m+b;j=off+a*m+(b+1)%m;k=i+m;l=j+m
    F.extend([(i,j,k),(j,l,k)] if orient else [(i,k,j),(j,k,l)])
 tones=np.array([(.21,.152,.120),(.178,.156,.146),(.249,.192,.145)][style])
 rows=[];cols=[]
 for i in range(16):
  u=.001+(i/15)*.999
  rows.append([point(2*pi*j/56,u) for j in range(56)])
  cols.append([tones*(.87+.1*cos(j/56*5*pi))for j in range(56)])
 loft(rows,cols)
 # Each lock follows the skull first and then leaves it as a narrow tapered tip. The dark
 # underside and ridged cross-section give the sweep volume from the side as well as the front.
 for layer,num in [(0,33),(1,25),(2,14)]:
  for j in range(num):
   end=j/num*2*pi+rng.uniform(-.052,.052);face=(cos(end)+1)*.5
   start=[.49,.33,.10][layer]+rng.uniform(-.09,.07)
   finish=[1.05,.88,.68][layer]+rng.uniform(-.065,.055)
   if cut=='crop':finish-=.017
   turn=(.46 if style==0 else .27 if style==1 else -.26*np.sign(sin(end)))*(.6+.42*face)+rng.uniform(-.085,.085)
   width=([.024,.027,.024][layer])*(1.+.05*style)
   if cut=='curtains'and face>.8:finish-=.115*(1-abs(sin(end)))
   rows=[];cols=[];tint=rng.uniform(.92,1.26)
   for l in range(13):
    s=l/12;u=start+(finish-start)*s;t=end-turn*(1.-s)**1.22
    if style==0:t+=.065*sin(s*pi)
    c=point(t,u,.003+(layer+1)*.0019+.004*sin(s*pi))
    radial=c-np.array([0,1.748,.005]);radial/=np.linalg.norm(radial)
    sideways=point(t+.025,u)-point(t-.025,u);sideways/=max(np.linalg.norm(sideways),1e-6)
    w=width*(.20+.80*sin(s*pi*.89+.11)**.5)*(1.-s**3.3)+.0004
    thick=.0027*(.2+sin(pi*s)**.6)
    rows.append([c+sideways*(w*cos(q))+radial*(thick*sin(q)) for q in np.arange(8)*2*pi/8])
    cols.append([tones*tint*(.8+.19*max(0,sin(q))+.07*sin(s*pi))for q in np.arange(8)*2*pi/8])
   loft(rows,cols)
 p=np.asarray(P);tri=np.array(F);n=np.zeros_like(p);centre=np.array([0,1.748,.005]);norms=np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]]);invert=(norms*(p[tri].mean(1)-centre)).sum(1)<0
 # Quad strips have a single outward direction on each exposed side. Lighting uses the
 # shell normal on narrow overlapping regions to remove unstable black seam pixels.
 tri[invert]=tri[invert][:,::-1];norms[invert]*=-1
 for k in range(3):np.add.at(n,tri[:,k],norms)
 n/=np.linalg.norm(n,axis=1,keepdims=True).clip(1.e-9)
 rad=p-centre;rad/=np.linalg.norm(rad,axis=1,keepdims=True).clip(1.e-9);n=.44*n+.56*rad;n/=np.linalg.norm(n,axis=1,keepdims=True).clip(1.e-9)
 p-=np.array([0,1.81,0]);rgba=np.column_stack([np.asarray(C),np.ones(len(p))])
 with (tmp/('groom-'+cut+'.meshdata')).open('wb')as f:
  for arr in [p.astype('<f4'),n.astype('<f4'),rgba.astype('<f4'),tri[:,::-1].copy().astype('<i4')]:f.write(struct.pack('<I',arr.nbytes));f.write(arr.tobytes())
