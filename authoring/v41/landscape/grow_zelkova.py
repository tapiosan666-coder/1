"""Grow a single asymmetrical Japanese zelkova and its three matching impostors.

Dimensions are normalized to the original nursery tree. The real planted trees
retain their positions, scales, and the existing spatial batching.
"""
from pathlib import Path
import argparse
import math
import os
import subprocess
import tempfile

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
rng = np.random.default_rng(2381)
vertices, normals, pigments, movement, triangles = [], [], [], [], []
UP = np.array([0.,1.,0.])
TAU = 2*math.pi


def unit(v):
    return v/max(1e-9,np.linalg.norm(v))


def ink(hexcode):
    channels=np.array([int(hexcode[i:i+2],16) for i in (0,2,4)])/255.
    return np.where(channels<.04045,channels/12.92,((channels+.055)/1.055)**2.4)


def vertex(point,normal,pigment,flex):
    vertices.append(point);normals.append(unit(normal));pigments.append(np.clip(pigment,0,1))
    movement.append((flex,0.))
    return len(vertices)-1


def branch(curve,radii,sections):
    bark=ink('8a7864')
    rings=[]
    for i,(p,r) in enumerate(zip(curve,radii)):
        tangent=unit(curve[min(i+1,len(curve)-1)]-curve[max(i-1,0)])
        right=unit(np.cross(tangent,[.12,0.,1.]))
        forward=unit(np.cross(tangent,right))
        ring=[]
        for j in range(sections):
            a=TAU*j/sections
            n=math.cos(a)*right+math.sin(a)*forward
            ridge=1.+(.105 if i==0 else .05)*math.cos(a*3.2+.3*i)
            tone=.84+.12*math.sin(a*3.+i*.6)+.09*math.sin(a-.4)
            ring.append(vertex(p+n*r*ridge,n,bark*tone,.005 if i==len(curve)-1 else 0.))
        rings.append(ring)
        if i:
            for j in range(sections):
                k=(j+1)%sections
                triangles.extend([(rings[i-1][j],ring[j],ring[k]),(rings[i-1][j],ring[k],rings[i-1][k])])


def leaf_spray(p,side,leaf_tone):
    # Folded, pointed leaves pick out the crown edge without a rectangular alpha card.
    for i in range(3):
        a=side+(i-1)*.91+rng.uniform(-.22,.22)
        across=np.array([math.cos(a),0.,math.sin(a)])
        edge=np.array([-across[2],0.,across[0]])
        length=rng.uniform(.014,.026)
        root=p+across*.003
        mid=root+across*length*.58+UP*.0017
        end=root+across*length-UP*rng.uniform(.001,.008)
        col=leaf_tone*rng.uniform(.91,1.14)
        n=unit(UP+across*.25)
        # midrib produces different bands of light on the two sides
        ids=[vertex(v,n+dn,col*k,1.) for v,dn,k in [
             (root,0, .86),(mid+edge*length*.24,edge*.4, .99),
             (mid+UP*.0025,0,.98),(mid-edge*length*.24,-edge*.4,.87),
             (end,0,1.02)]]
        a,b,c,d,e=ids
        triangles.extend([(a,b,c),(c,b,e),(a,c,d),(d,c,e)])


def tuft(center,size,orientation,tone):
    # Scalloped crown shoulders over flatter, shadowed undersides. Vary the
    # azimuth of each lobe; separate lower boughs leave windows into the crown.
    rings=[]
    segments=11
    phase=rng.uniform(0,TAU)
    variation=rng.uniform(.86,1.13,segments)
    for j,(height,radius) in enumerate([(-.77,.07),(-.59,.67),(-.17,1.),(.24,.94),(.61,.73),(.87,.36),(.96,.03)]):
        ring=[]
        for i in range(segments):
            a=TAU*i/segments+orientation
            rr=radius*variation[i]*(1.+.067*math.sin(a*4.2+phase+j*.48))
            col=tone*(.75+.25*(height+.7)/1.6+rng.uniform(-.065,.065))
            x,z=rr*math.cos(a),rr*math.sin(a)
            p=center+np.array([x*size[0],height*size[1]+math.sin(a*3+phase)*size[1]*.07,z*size[2]])
            n=unit(np.array([x*.68,height*1.15+.28,z*.68]))
            ring.append(vertex(p,n,col,.65))
            if j in (2,3,4) and rng.random()<.72:
                leaf_spray(p,a,tone*(1.05 if j>=3 else .8))
        rings.append(ring)
        if j:
            old=rings[-2]
            for i in range(segments):
                k=(i+1)%segments
                triangles.extend([(old[i],ring[k],ring[i]),(old[i],old[k],ring[k])])


