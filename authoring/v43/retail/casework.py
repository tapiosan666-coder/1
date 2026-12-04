"""Fit case cladding to the 2.01 x .956 m gables of the native cold cabinets.

The checked shelf arrangement is retained. Full and distant editions share
the same luminous hood, shelf-fronts, and perimeter material. This gives the
food anchor a continuous wall elevation from all directions.
"""
from pathlib import Path
import json,struct,sys
from showrooms import Salon,Goods,PROGRAMS,ROOT,BRASS,LUMINOUS,PAPER,METAL,VENEER,LAMP,MATT
from cold_stock import CabinetStock,DistantStock
from programs import BLACK

class Joinery(Salon):
    def __init__(self,keys,far):
        Goods.__init__(self,'food',0)
        groups=set(s[0] for s in keys)
        if 'salmon' in groups:
            finish='#41636b';colour='#a5aba1';variant=1
        elif 'milk' in groups:
            finish='#5e664b';colour='#b39470';variant=0
        else:
            finish='#815246';colour='#b59a71';variant=2
        self.coat=finish;self.trim=colour;self.v=variant;self.linen=PAPER
        # The original carcass has 90 mm insulated gables. Fold each metal-clad
        # side over the actual 2.01 m width; its dark reveals mark removable panels.
        for side in (-1,1):
            x=side*1.011
            self.box(x,1.076,-.002,.014,2.01,.901,finish)
            self.box(side*1.020,1.27,-.014,.006,1.14,.795,colour,VENEER)
            self.box(side*1.023,1.886,-.012,.011,.044,.80,BRASS,METAL)
            self.box(side*.959,1.07,.473,.087,2.05,.015,finish)
            if not far:
                self.box(side*1.021,.34,.02,.008,.143,.49,BLACK)
                for i in range(6):
                    self.box(side*1.028,.28+i*.023,.02,.010,.008,.47,colour,METAL)
                self.side_print(side,variant)
        # Under-shelf lips obscure the dead white extrusion while leaving price
        # strips and stock facing outward. The old back, opening and floor stay.
        for y in [.3475,.8075,1.2675,1.7275]:
            self.box(0,y-.025,.445,1.915,.048,.018,finish)
            self.box(0,y-.043,.453,1.87,.008,.008,BRASS,METAL)
            if not far:self.box(0,y-.041,.420,1.78,.012,.013,LUMINOUS,LAMP)
        self.box(0,2.12,.486,2.009,.175,.022,finish)
        self.box(0,2.210,.463,2.034,.016,.081,colour,METAL)
        self.box(0,2.035,.472,1.97,.010,.052,LUMINOUS,LAMP)
        # Keep the header ventilation at its existing location and carry the
        # editorial department strip between the two removable intake panels.
        self.plate(0,2.119,.505,.234,.142,variant)
        for side in [-.72,.72]:
            self.box(side,2.120,.502,.46,.061,.013,BLACK)
            if not far:
                for n in range(7):
                    self.box(side+(n-3)*.056,2.122,.511,.013,.055,.010,colour,METAL)

    def side_print(self,side,variant):
        x=1.028*side;cy=1.35
        from showrooms import image_uv
        sign=[(x,cy-.195,side*.312),(x,cy-.195,-side*.312),(x,cy+.195,-side*.312),(x,cy+.195,side*.312)]
        self.face(sign,'#ffffff',7,image_uv('food',variant))

def make(scratch):
    sets=json.loads((Path(__file__).parent/'cold-layouts.json').read_text())
    for name,positions in sets.items():
        for far in [False,True]:
            stock=DistantStock(positions) if far else CabinetStock(positions)
            casing=Joinery(positions,far)
            for s,data in casing.data.items():
                stock.data[s].extend(data)
            with (scratch/'model'/(name+('_distance' if far else '')+'.bin')).open('wb') as f:
                for i in range(11):
                    data=stock.data[i];f.write(struct.pack('<I',len(data)//36));f.write(data)
if __name__=='__main__':make(Path(sys.argv[1]))
