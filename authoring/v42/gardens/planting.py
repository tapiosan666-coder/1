"""Original meshes for the seasonal drifts in the east rain court. Local metres."""
import math
import random

import numpy as np

from geometry import Builder, UP, unit, v


def leaf(b, start, tip, wide, colour, spine='92A46C'):
    axis = tip - start
    across = unit(axis.copy() * v(1, 0, 1))
    side = unit(v(-across[2], .12, across[0])) * wide
    mid = start + axis * .47 + UP * wide * .52
    b.face([start, mid-side, mid+UP*.023], colour)
    b.face([mid-side, tip, mid+UP*.023], colour)
    b.face([start, mid+UP*.023, mid+side], spine)
    b.face([mid+UP*.023, tip, mid+side], spine)


def grasses(b, rng, rush):
    count = 23 if rush else 16
    for i in range(count):
        a = i*2.39996+rng.uniform(-.18,.18)
        vec = v(math.cos(a),0,math.sin(a))
        side = v(-vec[2],0,vec[0])*(.026 if rush else .046)*rng.uniform(.65,1.2)
        h = rng.uniform(.42,1.0) * (.92 if rush else .72)
        radius = rng.uniform(.27,.55)
        base = vec*rng.uniform(.03,.15)
        middle = base+vec*radius*.40+UP*h*.82
        cap = base+vec*radius+UP*h
        b.face([base-side*.25,base+side*.25,middle+side,middle-side],rng.choice(['65815A','60794A','758957']))
        b.face([middle-side,middle+side,cap],rng.choice(['A2A459','B7A963','8F9E66']))
        if i%5==0:
            b.beam(middle,cap+UP*.13,.009,.006,'8E8450',sides=5)
            b.beam(cap+UP*.07,cap+vec*.07+UP*.30,.022,.009,'BBAC81',sides=5)


def flowers(b, rng, mode):
    for i in range(16):
        a=i*2.39996
        vec=v(math.cos(a),0,math.sin(a))
        leaf(b, vec*.04+UP*.03, vec*rng.uniform(.23,.46)+UP*rng.uniform(.19,.43),rng.uniform(.035,.085),'48694E','81926A')
    for i in range(5):
        a=i*2.39996
        stem=v(math.cos(a)*rng.uniform(.08,.27),rng.uniform(.44,.76),math.sin(a)*rng.uniform(.08,.25))
        b.beam(stem*v(.14,0,.14),stem,.009,.005,'658253',sides=5)
        if mode=='sage':
            for j in range(7):
                origin=stem + UP * j * .037
                for k in range(3):
                    t=k*math.tau/3+i+j*.56
                    vec=v(math.cos(t),.35,math.sin(t))
                    f=origin+vec*(.073-j*.006)
                    side=v(-vec[2],0,vec[0])*.025
                    b.face([origin,f-side,f+UP*.035,f+side],rng.choice(['786297','9581B8','B0A7CB']))
        else:
            for j in range(11):
                t=j*math.tau/11+i; vec=v(math.cos(t),0,math.sin(t));side=v(-vec[2],0,vec[0])*.025
                mid=stem+vec*.069;end=stem+vec*rng.uniform(.105,.13)-UP*.014
                b.face([stem,mid+side,end,mid-side],rng.choice(['D5A735','E6BE53','F1CF64']),normal=UP)
            b.beam(stem-UP*.005,stem+UP*.038,.035,.018,'84653B',sides=7)


def hydrangea(b,rng):
    for i in range(8):
        a=i*2.39996;axis=v(math.cos(a),0,math.sin(a));t=axis*rng.uniform(.08,.40)+UP*rng.uniform(.38,.7)
        b.beam(v(0,0,0),t,.016,.012,'746446',sides=5)
        for j in range(5):
            k=a+j*1.5;d=v(math.cos(k),0,math.sin(k));s=t*(.28+.09*j)
            leaf(b,s,s+d*rng.uniform(.18,.32)+UP*.077,.094,'476F5B','749267')
        for j in range(17):
            q=j*2.39996;rr=.115*math.sqrt(j/17.);h=.095*(1-j/17.)
            start=t+v(math.cos(q)*rr,h,math.sin(q)*rr)
            for k in range(4):
                t2=q+k*math.pi/2;vec=v(math.cos(t2),0,math.sin(t2));side=v(-vec[2],0,vec[0])*.021
                b.face([start,start+vec*.026+side,start+vec*.051+UP*.01,start+vec*.026-side],rng.choice(['A8ACC3','B8C2CB','98AAA8','C1CFBC']),normal=UP)


