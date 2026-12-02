"""Build the permanent upper-floor gallery exhibits against the production physics survey."""
import argparse
import json
import math
import struct
import subprocess
from pathlib import Path
from mesh import Mesh
from print_atlas import draw,draw_wall
from floor_art import a_medallion,b_medallion
from wall_art import samples,editions,frieze_a,frieze_b

WALNUT="765441"; OAK="ba8b5e"; ASH="c4a685"; BIRCH="ddc19b"; INK="284442"; DEEP="203d43"; BRASS="b99158"; IVORY="eee1c5"; PARCHMENT="ddceb4"; COPPER="a85538"; TEAL="44827a"; SEA="94b5a5"; CLAY="b16246"; MILK="eedcc0"; STONE="b6ac96"; LIGHT="f7d49a"
def bevel_plinth(m,w,d,h,tone,base=0):
    # Continuous floor contact, recessed toe kick and raised countertop with a chamfered perimeter.
    m.box((0,base+.032,0),(w-.13,.064,d-.11),DEEP)
    m.box((0,base+h/2,0),(w-.055,h-.07,d-.055),tone,"timber")
    m.box((0,base+h-.035,0),(w,.07,d),STONE,"stone")
    m.box((0,base+h+.006,0),(w-.048,.017,d-.045),PARCHMENT,"stone")
    if base==0:m.collider((0,h/2,0),(w,h,d))
def battens(m,w,h,d):
    for i in range(round(w/.15)):
        x=-w/2+.11+i*.15
        for s in [-1,1]:m.box((x,.34,s*(d/2-.03)),(.059,h-.13,.045),ASH if i%4 else OAK,"timber")
def pottery(m,x,y,z,w,h,kind,c):
    P=[[(.48,0),(.49,.05),(.72,.14),(.94,.32),(1,.5),(.93,.67),(.74,.78),(.33,.87),(.31,.95),(.37,1)],
       [(.45,0),(.48,.055),(.49,.13),(.76,.22),(.99,.55),(1,.69),(.92,.79),(.54,.89),(.53,.98),(.56,1)],
       [(.30,0),(.30,.10),(.50,.17),(.82,.40),(.98,.77),(1,.96),(.98,1)],
       [(.28,0),(.3,.14),(.71,.36),(.98,.66),(1,.94),(.97,1)],
       [(.45,0),(.55,.08),(.65,.28),(.72,.61),(.68,.81),(.36,.91),(.33,.98),(.38,1)]][kind%5]
    profile=[(w*r,h*t) for r,t in P]
    profile += [(w*P[-1][0]-.011,h*.985)]+[(max(.01,w*r-.014),h*t) for r,t in reversed(P[1:-1])]+[(0,h*.105)]
    m.lathe((x,y,z),profile,c,N=32)
    for t in ([.32,.69] if kind in (0,1) else [.66]):
        i=min(range(len(P)),key=lambda i:abs(P[i][1]-t));r,p=P[i]
        m.lathe((x,y,z),[(w*r+.001,h*p),(w*r+.001,h*p+.005)],IVORY if c in [DEEP,TEAL] else COPPER,N=32)
    if kind==4:
        # handle and an upturned pouring spout on the studio teapot
        arc=[(x-w*.50-w*.52*math.sin(math.pi*j/14),y+h*(.83-.47*j/14),z) for j in range(15)]
        m.pipe(arc,w*.09,c,"glaze")
        m.pipe([(x+w*.54,y+h*.47,z),(x+w*.83,y+h*.59,z),(x+w*.98,y+h*.81,z),(x+w*1.16,y+h*.86,z)],w*.12,c,"glaze")
        m.lathe((x,y+h*.97,z),[(w*.37,0),(w*.37,.013),(w*.11,h*.10),(w*.09,h*.14),(0,h*.15)],c,N=28)
def lamp(m,x,y,z,w,h,kind):
    if kind==0:profile=[(.08,0),(.32,.15),(.62,.43),(.92,.77),(1,.93),(.95,1),(.90,1),(.88,.86),(.58,.44),(.27,.17)]
    elif kind==1:profile=[(.17,0),(.23,.12),(.59,.23),(1,.67),(.99,.74),(.73,.78),(.73,.90),(.54,1),(.47,1)]
    else:profile=[(.08,0),(.32,.06),(.64,.20),(.93,.42),(1,.60),(.94,.80),(.65,.96),(.43,1),(.35,1)]
    rings=[(w*r,(1-t)*h) for r,t in profile];m.lathe((x,y,z),rings[::-1],IVORY if kind%2==0 else BRASS,"fabric" if kind!=1 else "metal",40)
    m.lathe((x,y+.01,z),[(0,0),(w*(.42 if kind==2 else .66),.008),(0,.02)],LIGHT,"luminous",28)
    if kind==2:
        for i in range(1,8):
            r,p=profile[min(i,len(profile)-1)];m.lathe((x,y,z),[(w*r+.001,(1-p)*h),(w*r+.001,(1-p)*h+.008)],BIRCH,"timber",36)
