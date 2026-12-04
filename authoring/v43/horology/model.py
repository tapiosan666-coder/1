"""Fabrication model of the four-faced time lantern and its three-span gallery. Metres, Y up."""
import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "authoring/v41/landmarks"))
from geometry import Builder, UP, unit, v

BRONZE, TRIM, BLUE, STONE, LENS = "B47D53", "DDB878", "276365", "C4B59F", "FFDFAC"
TAU = math.tau
CLOCK = v(0, 8.15, 0)


def sweep(b, points, profile, axis, color, mat):
    """Mill a constant bevelled section along a curved centreline."""
    points = np.array(points)
    axis = unit(np.array(axis))
    rings = []
    for i, p in enumerate(points):
        along = unit(points[min(i+1, len(points)-1)] - points[max(0, i-1)])
        width = unit(np.cross(axis, along))
        deep = unit(np.cross(along, width))
        rings.append([p + x*width + y*deep for x, y in profile])
    for i, (a, c) in enumerate(zip(rings, rings[1:])):
        for j in range(len(profile)):
            k = (j+1) % len(profile)
            quad = [a[j], a[k], c[k], c[j]]
            outward = np.mean(quad, axis=0) - (points[i] + points[i+1])*.5
            if np.dot(np.cross(quad[1]-quad[0], quad[2]-quad[0]), outward) < 0:
                quad.reverse()
            b.face(quad, color, mat)
    for ring, end in [(rings[0], points[0]-points[1]), (rings[-1], points[-1]-points[-2])]:
        if np.dot(np.cross(ring[1]-ring[0], ring[2]-ring[0]), end) < 0: ring=list(reversed(ring))
        b.face(ring, color, mat)


def section(width, depth, bevel):
    a, z = width/2, depth/2
    return [(-a+bevel,-z),(a-bevel,-z),(a,-z+bevel),(a,z-bevel),
            (a-bevel,z),(-a+bevel,z),(-a,z-bevel),(-a,-z+bevel)]


def gallery(b):
    # All fascia is returned to the void side of the surveyed slab perimeter.
    for floor in [5.525, 11.05]:
        ring = [v(-12,floor,-9.51), v(12,floor,-9.51), v(12,floor,9.49), v(-12,floor,9.49)]
        for a, c in zip(ring, ring[1:]+ring[:1]):
            u=unit(c-a); inside=np.cross(u,UP); sides=np.linalg.norm(c-a)
            if np.dot(inside, -(a+c)*.5)<0:inside=-inside
            for altitude,offset,w,h,color,mat in [
                (-.31,.079,.15,.37,BLUE,"glaze"),(-.54,.12,.065,.07,TRIM,"metal"),
                (-.15,.13,.075,.048,LENS,"opal"),(-.10,.068,.13,.08,STONE,"stone")]:
                pa=a+UP*altitude+inside*offset;pc=c+UP*altitude+inside*offset
                sweep(b,[pa,pc],section(h,w,.014),inside,color,mat)
            # Fluted sections, jointed at the physical slab's corners.
            bays=round(sides/.69)
            for j in range(bays):
                p=a+(c-a)*((j+.5)/bays)+inside*.167-UP*.315
                sweep(b,[p-u*.16-UP*.083,p+u*.16+UP*.083],section(.041,.036,.006),inside,TRIM,"metal")
    # Three tied arches; below the open sky, springing from the built gallery lip.
    for z, rise in [(-8.52,2.2),(0,3.05),(8.50,2.2)]:
        def span(x,level):
            return v(x,11.08+(1-(x/12.12)**2)*rise+level,z)
        line=np.linspace(-12.12,12.12,37)
        top=[span(x,0) for x in line]; lower=[span(x,-.19-.55*(1-(x/12.12)**2)) for x in line]
        sweep(b,top,section(.25,.34,.042),v(0,0,1),BRONZE,"metal")
        sweep(b,lower,section(.15,.20,.03),v(0,0,1),"447779","glaze")
        for j in range(0,len(line)-1,3):
            # Branching webs carry the ridge girder down to its lower chord.
            t=top[j+1];b.beam(lower[j],t,.038,.055,TRIM,"metal")
            b.beam(t,lower[j+3],.055,.038,TRIM,"metal")
        for sign in [-1,1]:
            a=v(sign*12.07,10.81,z);c=v(sign*12.07,11.28,z)
            sweep(b,[a,c],section(.49,.58,.055),v(0,0,1),STONE,"stone")
            for dx in [-.15,.15]:
                b.beam(c+v(dx,-.03,-.19),c+v(dx,.045,-.19),.042,.036,BRONZE,"metal")
    for x in [-7.0,0,7.0]:
        ends=[v(x,11.08+(1-(x/12.12)**2)*r,z) for z,r in [(-8.52,2.2),(0,3.05),(8.50,2.2)]]
        sweep(b,ends,section(.14,.17,.025),v(1,0,0),BRONZE,"metal")


