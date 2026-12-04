"""Rebuild merchandising installations on the fitted tenant footprints.

Geometry uses Godot metres, +Z toward the customer. The low plinth, rail label
and side tables line up with the already commissioned equipment and routes.
"""
from pathlib import Path
from functools import lru_cache
import math
import json
from collections import Counter
import struct
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'authoring/v42/retail'))
from fabrication import Department, Goods, stock, ASSORTMENT, MATT, METAL, LAMP, VENEER, STEEL
from merchandise import DT
from scan_library import prototype
from programs import PROGRAMS, PAPER, BLACK, BRASS, ENAMEL, LUMINOUS

ART, MINERAL, CLOTH = 7,8,9
def image_uv(category,edition):
    n=list(PROGRAMS).index(category)*3+edition
    x=n%8;y=n//8
    return [((x+.006)/8,(y+.994)/9),((x+.994)/8,(y+.994)/9),
            ((x+.994)/8,(y+.006)/9),((x+.006)/8,(y+.006)/9)]

class Salon(Department):
    def __init__(self,cat,v,wall=False):
        Goods.__init__(self,cat,v)
        name,_,_,self.family,items,self.coat,self.trim=PROGRAMS[cat]
        self.items=items.split()
        self.linen=PAPER
        self.placed=[]
        self.photos=Counter()
        if wall:
            self.wall()
        else:
            self.build()

    def face(self,pts,col,mat=MATT,uv=None):
        # Metre UVs allow wood grain, stone and cotton to keep their physical size.
        if mat in (MINERAL,CLOTH):
            p=np.asarray(pts);normal=np.cross(p[1]-p[0],p[2]-p[0])
            axes=([0,2],[2,1],[0,1])[0 if abs(normal[1])==max(abs(normal)) else 1 if abs(normal[0])>abs(normal[2]) else 2]
            uv=(p[:,axes]/(.62 if mat==MINERAL else .38)).tolist()
        super().face(pts,col,mat,uv)

    def art(self,x,y,z,w,h,edition=None):
        self.face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],'#ffffff',ART,image_uv(self.cat,self.v if edition is None else edition%3))

    def plate(self,x,y,z,w,h,edition=None):
        self.box(x,y,z-.011,w+.018,h+.018,.020,BRASS,METAL)
        self.art(x,y,z+.0001,w,h,edition)

    def slab(self,x,y,z,w,d,t,col=PAPER,mat=MINERAL):
        self.roundbox(x,y-t*.5,z,w,t,d,min(t*.36,.036),col,mat)

    def shell(self,h):
        # A shadow reveal, recessed skirting and three moulding profiles. No feet
        # stick into a customer's approach. The front holds its tenant-specific name.
        self.roundbox(0,.054,0,2.40,.108,.855,.036,BLACK)
        self.roundbox(0,.10+(h-.14)*.5,-.008,2.55,h-.14,.961,.049,self.coat)
        self.slab(0,h,0,2.60,1.004,.05,PAPER)
        self.box(0,.118,.475,2.45,.020,.012,BRASS,METAL)
        self.box(0,.41,.494,.715,.173,.018,self.trim)
        # Doors rather than decorative stripes. Pulls stay clear of the ticket panel.
        for x in (-.81,.81):
            self.roundbox(x,.12+(h-.20)*.50,.479,.73,h-.20,.021,.01,self.trim,VENEER)
            self.box(x+.22,h-.116,.497,.110,.010,.011,BRASS,METAL)
        return h

    def horse(self,x,y,z,w,d):
        for side in (-1,1):
            for end in (-1,1):
                self.tube((x+side*(w*.45),.02,z+end*(d*.39)),(x+side*(w*.34),y-.058,z+end*(d*.25)),.020,BRASS)
            self.tube((x+side*w*.42,y*.31,z-d*.32),(x+side*w*.42,y*.31,z+d*.32),.016,BRASS)
        self.slab(x,y,z,w,d,.060,self.trim,VENEER)

    def arch(self,x,y,z,w,h,col,depth=.055):
        # Rolled return, with two radiused shoulders and a flat central span.
        r=min(w*.41,h*.475);bot=y;top=y+h
        pts=[(x-w*.5,bot,z),(x-w*.5,top-r,z)]
        for i in range(1,8):
            ang=math.pi-(i/7)*math.pi/2
            pts.append((x-w*.5+r+r*math.cos(ang),top-r+math.sin(ang)*r,z))
        for i in range(8):
            ang=math.pi/2-(i/7)*math.pi/2
            pts.append((x+w*.5-r+r*math.cos(ang),top-r+math.sin(ang)*r,z))
        pts.append((x+w*.5,bot,z))
        self.path(pts,depth*.5,col,METAL)
        return pts

    def scan(self,obj,x,y,z,bounds,yaw=0):
        self.photos[obj]+=1
        source=prototype(obj,self.scan_root)
        c,s=math.cos(yaw),math.sin(yaw)
        yaw_matrix=np.array([[c,0,-s],[0,1,0],[s,0,c]])
        pos=source[:,:3]@yaw_matrix
        lo=pos.min(0);hi=pos.max(0)
        scale=min(np.asarray(bounds)/np.maximum(hi-lo,.001))
        origin=np.array([(hi[0]+lo[0])*.5,lo[1],(hi[2]+lo[2])*.5])
        piece=np.empty(len(source),DT)
        piece['p']=(pos-origin)*scale + np.array([x,y,z])
        piece['n']=source[:,3:6]@yaw_matrix
        piece['rgba']=[255,255,255,255];piece['uv']=source[:,6:8]
        self.data[10].extend(piece.tobytes())

    def arrange(self,k,x,y,z,bounds,yaw=0,edition=None):
        variant=self.v if edition is None else edition%3
        scanned={'hardbacks':'book_encyclopedia_set_01','hat':'fishermans_hat','gamepad':'gamepad','pan':'brass_pan_01','bowls':'wooden_bowl_01','vase':('ceramic_vase_01','ceramic_vase_03')[variant%2],'lamp':'desk_lamp_arm_01','cake':('carrot_cake','strawberry_chocolate_cake')[variant%2],'ball':('american_football','baseball_01','football')[variant],'stereo':'portable_cassette_player','fern':'potted_plant_01'}
        if k in scanned:
            self.scan(scanned[k],x,y,z,bounds,yaw)
            self.placed.append((x,y,z,k))
            return
        arr=stock(self.cat,variant,k)
        p=np.concatenate([a['p'] for a in arr.values()])
        c,s=math.cos(yaw),math.sin(yaw)
        r=np.array([[c,0,-s],[0,1,0],[s,0,c]])
        p=p@r
        lo=p.min(0);hi=p.max(0)
        scale=min(1.5,min(np.asarray(bounds)/np.maximum(hi-lo,.001)))
        self.product(k,x-scale*(hi[0]+lo[0])*.5,y-scale*lo[1],z-scale*(hi[2]+lo[2])*.5,scale,yaw,variant)

    def rug_pattern(self,x,y,z,w,d):
        self.box(x,y-.008,z,w,.016,d,self.trim,CLOTH)
        for sx in (-1,1):
            self.box(x+sx*(w*.5-.035),y+.002,z,.022,.004,d-.03,self.coat,CLOTH)

    def ticket(self,x,y,z,k):
        self.price(x,y,z,sku=k)

    def farm_ticket(self,x,y,z,index):
        self.box(x,y,z,.123,.077,.015,BLACK)
        ax=1600+(index%3)*160;ay=1600+(index//3)*100
        uv=[((ax+2)/2560,(ay+98)/1800),((ax+158)/2560,(ay+98)/1800),((ax+158)/2560,(ay+2)/1800),((ax+2)/2560,(ay+2)/1800)]
        self.face([(x-.059,y-.036,z+.0085),(x+.059,y-.036,z+.0085),(x+.059,y+.036,z+.0085),(x-.059,y+.036,z+.0085)],'#ffffff',ART,uv)

    def gallery_island(self):
        h=self.shell(.62)
        scheme=[(-.84,.24,.55),(.005,.67,.65),(.86,.14,.52)]
        if self.v==1: scheme=[(-.87,.50,.60),(-.02,.21,.72),(.86,.32,.55)]
        if self.v==2: scheme=[(-.82,.20,.65),(-.02,.35,.59),(.83,.59,.61)]
        if self.family in ('service','exhibit','audio'):
            self.plate(-.83,h+.52,-.389,.76,.47)
            self.tube((-.83,h,-.412),(-.83,h+.53,-.412),.025,BRASS)
        for i,(x,l,w) in enumerate(scheme):
            d=.52 if i!=1 else .64
            if self.family in ('jewel','riser'):
                self.profile(x,h,-.06,[(0,.17),(.03,.18),(.06,.085),(l-.055,.082),(l-.03,w*.43),(l,w*.45)],self.trim,(1,d/w),18,mat=METAL)
                self.slab(x,h+l+.012,-.06,w,d,.024,self.coat,CLOTH)
            else:
                self.roundbox(x,h+l*.5,-.05,w,l,d,.036,self.trim,VENEER)
                self.slab(x,h+l+.012,-.05,w+.016,d+.02,.026,PAPER)
            key=self.items[(self.v+i)%3]
            self.arrange(key,x,h+l+.015,-.04,(w*.9,.50,d*.82),.10*(i-1),self.v+i)
            self.ticket(x,h+.038,.486,key)

    def lit_consultation(self):
        h=self.shell(.80)
        if self.family=='jewel':return
        if self.family=='apothecary':
            # Tiered dispensary drawers and hygiene supplies on recessed trays.
            for i in range(7):
                x=-1.06+i*.35
                self.roundbox(x,h+.18,-.23,.33,.36,.41,.015,self.trim,VENEER)
                self.box(x,h+.16,-.017,.081,.016,.015,BRASS,METAL)
                self.arrange(self.items[(i+self.v)%3],x,h+.36,-.20,(.24,.30,.23))
            self.plate(0,h+.58,-.35,.63,.32)
            self.tube((0,h,-.38),(0,h+.59,-.38),.015,BRASS)
        else:
            # A deliberate asymmetry: one large grooming mirror and an editorial
            # accessory stage. Three identical mirrors used to hide the stock.
            mx=[-.75,.67,.02][self.v]
            self.tube((mx,h,-.29),(mx,h+.67,-.29),.027,BRASS)
            self.ellipsoid(mx,h+.62,-.27,.34,.43,.036,self.coat,24)
            self.ellipsoid(mx,h+.62,-.229,.316,.404,.015,'#9cafa9',20)
            self.ring(mx,h+.62,-.210,.306,.394,0,.007,LUMINOUS,mat=LAMP,n=25)
            side=.66 if mx<.1 else -.68
            self.tube((side,h,-.291),(side,h+.65,-.291),.012,BRASS)
            self.plate(side,h+.64,-.267,.76,.48)
        for i in range(6):
            x=-1.04+.415*i
            self.slab(x,h+.04,.17,.38,.41,.04,self.trim,CLOTH)
            key=self.items[(i+self.v)%3]
            self.arrange(key,x,h+.041,.16,(.29,.23,.32),.08*(i%3-1),self.v+i)
            if not i%2:self.ticket(x,h+.048,.477,key)

    def salon_clothing(self):
        self.slab(0,.10,0,2.58,.99,.10,self.coat)
        self.arch(-.57,.10,-.18,1.20,1.63,BRASS,.043)
        self.tube((-1.14,1.53,-.17),(.004,1.53,-.17),.022,BRASS)
        for i in range(4):
            key=self.items[(i+self.v)%3];g=stock(self.cat,i%3,key)
            p=np.concatenate([a['p'] for a in g.values()])
            self.product(key,-1.02+.293*i,1.53-p[:,1].max()*.94,-.172,.94,.88,i)
        self.horse(.69,.64,.03,1.03,.82)
        self.box(.69,.58,.436,.56,.14,.016,self.trim,VENEER)
        # Pattern-cut torso on a milliner's turned stand with a draped wrap.
        tx=.78
        self.profile(tx,.64,-.05,[(0,.125),(.018,.136),(.034,.067),(.062,.039),(.235,.021)],BRASS,(1,.80),14,METAL)
        self.profile(tx,.875,-.05,[(0,.110),(.036,.128),(.120,.103),(.226,.137),(.285,.176),(.308,.164),(.347,.075),(.378,.048)],['#9e7770','#91a399','#b89964'][self.v],(1,.58),24,CLOTH)
        self.profile(tx,1.25,-.05,[(0,.048),(.029,.049),(.040,.036)],BRASS,(1,.82),12,METAL)
        self.path([(tx-.09,1.18,-.002),(tx+.067,1.04,.008),(tx+.09,.947,.012),(tx+.07,.904,.02)],.008,PAPER,MATT)
        self.scan('fishermans_hat',.34,.64,-.145,(.29,.20,.31),.15)
        self.arrange('scarf',.375,.64,.14,(.32,.20,.36),-.10)
        self.arrange('bag',1.063,.64,.147,(.27,.37,.35),-.16)
        self.ticket(.405,.653,.429,'scarf')

    def reading(self):
        self.shell(.45)
        # A face-out new-issue wing flanks actual spine-out carrels behind a
        # recessed reading ledge. The end-panel cheeks articulate the tiers.
        for i in range(4):
            x=-.95+i*.635; base=.53+(i%2)*.12
            if self.v==1:base=.60+(.18 if i<2 else .0)
            self.roundbox(x,.45+(base-.45)/2,.19,.62,base-.45,.57,.018,self.trim,VENEER)
            self.slab(x,base+.022,.19,.64,.58,.024,self.trim,VENEER)
            k=self.items[(self.v+i)%3]
            self.arrange(k,x,base+.024,.18,(.54,.30,.48),.10*(i%2-.5),i)
            self.ticket(x+.10,base+.035,.471,k)
        for side in (-1,1):
            rx=side*.67; y=[.97,1.14,.91][self.v] if side<0 else [1.14,.97,1.23][self.v]
            for end in (-1,1):
                self.silhouette([(rx+end*.53-.013,.45),(rx+end*.53+.013,.45),(rx+end*.53+.013,y+.09),(rx+end*.53-.013,y+.09)],(-.252,.37),self.trim)
            self.slab(rx,y,-.245,1.09,.37,.044,self.trim,VENEER)
            self.box(rx,y-.21,-.415,1.09,.42,.039,self.coat)
            self.arrange('hardbacks' if self.cat=='book' else 'notebooks',rx-.22,y,-.24,(.49,.27,.28),0,self.v+1)
            self.arrange('folio' if self.cat=='book' else 'ink',rx+.27,y,-.24,(.42,.26,.28),0,self.v+2)
        self.box(0,.25,.495,.655,.168,.017,self.trim,VENEER)

    def living(self):
        self.horse(-.33,.695,-.08,1.83,.77)
        self.horse(.91,.452,.115,.64,.62)
        self.box(-.37,.636,.301,.565,.131,.017,self.trim,VENEER)
        # A task light belongs to the furniture/interior settings, and a miniature
        # greenhouse frame or workshop display belongs to the other programmes.
        if self.family=='greenhouse':
            self.arch(-.34,.695,-.34,1.58,.84,self.coat,.036)
            self.tube((-1.10,1.33,-.34),(.43,1.33,-.34),.012,BRASS)
            for cx in [-.82,-.36,.10]:
                self.tube((cx,1.33,-.34),(cx,1.131,-.34),.004,BRASS)
                self.bowl(cx,1.07,-.31,.082,.07,self.trim)
        elif self.family=='active':
            self.arch(-.48,.695,-.34,1.11,.79,self.coat,.036)
            self.plate(-.48,1.22,-.310,.64,.41)
        else:
            self.tube((-.85,.695,-.33),(-.85,1.55,-.33),.016,BRASS)
            self.path([(-.85,1.52,-.33),(-.82,1.57,-.33),(-.54,1.57,-.25),(-.51,1.54,-.25)],.016,BRASS)
            self.profile(-.51,1.405,-.25,[(0,.139),(.014,.139),(.102,.064),(.13,.04)],self.coat,(1,1),18,METAL)
            self.profile(-.51,1.403,-.25,[(0,.119),(.004,.122)],LUMINOUS,(1,1),16,LAMP)
        self.rug_pattern(-.29,.711,-.045,1.40,.57)
        for i,(x,y,z,bounds) in enumerate([(-.78,.713,.00,(.54,.64,.49)),(-.08,.713,-.055,(.58,.51,.52)),(.92,.454,.13,(.49,.48,.49))]):
            self.arrange(self.items[(self.v+i)%3],x,y,z,bounds,.16*(i-1),self.v+i)
        if self.family=='active':
            obj='rubber_duck_toy' if self.cat=='toy' else ('american_football','football','baseball_01')[self.v]
            self.scan(obj,.393,.695,.09,(.30,.315,.30),.51)
        elif self.cat=='home':
            self.scan('carved_wooden_plate',.395,.695,.06,(.28,.081,.28),.15)
        self.ticket(-.58,.709,.299,self.items[self.v])

    def food_hall(self):
        h=self.shell([.55,.69,.60][self.v])
        if self.v==0:
            # The produce seller carries the awning on its rear edge. The open
            # front lets a shopper see and reach every sloping table of produce.
            for sx in (-1.19,1.19):
                self.tube((sx,h,-.417),(sx,1.86,-.417),.024,BRASS)
                self.tube((sx,1.72,-.42),(sx,1.88,.28),.014,BRASS)
            for i in range(12):
                x=-1.26+i*.21
                cloth=('#e7d1a0','#57746c')[i%2]
                profile=[(-.465,1.85),(-.30,1.91),(-.07,1.935),(.13,1.93),(.32,1.89),(.351,1.87)]
                for (a,ha),(b,hb) in zip(profile,profile[1:]):
                    face=[(x,ha,a),(x+.210,ha,a),(x+.210,hb,b),(x,hb,b)]
                    self.face(face,cloth,CLOTH);self.face(face[::-1],cloth,CLOTH)
                self.silhouette([(x,1.871),(x+.21,1.871),(x+.21,1.80),(x+.167,1.773),(x+.090,1.765),(x+.036,1.78),(x,1.8)],(.346,.009),cloth)
            self.plate(0,1.50,-.403,.70,.45)
            self.tube((0,1.42,-.431),(0,1.86,-.431),.014,BRASS)
            for n in range(3):
                x=(n-1)*.825
                for j in range(2):
                    z=.215-.43*j;lev=h+.125*j
                    if j:self.slab(x,lev,z,.79,.41,.125,self.trim,VENEER)
                    self.tray(x,lev,z,.80,.414)
                    if n==0:
                        for ix in range(5):
                            for iz in range(3):
                                self.scan(('food_apple_01','food_pears_asian_01')[j],x+(ix-2)*.142,lev+.027,z+(iz-1)*.120,(.145,.121,.124),ix*.69+iz*1.45)
                        if not j:
                            for ix in range(4):self.scan('food_apple_01',x+(ix-1.5)*.143,lev+.108,z+.051,(.135,.105,.122),ix*.8)
                    elif n==2:
                        for t in range(3):
                            self.arrange('peppers',x-.24+t*.24,lev+.026,z,(.23,.22,.36),.31*t,j+t)
                    else:
                        # Open field crates with oranges or hand-shaped root vegetables.
                        for row in range(3):
                            for col in range(5-(row%2)):
                                xx=x+(col-2+row%2*.48)*.146;zz=z+(row-1)*.104
                                self.scan(('food_lime_01','food_avocado_01')[j],xx,lev+.030,zz,(.115,.139,.101),col*.78+row*.55)
                    self.farm_ticket(x+.23,lev+.062,z+.184,n*2+j)
        elif self.v==1:
            # Wet fish counter: insulated rounded returns, crushed ice, fillets,
            # side-on whole sea bream, lemon and the overhead task-light blade.
            for sx in (-1.23,1.23):
                self.silhouette([(sx-.022,h),(sx+.022,h),(sx+.022,h+.57),(sx-.022,h+.57)],(-.12,.65),self.trim)
                self.tube((sx,h,-.411),(sx,h+.92,-.411),.021,STEEL)
            self.slab(0,h+.94,-.215,2.57,.50,.051,self.coat)
            self.box(0,h+.883,-.017,2.34,.010,.022,LUMINOUS,LAMP)
            self.slab(0,h+.047,-.02,2.44,.84,.047,'#dce1d0')
            for i in range(4):
                x=(i-1.5)*.584
                self.tray(x,h+.05,-.015,.56,.72)
                if i%2:
                    self.arrange('sushi',x,h+.087,.164,(.48,.19,.32),-.08,i)
                    self.arrange('fish',x,h+.087,-.194,(.44,.22,.30),.08,i)
                else:
                    for j in range(3):
                        z=-.207+.20*j
                        self.ellipsoid(x-.045,h+.13,z,.176,.049,.079,'#9fa9a0',13)
                        self.ellipsoid(x+.066,h+.14,z,.103,.050,.077,'#a4b7b2',11)
                        self.ellipsoid(x+.134,h+.162,z+.037,.012,.010,.013,BLACK,8)
                        p=[(x-.166,h+.129,z),(x-.28,h+.143,z+.065),(x-.269,h+.128,z),(x-.273,h+.14,z-.06)]
                        self.face(p, '#919e92');self.face(p[::-1],'#919e92')
                        self.wheel(x+.17,h+.108,z+.043,.031,.012,'#dccc60')
                self.ticket(x,h+.065,.481,'fish' if not i%2 else 'sushi')
        else:
            # A baker's bread scales and front-facing rattan baskets on two heights.
            self.hood(h,1.86)
            for i in range(3):
                x=(i-1)*.825
                for j in range(2):
                    y=h+j*.23;z=.224-j*.458
                    if j:self.slab(x,y,z,.77,.42,.23,self.trim,VENEER)
                    self.tray(x,y,z,.80,.42)
                    for n in range(8):
                        xw=x-.35+n*.10
                        self.tube((xw,y+.02,z+.211),(xw,y+.088,z+.211),.006,'#ad8759',MATT)
                    self.tube((x-.38,y+.091,z+.211),(x+.38,y+.091,z+.211),.008,'#c29a68',MATT)
                    key=['baguettes','croissants','sandwich'][(i+j)%3]
                    self.arrange(key,x,y+.026,z,(.70,.32,.33),.02*(i-1),self.v+j+i)
                self.ticket(x+.22,h+.051,.479,'baguettes')

    def hood(self,y,top):
        # Open-ended oak canopy, with translucent diffusers on its underside.
        for x in (-1.14,1.14):
            self.tube((x,y,-.384),(x,top,-.384),.024,BRASS)
            self.tube((x,top-.21,-.384),(x,top-.038,.263),.015,BRASS)
        self.slab(0,top,-.047,2.55,.79,.067,self.trim,VENEER)
        for x in [-.80,0,.80]:
            self.profile(x,top-.074,.16,[(0,.074),(.018,.077)],LUMINOUS,(1,1),12,LAMP)

    def food_service(self):
        h=self.shell(.875);self.hood(h,1.88)
        # Sheltered ordering end and illuminated turnover ledge: people can tell
        # where food is ordered and where it is collected from the aisle.
        self.tube((-.71,h,-.393),(-.71,1.72,-.393),.015,BRASS)
        self.plate(-.71,1.53,-.371,.75,.48)
        if self.cat=='cafe':
            self.arrange('espresso',-.82,h+.003,.05,(.62,.49,.55),-.04,self.v)
            self.arrange('grinder',-.23,h+.003,-.06,(.38,.43,.38),.12,self.v+1)
        else:
            self.arrange('pot',-.83,h+.004,.04,(.61,.44,.55),-.15,self.v)
            self.arrange('ramen',-.27,h+.004,-.06,(.41,.25,.45),0,self.v+1)
        for side in (.06,1.19):
            self.tube((side,h,-.317),(side,h+.47,-.317),.014,BRASS)
            self.tube((side,h+.47,-.317),(side,h+.46,.181),.012,BRASS)
        self.slab(.625,h+.49,-.06,1.20,.59,.03,self.trim,VENEER)
        self.box(.625,h+.451,.195,1.10,.012,.014,LUMINOUS,LAMP)
        for i in range(3):
            x=.231+i*.399;key=['cake','croissants','sandwich'][i] if self.cat=='cafe' else self.items[(self.v+i)%3]
            self.dish(x,h+.001,.103,.172,'#e3d9bf')
            self.arrange(key,x,h+.028,.104,(.306,.24,.313),.07*i,self.v+i)
            self.ticket(x,h+.043,.474,key)

    def technology(self):
        if self.cat=='electronics':
            self.appliance()
            # Separate camera/sound demonstration millwork from the rear face.
            self.tube((.75,.79,-.332),(.75,1.57,-.332),.015,STEEL)
            self.plate(.75,1.37,-.307,.79,.50)
        else:
            h=self.shell(.76)
            for i in range(3):
                x=(i-1)*.81;l=.10 if i!=self.v else .23
                self.slab(x,h+l,-.012,.70,.74,l,ENAMEL)
                k=self.items[(self.v+i)%3]
                self.arrange(k,x,h+l,-.005,(.57,.46,.54),.11*(i-1),i)
                self.path([(x-.04,h+l+.01,-.13),(x-.16,h+l+.009,-.22),(x-.20,h+l+.009,-.30)],.005,BLACK)
                self.ticket(x+.22,h+.051,.471,k)
            self.plate(0,1.46,-.388,.91,.57)
            self.tube((0,h,-.418),(0,1.49,-.418),.029,STEEL)

    def wall(self):
        # Shallow wall-mounted shop windows are above the existing clear headroom.
        # The v42 brand plate sits on the middle portion of this back plate.
        self.box(0,.348,-.187,3.25,.69,.042,self.coat)
        self.slab(0,.145,0,3.33,.415,.052,self.trim,VENEER)
        self.box(0,.584,-.172,1.53,.164,.019,self.trim,VENEER)
        for x in (-1.53,1.53):
            self.tube((x,.02,-.136),(x,.103,.160),.018,STEEL)
        # A boutique try-on rail, gallery vitrine or demonstration display reads
        # differently in silhouette, including at the boundary between two shops.
        if self.family in ('rail','mirror','jewel','room','greenhouse'):
            for x in (-.81,.81):
                self.arch(x,.14,-.081,1.45,.54,BRASS,.024)
            self.slab(0,.735,-.055,3.28,.307,.056,self.trim,VENEER)
        elif self.family in ('tech','play','audio','exhibit','service'):
            self.slab(0,.725,-.035,3.32,.31,.076,self.coat)
            for x in (-1.49,-.50,.50,1.49):
                self.tube((x,.137,-.10),(x+.033,.66,-.17),.022,STEEL)
        else:
            for x in (-1.60,-.55,.55,1.60):
                self.box(x,.41,-.017,.037,.53,.33,self.trim,VENEER)
            self.slab(0,.715,-.013,3.31,.35,.051,self.trim,VENEER)
        self.box(0,.661,.085,3.16,.012,.019,LUMINOUS,LAMP)
        side=(-1 if self.v==1 else 1)
        self.plate(side*1.05,.404,-.124,.60,.38)
        for i,x in enumerate([-1.35,-.80,-.265,.265,.80,1.35]):
            if abs(x-side*1.05)<.35:
                key=self.items[(i+self.v)%3]
                self.arrange(key,x,.148,.050,(.39,.155,.23),0,i+self.v)
            else:
                key=ASSORTMENT[self.cat][(self.v+i)%len(ASSORTMENT[self.cat])]
                self.arrange(key,x,.148,-.011,(.48,.40,.32),.08*(i%3-1),i+self.v)

    def build(self):
        builders={'market':self.food_hall,'rail':self.salon_clothing,'library':self.reading,
                  'mirror':self.lit_consultation,'apothecary':self.lit_consultation,
                  'counter':self.food_service,'tech':self.technology,'room':self.living,
                  'greenhouse':self.living,'active':self.living,'play':self.arcade}
        builders.get(self.family,self.gallery_island)()
        if self.family=='play':
            self.plate(-.45,1.74,-.288,.68,.43)
            self.tube((-.45,1.64,-.323),(-.45,1.80,-.323),.019,STEEL)

def bake(scratch):
    # The catalogue contains only editions actually used by the tenant schedule.
    Salon.scan_root=str(scratch)
    out=scratch/'model';out.mkdir(parents=True,exist_ok=True)
    ledger={}
    for f in sorted((ROOT/'assets/v42/retail/models').glob('*.res')):
        if f.stem.startswith('shelf_'):continue
        cat,v,kind=f.stem.split('_')
        d=Salon(cat,int(v),kind=='rail')
        with (out/(f.stem+'.bin')).open('wb') as fp:
            for s in range(11):
                values=d.data[s];fp.write(struct.pack('<I',len(values)//36));fp.write(values)
        ledger[f.stem]={'scans':dict(d.photos),'floor_or_wall':kind,'stock':[event[3] for event in d.placed]}
        print(f.stem,flush=True)
    (scratch/'catalogue.json').write_text(json.dumps(ledger,separators=(',',':')))
if __name__=='__main__':bake(Path(sys.argv[1]))