def framed(m,x,y,z,s,tile,reverse=None):
    m.box((x,y,z),(s+.075,s+.075,.073),WALNUT,"timber")
    m.print(x,y,z+.038,s,s,tile);m.print(x,y,z-.038,s,s,tile if reverse is None else reverse,True)
def canopy(m,w,d,height,colour=DEEP):
    for x in [-w*.474,w*.474]:
        for z in [-d*.29,d*.29]:
            m.box((x,height*.5,z),(.067,height,.08),colour,"metal")
            m.box((x,.05,z),(.12,.10,.12),BRASS,"metal")
        m.box((x,height-.16,0),(.095,.32,d),colour)
    m.box((0,height-.075,0),(w,.15,d),colour,"timber")
    m.box((0,height-.151,d*.36),(w-.12,.024,.034),LIGHT,"luminous")
    m.box((0,height-.151,-d*.36),(w-.12,.024,.034),LIGHT,"luminous")
    m.box((0,height+.01,0),(w-.06,.02,d-.05),OAK,"timber")
def feet_board(m,x,z,size,y,tile,reverse):
    m.box((x,.38,z),(.09,.76,.09),BRASS,"metal")
    framed(m,x,y,z,size,tile,reverse)
def ceramics(m,w,d):
    bevel_plinth(m,w,d,.66,OAK);battens(m,w,.59,d);canopy(m,w*.99,d*.92,2.83,DEEP)
    # A suspended gallery print anchors both approaches; curated objects occupy separate stepped tiers.
    x=-w*.31;framed(m,x,1.83,-.035,1.32,0,2)
    for dx in [-.42,.42]:m.bar((x+dx,2.50,-.035),(x+dx,2.73,-.035),.012,BRASS)
    m.box((w*.19,.82,-.11),(w*.46,.30,.70),PARCHMENT,"stone")
    pottery(m,.54,.982,-.19,.287,.79,0,TEAL)
    pottery(m,1.36,.982,-.12,.220,.67,1,CLAY)
    pottery(m,.98,.982,.09,.148,.26,2,IVORY)
    pottery(m,1.81,.679,.18,.185,.38,4,DEEP)
    for x,z,kind,c in [(-1.76,.41,2,SEA),(-1.16,.4,3,IVORY),(-.47,.43,4,CLAY),(.28,.40,2,TEAL)]:
        pottery(m,x,.679,z,.153,.185,kind,c)
    for x in [.45,1.36]:
        m.bar((x,2.73,.01),(x,2.38,.01),.008,DEEP);lamp(m,x,2.12,.01,.18,.26,1)
def lights(m,w,d):
    bevel_plinth(m,w,d,.43,DEEP);canopy(m,w,d*.88,3.02,WALNUT)
    framed(m,-w*.315,1.67,0,.93,1,3)
    for i,(x,h,ww,hh) in enumerate([(-.35,1.88,.32,.34),(.43,1.51,.43,.41),(1.31,2.07,.26,.33)]):
        m.bar((x,2.92,-.02),(x,h+hh,-.02),.013,DEEP);lamp(m,x,h,-.02,ww,hh,i)
    for x,h,c in [(-.50,.44,TEAL),(.58,.31,CLAY),(1.40,.51,SEA)]:
        m.lathe((x,.45,.04),[(.20,0),(.21,.015),(.12,.04),(.05,h-.10),(.045,h)],c)
        lamp(m,x,.45+h,.04,.24,.26,2)
