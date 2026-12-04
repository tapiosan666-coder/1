"""Shop-built joinery of the clock market and the two distinct inter-wing passages.

All mesh coordinates are metres. Bridge bays use the physically surveyed floor, side
glazing and slab soffit. Furnishings stay outside the middle 4.5 m of each link.
"""
import argparse
import json
import math
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'authoring/v43/horology'))
from model import Builder, UP, v, section, sweep

class Joinery(Builder):
    grain = None

    def face(self, points, col, mat='enamel', normal=None, uv=None):
        if mat=='wood' and uv is None and self.grain is not None:
            points=np.asarray(points)
            tangent=self.grain
            n=np.cross(points[1]-points[0],points[2]-points[0])
            across=np.cross(n,tangent)
            if np.linalg.norm(across)>1e-7:
                across/=np.linalg.norm(across)
                uv=[(np.dot(p,tangent)/1.7,np.dot(p,across)/.52) for p in points]
        super().face(points,col,mat,normal,uv)


ASH, END, OIL, BRASS, DARK, LIGHT = 'C89769', 'DDBD92', '755234', 'C2A06D', '425252', 'FFE2B1'


def rail(mesh, points, width, depth, axis, color, material):
    mesh.grain=np.asarray(points[-1])-np.asarray(points[0])
    mesh.grain/=max(1e-8,np.linalg.norm(mesh.grain))
    sweep(mesh, points, section(width,depth,min(.018,width*.19,depth*.19)),axis,color,material)


def stall(work):
    frame=Joinery(work,'market_frame',[0,0,0])
    roof=Joinery(work,'market_eaves',[0,0,0])
    # The roof shades the preparation bench at the back. The frontage is open
    # above its merchandise, leaving a continuous view upwards to the clock.
    for x in [-1.37,1.37]:
        p=v(x,0,-1.07)
        rail(frame,[p,p+UP*.12],.22,.19,v(0,0,1),DARK,'metal')
        rail(frame,[p+UP*.10,p+UP*2.17],.085,.085,v(0,0,1),ASH,'wood')
        rail(frame,[v(x,1.86,-1.07),v(x,2.10,-.36)],.060,.06,v(1,0,0),BRASS,'metal')
        rail(frame,[v(x,2.13,-1.29),v(x,2.13,-.25)],.067,.075,v(1,0,0),OIL,'wood')
    for z in [-1.24,-.32]:
        rail(roof,[v(-1.50,2.13,z),v(1.50,2.13,z)],.082,.07,v(0,0,1),OIL,'wood')
    for i in range(23):
        x=-1.46+i*2.92/22
        points=[v(x,2.19+.045*math.sin(math.pi*j/12),-1.29+j*1.04/12) for j in range(13)]
        rail(roof,points,.070,.043,v(1,0,0),[ASH,END,'BD926D'][i%3],'wood')
    rail(roof,[v(-1.27,2.081,-.36),v(1.27,2.081,-.36)],.040,.030,v(0,0,1),LIGHT,'lens')
    portal=Joinery(work,'market_entry',[0,0,0])
    # A floor-standing programme header on the west side replaces the full-width
    # truss. The sign itself remains the original locally produced event artwork.
    for x in [-5.24,-2.48]:
        p=v(x,0,0)
        rail(portal,[p,p+UP*.105],.37,.39,v(0,0,1),DARK,'metal')
        rail(portal,[p+UP*.08,p+UP*2.35],.095,.12,v(0,0,1),ASH,'wood')
    rail(portal,[v(-5.48,2.22,0),v(-2.24,2.22,0)],.46,.08,v(0,0,1),OIL,'wood')
    return [frame.write(),roof.write(),portal.write()]