def grow():
    foot=np.array([.004,.003,-.008])
    curve=np.array([foot,[.002,.08,-.008],[-.005,.175,-.003],[-.016,.277,.005],
                    [-.026,.372,.014],[-.034,.458,.012],[.004,.605,-.02],[.027,.75,-.026]])
    branch(curve,[.032,.022,.0165,.014,.0125,.009,.005,.001],12)
    # Deliberately unequal structural forks, including a low spreading arm.
    palette=[ink(c) for c in ['527d52','608850','688f54','729653','5d895e','76994c']]
    for i in range(14):
        theta=(i*2.399963+.44)%TAU
        tier=i%4
        height=[.51,.64,.75,.84][tier]+rng.uniform(-.033,.045)
        span=[.27,.28,.235,.125][tier]*rng.uniform(.80,1.13)
        run=np.array([math.cos(theta)*.91,0.,math.sin(theta)*1.24])
        perp=np.array([-math.sin(theta),0.,math.cos(theta)])
        start=curve[3+(i%3)]
        p=start+run*span+UP*(height-start[1])
        bend=start+(p-start)*.43+run*.022+perp*rng.uniform(-.033,.033)-UP*.045
        wrist=start+(p-start)*.75-perp*.022-UP*.007
        branch(np.array([start,bend,wrist,p]),[.0125*(1.-tier*.12),.0095,.0054,.0018],8)
        for j in range(4):
            off=(j-1.5)*.035
            end=p+off*perp+run*rng.uniform(-.040,.041)+UP*rng.uniform(-.023,.043)
            branch(np.array([wrist,(wrist+end)*.5+UP*.012+perp*off*.23,end]),[.0045,.0028,.001],5)
            scale=rng.uniform(.065,.097)
            color=palette[(i+j//2)%len(palette)]*(1.+tier*.045)
            tuft(end, np.array([scale*1.22,scale*.74,scale*1.24]),theta+off,color)
    for i in range(5):
        theta=TAU*i/5
        end=np.array([.033+math.cos(theta)*.05,.916+(.018 if i==2 else .0),-.022+math.sin(theta)*.055])
        branch(np.array([curve[-2],curve[-1],end]),[.0055,.004,.001],5)
        tuft(end,[.075,.070,.084],theta,palette[(i+2)%len(palette)]*1.20)


def write_impostors(v,n,c,t):
    tile=640
    atlas=Image.new('RGBA',(tile*3,tile))
    sun=unit(np.array([-.38,.76,.54]))
    for side in range(3):
        ang=2.16*side
        right=np.array([math.cos(ang),0.,-math.sin(ang)])
        forward=np.cross(right,UP)
        xy=np.stack([(v@right/1.067+.5)*tile,(1.-(v[:,1]+.06)/1.12)*tile],axis=1)
        shade=np.clip(.67+.68*np.maximum(0,n@sun),0,1.5)[:,None]
        srgb=np.clip(1.055*(c*shade)**(1/2.4)-.055,0,1)
        face_col=np.array((srgb[t].mean(axis=1)*255),dtype=np.uint8)
        depth=(v@forward)[t].mean(axis=1)
        panel=Image.new('RGBA',(tile,tile))
        pen=ImageDraw.Draw(panel)
        for k in np.argsort(depth):
            pen.polygon([tuple(p) for p in xy[t[k]]],fill=tuple(face_col[k])+(255,))
        atlas.paste(panel,(side*tile,0))
    path=ROOT/'assets/v38/surfaces/canopy-atlas.png'
    atlas.resize((1536,512),Image.Resampling.LANCZOS).save(path,optimize=True)


if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('--godot',default='godot')
    options=args.parse_args()
    grow()
    v,n,c,uv,t=map(np.array,(vertices,normals,pigments,movement,triangles))
    # Preserve the available crown envelope in both axes, including rims.
    factors=np.array([.63,.985,.926])/(v.max(axis=0)-v.min(axis=0))
    v*=factors
    v[:,1]+=.005-v[:,1].min()
    n/=factors
    n/=np.linalg.norm(n,axis=1)[:,None]
    with tempfile.NamedTemporaryFile(suffix='.meshbin') as tmp:
        np.asarray([len(v),3*len(t)],'<i4').tofile(tmp)
        for a in [v,n,c,uv]:np.asarray(a,'<f4').tofile(tmp)
        np.asarray(t,'<i4').tofile(tmp)
        tmp.flush()
        subprocess.run([options.godot,'--headless','--path',str(ROOT),'--script',str(Path(__file__).with_name('bake_canopy.gd')),'--',tmp.name],check=True)
    write_impostors(v,n,c,t)
    print(len(v),'vertices,',len(t),'triangles',flush=True)
