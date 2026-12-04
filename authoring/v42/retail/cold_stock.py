"""Replenish only the cold cabinets found in released spatial assets. Units are metres."""
from pathlib import Path
from collections import Counter,defaultdict
import json,math,sys,zlib
from shapely.geometry import Polygon,box
from shapely import union_all
from PIL import Image,ImageDraw,ImageFont
from fabrication import Goods, MATT, METAL, PRINT, LAMP, CREAM, STEEL, DARK, LIGHT
from tickets import uv as ticket_uv
from fit import ROOT,put,read
import struct
CARDS={
 'salmon':('生鮭 切り身','SALMON','北海便','2切','#b9553c','#f3c093'),
 'mackerel':('さば 切り身','MACKEREL','鮮魚売場','2切','#3d7081','#b5d0c6'),
 'pork':('豚ロース薄切り','PORK LOIN','精肉売場','180 g','#9c5856','#f2c2bd'),
 'beef':('牛切り落とし','BEEF SLICES','精肉売場','200 g','#833e47','#efa29c'),
 'sushi':('炙り寿司','ABURI SUSHI','店内調理','3貫','#ad5f38','#f4bc72'),
 'bento':('里山 のり弁','NORIBEN','惣菜工房','1人前','#536b4d','#cfda8b'),
 'croquette':('野菜コロッケ','CROQUETTE','店内仕込み','2個','#ac733b','#eecc77'),
 'peas':('冷凍 枝豆','EDAMAME','冷凍野菜','180 g','#548051','#bed17f'),
 'udon':('讃風 うどん','UDON','冷凍麺','2食','#3f6575','#cedbc2'),
 'juice':('果実のジュース','CITRUS PRESS','果汁100%','200 mL','#c67435','#f4bc66'),
 'milk':('牧場ミルク','FARM MILK','成分無調整','200 mL','#446c81','#cadeda'),
 'bread':('石窯プチパン','STONE BAKE','焼き上がり','2個','#87603e','#eac492'),
 'cookies':('発酵バターサブレ','BUTTER SABLE','焼き菓子','6枚','#917347','#e3c78f'),
}
GROUPS={'fish':['salmon','mackerel','pork','beef'],'deli':['bento','sushi','croquette','bento'],'frozen':['peas','udon','peas','udon'],'pantry':['juice','milk','cookies','bread']}
def art(scratch):
    W,H=192,128;c=4;out=Image.new('RGB',(c*W,4*H),'#dad8c7');fontdir='/usr/share/fonts/opentype/noto/'
    def face(size,bold=False):return ImageFont.truetype(fontdir+'NotoSansCJK-'+('Bold' if bold else 'Regular')+'.ttc',size)
    small=face(13,True);large=face(20,True);micro=face(12)
    for i,(key,(jp,en,section,qty,accent,bright))in enumerate(CARDS.items()):
        tile=Image.new('RGB',(W,H),'#f4eedc');d=ImageDraw.Draw(tile)
        d.polygon([(0,0),(65,0),(45,104),(0,128)],fill=accent)
        d.ellipse((-10,39,54,95),fill=bright)
        if key in ('salmon','mackerel'):d.polygon([(0,66),(22,50),(41,60),(50,51),(48,72),(40,67),(19,79)],fill=accent)
        elif key in ('udon','peas','juice','milk'):d.arc((0,44,47,86),0,180,fill=accent,width=5)
        elif key in ('pork','beef'):d.ellipse((3,57,42,76),outline=accent,width=4);d.arc((8,61,33,72),150,335,fill=accent,width=3)
        else:d.polygon([(2,71),(8,52),(33,48),(44,68),(32,79),(7,80)],outline=accent,width=3)
        d.text((62,5),section,font=small,fill=accent);d.text((55,31),jp,font=large,fill='#293637')
        d.line((58,66,183,66),fill=accent,width=3);d.text((57,69),en,font=small,fill=accent)
        d.text((55,95),qty,font=large,fill='#293637')
        for a in range(25):d.line((131+a*2,99,131+a*2,118 if a%5 else 121),fill=accent,width=1 if a%3 else 2)
        out.paste(tile,(i%4*W,i//4*H))
    out.save(scratch/'wraps.png')
def tile(key):
    k=list(CARDS).index(key);u=k%4;v=k//4
    return [((u+.015)/4,(v+.982)/4),((u+.985)/4,(v+.982)/4),((u+.985)/4,(v+.018)/4),((u+.015)/4,(v+.018)/4)]
class CabinetStock(Goods):
    def __init__(self,layout):
        super().__init__('food',0)
        for key,x,y,z in layout:self.pack(key,x,y,z)
        for lev in sorted(set(round(s[2],4) for s in layout)):
            sections=[s for s in layout if round(s[2],4)==lev]
            for s in sections[::max(1,len(sections)//3)]:
                key,x,_,_=s
                self.box(x,lev-.018,.431,.106,.039,.009,'#d8d8c8')
                self.front(x,lev-.017,.4365,.100,.033,key)
        # An internal case diffuser follows the cabinet header; no additional real-time lights.
        self.box(0,1.972,-.283,1.82,.012,.022,'#eef6d9',LAMP)
    def front(self,x,y,z,w,h,key):
        self.face([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],'#ffffff',6,tile(key))
    def cover(self,x,y,z,w,d,key):
        self.face([(x-w/2,y,z+d/2),(x+w/2,y,z+d/2),(x+w/2,y,z-d/2),(x-w/2,y,z-d/2)],'#ffffff',6,tile(key))
    def pack(self,key,x,y,z):
        jp,en,dept,qty,accent,bright=CARDS[key]
        if key in ('peas','udon','cookies','bread'):
            # Gusseted freezer / bakery bag, sealed top and standing bottom, printed in register.
            levels=[(.001,.150,.073),(.013,.172,.084),(.105,.182,.064),(.181,.172,.034),(.194,.178,.016)]
            rings=[]
            for h,w,d in levels:
                rings.append([(x-w/2,y+h,z-d/2),(x+w/2,y+h,z-d/2),(x+w/2,y+h,z+d/2),(x-w/2,y+h,z+d/2)])
            for a,b in zip(rings,rings[1:]):
                for i in range(4):self.face([a[i],b[i],b[(i+1)%4],a[(i+1)%4]],accent)
            self.face(rings[-1][::-1],bright)
            self.face([rings[1][3],rings[1][2],rings[3][2],rings[3][3]],'#ffffff',6,tile(key))
            self.box(x,y+.185,z,.174,.007,.018,bright)
            return
        if key in ('milk','juice'):
            # Twin gable-top cartons, not cylindrical drink placeholders.
            for r in [-.048,.048]:
                a=x+r;w=.078;d=.071;h=.112
                self.box(a,y+h/2,z,w,h,d,'#e8e1c9')
                self.front(a,y+h*.52,z+d*.5+.001,w*.94,h*.91,key)
                for sign in [-1,1]:
                    self.face([(a-w/2,y+h,z+sign*d/2),(a+w/2,y+h,z+sign*d/2),(a+w/2,y+h+.034,z),(a-w/2,y+h+.034,z)],bright)
                self.box(a,y+h+.035,z,.079,.013,.012,accent)
            return
        # Pre-portioned chilled trays. The vertical sidewalls are tapered to a raised
        # dark or foam rim. An ingredient label covers just one corner of the food.
        self.roundbox(x,y+.010,z,.19,.02,.137,.005,'#27352f' if key not in ('pork','beef') else '#d8cab2')
        self.roundbox(x,y+.022,z,.202,.012,.146,.004,'#485649' if key not in ('pork','beef') else '#f2e2c8')
        if key in ('salmon','mackerel','pork','beef'):
            food={'salmon':'#de8664','mackerel':'#829da2','pork':'#d79482','beef':'#b96361'}[key];skin='#51676a' if key=='mackerel' else '#f2bf9f'
            for idx in range(3):
                px=x+(idx-1)*.051;cy=y+.032+idx*.003
                pts=[(-.024,-.043),(.013,-.050),(.028,-.026),(.022,.041),(-.009,.046),(-.028,.019)]
                f=[(px+u,cy+.010,z+v) for u,v in pts]
                self.face(f[::-1],food)
                for i in range(len(f)):
                    q=f[(i+1)%len(f)];p=f[i];self.face([(p[0],cy-.007,p[2]),p,q,(q[0],cy-.007,q[2])],skin if i%3==0 else food)
                for line in range(2):
                    zz=z-.021+line*.028
                    self.face([(px-.019,cy+.0103,zz+.008),(px+.019,cy+.0103,zz-.004),(px+.021,cy+.0103,zz-.002),(px-.018,cy+.0103,zz+.011)][::-1],'#efc3a8')
        elif key=='sushi':
            for i in [-1,0,1]:
                a=x+i*.051
                self.roundbox(a,y+.044,z,.043,.035,.071,.011,'#efe7d3')
                self.roundbox(a,y+.064,z,.048,.012,.078,.006,'#cf7957')
                self.box(a,y+.071,z,.012,.005,.075,'#465349')
        elif key=='croquette':
            for i in [-1,1]:self.ellipsoid(x+i*.041,y+.051,z,.040,.024,.050,'#c4924e',9)
        else:
            self.roundbox(x-.041,y+.045,z,.082,.026,.095,.009,'#f2e6ce')
            self.box(x-.040,y+.059,z,.043,.006,.081,'#374a3f')
            for i in range(3):self.ellipsoid(x+.036+(i%2)*.021,y+.049,z-.025+i*.025,.023,.018,.022,['#aa6138','#7f9956','#e0a355'][i],8)
        self.cover(x+.053,y+.075,z+.025,.071,.046,key)
class DistantStock(Goods):
    """An opaque pack silhouette replaces subpixel contents and type beyond the first aisle."""
    def __init__(self,layout):
        super().__init__('food',0)
        for key,x,y,z in layout:
            _,_,_,_,accent,bright=CARDS[key]
            if key in ('milk','juice'):w,h,d=.17,.148,.07
            elif key in ('peas','udon','cookies','bread'):w,h,d=.172,.189,.074
            else:w,h,d=.197,.059,.144
            self.box(x,y+h/2,z,w,h,d,bright)
            self.box(x,y+h*.72,z+d*.502,w*.92,h*.51,.001,accent)
def prepare_inputs(out):
    sys.path.insert(0,str(ROOT/'authoring/v37'))
    from fit_departments import read as source
    data=source('source/v294/retail-plan.json.zst')
    groups=defaultdict(list)
    for p in data['products']:groups[p['host']].append(p)
    records=[dict(h=h,products=groups[h['id']])for h in data['fixtures'] if h['model']=='fixture_cold_case' and groups[h['id']]]
    put(out/'cold-cases.json',records)
def make(scratch,proof):
    records=read(scratch/'cold-cases.json');native=read(scratch/'live-hosts.json')
    found=set(native['found']);bounds=read(scratch/'stockbounds.json')
    contacts=defaultdict(list)
    for x0,z0,x1,z1,x2,z2,y in native['surfaces']:
        contacts[round(y,4)].append(Polygon([(x0,z0),(x1,z1),(x2,z2)]))
    tops=sorted(y for y in contacts if abs((y-.3475)/.46-round((y-.3475)/.46))<.002)
    support={y:union_all(contacts[y]).buffer(-.006)for y in tops}
    patterns={};matched=[];skip=[];codes=Counter()
    for q in records:
        h=q['h'];id=h['id']
        if id not in found:skip.append(id);continue
        px,py,pz=h['p'];nx,nz=h['n'];yaw=math.atan2(nx,nz); sx=h['scale_x'];ss=h['scale']
        old=defaultdict(list);stock=defaultdict(list)
        for p in q['products']:
            dx,dz=p['p'][0]-px,p['p'][2]-pz
            x,z=(dx*nz-dz*nx)/sx,(dx*nx+dz*nz)/ss
            y=(p['p'][1]-py)/ss;lev=min(tops,key=lambda f:abs(f-y))
            b=bounds[p['model']]; w=p.get('scale_x',1.)
            old[lev].append(box(x+b[0]*w-.018,z+b[2]*p['scale']-.018,x+b[3]*w+.018,z+b[5]*p['scale']+.018))
            stock[lev].append(p['model'])
        items=[]
        for levelno,lev in enumerate(tops):
            if not stock[lev]:continue
            existing=set(stock[lev])
            group='fish' if 'sku_meat'in existing or 'sku_fish'in existing else ('deli' if 'sku_deli' in existing and levelno%2==0 else 'frozen') if 'sku_frozen'in existing or 'sku_deli' in existing else 'pantry'
            positions=[(x,.268) for x in [-.784,-.525,-.264,0,.264,.525,.784]]
            positions +=[(x,-.255)for x in [-.710,-.36,0,.36,.710]]+[(x,0.)for x in [-.329,.329]]
            for index,(x,z)in enumerate(positions):
                footprint=box(x-.106,z-.081,x+.106,z+.081)
                if not support[lev].covers(footprint) or any(r.intersects(footprint)for r in old[lev]):continue
                key=GROUPS[group][(index//2+levelno)%4];items.append([key,x,lev+.0008,z]);old[lev].append(footprint);codes[key]+=1
        if not items:skip.append(id);continue
        key='shelf_'+format(zlib.crc32(json.dumps(items).encode()),'08x')
        patterns[key]=items
        matched.append(dict(host=id,store=h['store_id'],wing=h['wing'],floor=h['floor'],p=[px,py,pz,yaw,sx,ss],model=key,packages=len(items),levels=len(set(i[2]for i in items))))
    art(scratch)
    for key,items in patterns.items():
        for filename,model in [(key,CabinetStock(items)),(key+'_distance',DistantStock(items))]:
            data=model.arrays()
            with (scratch/'models'/(filename+'.bin')).open('wb')as f:
                for mi in range(7):
                    arr=data.get(mi);f.write(struct.pack('<I',len(arr)if arr is not None else 0))
                    if arr is not None:f.write(arr.tobytes())
    put(ROOT/'authoring/v42/retail/chilled.json',matched)
    cells=read(scratch/'cells.json');by_name={c['name']:c for c in cells}
    for cell in cells:cell['rows']=[r for r in cell['rows'] if not r.get('chilled')]
    for r in matched:
        p=r['p'];name=f"{r['wing']}_{r['floor']}_{math.floor(p[0]/32)}_{math.floor(p[2]/32)}"
        c=by_name.setdefault(name,dict(wing=r['wing'],floor=r['floor'],name=name,rows=[]))
        c['rows'].append(dict(store=r['store'],host=r['host'],model=r['model'],p=p,chilled=True,rail=False,solids=[]))
    put(scratch/'cells.json',list(by_name.values()))
    summary={'surveyed':len(records),'runtime_mesh_matched':len(found),'stocked_cases':len(matched),'stocked_stores':len(set(r['store']for r in matched)),'cases_by_store':dict(Counter(r['store']for r in matched)),'shelf_levels':sum(r['levels']for r in matched),'modeled_packages':sum(r['packages'] for r in matched),'package_types':dict(codes),'shared_packing_patterns':len(patterns),'not_stocked_without_runtime_host':skip,'native_support_heights_m':tops}
    put(proof/'existing-cold-cabinets.json',summary)
    print({k:v for k,v in summary.items() if k not in ('not_stocked_without_runtime_host','cases_by_store','package_types')})
if __name__=='__main__':
    scratch=Path(sys.argv[2])
    if sys.argv[1]=='locate':prepare_inputs(scratch)
    else:make(scratch,Path(sys.argv[3]))
