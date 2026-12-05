"""Metric, site-specific architecture; exported cells are streamed by the normal game."""
import json, math, sys
from pathlib import Path
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'authoring/v43/horology'))
from model import Builder, v, UP, unit, section, sweep

WOOD,CREAM,GREEN,BRASS,DARK='99704e','ede0bc','23554d','bb945d','343939'
STAGE=Path(sys.argv[1])
STAGE.mkdir(parents=True,exist_ok=True)

class Cell(Builder):
    def __init__(self,name,pos,yaw=0,reach=28):
        super().__init__(STAGE,name,pos,yaw,reach)
        self.boxes=[];self.spots=[]
    def box(self,x,y,z,w,h,d,col,mat='matte'):
        a,b,c=w/2,h/2,d/2
        points=[v(x+i*a,y+j*b,z+k*c) for k in (-1,1) for j in (-1,1) for i in (-1,1)]
        for ids in [(4,5,7,6),(1,0,2,3),(0,4,6,2),(5,1,3,7),(6,7,3,2),(0,1,5,4)]:
            self.face([points[i] for i in ids],col,mat)
    def line(self,points,w,d,color,material='metal',axis=(0,0,1)):
        sweep(self,np.array(points),section(w,d,min(w,d)*.19),v(*axis),color,material)
    def print_panel(self,x,y,z,w,h,tile):
        col,row=tile%4,tile//4
        uv=[((col+a)/4,(row+b)/3) for a,b in [(0.002,.997),(.998,.997),(.998,.003),(.002,.003)]]
        self.face([v(x-w/2,y-h/2,z),v(x+w/2,y-h/2,z),v(x+w/2,y+h/2,z),v(x-w/2,y+h/2,z)],'ffffff','print',uv=uv)
    def spec(self):
        return self.write()|{'boxes':self.boxes,'spots':self.spots}
    def sphere(self,p,r,sc,col,kind='matte',pear=False):
        # Smooth vertex normals across shared rings, not faceted stacked discs.
        nseg,nlat=12,9
        def vertex(i,j):
            a=i*math.tau/nseg; h=-math.pi/2+math.pi*j/nlat
            shrink=(1-.33*math.sin(h)) if pear else 1.
            n=v(math.cos(h)*math.cos(a),math.sin(h),math.cos(h)*math.sin(a))
            q=p+r*n*sc*v(shrink,1,shrink)
            return q,unit(n/sc)
        vs,indices,table=self.surfaces[kind]
        import struct
        rr,gg,bb=bytes.fromhex(col)
        for j in range(nlat):
            for i in range(nseg):
                loop=[]
                for a,b in [(i,j),(i,j+1),(i+1,j+1),(i+1,j)]:
                    q,n=vertex(a,b)
                    shade=.84+.16*(n[1]+1)/2
                    data=struct.pack('<8f4B',*q,*n,a/nseg,b/nlat,round(rr*shade),round(gg*shade),round(bb*shade),255)
                    if data not in table:table[data]=len(vs);vs.append(data);self.points.append(q)
                    loop.append(table[data])
                if j+1<nlat:indices.extend([loop[0],loop[2],loop[1]])
                if j>0:indices.extend([loop[0],loop[3],loop[2]])

def bookstore_front():
    s=Cell('OriennePortal',[325.5,0,-64.85],reach=40)
    # Two returns fit the solid frontage outside the existing five-metre doorway.
    for side in (-1,1):
        for i in range(13):
            t=i/12
            x=side*(3.48+1.68*t)
            curve=[v(x,.11,.01),v(x,2.03,.015),v(x-side*.17,2.51,.09),
                   v(x-side*.43,2.96,.30),v(x-side*.95,3.63+.22*t,.51),
                   v(x-side*(1.31+.16*t),4.12+.23*t,.73)]
            # A rising fan of laminated book leaves. A dark arris makes each fold legible.
            s.line(curve,.13,.23,WOOD if i%4 else 'c8ae82','wood')
            s.line([p+v(0,0,.12) for p in curve],.019,.016,'d2b582','metal')
        s.box(side*4.35,.14,.02,1.87,.23,.28,'41443b','stone')
        s.boxes.append([side*4.34,1.04,.03,1.85,2.08,.29])
    # A thin backlit fascia bridges the public opening, high above walking height.
    for z in (.0,.82):
        s.line([v(x,4.20+.23*(x/7.6)**2,z) for x in np.linspace(-7.6,7.6,29)],.14,.14,BRASS)
    for x in np.linspace(-7.52,7.52,47):
        y=4.20+.23*(x/7.6)**2
        section_points=[v(x,y,-.06),v(x,y+.025,.15),v(x,y+.137,.55),v(x,y+.16,.86)]
        s.line(section_points,.115,.074,CREAM if abs(x)%1>.22 else 'b59065','wood',(1,0,0))
    # A shallow timber panel lies on the surveyed solid wall, beside the entrance.
    for x in (-8.7,7.5):
        s.box(x,1.76,.00,2.15,2.72,.16,'304540','matte')
        s.print_panel(x,1.83,.09,1.91,1.44,6)
        for off in (-1.03,1.03):s.box(x+off,1.76,.105,.034,2.67,.036,BRASS,'metal')
        s.box(x,3.06,.16,2.18,.055,.21,'f1dcb7','lamp')
    return s