def octagon(radius,cut,y):
    return [v(x,y,z) for x,z in [(-radius+cut,radius),(radius-cut,radius),(radius,radius-cut),
      (radius,-radius+cut),(radius-cut,-radius),(-radius+cut,-radius),(-radius,-radius+cut),(-radius,radius-cut)]]


def shell(b, levels, colors, mat):
    for n,(low,high) in enumerate(zip(levels,levels[1:])):
        a=octagon(*low);c=octagon(*high)
        for j in range(8):
            k=(j+1)%8
            q=[a[j],a[k],c[k],c[j]]
            mid=np.mean(q,axis=0);out=mid.copy();out[1]=0
            if np.dot(np.cross(q[1]-q[0],q[2]-q[0]),out)<0:q.reverse()
            b.face(q,colors[n%len(colors)],mat)


def timepiece(b):
    # Visible from both cross streets as well as the galleries. Its lower diffuser
    # illuminates the mechanical finial when viewed from directly underneath.
    shell(b,[(.037,.012,4.94),(.26,.08,5.20),(.43,.13,5.28),(.43,.13,5.38),
             (1.96,.42,5.70),(2.39,.48,5.88),(2.36,.45,6.00)],
             [TRIM,BRONZE,"867254",LENS,BLUE,TRIM],"metal")
    shell(b,[(.1,.04,5.48),(1.98,.43,5.72),(2.03,.43,5.78)],[LENS],"opal")
    shell(b,[(2.32,.52,5.98),(2.32,.52,10.25)],["36585A"],"glaze")
    shell(b,[(2.32,.52,10.25),(2.46,.54,10.31),(2.47,.55,10.43),(2.33,.50,10.49),
             (1.96,.44,10.53),(.68,.18,10.93),(.26,.08,10.99)],
             [BRONZE,TRIM,BLUE,TRIM,"267373",BRONZE],"metal")
    for axis in [v(0,0,1),v(1,0,0),v(0,0,-1),v(-1,0,0)]:
        right=np.cross(UP,axis)
        c=CLOCK+axis*2.34
        for r,w,dep,color,mat in [(2.155,.14,.115,BRONZE,"metal"),(2.025,.051,.125,TRIM,"metal"),
                (1.978,.036,.111,LENS,"opal")]:
            b.ring(c,axis,r,w,dep,color,88,mat)
        # Printed vitreous enamel dial receives light and casts a normal shadow.
        for j in range(96):
            a=j*TAU/96;t=(j+1)*TAU/96
            pairs=[(0.,0.),(math.cos(a),math.sin(a)),(math.cos(t),math.sin(t))]
            q=[c+axis*.072+1.955*(u*right+w*UP) for u,w in pairs]
            b.face(q,"FFFFFF","dial",axis,[(.5+.5*u,.5-.5*w) for u,w in pairs])
        for s in [-1,1]:
            for k in range(4):
                # Stepped rolled bronze meeting corners, each with a capped glass flute.
                t=k*.044;bot=c+right*s*(2.025-t)+UP*(-1.97+.4*t)+axis*(-.16-t)
                b.beam(bot,bot+UP*(3.92-.7*t),.065,.052,[BRONZE,BLUE,LENS,TRIM][k],
                       ["metal","glaze","opal","metal"][k],10)
        for sign in [-1,1]:
            pt=c+right*(.70*sign)+UP*2.48
            apex=v(pt[0]*1.22,13.72,pt[2]*1.22)
            b.beam(pt,apex,.039,.046,TRIM,"metal",9)
            # Actual ties connect each suspension point to the crown's central structural arch.
            arch=v(apex[0],11.08+(1-(apex[0]/12.12)**2)*3.05,0)
            b.beam(apex,arch,.065,.081,BRONZE,"metal",10)