def tree(b,rng):
    colours=['71936A','809B69','9DAB74','5A805E','829A61']
    for i in range(4):
        angle=i*1.59+.35
        axis=v(math.cos(angle),0,math.sin(angle))
        root=axis*.10
        fork=axis*.34+UP*rng.uniform(1.1,1.6)
        top=axis*rng.uniform(.58,.80)+UP*rng.uniform(2.55,3.50)
        b.beam(root,fork,.077,.062,'80745D',sides=8);b.beam(fork,top,.062,.025,'A28A6B',sides=8)
        for j in range(5):
            q=angle+j*1.25;d=v(math.cos(q),0,math.sin(q));s=fork+(top-fork)*(.19+.145*j)
            end=s+d*rng.uniform(.47,.85)+UP*rng.uniform(.22,.60)
            b.beam(s,end,.036,.012,'9D8469',sides=6)
            for n in range(9):
                az=n*2.39996+rng.uniform(-.3,.3);c=end+v(math.cos(az)*.39,rng.uniform(-.1,.18),math.sin(az)*.39)
                nor=unit(v(math.cos(az),rng.uniform(.35,.94),math.sin(az)))
                u=unit(v(-nor[2],0,nor[0]))*rng.uniform(.51,.67)
                w=unit(np.cross(nor,u))*.47
                b.face([c-u-w,c+u-w,c+u+w,c-u+w],rng.choice(colours),'foliage',nor,[(0,1),(1,1),(1,0),(0,0)])


def produce(stage):
    result=[]
    for i,name in enumerate(('sedge','rush','sage','coneflower','hydrangea','serviceberry')):
        b=Builder(stage,name,[0,0,0]);rng=random.Random(481+i)
        if i in (0,1):grasses(b,rng,i==1)
        elif i in (2,3):flowers(b,rng,name)
        elif i==4:hydrangea(b,rng)
        else:tree(b,rng)
        result.append(b.write())
    for i,name in enumerate(('sedge','rush','sage','coneflower','hydrangea','serviceberry')):
        rng=random.Random(481+i); b=Builder(stage,name+'_distance',[0,0,0])
        if name=='serviceberry':
            for j in range(6):
                q=j*2.39996; end=v(math.cos(q)*.88,2.2+.88*(j%3)/2,math.sin(q)*.88)
                b.beam(v(0,0,0),end,.093,.018,'83755F',sides=5)
                for k in range(7):
                    t=k*2.39996; nor=unit(v(math.cos(t),.4,math.sin(t)))
                    u=unit(np.cross(UP,nor))*1.00; w=unit(np.cross(nor,u))*.65
                    c=end + v(math.cos(t)*.64,.13+math.sin(t)*.1,math.sin(t)*.64)
                    b.face([c-u-w,c+u-w,c+u+w,c-u+w],['75916B','8CA26D','678962'][k%3],'foliage',nor,[(0,1),(1,1),(1,0),(0,0)])
        else:
            # The mass and plant tips retain each species' silhouette after thin leaflets merge.
            for j in range(7):
                t=j*2.39996; vec=v(math.cos(t),0,math.sin(t))
                h=[.63,.9,.73,.63,.63][i]*rng.uniform(.72,1.16)
                top=vec*rng.uniform(.19,.39)+UP*h
                leaf(b,vec*.02,top, [.08,.05,.09,.09,.135][i], '597959','86956B')
                if name in ('sage','coneflower','hydrangea') and j%2==0:
                    tone={'sage':'B1A0C6','coneflower':'E8C55F','hydrangea':'B6C5CD'}[name]
                    mid=top+UP*.075;r=.08 if name!='hydrangea' else .135
                    ring=[top+v(math.cos(k*math.pi/3)*r,0,math.sin(k*math.pi/3)*r) for k in range(6)]
                    for k in range(6): b.face([ring[k],mid,ring[(k+1)%6]],tone)
        result.append(b.write())
    return result
