"""Refit an occupied service counter in its existing spatial and interaction envelope."""
import json, math, struct, sys
from collections import Counter
from functools import lru_cache
from pathlib import Path
import numpy as np
from showcases import ROOT, Goods, CATEGORIES, PAL4, PAPER, INK, OAK, STEEL, BRONZE, MATT, METAL, LAMP, VENEER
from services import Station,TRADES

class Samples(Goods):
    def make(self,theme):
        d,a,c=PAL4[(list(CATEGORIES).index(self.cat)*5+self.v)%len(PAL4)]
        if theme in ('swatch','foot'):
            self.roundbox(0,.023,0,.47,.046,.28,.02,OAK,VENEER)
            if theme=='swatch':
                for j,col in enumerate([d,a,c]):
                    self.roundbox(-.062,.066+j*.053,-.013,.28-.03*j,.051,.20,.019,col)
                    self.path([(-.16,.08+.053*j,.087),(-.13,.08+.053*j,.09),(.032,.081+.053*j,.088)],.002,PAPER)
                self.profile(.153,.05,.012,[(0,.043),(.012,.048),(.065,.047),(.067,.036)],PAPER,sides=20)
                self.path([(.147,.052,.05),(.14,.052,.091),(.085,.052,.118),(.025,.052,.118)],.003,BRONZE)
            else:
                self.box(-.025,.058,0,.34,.025,.145,STEEL,METAL)
                self.ellipsoid(-.032,.082,-.005,.137,.026,.047,c)
                for j in range(11):self.box(-.17+j*.027,.072,.056,.003,.002,.015 if j%2 else .026,INK)
                for j in [-1,1]:self.box(j*.162,.101,0,.016,.08,.14,d)
        elif theme in ('dripper','table'):
            self.roundbox(0,.018,0,.46,.036,.27,.018,OAK,VENEER)
            if theme=='dripper':
                self.pole_pair(-.155,.043,.23,-.073,BRONZE)
                self.tube((-.155,.23,-.073),(.035,.23,-.073),.009,BRONZE)
                self.ring(.019,.23,.004,.066,0,.066,.005,BRONZE,'xz')
                self.profile(.018,.217,.005,[(0,.014),(.025,.033),(.096,.069),(.107,.073),(.100,.064),(.038,.025)],PAPER,sides=22)
                for j in range(12):
                    t=j*math.tau/12
                    self.tube((.018+.031*math.cos(t),.248,.005+.031*math.sin(t)),(.018+.064*math.cos(t),.31,.005+.064*math.sin(t)),.0023,c)
                self.profile(.017,.04,.006,[(0,.043),(.015,.055),(.090,.062),(.097,.058),(.088,.051)],a,sides=22)
                self.ring(.080,.098,.009,.022,.026,0,.006,a)
                self.roundbox(.149,.101,-.052,.088,.134,.085,.009,c)
            else:
                for x in [-.097,.078]:
                    self.bowl(x,.035,0,.075,.052,PAPER)
                    self.ellipsoid(x,.077,0,.060,.029,.058,'#b8774d')
                for j in [0,.017]:self.tube((-.18,.04,.093+j),(.15,.052,.093+j),.003,d)
        elif theme in ('produce','seed'):
            self.roundbox(0,.034,0,.45,.068,.255,.015,OAK,VENEER)
            for x in [-.21,.21]:self.box(x,.082,0,.013,.080,.252,c)
            for z in [-.117,.117]:self.box(0,.070,z,.439,.054,.012,c)
            for j in range(8):
                x=(j%4-1.5)*.096;z=(j//4-.5)*.102
                if theme=='produce':
                    self.ellipsoid(x,.101+(j%2)*.006,z,.045,.042,.041,('#c07645','#bc5e43','#9eaa60')[j%3])
                    self.leaf(x,.136,z,.018,.015,-.021,.007,'#55664a')
                else:
                    self.profile(x,.062,z,[(0,.030),(.059,.042),(.061,.038)],'#a56b4b',sides=10)
                    for k in range(3):
                        t=k*math.tau/3+j
                        self.leaf(x,.108,z,.038*math.cos(t),.048+k*.013,.038*math.sin(t),.013,('#6f8b55','#5b8050','#829856')[k])
        elif theme in ('beauty','care','jewel','lens'):
            self.roundbox(0,.024,0,.42,.048,.23,.023,c)
            if theme in ['beauty','care']:
                for i in range(3):
                    x=(i-1)*.105
                    if theme=='beauty':
                        self.profile(x,.05,.012,[(0,.042),(.022,.045),(.028,.04)],BRONZE,sides=20,mat=METAL)
                        self.profile(x,.077,.012,[(0,.037),(.005,.036)],('#c18c7d','#a56764','#c9a88b')[i],sides=20)
                    else:
                        self.profile(x,.048,.012,[(0,.033),(.088,.034),(.1,.019),(.109,.019)],'#955c36',sides=14)
                        self.profile(x,.154,.012,[(0,.021),(.032,.021)],PAPER,sides=14)
                        self.box(x,.093,.045,.044,.041,.003,c)
            elif theme=='lens':
                for x in [-.060,.060]:self.ring(x,.106,.02,.055,.036,0,.005,BRONZE)
                self.tube((-.008,.111,.02),(.008,.111,.02),.004,BRONZE)
                for x in [-.114,.114]:self.path([(x,.107,.021),(x,.117,-.046),(x*.82,.079,-.095)],.004,INK)
                for j in range(2):self.box(.153,.060,-.026+j*.035,.062,.013,.021,d)
            else:
                self.roundbox(-.045,.067,0,.25,.05,.152,.018,d)
                for j in range(3):
                    x=-.122+j*.078
                    self.ring(x,.110,0,.025,.030,0,.004,BRONZE)
                    self.ellipsoid(x,.139,.004,.012,.013,.010,('#568f8f','#a76a7b',PAPER)[j],8)
        elif theme in ('controller','device','terminal'):
            self.roundbox(0,.034,0,.40,.068,.21,.025,d)
            if theme=='controller':
                self.profile(-.1,.064,.006,[(0,.031),(.014,.031),(.020,.010),(.082,.010)],STEEL,sides=14,mat=METAL)
                self.ellipsoid(-.1,.156,.006,.032,.033,.032,a)
                for i in range(6):self.profile(.023+i%3*.055,.065,-.034+i//3*.066,[(0,.022),(.016,.021)],(c,a,STEEL)[i%3],sides=12)
            else:
                self.roundbox(-.04,.118,-.02,.207,.139,.046,.016,'#374644')
                self.box(-.04,.118,.004,.176,.103,.003,'#83aca6',LAMP)
                for j in range(3):self.box(-.063,.144-j*.021,.006,.095-j*.014,.004,.002,PAPER)
                for j in range(9):self.roundbox(.105+j%3*.025,.075,.010+j//3*.023,.017,.012,.016,.003,c)
                if theme=='terminal':
                    self.roundbox(.135,.108,-.053,.078,.085,.065,.009,STEEL)
                    self.box(.135,.152,-.032,.056,.003,.046,PAPER)
        elif theme in ('book','record','film','paper'):
            self.roundbox(0,.021,0,.43,.042,.25,.012,OAK,VENEER)
            for j,col in enumerate([d,a,c]):
                self.roundbox(-.071,.053+j*.021,-.015,.238-j*.010,.020,.176-j*.007,.005,col)
                self.box(-.071,.053+j*.021,.073-j*.0035,.218-j*.01,.012,.005,PAPER)
            if theme in ['record','film']:
                self.profile(.107,.047,.003,[(0,.075),(.008,.075)],'#253034',sides=28)
                for j in range(3):self.ring(.107,.056,.003,.057-j*.008,0,.057-j*.008,.0015,'#737c76','xz',n=20)
                self.profile(.107,.055,.003,[(0,.024),(.003,.024)],a,sides=16)
            else:
                self.roundbox(.125,.082,-.028,.065,.076,.063,.009,d)
                for j in range(3):self.tube((.107+j*.015,.089,-.03),(.097+j*.023,.183+j*.009,-.039),.004,BRONZE)
        elif theme in ('ceramic','material','print'):
            self.roundbox(0,.022,0,.46,.044,.26,.018,OAK,VENEER)
            if theme=='ceramic':
                self.profile(-.091,.046,.005,[(0,.041),(.02,.061),(.106,.073),(.118,.056),(.121,.044),(.166,.043)],c,sides=20)
                self.ring(-.015,.137,.002,.029,.033,0,.006,c)
                self.bowl(.10,.047,.007,.077,.059,a)
            else:
                for j,col in enumerate([a,c,d,STEEL]):
                    self.roundbox(-.069+j*.039,.058+j*.017,.007+j*.006,.200,.019,.143,.006,col)
                self.profile(.130,.046,.0,[(0,.050),(.027,.061),(.088,.050),(.127,.031),(.143,.033)],c,sides=14)
        else: # A miniature play workshop, wooden train with four visible wheels.
            self.roundbox(0,.019,0,.445,.038,.19,.011,OAK,VENEER)
            for i in range(3):
                x=-.131+i*.13
                self.roundbox(x,.090,.001,.116,.074,.085,.009,(d,a,c)[i])
                if i==0:self.roundbox(x-.014,.15,.001,.076,.08,.085,.006,a)
                for wx in [-.040,.040]:
                    self.wheel(x+wx,.065,.048,.020,.009,INK)
                    self.wheel(x+wx,.065,-.048,.020,.009,INK)
        return self.arrays()

    def pole_pair(self,x,y1,y2,z,col):self.tube((x,y1,z),(x,y2,z),.011,col)

THEMES={'apparel':'swatch','shoes':'foot','sports':'foot','food':'produce','garden':'seed','cafe':'dripper','restaurant':'table','beauty':'beauty','pharmacy':'care','optics':'lens','accessories':'jewel','electronics':'device','mobile':'device','arcade':'controller','toy':'play','service':'terminal','book':'book','music':'record','cinema':'film','stationery':'paper','home':'ceramic','furniture':'material','gallery':'print'}

@lru_cache(None)
def sample(cat,edition,theme):return Samples(cat,edition).make(theme)

class Refit(Station):
    def __init__(self,cat,v):
        super().__init__(cat,v)
        self.dark,self.accent,self.light=PAL4[(list(CATEGORIES).index(cat)*5+v)%len(PAL4)]
        self.count=0;self.short=False
    def flat_art(self,x,y,z,w,h):
        tile=list(CATEGORIES).index(self.cat)*2+self.v%2
        a=(tile%8+.015)/8;b=(tile%8+.985)/8;c=(tile//8+.015)/6;d=(tile//8+.985)/6
        self.face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],'#ffffff',5,[(a,d),(b,d),(b,c),(a,c)])
    def cardholder(self,x,y,z,w,h):
        self.roundbox(x,y+.008,z,w,.016,.071,.004,self.dark)
        self.roundbox(x,y+h*.5+.009,z,w,h,.017,.005,BRONZE,METAL)
        self.flat_art(x,y+h*.5+.009,z+.0092,w*.91,h*.90)
    def corpus(self,x,z,w,h,d):
        super().corpus(x,z,w,h,d)
        front=z+d/2-.023
        for side in [-1,1]:
            xx=x+side*w*.226
            self.roundbox(xx,h*.46,front,w*.398,h*.56,.016,.004,self.dark)
            self.box(xx,h*.46,front+.009,w*.373,h*.49,.006,self.light)
            self.tube((xx-w*.045,h*.608,front+.015),(xx+w*.045,h*.608,front+.015),.005,BRONZE)
        self.box(x,h*.174,front+.008,w*.80,.010,.007,self.accent)
    def standing_desk(self,x,z,w,h,d):
        super().standing_desk(x,z,w,h,d)
        if w<.9:return
        self.roundbox(x,h-.122,z-.006,w*.83,.132,d*.76,.018,self.dark)
        for j in [-1,1]:
            self.box(x+j*w*.19,h-.116,z+d*.37,w*.32,.072,.006,OAK,VENEER)
            self.tube((x+j*w*.19-.035,h-.11,z+d*.38),(x+j*w*.19+.035,h-.11,z+d*.38),.004,BRONZE)
    def item(self,kind,x,y,z,max_width,max_height,max_depth,spin=0,cap=1.3,variant=None):
        self.count+=1
        if self.count>1 and not self.short:
            return super().item(kind,x,y,z,max_width,max_height,max_depth,spin,cap,variant)
        theme='terminal' if self.short and self.cat not in ['arcade','music','cinema'] else THEMES[self.cat]
        arrays=sample(self.cat,self.v,theme);s,c=math.sin(spin),math.cos(spin)
        rot=np.array([[c,0,s],[0,1,0],[-s,0,c]],dtype='f')
        p=np.concatenate([v['p']@rot.T for v in arrays.values()])
        lo,hi=p.min(0),p.max(0);size=np.maximum(hi-lo,.001)
        k=min(cap,min(np.array([max_width,max_height,max_depth])/size))
        mid=[(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2]
        for mat,arr in arrays.items():
            buf=arr.copy();buf['p']=(arr['p']@rot.T-mid)*k+[x,y,z];buf['n']=arr['n']@rot.T
            self.data[mat].extend(buf.tobytes())
        self.products.append(theme)

def generate(target):
    target=Path(target);target.mkdir(parents=True,exist_ok=True)
    sites=json.loads((ROOT/'source/v39retail/stations.json').read_text())
    solids=json.loads((ROOT/'source/v39retail/service-solids.json').read_text())
    keys=sorted({r['program'] for r in sites});ledger=[]
    for key in keys:
        role,cat,v=key.split('-');v=int(v);obj=Refit(cat,v)
        if role=='floor':obj.build_floor()
        else:obj.short=True;obj.build_small(role=='checkout')
        baseline=solids[key]
        if len(obj.parts)!=len(baseline) or (baseline and not np.allclose(obj.parts,baseline,atol=.00001)):raise RuntimeError('changed service collision: '+key)
        with open(target/(key+'.bin'),'wb') as file:
            for index in range(6):
                raw=obj.data[index];file.write(struct.pack('<I',len(raw)//36));file.write(raw)
        ledger.append(dict(key=key,category=cat,items=obj.products,original_collision_parts=len(baseline)))
    (target/'programs.json').write_text(json.dumps(ledger,separators=(',',':')))
    print('Rebuilt',len(keys),'service models;',len(sites),'operating locations')
if __name__=='__main__':generate(sys.argv[1])