def bridge(work,row):
    _,_,code,x,z,y,yaw,old_soffit=row
    ab=code.startswith('AB')
    pos=[x,y,z]
    b=Joinery(work,code,pos)
    # Each module is modelled on its surveyed longitudinal axis.
    along=v(math.sin(yaw),0,math.cos(yaw)); cross=v(math.cos(yaw),0,-math.sin(yaw))
    def at(station,h,side):return along*station+UP*h+cross*side
    upper='2F' in code
    soffit=min(old_soffit)-y
    # At the inter-wing expansion joints the actual soffit steps down.
    soffit=min(soffit,4.64 if upper else 4.78)
    number=int(code.split('-')[-1])
    if ab:
        # A folded clerestory ribbon moves up from the enclosed urban street
        # into the open glass span. Everything below the window head stays clear.
        half=9.166666/2
        for s in [-1,1]:
            margin=2.38
            for station in [-half+.20, .48*half]:
                path=[at(station,soffit-.92,margin*s),at(station,soffit-.65,2.29*s),
                      at(station+.12,soffit-.39,1.94*s),at(station+.31,soffit-.25,1.30*s),
                      at(station+.48,soffit-.19,.67*s)]
                rail(b,path,.145,.170,along,DARK if not upper else '76726A','metal')
                rail(b,[p-UP*.078 for p in path[1:]],.045,.135,along,END,'wood')
            for rank in range(5):
                height=soffit-.23-rank*.085
                side=1.04+rank*.26
                line=[at(t,height+.055*math.sin((number*2*half+t+half)/9.),
                         s*(side+.055*math.sin(t*.44))) for t in np.linspace(-half,half,9)]
                rail(b,line,.083,.105,UP,[ASH,'AA815A',END,'B88A61','987451'][rank],'wood')
            rail(b,[at(t,soffit-.73,s*2.35) for t in [-half+.07,half-.07]],.030,.047,UP,LIGHT,'lens')
        # A shallow bas-relief of one imaginary river can be followed from the
        # civic avenue to the garden. Each bay is one reach of the same artwork.
        # Place bronze, ceramic and stone on the glazed sill, below the view.
        if upper or number<4:
            side=1 if upper else -1
            for part in range(2):
                left=-half+.22+part*half
                width=half-.42
                back=s=2.47*side
                b.blade([at(left,.83,back),at(left+width,.83,back),at(left+width,1.22,back),at(left,1.22,back)],
                        '385255' if upper else '516365','patina',.022)
                def shore(t,bank):
                    world=number*2*half+t+half
                    return 1.027+.077*math.sin(world*.31)+.046*math.cos(world*.83)+bank*(.030+.014*math.sin(world*.88))
                for level,color in [(-2,'7F9290'),(-1,BRASS),(1,'CFB582'),(2,'839C93')]:
                    trace=[at(t,shore(t,level),side*2.450) for t in np.linspace(left+.05,left+width-.05,20)]
                    rail(b,trace,.012 if abs(level)==1 else .008,.010, cross,color,'metal')
                for j in range(2+number%3):
                    t=left+.55+(j+.5)*(width-1.1)/(2+number%3)
                    q=at(t,shore(t,1)+.029,side*2.442)
                    b.beam(q,q+UP*(.033+.012*((j+number)%4)),.034,.007,'B9A771','metal',6)
    else:
        # The wet-garden threshold has fan-shaped screens facing its masonry
        # abutments. Between the fans there is sky/glazing, with no upright
        # in the centre. C's shorter crossing uses a wider portal than A/B.
        half=3.45
        for s in [-1,1]:
            wall=2.43 if upper else 3.87
            side=s*wall
            outer=at(0,2.40,side)
            for j in range(9):
                run=(j-4)*.72
                knees=[outer+along*(j-4)*.065,
                       at(run*.40,3.23,s*(wall-.17-.20*abs(j-4)/4)),
                       at(run,soffit-.27,s*(wall-1.13+.14*abs(j-4)))]
                rail(b,knees,.105,.078,along,[ASH,'997857',END][j%3],'wood')
            rail(b,[at(t,soffit-.22,s*(wall-.85)) for t in [-half,half]],.12,.15,UP,DARK,'metal')
            rail(b,[at(t,soffit-.31,s*(wall-.85)) for t in [-half+.18,half-.18]],.031,.032,UP,LIGHT,'lens')
    b.provenance={'passage':code[:2],'floor':code[3:5],'soffit':soffit}
    return b.write()


def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('stage',type=Path)
    stage=ap.parse_args().stage;stage.mkdir(parents=True,exist_ok=True)
    rows=json.loads((ROOT/'source/v39architecture/landmarks.json').read_text())
    meshes=stall(stage)
    meshes.extend(bridge(stage,r) for r in rows if r[0]=='bridge')
    (stage/'workshop.json').write_text(json.dumps(meshes))
    print(len(meshes),'fabrication meshes',sum(m['triangles'] for m in meshes),'triangles')
if __name__=='__main__': main()