def textile(m,w,d):
    bevel_plinth(m,w,d,.53,ASH)
    for x in [-w*.455,w*.455]:
        m.box((x,1.25,-.2),(.08,2.5,.08),WALNUT,"timber")
    m.bar((-w*.48,2.49,-.2),(w*.48,2.49,-.2),.044,BRASS)
    for i,(x,c) in enumerate([(-.94,CLAY),(-.12,SEA),(.74,IVORY)]):
        top=2.42;bottom=[.96,.8,1.10][i]
        for seg in range(10):
            xa=x-.30+seg*.061;xb=xa+.061;za=-.14+.035*math.cos(seg*.8);zb=-.14+.035*math.cos((seg+1)*.8)
            m.facet([(xa,bottom,za),(xb,bottom,zb),(xb,top,zb),(xa,top,za)],c,"fabric",[[0,0,1]]*4)
            for j in range(3):
                y=bottom+.12+.052*j
                m.facet([(xa,y,za+.004),(xb,y,zb+.004),(xb,y+.015,zb+.004),(xa,y+.015,za+.004)],DEEP,"fabric",[[0,0,1]]*4)
    for x,c in [(-.9,TEAL),(-.1,CLAY),(.76,IVORY)]:pottery(m,x,.55,.31,.205,.24,2,c)
    feet_board(m,1.25,.05,.52,1.16,3,0)
def studio(m,w,d):
    bevel_plinth(m,w,d,.71,WALNUT);battens(m,w,.59,d)
    framed(m,-w*.31,1.64,-.10,.87,2,0);m.box((-w*.31,1.01,-.1),(.06,.6,.06),BRASS)
    for j,(x,h,c) in enumerate([(-.53,.52,TEAL),(.03,.72,CLAY),(.68,.40,SEA),(1.38,.53,IVORY)]):
        riser=.07+j%2*.11;m.lathe((x,.721,-.12),[(.24,0),(.24,riser),(.22,riser+.008)],OAK,"timber",28)
        pottery(m,x,.733+riser,-.12,.211,h,j,c)
    for j in range(6):
        x=-1.5+j*.52;pottery(m,x,.732,.41,.141,.105+j%2*.025,3,[MILK,TEAL,CLAY][j%3])
def dial(m,x,y,z,r,ticks=60,static=True):
    m.ring(x,y,z,r,.029,BRASS);m.ring(x,y,z+.012,r*.92,.010,IVORY)
    for i in range(ticks):
        a=i*math.tau/ticks;L=r*(.78 if i%5==0 else .89)
        m.bar((x+r*.965*math.sin(a),y+r*.965*math.cos(a),z+.02),(x+L*math.sin(a),y+L*math.cos(a),z+.02),.009 if i%5==0 else .004,IVORY,"paint",6)
    if not static:return
    m.bar((x,y,z+.085),(x+r*.63,y+r*.41,z+.085),.018,IVORY)
    m.bar((x,y,z+.102),(x-r*.24,y+r*.64,z+.102),.026,COPPER)
    m.bar((x,y,z+.08),(x,y,z+.16),.043,BRASS)
def clockshop(m,w,d):
    bevel_plinth(m,w,d,.74,DEEP)
    # A freestanding open-backed horology instrument on a finished, double-sided display drum.
    for x in [-1.87,0.35]:
        m.box((x,1.76,-.17),(.103,2.02,.14),WALNUT,"timber")
        m.box((x,2.74,-.17),(.16,.15,.21),BRASS,"metal")
    m.box((-.76,2.79,-.17),(2.4,.12,.14),DEEP)
    m.box((-.76,1.78,-.17),(2.14,1.80,.135),DEEP,"timber")
    for sign in [-1,1]:
        plane=-.17+sign*.094
        for xx,yy,r,t,c in [(-1.16,1.62,.565,33,BRASS),(-.56,2.21,.308,19,COPPER),(-.28,1.68,.272,17,BRASS)]:
            m.gear(xx,yy,plane if sign==1 else plane-.055,r,.048,t,c,yy)
        dial(m,-1.16,1.62,plane+.061 if sign==1 else plane-.105,.65,static=False)
    m.box((1.23,1.73,-.075),(1.36,1.95,.14),WALNUT,"timber")
    for sign in [-1,1]:
        z=-.075+.073*sign
        m.print(1.23,1.84,z,1.245,1.245,4 if sign==1 else 5,sign==-1)
        for dx in [-.642,.642]:m.box((1.23+dx,1.77,z),(.026,1.76,.033),BRASS,"metal")
        for i in range(11):
            x=.67+i*.112;m.box((x,.96,z),(.057,.14,.027),OAK,"timber")
        m.box((1.23,1.09,z),(1.24,.027,.034),BRASS,"metal")
    for sx in [-1,1]:
        for i in range(10):m.box((1.23+sx*.687,.90+i*.18,-.075),(.022,.022,.14),BRASS,"metal")
    # Narrow mechanism bench with three tools held in brass yokes.
    for i,(x,r,c) in enumerate([(.67,.15,BRASS),(1.11,.20,COPPER),(1.58,.17,BRASS)]):
        m.box((x,.77,.37),(.34,.045,.25),ASH,"timber")
        m.bar((x,.785,.36),(x,.99,.36),.023,DEEP);m.gear(x,1.01,.36,r,.03,15+i*2,c)
