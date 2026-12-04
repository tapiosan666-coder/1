"""Design/fabrication source of the C-wing resort. Positions are in world metres."""
import json
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from shapely import affinity, constrained_delaunay_triangles
from shapely.geometry import Point, Polygon, box, shape
from shapely.ops import unary_union

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'authoring/v42/commons'))
from furniture import Shop,Builder,v,UP
STAGE=Path(sys.argv[1]);STAGE.mkdir(exist_ok=True,parents=True)
read=lambda p:json.loads((ROOT/p).read_text())
write=lambda path,d:path.write_text(json.dumps(d,ensure_ascii=False,separators=(',',':')))
CREAM='f0e2c8'; PALE='cfbc9b'; STONE='b0a18a'; DEEP='263c38'; LEAF='406e5a'; LIME='a7b770'; BRASS='b89861'; TM='ad805a'; DARK='694734'; COP='ae664e'; CLAY='bb8065'; TEAL='497b7b'; WHITE='f5f1de'
rows=[
('地下 焼き菓子工房','FOURNEAU   /   BREAD FROM THE OVEN','dfbe91','603d32','8e4a37'),
('菓子の標本室','SUGAR WINDOW   /   PATISSERIE','d6b6a8','513f48','947174'),
('雨庭 青果市','RAIN COURT   /   ORCHARD MARKET','dbc798','344e40','cf7952'),
('苗とハーブ','NURSERY   /   SEASONAL CUTTINGS','e0d6ae','395857','a4a16d'),
('香草の回廊','BOTANICAL WALK   /   HERB LIBRARY','c9cfb2','345c51','927c4e'),
('テラスの食卓','MIREVA LINE   /   TERRACE TABLE','e9cab0','714838','bc7054'),
('夕凪の庭','GARDEN ROOM   /   SUNSET TERRACE','e8ce95','365955','b17b54'),
('潮音の庭','TIDAL BASIN   /   WATER AND WIND','d4dabc','3e6766','8d9978')]
def atlas():
    w,h=640,224
    im=Image.new('RGB',(w*2,h*4));font='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
    for i,(name,sub,bg,fg,ac) in enumerate(rows):
        q=Image.new('RGB',(w,h),'#'+bg);d=ImageDraw.Draw(q);f='#'+fg;a='#'+ac
        d.line((18,14,622,14),fill=f,width=2);d.line((18,210,622,210),fill=f,width=2)
        d.text((22,15),'C O V E     •     '+['B A K E R Y','S W E E T S','M A R K E T','P L A N T S','G A R D E N','D I N I N G','R O O F','R A I N'][i],font=ImageFont.truetype(font,17),fill=f)
        d.text((17,56),name,font=ImageFont.truetype(font,55),fill=f)
        d.text((23,168),sub,font=ImageFont.truetype(font,16),fill=f)
        for j in range(5):
            x=490+((j*29)%83);y=66+((j*17)%89)
            if i in (2,1):d.ellipse((x-14,y-13,x+15,y+16),fill=a,outline=f,width=2);d.line((x+1,y-13,x+7,y-24),fill=f,width=2)
            elif i in (0,3,4):d.arc((x-14,y-20,x+14,y+11),5,150,fill=a,width=4);d.arc((x-31,y-9,x+2,y+19),90,245,fill=f,width=4);d.line((x-15,y+15,x+11,y-22),fill=f,width=2)
            else:d.arc((456+j*5,79+j*12,598-j*4,128+j*12),175,357,fill=a if j%2 else f,width=3)
        im.paste(q,(i%2*w,i//2*h))
    im.save(STAGE/'prints.png')

works=[]; sites=[]
class Work(Shop):
    def __init__(self,code,x,y,z,angle=0,reach=52):
        self.code=code;self.round=[]
        super().__init__(Builder(STAGE,code,[x,y,z],angle,reach),0,0)
    def finish(self):
        row=self.b.write();row['boxes']=self.hit;row['round']=self.round
        works.append(row)
    def label(self,x,y,z,w,h,i):
        a,b=i%2/2,i//2/4
        self.b.face([v(x-w/2,y,z),v(x+w/2,y,z),v(x+w/2,y+h,z),v(x-w/2,y+h,z)],WHITE,'print',uv=[(a+.001,b+.249),(a+.499,b+.249),(a+.499,b+.001),(a+.001,b+.001)])
    def drum(self,x,y,z,r,h):self.round.append([x,y+h*.5,z,r,h])
    def reed(self,x,y,z,s,seed):
        rng=random.Random(seed)
        for j in range(16):
            ang=2.39996*j+rng.uniform(-.22,.22);direction=v(math.cos(ang),0,math.sin(ang));half=v(-direction[2],0,direction[0])*s*rng.uniform(.063,.11)
            foot=v(x,y,z)+direction*.043*s;h=s*rng.uniform(.58,1.16);e=rng.uniform(.35,.63)*s
            mid=foot+direction*e*.5+UP*h*.75;end=foot+direction*e+UP*h
            c=['60855e','728c5c','9aa761','427666','96915e'][j%5]
            self.b.face([foot,mid-half,end,mid+UP*.028],c,'pigment')
            self.b.face([foot,mid+UP*.028,end,mid+half],['8da16c','9aa766','789966'][j%3],'pigment')
            if j%5==0:
                tip=end+UP*.23*s
                self.b.beam(mid,tip,.009*s,.006*s,c,'pigment',5)
                self.b.beam(tip,tip+direction*.065*s+UP*.16*s,.023*s,.010*s,'af8d58','pigment',5)
    def arch(self,x,y,z,curve,r,col,mat='timber'):
        pts=[v(x+xx,y+yy,z+zz) for xx,yy,zz in curve]
        self.b.path(pts,r,col,mat,8)

def bakery():
    a=(-154.351081,-337.887295);u=(.216930,.976187);n=(-u[1],u[0]);yaw=math.atan2(n[0],n[1])
    for ix,(t,w) in enumerate([(3.55,5.0),(9.3,5.2)]):
        s=Work(['KilnCounter','PatisserieWindow'][ix],a[0]+u[0]*t,-5.35,a[1]+u[1]*t,yaw)
        s.block(0,0,.27,w,.14,.58,DARK,'timber');s.block(0,.14,.265,w-.07,.65,.54,COP if not ix else TEAL,'stone')
        for j in range(17):s.box(-w*.48+j*w*.96/16,.18,.544,.125,.57,.028,CLAY if not ix else LEAF,'pigment')
        s.box(0,.79,.35,w+.03,.09,.70,CREAM,'stone')
        for side in [-1,1]:
            x=side*(w/2-.09);s.block(x,.86,.09,.14,2.22,.21,DARK,'timber')
            s.pipe((x,2.66,.14),(x,3.02,.89),.035,BRASS)
        for j in range(12):
            x=-w*.5+(j+.5)*w/12
            q=[v(x-w/24,3.2,-.055),v(x+w/24,3.2,-.055),v(x+w/24,3.06,.94),v(x-w/24,3.06,.94)]
            s.b.blade(q,[CLAY,CREAM][(j//2)%2] if not ix else [TEAL,'d1cfaf'][j%2], 'pigment',.04)
            s.b.blade([q[3],q[2],q[2]-UP*.12,q[3]-UP*.12],[COP,PALE][(j//2)%2] if not ix else [LEAF,PALE][j%2],'pigment',.016)
        s.box(0,2.36,.06,w-.21,.55,.13,DEEP,'timber');s.label(0,2.38,.129,1.65,.51,ix)
        if not ix:
            for cx in [-1.13,1.14]:
                s.box(cx,.91,.12,1.4,1.08,.25,'4c382f','stone')
                s.box(cx,.93,.258,1.08,.46,.024,'2f332e','pigment')
                for j in range(13):
                    lo=j*math.pi/13;hi=(j+.92)*math.pi/13
                    pts=[v(cx+r*math.cos(a),1.36+r*math.sin(a),.28) for a,r in [(lo,.51),(lo,.72),(hi,.72),(hi,.51)]]
                    s.b.blade(pts,[COP,'bb795e','c28c6c'][j%3],'stone',.11)
                s.box(cx,.945,.278,.91,.045,.036,'f2a45c','lamp')
            for j in range(10):
                x=-2.06+j*.43;z=.47+.075*math.sin(j*2)
                s.lathe(x,.882,z,[(0,.105),(.034,.14),(.099,.118),(.135,.062),(.139,.01)],['c38a53','d9a465','b97b4e'][j%3],12,'pigment',.75)
                for k in range(3):s.pipe((x-.065+k*.056,.985,z-.047),(x-.022+k*.047,1.006,z+.022),.007,'f1cb8d',5,False)
        else:
            for k in range(3):
                s.box(0,.93+k*.44,.2,w-.44,.048,.4,PALE,'timber')
                for j in range(10):
                    x=-w*.41+j*w*.82/9;cc=['d7a080','9c5360','7d9671','c4a065','9d6d52'][(k*3+j)%5]
                    s.lathe(x,1.0+k*.44,.24,[(0,.088),(.035,.092),(.058,.096),(.078,.075),(.085,.05)],cc,12,'pigment')
                    s.lathe(x,1.085+k*.44,.24,[(0,.043),(.038,.016)],['e7c4a6','c47f75','d7be80'][j%3],9,'pigment')
        s.finish()

def rain():
    # Refill the surveyed L-2 dry riverbed; water follows its centreline and never
    # covers a public walk, the dog venue or any of the three v42 rain garden paths.
    f=next(r for r in read('source/v32/map-data.json')[:15] if r['wing']=='C' and r['label']=='1F')
    parcel=affinity.translate(Polygon(next(i for i in f['items'] if i['id']=='L-2')['geometry'][0][0]),429,-46)
    nav=read(read('source/v30/navigation/index.json')['normal-C-1F'][6:])
    nav=unary_union([Polygon(p[0],p[1:]) for p in nav['walk_polygons']])
    pads=[shape(p['geometry']) for p in read('source/v16/commons.json')['pads']]
    dog=read('source/v28/terrain-plan.json')
    bank=parcel.buffer(-1.38).difference(nav.buffer(2.35)).difference(unary_union(pads+[Polygon(dog['garden']),Polygon(dog['neck'])]).buffer(1.48))
    def channel(x):return -333.5+.425*(x-9)+2.13*math.sin((x-12)*.15)+.65*math.cos(x*.23)
    west,east=13.5,74.3;xs=np.linspace(west,east,135)
    half=lambda x:(.62+.24*math.cos(x*.2))*min(1,(x-west)*.4+.035,(east-x)*.4+.035)
    water=Polygon([(x,channel(x)-half(x)) for x in xs]+[(x,channel(x)+half(x)) for x in xs[::-1]]).intersection(bank)
    for i,(left,right) in enumerate([(west,36),(36,54),(54,east)]):
        s=Work('ReedWater'+str(i+1),(left+right)/2,0,channel((left+right)/2),reach=155)
        poly=water.intersection(box(left,-345,right,-294));center=np.asarray(s.b.pos)
        for tri in constrained_delaunay_triangles(poly).geoms:
            q=[v(x,.117,z)-center for x,z in list(tri.exterior.coords)[:-1]]
            if np.cross(q[1]-q[0],q[2]-q[0])[1]<0:q.reverse()
            s.b.face(q,'ffffff','water')
        s.finish()
    s=Work('TidalBasin',41.8,0,channel(41.8),reach=170)
    # Three counterbalanced copper lily-bowls pour into one another and the shallow runnel.
    # Fluted bell profiles and contrasting fired glazed interiors read from the upper decks.
    for j,(x,z,rad,ht) in enumerate([(-1.55,.02,1.61,2.72),(.54,.37,1.30,1.75),(2.10,.13,.94,.93)]):
        s.lathe(x,.01,z,[(0,.40*rad),(.11,.52*rad),(.17,.43*rad),(.22,.25*rad)],STONE,28,'stone')
        s.lathe(x,.18,z,[(0,.28*rad),(.13*ht,.22*rad),(.66*ht,.16*rad),(.77*ht,.36*rad)],'57726b',24,'metal')
        s.drum(x,.02,z,.43*rad,max(.4,ht-.06))
        rings=[]
        for y,r in [(ht-.54,.22),(ht-.43,.48),(ht-.23,.80),(ht,.99),(ht+.042,1.0),(ht+.052,.967),(ht-.012,.935),(ht-.16,.71),(ht-.28,.16)]:
            ring=[]
            for k in range(56):
                a=k*math.tau/56;rr=rad*r*(1+.024*math.cos(7*a));drop=.105*max(0,math.cos(a))**16
                ring.append(v(x+rr*math.cos(a),y-drop*max(0,r-.38),z+rr*.81*math.sin(a)))
            rings.append(ring)
        # Collision follows the flared shell itself; the narrow pedestal stays cylindrical.
        for layer in [0,2,4,6]:
            aa,bb=rings[layer],rings[layer+2]
            for k in range(0,56,2):
                j1=(k+2)%56
                for p0,p1,p2 in [(aa[k],bb[k],bb[j1]),(aa[k],bb[j1],aa[j1])]:
                    s.b.ground.extend([p0.tolist(),p1.tolist(),p2.tolist()])
        for n,(aa,bb) in enumerate(zip(rings,rings[1:])):
            for k in range(56):
                t=(k+1)%56;c=(['57786f','729088','7f9587','c79b6b','d4b181','6c9188','59887e','52857d'][n])
                s.b.blade([aa[k],aa[t],bb[t],bb[k]],c,'metal',.008) if n in [3,4] else s.b.face([aa[t],aa[k],bb[k],bb[t]],c,'metal')
        s.lathe(x,ht-.087,z,[(0,rad*.849),(.004,rad*.849)],'ffffff',52,'water',.81)
        for k in range(11):
            theta=-.17+k*.033;start=v(x+rad*math.cos(theta),ht-.026,z+rad*.81*math.sin(theta))
            end=ht-([1.72,.89,.12][j]);pts=[start+v(.24*t,end*(-t*t),0) for t in np.linspace(0,1,8)]
            s.b.path(pts,.017+.005*(k%3),'ffffff','spray',6)
        for k in range(12):
            a=k*math.tau/12;s.b.path([v(x+.26*rad*math.cos(a),ht-.515,z+.21*rad*math.sin(a)),v(x+.76*rad*math.cos(a),ht-.27,z+.62*rad*math.sin(a)),v(x+.98*rad*math.cos(a),ht-.003,z+.805*rad*math.sin(a))],.018,'b68d64','metal',5)
    s.finish()

def sail(s,cx,z,w,span,h,style):
    # Tensioned awning with alternating knitted panels, sewn valance, real boltrope and triangle arms.
    base=[['9b593f','e3bb88'],['4c7d74','c1c3a6'],['a96652','d9aa7e'],['5c7171','baa88d']][style%4]
    def pt(x,t):
        side=abs(x/(w*.5));return v(cx+x,h-.37*t+.16*side*t-.17*math.sin(math.pi*t)*(1-side*.55),z+t*span)
    for j in range(12):
        a=-w*.5+w*j/12;b=a+w/12
        for m in range(4):
            lo=m/4;hi=(m+1)/4;s.b.blade([pt(a,lo),pt(b,lo),pt(b,hi),pt(a,hi)],base[(j//2)%2],'pigment',.018)
        p,q=pt(a,1),pt(b,1);s.b.blade([p,q,q-UP*.12,p-UP*.12],base[(j//2)%2],'pigment',.014)
    for side in [-1,1]:
        a=side*(w*.5-.12)
        p=pt(a,.96);s.b.beam(v(cx+a,h-.68,z),p,.036,.027,BRASS,'metal',8)
        s.b.beam(v(cx+a,h-.02,z),p,.022,.019,BRASS,'metal',8)
    s.b.path([pt(o,1) for o in np.linspace(-w*.5,w*.5,15)],.024,BRASS,'metal',7)

def orchard():
    for j,(xx,zz) in enumerate([(26.4,-365.1),(42.3,-365.37)]):
        s=Work(['OrchardMarket','CuttingsHouse'][j],xx,0,zz,math.pi-.09,reach=75)
        for side in [-1,1]:
            s.block(1.97*side,0,-.46,.10,2.60,.13,DARK,'timber');s.box(1.97*side,.11,-.46,.15,.28,.17,BRASS,'metal')
        s.box(0,2.54,-.45,4.06,.18,.22,TM,'timber');sail(s,0,-.46,4.35,1.48,2.69,j)
        s.box(0,1.95,-.48,3.80,.49,.06,DEEP,'timber');s.label(0,1.96,-.442,1.48,.465,2+j)
        s.block(0,0,-.06,3.77,.18,.78,DARK,'timber')
        for k in range(4):
            x=-1.39+.93*k
            for z,y in [(-.275,.79),(.11,.57)]:
                s.box(x,.16,z,.842,y-.16,.40,TM,'timber')
                for iz in [-.17,.17]:s.box(x,y-.012,z+iz,.86,.089,.035,PALE,'timber')
                if j==0:
                    for jj in range(7):
                        px=x-.30+.096*jj;pz=z+math.sin(jj*2.21+k)*.07
                        col=['ca8753','b65e4a','91a061','d1a05b'][k]
                        s.lathe(px,y+.008,pz,[(0,.044),(.035,.063),(.083,.057),(.106,.030)],col,9,'pigment',1+.12*(k%3))
                        s.pipe((px,y+.105,pz),(px+.012,y+.127,pz),.005,DARK,5)
                else:
                    for jj in range(2):s.reed(x-.17+.34*jj,y+.012,z,.32+.07*((k+jj)%3),k*2+jj)
        s.solid(0,.15,-.03,3.76,.73,.78);s.finish()

def plant_trough(s,x,z,length,h,seed):
    # Raised ceramic envelope has a folded lip, a recessed earth surface and real footing.
    s.box(x,0,z,length-.13,.075,.52,DARK,'stone')
    s.block(x,.075,z,length,h-.075,.68,'9a9986','stone',.105)
    s.box(x,h-.043,z,length+.045,.083,.735,PALE,'stone',.11)
    s.box(x,h+.040,z,length-.155,.012,.535,'706d55','soil',.058)
    for j in range(max(2,int(length/.52))):
        xx=x-length/2+.29+j*.52
        height=.40+.14*((j+seed)%3)
        if (j+seed)%3==0:s.reed(xx,h+.052,z+.042*math.sin(j*2.11),height,seed+13*j)
        else:shrub(s,xx,h+.052,z+.042*math.sin(j*2.11),height,seed+13*j)

def arch_walk():
    for idx,(cx,span) in enumerate([(6.5,8.8),(27.7,12.8),(46.5,10.6)]):
        s=Work('HerbWalk'+str(idx+1),cx,5.525,-199.88,reach=82)
        half=span/2
        for x in [-half+.20,0,half-.2]:
            s.block(x,0,.15,.29,.17,.38,STONE,'stone')
            s.block(x,.17,.15,.105,2.48,.13,'507365','metal')
            for dx in [-.60,.6]:
                s.b.path([v(x,1.91,.15),v(x+dx*.24,2.31,.20),v(x+dx*.66,2.58,.48),v(x+dx,2.77,.90)],.045,TM,'timber',7)
        for off in [.16,.80]:
            pts=[v(x,2.67+.093*math.cos(x*.62),off) for x in np.linspace(-half,half,20)]
            s.b.path(pts,.061,TM,'timber',8)
        # Divided botanical screens preserve view from the galleries and seat-height views.
        for j,x in enumerate(np.linspace(-half+.38,half-.38,max(3,int(span/1.35)))):
            for z,h in [(.17,.0),(.78,.16)]:
                if z>.4 and j%3==0:continue
                s.b.path([v(x-.30,2.68+h,z),v(x,2.78+h,z+.03),v(x+.32,2.73+h,z)],.024,BRASS,'metal',6)
            if j%2==0:
                # Hanging wisteria-like panicles, individually modelled leaf pairs and fruit.
                rng=random.Random(j+idx*21)
                for m in range(4):
                    xx=x+rng.uniform(-.32,.32);length=rng.uniform(.31,.76);zz=.27+rng.uniform(-.11,.21)
                    s.b.path([v(xx,2.70,zz),v(xx+.044,2.64-length*.5,zz+.03),v(xx-.016,2.70-length,zz)],.011,LEAF,'pigment',5)
                    for n in range(5):
                        y=2.61-n*length*.16;scale=.098*(1-.11*n)
                        for side in [-1,1]:
                            base=v(xx,y,zz);tip=base+v(side*scale,-scale*.82,.042);mid=(base+tip)*.5
                            s.b.blade([base,mid+v(.011,.027,-.036),tip,mid-v(.011,.027,-.036)],['56906a','89a974','a6b87b'][(m+n)%3],'pigment',.004)
        # Preserve the existing public bench under the eastern half of the middle arbour.
        troughs=[(-5.52,1.33),(-1.46,1.93)] if idx==1 else [(x,span*.42) for x in [-span*.25,span*.25]]
        for x,length in troughs:
            plant_trough(s,x,.18,length,.37+idx*.03,idx+int(abs(x)*12))
        for j,x in enumerate([-half+.2,0,half-.2]):
            if idx==1 and j>0:continue
            grape_train(s,(x,.47,.18),(x,2.62,.18),idx*7+j)
        for j in range(3):
            lo=-half+j*span/3;hi=lo+span/3
            grape_train(s,(lo,2.64,.19),(hi,2.71,.72),idx*9+j+117)
        if idx==1:
            s.box(0,1.06,.18,1.11,.41,.065,TM,'timber');s.label(0,1.075,.216,1.058,.373,4)
        s.finish()

def deck_cafe():
    # Service on the existing MIREVA LINE facade, outside the shop's opening.
    # Local +z points north into customer gallery, avoiding the centre walking band.
    for idx,cx in enumerate([27.4,47.3]):
        s=Work('TerraceTable'+str(idx+1),cx,10.875,-195.87,math.pi,reach=82)
        w=5.25
        for side in [-1,1]:
            x=side*(w*.5-.07)
            s.block(x,0,.14,.15,2.98,.21,TM,'timber');s.box(x,.09,.15,.19,.29,.24,BRASS,'metal')
        sail(s,0,.04,w+.32,1.69,3.10,2)
        s.box(0,2.17,.10,w-.26,.55,.093,COP,'pigment');s.label(0,2.22,.151,1.41,.438,5)
        if idx:
            for k in [-1,1]:
                x=1.50*k
                s.block(x,.4,.41,1.44,.10,.59,TM,'timber');s.solid(x,0,.41,1.32,.5,.54)
                for leg in [-1,1]:s.box(x+leg*.53,.025,.41,.083,.37,.34,DEEP,'metal')
            for x in [-.62,.66]:
                s.box(x,.01,.98,.46,.055,.29,DEEP,'metal');s.pipe((x,.06,.98),(x,.69,.98),.041,BRASS)
                s.box(x,.69,.98,.70,.06,.57,PALE,'stone',.12);s.solid(x,0,.98,.56,.73,.45)
                s.cup(x-.08,.75,.99)
        else:
            s.block(0,.04,.21,w-.23,.81,.41,'966552','timber')
            s.box(0,.85,.32,w-.06,.10,.63,CREAM,'stone')
            for j in range(9):
                x=-1.99+j*.48
                if j<5:
                    s.lathe(x,.95,.37,[(0,.148),(.019,.153)],CREAM,12,'pigment')
                    s.lathe(x,.972,.37,[(0,.112),(.054,.085),(.093,.03)],['d8ad77','bf7b50','baa369'][j%3],12,'pigment')
                else:s.vessel(x,.95,.33,.111,.24,1,[TEAL,CREAM,COP][j%3])
        for x in [-1.4,1.4]:s.pipe((x,2.87,.86),(x,2.51,.86),.012,DEEP);s.lamp(x,2.38,.86,.135,BRASS)
        s.finish()

def roof():
    s=Work('SunsetArbour',-54.4,16.4,-185,reach=130)
    # Continuous trellised arc, a back edge of raised herbs and open spaces for café guests.
    ribs=[(-6.1,-.62),(-3.35,-1.33),(.0,-1.45),(3.1,-1.02),(5.7,-.02)]
    def roof_pt(x,z,depth):
        return v(x,2.98+.11*x+.27*math.sin((x+6)*.27)+.30*math.sin(depth*math.pi*.78),z+depth*2.70)
    for x,z in ribs:
        s.block(x,.009,z,.32,.13,.40,STONE,'stone')
        s.block(x,.14,z,.16,2.01,.19,DARK,'timber')
        for dx,dep in [(-.33,0),(.32,.23),(0,.88)]:
            pts=[v(x,1.61,z),v(x+dx*.24,2.05,z+.24),v(x+dx*.72,2.41,z+.68*dep),roof_pt(x+dx,z,dep)]
            s.b.path(pts,.078,TM,'timber',8)
    def spine(x):return float(np.interp(x,[x for x,z in ribs],[z for x,z in ribs]))
    for dep in [0,.29,.64,1]:
        s.b.path([roof_pt(x,spine(x),dep) for x in np.linspace(-6.5,6.2,27)],.068,DARK if dep in [0,1] else TM,'timber',8)
    for j,x in enumerate(np.linspace(-6.45,6.17,45)):
        z=spine(x)
        pts=[roof_pt(x,z,depth)+UP*.06 for depth in np.linspace(-.05,1.06,8)]
        s.b.path(pts,.043,TM if j%4 else PALE,'timber',7)
    for j,(u,w) in enumerate([(-4.75,2.13),(-1.7,2.60),(1.55,2.32),(4.2,1.82)]):
        z=spine(u)
        plant_trough(s,u,z+.13,w,.40+(j%2)*.08,j*7)
    for j,(x,z) in enumerate([(-3.0,.97),(1.03,.96),(4.43,1.44)]):
        s.lounge(x,z,1.42,True);s.cup(x+.51,.473,z+.07)
    for j,x in enumerate([-4.75,-.86,3.04]):
        z=spine(x)+1.82;s.lathe(x,.02,z,[(0,.218),(.06,.21),(.12,.08)],DEEP,13,'metal')
        s.pipe((x,.10,z),(x,.54,z),.044,BRASS);s.lathe(x,.54,z,[(0,.34),(.045,.36)],PALE,20,'stone')
        s.drum(x,0,z,.28,.59);s.vessel(x,.587,z,.044,.076,1,CREAM)
    s.box(5.64,1.76,.01,1.01,.39,.075,DARK,'timber');s.label(5.64,1.77,.052,.95,.352,6)
    s.finish()

def house_fascias():
    # The fascia ties into the store's mapped facade. No supports, kiosks or
    # display bases are placed in the public through aisle or on the storefront centreline.
    for r in read('source/v17/brands.json'):
        if r['wing']!='C' or r['floor'] not in ('1F','2F','3F'):continue
        floor,block,n=r['store_id'].split('-')
        style=['CW','CNW','CNE','CE','CSE','CSW'].index(block)
        seed=int(n); floor_index=int(r['floor'][0])-1
        p=r['sign_position'];yaw=math.atan2(*r['normal'])
        s=Work('House_'+r['store_id'].replace('-','_'),p[0],[0.,5.525,10.875][floor_index],p[2],yaw,reach=58)
        c=['597c72','a66e62','748b98','6c8360','ad7964','927b66'][style]
        for side in [-1,1]:
            center=side*(4.4+.09*style);w=2.20+.13*((seed+style)%4)
            if block=='CSE' and floor_index==2 and n=='3':continue
            depth=.57+.11*((seed+floor_index)%3)
            if style%3==0:
                for x in [center-w*.48,center+w*.48]:
                    pts=[v(x,2.34,.065),v(x,2.69,.17),v(x,2.87,depth*.63),v(x,2.9,depth)]
                    s.b.path(pts,.037,c,'metal',7)
                for j in range(12):
                    x=center-w/2+(j+.5)*w/12
                    s.b.blade([v(x-.06,3.04,.015),v(x+.06,3.04,.015),v(x+.06,2.92,depth),v(x-.06,2.92,depth)],TM,'timber',.04)
                s.b.beam(v(center-w*.50,2.92,depth),v(center+w*.50,2.92,depth),.045,.045,BRASS,'metal',8)
            elif style%3==1:
                # Porcelain fan voussoirs define a deep arched window head.
                for j in range(18):
                    lo=j*math.pi/18;hi=(j+.91)*math.pi/18
                    pts=[v(center+scale*w*.54*math.cos(a),2.39+scale*.79*math.sin(a),.23) for a,scale in [(lo,.84),(lo,1),(hi,1),(hi,.84)]]
                    s.b.blade(pts,[c,CLAY,PALE][j%3],'stone',.38)
                s.box(center,3.13,.12,w*1.16,.14,.30,c,'stone')
            else:
                sail(s,center,.04,w,depth,3.08+.095*(seed%2),style+floor_index)
        if s.b.points:s.finish()


def market_portico():
    # Splayed glulam portals mark the threshold from the open-water garden to the orchard market.
    # The arch starts outside the path. Its daylight slot widens on the garden-facing side.
    s=Work('OrchardGate',29.30,0,-362.44,-.275,reach=120)
    def arch(z,t):
        a=math.pi*t
        return v(-3.05*math.cos(a)+.27*math.sin(a)*z,2.47+1.76*math.sin(a)+(.15+.18*math.sin(a))*z,z+.25*math.sin(2*a))
    def timber_arch(z,r,tilt):
        for sign in [-1,1]:
            x=3.05*sign
            s.block(x,0,z,.40,.15,.45,STONE,'stone')
            s.block(x,.15,z,.25,.34,.32,'685e4e','metal')
            s.block(x,.48,z,.205,2.04+z*.15,.25,TM,'timber')
            # Model the bolted steel shoes where the columns splay into the curved arch.
            for y in [.23,.39]:
                for side in [-1,1]:
                    s.b.beam(v(x-.135,y,z+side*.088),v(x+.134,y,z+side*.088),.024,.024,BRASS,'metal',8)
        for l,r1 in zip(np.linspace(0,1,37),np.linspace(0,1,37)[1:]):
            a,b=arch(z,l),arch(z,r1)
            normal_a=v(-math.cos(l*math.pi),math.sin(l*math.pi),0);normal_b=v(-math.cos(r1*math.pi),math.sin(r1*math.pi),0)
            # Laminated rectangular sections make the rings read as timber and not tubing.
            verts=[a-normal_a*r,a+normal_a*r,b+normal_b*r,b-normal_b*r]
            s.b.blade(verts,TM,'timber',.15)
            s.b.path([a+normal_a*r+v(0,0,.075),b+normal_b*r+v(0,0,.075)],.015,BRASS,'metal',5)
    timber_arch(-1.07,.097,0);timber_arch(.96,.115,0)
    for j in range(29):
        t=(j+.55)/29
        if .38<t<.58:continue
        a=arch(-1.19,t)+v(0,.095,0);b=arch(1.12,t+.006)+v(0,.111,0)
        s.b.path([a,(a+b)*.5+UP*.065,b],.037,TM,'timber',7)
    for lo,hi in [(.08,.32),(.65,.89)]:
        def sailp(t,z):
            return arch(z,t)+UP*(.040+.16*math.sin((z+1.05)/2.1*math.pi)*math.sin((t-lo)/(hi-lo)*math.pi))
        for j in range(8):
            t=lo+(hi-lo)*j/8;t1=t+(hi-lo)/8
            for k in range(5):
                z=-1.04+.40*k
                s.b.blade([sailp(t,z),sailp(t1,z),sailp(t1,z+.4),sailp(t,z+.4)],['a7875a','beab7b','c4b186'][j%3],'pigment',.016)
    s.finish()
    # The opposite approach has a single folded, asymmetric cupola. Its centre stays open.
    s=Work('WaterPortal',72.5,0,-343.2,-1.17,reach=115)
    for x,z in [(-2.43,-.45),(2.56,.65)]:
        s.block(x,0,z,.36,.11,.47,STONE,'stone')
        s.block(x,.11,z,.185,2.64,.22,'74877b','metal')
        for sign in [-1,1]:
            s.b.path([v(x,2.04,z),v(x*.85,2.58,z+.34*sign),v(x*.68,3.08,z+.87*sign)],.057,'8b8f71','metal',8)
    def fold(x,z):
        return v(x,3.22+.62*math.cos(x*.49)+.24*math.sin(z*1.5+x*.2)+z*.16,z)
    for j in range(24):
        a=-3.21+j*.27;b=a+.27
        radius=lambda x:max(.18,1-(x/3.45)**2)**.56
        for side in [-1,1]:
            z0=.12*side;z1=side*1.65*radius(a);z2=side*1.65*radius(b)
            pts=[fold(a,z0),fold(b,z0),fold(b,z2),fold(a,z1)]
            s.b.blade(pts,['7e9b8a','91ab96','829b89'][j%3],'metal',.048)
            s.b.beam(pts[3],pts[2],.036,.036,BRASS,'metal',7)
            if j%2==0:s.b.beam(pts[0]-UP*.065,pts[3]-UP*.065,.046,.038,TM,'timber',7)
    s.finish()

def kiln_arcade():
    ax,az=-154.351081,-337.887295;u=(.216930,.976187);n=(-u[1],u[0]);yaw=math.atan2(n[0],n[1])
    for j,(start,end) in enumerate([(0.85,12.95),(13.00,24.75),(24.80,34.84)]):
        mid=(start+end)/2;w=end-start;s=Work('BakerArcade'+str(j+1),ax+u[0]*mid,-5.35,az+u[1]*mid,yaw,reach=75)
        # Real underside of the public slab is 4.97 m over the shop datum.
        # Raised, ventilated tile vault mounted above the existing window boxes.
        def arch(x,t):
            return v(x,4.61-.87*(1-math.cos(math.pi*.50*t)),.035+1.80*math.sin(math.pi*.50*t))
        for rib,x in enumerate(np.linspace(-w*.5,w*.5,max(5,round(w/1.8)+1))):
            line=[arch(x,t) for t in np.linspace(0,1,19)]
            s.b.path(line,.056,BRASS,'metal',7)
            s.box(x,3.39,.06,.115,.45,.20,TM,'timber')
            s.b.beam(v(x,3.48,.10),arch(x,.78)-UP*.045,.041,.035,DARK,'metal',8)
            if rib%2==0:
                s.b.beam(v(x,4.032,1.22),v(x,3.45,1.22),.015,.015,BRASS,'metal',6)
                s.lamp(x,3.315,1.22,.19,'b7996d')
        for t0,t1 in [(0,.20),(.23,.45),(.48,.68),(.70,.87),(.88,1)]:
            for xx in np.linspace(-w*.5,w*.5,int(w/.68)+1)[:-1]:
                lx=xx+.014;rx=min(w*.5-.01,xx+w/int(w/.68)-.014)
                pts=[arch(lx,t0),arch(rx,t0),arch(rx,t1),arch(lx,t1)]
                s.b.blade(pts,[PALE,'b88d6e','d1ab82','c19575','99745d'][int(t0*5)],'stone',.06)
        s.finish()

def paving():
    # Cut wear surfaces to certified public floor before tessellating. They are
    # a wearing course over the existing collider, not new walkable slabs.
    navs=read('source/v30/navigation/index.json')
    for label,ox,y,oz,width,depth,angle,palette in [
            ('2F',28.0,5.525,-198.09,55.,3.94,0,['bcb9a0','c4c1aa','aea994','cbc6af']),
            ('3F',36.2,10.875,-197.36,36.5,3.6,0,['be9c85','c6aa90','b18d78','d2b49c']),
            ('RF',-52.3,16.4,-184.92,24.0,8.8,-.09,['c6b18e','cebc9e','b9a68d','d3c3aa'])]:
        geo=read(navs['normal-C-'+label][6:])
        pub=unary_union([Polygon(poly[0],poly[1:]).buffer(0) for poly in geo['walk_polygons']])
        pub=affinity.translate(pub,-ox,-oz).buffer(-.10)
        cap=min(depth/2,width/3)
        court=box(-width/2+cap,-depth/2+cap,width/2-cap,depth/2-cap+.04).buffer(cap,quad_segs=11)
        pub=pub.intersection(affinity.rotate(court,angle*180/math.pi))
        lift=.017 if label=='RF' else .010
        s=Work('WearingCourse'+label,ox,y,oz,reach=74)
        fields=[(pub,palette[2],.0)]
        border=pub.boundary.buffer(.072)
        fields.append((border.intersection(pub),BRASS,.0015))
        step=(.66 if label=='RF' else .69);span=(1.42 if label=='3F' else 1.16)
        rnd=random.Random(34)
        for row,z in enumerate(np.arange(-depth*.68,depth*.68,step)):
            for x in np.arange(-width*.55,width*.55,span):
                a=x+(row%2)*span*.50
                unit=box(a+.010,z+.010,a+span-.010,z+step-.010)
                piece=affinity.rotate(unit,angle*180/math.pi,origin=(0,0)).intersection(pub)
                if piece.area<.001:continue
                fields.append((piece,palette[rnd.randrange(4)],.001))
        if label=='RF':
            # Concentric brass/green compass traces lead from the existing café to the arbour.
            for r in [1.52,1.59,2.51,2.58,3.85]:
                band=Point(-2.85,.05).buffer(r,quad_segs=32).boundary.buffer(.018).intersection(pub)
                fields.append((band,TEAL if r in [2.51,2.58] else BRASS,.004))
        for patch,col,dy in fields:
            if patch.is_empty or patch.area<.00001:continue
            for tri in constrained_delaunay_triangles(patch).geoms:
                q=[v(x,lift+dy,z) for x,z in list(tri.exterior.coords)[:-1]]
                if np.cross(q[1]-q[0],q[2]-q[0])[1]<0:q.reverse()
                s.b.face(q,col,'stone')
        s.finish()


def grape_train(s,start,end,seed):
    """A lignified climbing vine trained along a real trellis, with folded serrated leaves."""
    rng=random.Random(seed);a,b=v(*start),v(*end);axis=b-a
    tangent=axis/max(np.linalg.norm(axis),.001);side=np.cross(tangent,UP)
    if np.linalg.norm(side)<.01:side=v(1,0,0)
    side=side/np.linalg.norm(side)
    spine=[a+axis*t+side*.071*math.sin(t*11+seed)+UP*.042*math.sin(t*17) for t in np.linspace(0,1,17)]
    s.b.path(spine,.018, '71663e','pigment',5)
    for j,base in enumerate(spine[1:-1]):
        flip=1 if j%2 else -1;outer=side*flip
        branch=base+outer*rng.uniform(.24,.44)+UP*rng.uniform(-.30,.15)
        s.b.beam(base,branch,.011,.006,'7b7950','pigment',5)
        for k in range(3):
            base2=base+(branch-base)*(.42+.24*k);g=outer*.6+tangent*(k-1)*.64+UP*rng.uniform(-.46,-.08)
            g=g/np.linalg.norm(g);ac=np.cross(g,UP);ac=ac/max(np.linalg.norm(ac),.01)
            l=rng.uniform(.16,.30);ww=l*rng.uniform(.44,.64)
            tip=base2+g*l;ridge=base2+g*l*.46+UP*.037
            cc=rng.choice(['528354','679357','699963','83a866','487952']);cd=rng.choice(['8cae70','7ca460','6f9663'])
            for sign,colour in [(-1,cc),(1,cd)]:
                outline=[base2,base2+g*l*.10+ac*ww*.72*sign,base2+g*l*.31+ac*ww*.56*sign,base2+g*l*.4+ac*ww*sign,base2+g*l*.51+ac*ww*.69*sign,base2+g*l*.65+ac*ww*.80*sign,tip]
                for q,r in zip(outline,outline[1:]):s.b.face([q,r,ridge],colour,'pigment')
        if j%5==2:
            top=branch-UP*.018
            for k in range(6):
                y=.046*k;r=.038*(1-k*.10)
                s.lathe(top[0]+.019*math.sin(k*2.29),top[1]-y,top[2]+.023*math.cos(k*2.29),[(0,r*.44),(.018,r),(.042,r*.4)],['947b9a','b8a0b5','8e88a3'][k%3],6,'pigment')

def water_belvedere(east_exit=False):
    s=Work('ReedBelvedere',43.55,0,-330.20,reach=94)
    # The platform starts on the north side of the existing boardwalk. It oversails
    # the old green bank, preserving both watercourse and the original through path.
    def height(z):return .807+max(0.,min(1,z/5.42))*.234
    def width(z):
        return 1.06+.85*max(0,min(1,(z-2.89)/1.16))
    # Surveyed deck meets the old wear layer at y=.808. First board sits flush.
    for j in range(39):
        z=-.095+j*.157;zz=z+.153;a=width(z);b=width(zz)
        floorpts=[v(-a,height(z),z),v(-b,height(zz),zz),v(b,height(zz),zz),v(a,height(z),z)]
        s.b.face(floorpts,['b89a72','c6aa82','bda17a','b59873'][j%4],'timber')
        for side in [-1,1]:
            aa=side*a;bb=side*b;s.b.blade([v(aa,height(z)-.104,z),v(bb,height(zz)-.104,zz),v(bb,height(zz),zz),v(aa,height(z),z)],PALE,'timber',.032)
    # Smooth continuous bearing surface and closed fascia share the deck's precise profile;
    # seams remain visual so the player camera never bobs on them.
    for z0,z1 in zip([-.095,0,2.89,4.05,5.42],[0,2.89,4.05,5.42,6.02]):
        a,b=width(z0),width(z1)
        corners=[v(-a,height(z0),z0),v(-b,height(z1),z1),v(b,height(z1),z1),v(a,height(z0),z0)]
        for tri in [[0,2,1],[0,3,2]]:s.b.ground.extend([corners[i].tolist() for i in tri])
    for z in [.32,2.80,4.12,5.88]:
        for side in [-1,1]:
            if east_exit and side==1 and z==4.12:continue
            x=side*(width(z)-.065);y=height(z)
            s.b.beam(v(x,-.015,z),v(x,y-.06,z),.086,.085,'6b6754','metal',8)
            s.b.beam(v(x,y,z),v(x,y+1.02,z),.031,.032,BRASS,'metal',8)
            s.block(x,y+.01,z,.087,1.0,.088,'65877a','metal')
    for side in [-1,1]:
        knots=[.32,2.8] if east_exit and side==1 else [.32,2.8,4.12,5.88]
        for h,r,col in [(.34,.014,BRASS),(.66,.014,BRASS),(1.01,.046,TM)]:
            pts=[v(side*(width(z)-.065),height(z)+h,z) for z in knots]
            s.b.path(pts,r,col,'timber' if h>.95 else 'metal',7)
        for z0,z1 in zip(knots,knots[1:]):
            # A narrow glass infill is physically backed by the visible two-wire screen,
            # with the collider rotated by the actual edge rather than a rectangular envelope.
            a=v(side*(width(z0)-.065),height(z0)+.06,z0);b=v(side*(width(z1)-.065),height(z1)+.06,z1)
            c=b+UP*.91;d=a+UP*.91
            for tri in [[a,b,c],[a,c,d]]:s.b.ground.extend([p.tolist() for p in tri])
            for k in range(1,4):
                t=k/4;p=a+(b-a)*t;s.b.beam(p,p+UP*.93,.009,.009,BRASS,'metal',5)
    z=5.88;a=width(z)-.064
    for h,r,col in [(.34,.018,BRASS),(.66,.018,BRASS),(1.01,.05,TM)]:s.b.beam(v(-a,height(z)+h,z),v(a,height(z)+h,z),r,r,col,'metal' if h<.9 else 'timber',9)
    for x in np.linspace(-a,a,15):s.b.beam(v(x,height(z)+.055,z),v(x,height(z)+.996,z),.01,.01,BRASS,'metal',6)
    s.solid(0,height(z)+.045,z,2*a,.95,.068)
    s.finish()

def remote_prospects():
    records=read('authoring/v43/resort/prospects.json')
    district_ids=['CW','CNW','CNE','CE','CSE','CSW']
    for r in records:
        label,block=r['id'].split('_');idx=district_ids.index(block)
        s=Work('Prospect_'+r['id'],r['x'],r['y'],r['z'],r['yaw'],reach=55)
        if label=='2F':
            # Glasshouse bay, single-sided hanging garden. Floor and forecourt remain open.
            plant_trough(s,0,-.24,3.18,.46,idx+32)
            for x in [-1.43,1.43]:
                s.block(x,0,-.37,.14,2.27,.16,TEAL,'metal')
                points=[v(x,1.88,-.37),v(x,2.36,-.37),v(x,2.58,-.16),v(x,2.63,.16),v(x,2.59,.50)]
                s.b.path(points,.036,BRASS,'metal',8)
            for j,(z,y) in enumerate([(-.36,2.35),(-.18,2.54),(.11,2.63),(.50,2.59)]):
                s.b.beam(v(-1.55,y,z),v(1.55,y,z),.026,.026,BRASS,'metal',7)
            for j in range(8):
                x=-1.43+.41*j;s.b.blade([v(x,2.49,-.23),v(x+.22,2.49,-.23),v(x+.22,2.62,.12),v(x,2.62,.12)],'9db299','pigment',.020)
            for x in [-1.42,1.38]:grape_train(s,(x,.58,-.31),(x,2.34,-.29),idx+4)
            grape_train(s,(-1.45,2.30,-.27),(1.35,2.41,-.27),idx+7)
        else:
            # Join little reading galleries and lookouts to the shoulder of the deck.
            # A pass lives on the street side, and the opening is oriented toward the aisle.
            color=['466e64','a36555','48757c','867052','60795f','835e57'][idx]
            for x in [-1.44,1.44]:
                s.block(x,0,-.36,.26,.12,.37,STONE,'stone');s.block(x,.12,-.36,.10,2.15,.14,DEEP,'metal')
            if label=='3F':
                s.lounge(-.54,-.21,1.45,True);s.cafe_table(.72,-.08,.32)
            else:
                s.lounge(.35,-.15,1.60,True);s.reed(-1.12,.43,-.14,.60,idx)
                s.lathe(-1.12,.0,-.14,[(0,.17),(.06,.20),(.39,.24),(.43,.25)],PALE,18,'stone');s.drum(-1.12,.0,-.14,.20,.43)
            for j,(lo,hi) in enumerate(zip(np.linspace(-1.60,1.60,17),np.linspace(-1.60,1.60,17)[1:])):
                def q(x,t):
                    crest=math.sin((x+1.6)/3.2*math.pi)
                    return v(x,2.33+.21*crest+.14*math.sin(t*math.pi)-.10*t,-.46+t*.98)
                for m in range(3):
                    t=m/3
                    s.b.blade([q(lo,t),q(hi,t),q(hi,t+1/3),q(lo,t+1/3)],color if j%5 else PALE,'pigment',.027)
                if j%4==0:s.b.beam(q(lo,0)-UP*.025,q(lo,1)-UP*.025,.026,.025,TM,'timber',7)
            for x in [-1.44,1.44]:s.b.beam(v(x,1.84,-.36),v(x,2.29,.38),.037,.028,BRASS,'metal',8)
        s.finish()


def stone_maps():
    """Periodic cut-limestone: 1.2m wear samples, mineral grain, pinholes, normal + roughness."""
    dims=256;rng=np.random.default_rng(43048);yy,xx=np.mgrid[0:dims,0:dims]
    ky=np.fft.fftfreq(dims)*dims;kx=np.fft.fftfreq(dims)*dims
    wave=np.sqrt(ky[:,None]**2+kx[None,:]**2)
    def texture(cut):
        arr=np.fft.ifft2(np.fft.fft2(rng.normal(0,1,(dims,dims)))*np.exp(-.5*(wave/cut)**2)).real
        return (arr-arr.mean())/arr.std()
    clouds=texture(4.2);stone=texture(19);grain=texture(58);micro=rng.normal(0,1,(dims,dims))
    vein=np.exp(-np.square((stone+clouds*.64)*3))*3.4
    channel=239+3.2*clouds+3.65*stone+3.2*grain-8.*np.maximum(grain-1.6,0)-vein
    rgb=np.stack([channel+1.6,channel+.2,channel-2.5],axis=2)
    Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(STAGE/'stone_color.png')
    depth=.25*clouds+.59*stone+.36*grain-np.maximum(micro-1.45,0)*.65
    gx=(np.roll(depth,-1,1)-np.roll(depth,1,1))*.30
    gy=(np.roll(depth,-1,0)-np.roll(depth,1,0))*.30
    normals=np.stack([-gx,gy,np.ones_like(gx)],axis=2);normals/=np.sqrt((normals**2).sum(2))[:,:,None]
    Image.fromarray(np.uint8(np.clip((normals*.5+.5)*255,0,255))).save(STAGE/'stone_normal.png')
    Image.fromarray(np.uint8(np.clip(179+9*grain+6*stone,145,215)),'L').save(STAGE/'stone_rough.png')

def shrub(s,x,y,z,h,seed):
    rng=random.Random(seed)
    for arm in range(8):
        th=arm*2.40+rng.uniform(-.19,.19);rad=v(math.cos(th),0,math.sin(th));side=v(-rad[2],0,rad[0])
        start=v(x,y,z)+rad*.026
        scale=h*rng.uniform(.56,1.14)
        crown=start+rad*(.12+.17*(arm%3))*h+UP*scale
        mid=start+rad*.09*h+UP*scale*.54
        s.b.path([start,mid,crown],.013*h,'79694d','pigment',5)
        for n in range(1,8):
            t=n/8;stem=mid+(crown-mid)*t
            amount=.10+.08*math.sin(t*math.pi)
            for sign in [-1,1]:
                tip=stem+side*sign*amount*h+rad*.051*h+UP*.046*h
                center=(tip+stem)*.50
                full=h*(.058+.017*math.sin(n*2))*max(.48,math.sin(t*math.pi))
                pa=center+rad*full;pb=center-rad*full;crease=center+UP*.023*h
                col=rng.choice(['4f785a','6e8e63','759766','789575','68896c','5e8568'])
                for tri,c in [([stem,pa,crease],col),([pa,tip,crease],col),([tip,pb,crease],'8caa79'),([pb,stem,crease],'76976e')]:s.b.face(tri,c,'pigment')
        if seed%3:
            for i in range(5):
                a=i*math.tau/5;center=crown+v(math.cos(a)*.036*h,.018*h,math.sin(a)*.036*h)
                for j in range(4):
                    a0=j*math.tau/4+a;d=v(math.cos(a0),0,math.sin(a0));side2=v(-d[2],0,d[0])
                    pts=[center,center+d*.018*h+side2*.025*h,center+d*.047*h+UP*.019*h,center+d*.018*h-side2*.025*h]
                    s.b.face(pts,['e4d9bd','f2e7d0','c8bfcb','e0cca9'][(i+seed)%4],'pigment')

if __name__=='__main__':
    atlas();stone_maps();bakery();rain();orchard();arch_walk();deck_cafe();roof();house_fascias();market_portico();kiln_arcade();paving();water_belvedere();remote_prospects()
    write(STAGE/'works.json',works)
    write(STAGE/'inventory.json',[{k:w[k] for k in ('id','pos','yaw','reach','triangles','bounds')} for w in works])
    print(len(works),'work packages',sum(w['triangles'] for w in works),'triangles')