def paintings(stage):
    size=1024
    y,x=np.mgrid[:size,:size]
    u=(x-size/2)/(size/2);vv=(size/2-y)/(size/2)
    r=np.sqrt(u*u+vv*vv);a=np.arctan2(vv,u)
    rng=np.random.default_rng(4301)
    wav=.3*np.sin(a*92+np.sin(r*48)*2.4)+.12*np.sin(a*165-r*29)
    under=np.exp(-r**3*3)+.12*vv+.05*wav+rng.normal(0,.012,r.shape)
    color=np.stack([37+under*20,76+under*39,77+under*41],axis=-1)
    im=Image.fromarray(np.uint8(np.clip(color,0,255))); d=ImageDraw.Draw(im)
    def pt(r,angle):return(size*.5+r*math.sin(angle),size*.5-r*math.cos(angle))
    for circle,col,wd in [(479,'#dbbf8a',3),(462,'#9c996f',2),(416,'#f0d9a4',4),(313,'#9baba0',2),(305,'#d1b993',2),(191,'#87aaa3',2)]:
        d.ellipse((512-circle,512-circle,512+circle,512+circle),outline=col,width=wd)
    serif=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf',60)
    title=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',21)
    for k in range(60):
        angle=k*TAU/60
        d.line([pt(451,angle),pt(423 if k%5 else 415,angle)],fill='#f4e2b8',width=4 if k%5 else 10)
    for j in range(12):
        d.text(pt(364,j*TAU/12),str(j or 12),font=serif,fill='#fff2ce',anchor='mm')
    for k in range(40):
        p=[]
        for j in range(65):
            t=j/64*TAU
            angle=t+.105*math.sin(4*t+k*TAU/40)
            p.append(pt(139+37*math.cos(4*t+k*TAU/40),angle))
        d.line(p,fill='#729590',width=1)
    d.text((512,276),'T O K I',font=title,fill='#e4cb93',anchor='mm')
    d.text((512,749),'HOROLOGY  HALL',font=title,fill='#e4cb93',anchor='mm')
    im.save(stage/'dial.png')
    grain=np.random.default_rng(5831).normal(size=(256,256))
    grain=ndimage.gaussian_filter(grain,(.58,3.),mode='wrap')
    dy,dx=np.gradient(grain)
    normal=np.uint8(np.clip(np.stack((127.5-30*dx,127.5+30*dy,np.full_like(dx,254)),axis=-1),0,255))
    Image.fromarray(normal).save(stage/'brushed.png')


if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('stage',type=Path);args=parser.parse_args()
    args.stage.mkdir(exist_ok=True,parents=True)
    b=Builder(args.stage,'B_hours_clock',[0,0,5.51],reach=42)
    gallery(b);timepiece(b);paintings(args.stage)
    pieces={"case":b.write()}
    pend=Builder(args.stage,"bob",[0,0,0])
    for x in [-.20,.20]:
        pend.beam(v(x,0,0),v(x*.40,-1.06,0),.021,.026,TRIM,"metal",9)
    for axis in [v(0,0,1),v(1,0,0)]:
        pend.ring(v(0,-1.26,0),axis,.34,.075,.031,TRIM,49)
    pend.beam(v(0,-1.52,0),v(0,-1.18,0),.043,.19,BLUE,"glaze",32)
    pend.beam(v(0,-1.18,0),v(0,-.98,0),.19,.035,TRIM,"metal",32)
    pieces["bob"]=pend.write()
    for name,length,width in [("Hour",1.19,.125),("Minute",1.71,.086)]:
        hand=Builder(args.stage,name,[0,0,0])
        for contour,col in [(1.0,TRIM),(.56,"162F3E")]:
            side=width*contour;z=.011 if contour==1 else .038
            hand.blade([v(0,length*contour**.09,z),v(-side,length*.55,z),v(-side*.58,.21,z),
                        v(-side*.64,-.21,z),v(side*.64,-.21,z),v(side*.58,.21,z),v(side,length*.55,z)],
                        col,"metal",.025)
        hand.beam(v(0,0,-.02),v(0,0,.052),width*.94,width*.82,TRIM,"metal",24)
        pieces[name]=hand.write()
    (args.stage/'geometry.json').write_text(json.dumps(pieces))
    print(pieces['case']['triangles'],pieces['case']['bounds'])