def orbit(m,w,d):
    bevel_plinth(m,w,d,.70,DEEP)
    m.lathe((.37,.718,0),[(.46,0),(.49,.06),(.42,.12),(.21,.16),(.13,.27),(.13,.38)],BRASS,"metal")
    cy=1.69
    for q,z in [(.32,.11),(.59,.04),(.85,-.08)]:m.ring(.37,cy,z,q,.024,BRASS)
    for x,y,z,c,r in [(.37,cy,0,BRASS,.16),(.96,cy,.035,TEAL,.082),(.152,cy+.26,.10,CLAY,.07),(-.35,cy-.46,-.08,SEA,.11)]:
        m.lathe((x,y-r,z),[(math.sin(i*math.pi/20)*r,(1-math.cos(i*math.pi/20))*r) for i in range(21)],c,"glaze",28)
    for yy in [1.13,2.25]:m.bar((.37,cy,0),(.37,yy,0),.018,BRASS)
    framed(m,-w*.35,1.63,0,.82,6,4)
    m.box((-w*.35,1.02,0),(.07,.65,.08),BRASS)
def archive(m,w,d):
    bevel_plinth(m,w,d,.58,WALNUT);canopy(m,w*.98,d*.87,2.50,DEEP)
    framed(m,-1.10,1.60,-.05,.86,7,4)
    m.box((.57,1.52,-.14),(1.82,1.59,.16),COPPER,"timber")
    for x,y,r in [(.26,1.77,.325),(1.01,1.68,.238),(.57,1.15,.191)]:
        dial(m,x,y,-.03,r,40)
    for x,c in [(-1.29,IVORY),(-.72,BRASS),(.03,COPPER),(.73,SEA),(1.26,IVORY)]:
        m.box((x,.69,.34),(.39,.16,.28),DEEP,"timber");dial(m,x,.743,.492,.095,20)
def escapement(m,w,d):
    bevel_plinth(m,w,d,.72,WALNUT)
    for x in [-.29,1.5]:
        m.box((x,1.53,-.13),(.085,1.64,.105),BRASS,"metal")
    m.box((.60,2.36,-.13),(1.95,.105,.145),BRASS,"metal")
    m.box((.60,1.56,-.13),(1.72,1.47,.11),DEEP)
    for x,y,r,t,c in [(.36,1.72,.37,24,BRASS),(.93,1.87,.221,14,COPPER),(.91,1.49,.167,12,IVORY)]:
        m.gear(x,y,-.047,r,.04,t,c)
    m.bar((.46,2.22,.025),(.77,1.10,.025),.021,BRASS)
    m.gear(.77,1.09,.025,.124,.035,14,COPPER)
    framed(m,-1.00,1.64,-.06,.83,5,7)
    m.box((-1,1.06,-.06),(.07,.65,.07),BRASS)
BUILDERS=[ceramics,lights,textile,studio,clockshop,orbit,archive,escapement,a_medallion,b_medallion,samples,editions,frieze_a,frieze_b,frieze_a]
def main():
    parser=argparse.ArgumentParser();parser.add_argument("project",type=Path);parser.add_argument("work",type=Path);args=parser.parse_args()
    folder=Path(__file__).resolve().parent;args.work.mkdir(exist_ok=True,parents=True)
    draw(args.work/"atlas.png");draw_wall(args.work/"wall.png")
    data=[]
    for site,builder in zip(json.loads((folder/"sites.json").read_text()),BUILDERS,strict=True):
        wing,name,x,y,z,yaw,w,d=site;m=Mesh();builder(m,w,d)
        surfaces=[]
        for finish,(verts,indices,_) in m.surfaces.items():
            fname=name+"-"+finish+".bin"
            with (args.work/fname).open("wb") as f:
                f.write(struct.pack("<II",len(verts),len(indices)))
                for v in verts:f.write(struct.pack("<8f3Bx",*v))
                for i in indices:f.write(struct.pack("<I",i))
            surfaces.append([finish,fname])
        data.append(dict(id=name,wing=wing,floor="2F" if wing=="A" else "3F",pos=[x,y,z],yaw=yaw,w=w,d=d,surfaces=surfaces,collision=m.collision))
    (args.work/"geometry.json").write_text(json.dumps(data))
    subprocess.run(["godot","--headless","--path",str(args.project),"--script",str(folder/"bake.gd"),"--",str(args.work.resolve())],check=True)
if __name__=="__main__":main()