def book(s,x,y,z,w,h,t,tile,spine=False):
    s.box(x,y+h/2,z,w,h,t,'554438','matte')
    s.box(x,y+h/2+.001,z,w*.93,h,t*.86,'d7c8a8')
    if not spine:s.print_panel(x,y+h/2,z+t/2+.001,w,h,tile)
    else:
        color=['c4ab7c','43574d','933e37','c78b57','694857','2c444b'][tile%6]
        s.box(x,y+h/2,z+t/2,w,h,.007,color)
        for q in [.20,.82]:s.box(x,y+h*q,z+t/2+.004,w*.85,.008,.005,'cbad78','metal')

def bookwall():
    s=Cell('OrienneBindery',[317.55,0,-81.84],reach=23)
    # Rear sales partition at -81.9; keep the working door at world X 316.6..318.45.
    for cx,w in [(-3.07,3.13),(1.80,1.52)]:
        s.box(cx,1.58,.08,w,3.10,.18,'314641')
        s.box(cx,.15,.24,w,.26,.46,'5a453b','wood')
        s.boxes.append([cx,1.48,.24,w,2.96,.48])
        for sign in (-1,1):
            x=cx+sign*(w*.5-.075)
            s.box(x,1.49,.25,.105,2.91,.47,WOOD,'wood')
            s.box(x,1.49,.49,.031,2.91,.034,BRASS,'metal')
        for tier in range(5):
            y=.32+tier*.52
            s.box(cx,y,.27,w-.10,.052,.48,'a27b57','wood')
            s.box(cx,y-.043,.47,w-.12,.019,.025,'e9d4a5','lamp')
            count=math.floor((w-.20)/.27);step=(w-.19)/count
            for i in range(count):
                x=cx-w/2+.095+(i+.5)*step
                if (i+tier)%4==2:
                    for j in range(3):
                        book(s,x+(j-1)*.061,y+.027,.32,.053,.27+.018*(j%2),.19,(i+j+tier)%6,True)
                else:
                    book(s,x,y+.027,.31,step*.78,.30+((i+tier)%3)*.032,.052,(i+2*tier)%6)
    # Wall-spanning cornice and a paper-fold relief clear the staff door below.
    for i in range(41):
        x=-5.7+i*.29
        y=3.33+.24*math.cos(x*.77)
        s.line([v(x,4.27,.04),v(x,4.10,.29),v(x,y+.16,.58),v(x,y,.55)],.18,.085,
               ['c8a577','e8d3a4','af885b','cfac72'][i%4],'wood',(1,0,0))
    s.box(0,2.97,.28,2.65,.61,.15,GREEN)
    s.print_panel(0,2.98,.363,1.02,.58,6)
    for x in (-1.08,1.08):s.box(x,2.98,.364,.24,.018,.014,BRASS,'metal')
    s.spots=[[-3.05,3.25,.67,-3.05,1.36,.22],[1.86,3.22,.67,1.86,1.36,.22]]
    return s

def observatory():
    s=Cell('MeridianWeave',[0,0,5.51],reach=85)
    # Four suspension cables return to each surveyed crossbow at z +/-7.90.
    # The east/west banks flank the four moving dials; the middle stays open.
    for side in (-1,1):
        for idx in range(16):
            z=-7.15+idx*.95
            outer=10.85-.23*math.cos(z*.6)
            inner=4.1+.56*math.cos(z*.43+side*.4)
            path=[]
            for j in range(22):
                t=j/21
                x=side*(outer*(1-t)+inner*t)
                y=13.78-2.43*t-1.32*math.sin(t*math.pi)+.63*math.sin(z*.47+t*.9)
                path.append(v(x,y,z+.54*math.sin(t*math.pi+z*.21)))
            # Folded, perforated louvers in the colours of the four seasons.
            cl=['c59b5e','9d6b45','c9ac74','9b8354'][idx%4]
            for j,(p,q) in enumerate(zip(path,path[1:])):
                t=(j+.5)/(len(path)-1)
                wid=.12+.252*math.sin(t*math.pi)**.68
                ridge=UP*(.10+.15*math.sin(t*math.pi))
                for sg in (-1,1):
                    outer_edge=v(0,0,sg*wid)
                    a=[p+ridge,q+ridge,q+outer_edge,p+outer_edge]
                    s.blade(a,cl if sg==1 else ['827b5c','768572','997957','668074'][idx%4],'silk',.023)
            s.line(path,.031,.040,'e1c191','metal')
            for j in (0,14):
                p=path[j];top=v(side*(10.86 if j==0 else 6.09),14.32 if j==0 else 14.58,p[2])
                s.beam(p,top,.014,.014,DARK,'metal',6)
        for x,yy in [(side*10.86,14.32),(side*6.09,14.58)]:
            s.beam(v(x,yy,-7.91),v(x,yy,7.91),.062,.062,'675744','metal',10)
            for z in [-7.9,7.9]:
                roof=13.76+1.31*(1-(x/11.72)**2)
                s.beam(v(x,yy,z),v(x,roof,z),.083,.083,BRASS,'metal',10)
    return s

def crate(s,x,y,z,w,d):
    s.box(x,y+.034,z,w,.068,d,'806044','wood')
    for sign in (-1,1):
        for tier in range(2):
            s.box(x,y+.07+tier*.081,z+sign*d/2,w,.058,.026,'a8855b','wood')
        s.box(x+sign*w/2,y+.106,z,.028,.168,d,'90704d','wood')
        for rear in (-1,1):
            s.box(x+sign*(w*.5-.033),y+.105,z+rear*(d*.5-.038),.042,.22,.044,'765638','wood')

def greengrocer():
    s=Cell('OrchardWindow',[23.25,0,-183.675],-math.pi/2,reach=73)
    # Glazing and its protecting collision occupy the same plane as the previous window.
    s.box(0,1.96,-.735,8.52,2.36,.09,'254d40')
    s.box(0,.869,-.32,8.55,.145,.77,'bca783','stone')
    for x in (-4.22,0,4.22):s.box(x,2.01,.016,.073,2.18,.12,'987b54','metal')
    for x in (-2.11,2.11):
        s.box(x,3.11,-.31,4.19,.12,.75,GREEN)
        s.face([v(x-2.055,.936,.018),v(x+2.055,.936,.018),v(x+2.055,3.097,.018),v(x-2.055,3.097,.018)],'ffffff','glass')
    s.boxes.append([0,2.014,-.005,8.43,2.159,.046])
    # Terraced glazed tile in the base, with set-back sides and a raised backsplash.
    s.box(0,1.0,-.30,8.38,.14,.72,'cec3a4','stone')
    for row in range(2):
        for col in range(37):
            x=(col-18)*.224
            s.box(x,1.10+.137*row,-.616,.212,.124,.045,
                  ['c8bca2','c8c7a0','d8cdb0','b3bea2'][(col+row*3)%4],'glaze')
    s.box(0,1.40,-.53,8.36,.073,.29,'ac825a','wood')
    for x in (-3.72,-1.87,0,1.87,3.72):
        s.box(x,2.60,-.64,.04,.67,.07,'91744f','metal')
        s.box(x,2.84,-.54,.55,.053,.23,'d0b488','metal')
        s.box(x,2.811,-.51,.45,.014,.16,'f7db9d','lamp')
    s.print_panel(0,2.18,-.67,1.39,1.04,7)
    for sign in (-1,1):
        for i in (0,1):
            x=sign*(1.45+i*1.53)
            s.print_panel(x,2.10,-.68,.86,.65,8+(i+(1 if sign<0 else 0))%3)
    rng=np.random.default_rng(8642)
    palettes=[['df8a2f','da7827','da9a36'],['a2ac60','b5b961','95a352'],['ad4530','bb563b','ab4233']]
    for i in range(8):
        x=(i-3.5)*1.025
        for upper in (False,True):
            y,z=(1.449,-.48) if upper else (1.08,-.215)
            crate(s,x,y,z,.95,.27 if upper else .31)
            cat=(i+int(upper))%3
            for j in range(12):
                scale=rng.uniform(.073,.099)
                xx=x+(j%5-2)*.169+rng.uniform(-.014,.014)
                zz=z+(j//5-.80)*.084
                yy=y+.103+(j//10)*.092
                p=v(xx,yy,zz)
                s.sphere(p,scale,v(1,1.43 if cat==1 else .92,1),palettes[cat][j%3],'fruit',pear=cat==1)
                if (j+i)%3==0:
                    stem=p+v(.009,scale*(1.36 if cat==1 else .87),0)
                    s.beam(stem,stem+v(.012,.036,-.007),.006,.003,'6d5740','wood',6)
                    s.blade([stem,stem+v(-.04,.032,.012),stem+v(-.07,.043,.011),stem+v(-.035,.010,-.013)],'667d47','matte',.002)
            if not upper:
                s.box(x+.28,y+.21,z+.161,.165,.095,.015,'f0dec0')
                s.print_panel(x+.28,y+.21,z+.17,.16,.092,8+cat)
    # Sewn canvas canopy with curved battens and a separate hanging scalloped valance.
    # The lowest point over the outdoor walk is 2.74 m above its floor.
    for i in range(25):
        start=-4.48+i*8.96/25; end=start+8.96/25
        color='e6d3a0' if i%2==0 else 'a45635'
        profile=[(-.06,3.48),(.22,3.465),(.43,3.398),(.62,3.28),(.74,3.13),(.80,3.008)]
        for (za,ya),(zb,yb) in zip(profile,profile[1:]):
            s.blade([v(start,ya,za),v(end,ya,za),v(end,yb,zb),v(start,yb,zb)],color,'silk',.016)
        for j in range(8):
            def scallop(t):return v(start+(end-start)*t,2.91-.158*math.sin(math.pi*t)**.80,.80)
            a,b=j/8,(j+1)/8
            s.blade([v(start+(end-start)*a,3.015,.80),scallop(a),scallop(b),v(start+(end-start)*b,3.015,.80)],color,'silk',.014)
        if i%4==0:
            s.path([v(start,y-.044,z) for z,y in profile],.022,'785e40','metal',7)
    for x in [-4.38,-2.22,0,2.22,4.38]:
        s.line([v(x,2.71,.04),v(x,3.00,.70),v(x,3.14,.72)],.057,.046,'43584a','metal',(1,0,0))
    s.spots=[[-2.05,2.83,-.09,-2.05,1.22,-.33],[2.05,2.83,-.09,2.05,1.22,-.33]]
    return s

def lantern_gallery():
    s=Cell('PaperLanternWalk',[344,0,-60.2],reach=42)
    # The surveyed concrete soffit is at 5.14–5.30 m; ties enter the slab.
    # The curved spine follows the walking direction, leaving the shop signs clear.
    qs=np.linspace(-17.5,17.5,71)
    def lane(x):return .123*x+.22*math.sin(x*.14)
    s.line([v(x,4.87,lane(x)) for x in qs],.065,.09,'61503d','metal',(0,0,1))
    for x in [-16,-12,-7,-3,2,7,11,16]:
        s.beam(v(x,4.88,lane(x)),v(x,5.32,lane(x)),.033,.033,'787367','metal',8)
    for i,(cx,l,w,dip) in enumerate([(-12.7,3.65,1.80,.39),(-4.6,3.70,1.38,.48),
                                      (4.1,4.20,1.79,.53),(13.1,3.82,1.48,.40)]):
        cz=lane(cx)
        for k in range(64):
            a=k*math.tau/64;b=(k+1)*math.tau/64
            def outline(t,rad,height,crease):
                wave=crease*(.5+.5*math.cos(32*t))
                return v(cx+l*math.cos(t)*(rad+wave*.014),height+wave*.105+.104*math.sin(t*2+i*.45),
                         cz+w*math.sin(t)*(rad+wave*.023)+.10*l*math.cos(t)*rad)
            for inner,outer,yi,yo in [(0.32,.49,4.50-dip,4.54-dip),(.49,.80,4.54-dip,4.60-dip*.55),(.80,1.,4.60-dip*.55,4.66)]:
                col=['ccaa77','e6d3a3','b89060','e1c591'][(i+k)%4]
                pts=[outline(a,inner,yi,1),outline(b,inner,yi,1),outline(b,outer,yo,1),outline(a,outer,yo,1)]
                s.blade(pts,col,'parchment',.018)
            edge=[outline(t,1,4.66,1) for t in (a,b)]
            s.beam(edge[0],edge[1],.027,.027,BRASS,'metal',6)
            inner=[outline(t,.32,4.50-dip,1) for t in (a,b)]
            s.beam(inner[0],inner[1],.024,.024,'ffdf9c','lamp',6)
        for sg in (-1,1):
            s.beam(v(cx+sg*l*.56,4.50,cz+sg*l*.056),v(cx+sg*l*.56,5.32,cz+sg*l*.056),.018,.018,DARK,'metal',8)
    return s

if __name__=='__main__':
    data=[f().spec() for f in [bookstore_front,bookwall,lantern_gallery,observatory,greengrocer]]
    (STAGE/'works.json').write_text(json.dumps(data))
    print([(x['id'],x['triangles']) for x in data])
