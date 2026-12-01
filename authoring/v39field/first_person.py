"""Original fitted scanning glove and interchangeable long-range optical head."""
from pathlib import Path
import math,bpy
from mathutils import Vector
code=Path(__file__).with_name('fabricate.py').read_text().split('\nclear()\nink=')[0]
exec(compile(code,'fabricate.py','exec'))
clear()
fabric=mat('Charcoal knitted glove',(.034,.046,.054),0,.89);leather=mat('Nubuck reinforcement',(.107,.087,.062),0,.76);piping=mat('Woven amber binding',(.58,.32,.104),.05,.50);coat=mat('Deep indigo jacket',(.061,.102,.164),0,.8)
metal=mat('Clasp chrome',(.43,.48,.58),.7,.23);lens=mat('Optical glass',(.026,.140,.161),.68,.13);cyan=mat('Reader emitter',(.16,.91,.7),.1,.27,1.5)
def sweep(name,cs,m,sub=1):
 vs=[];fs=[];n=16
 centers=[Vector(v[:3]) for v in cs]
 for i,(p,row) in enumerate(zip(centers,cs)):
  t=(centers[min(i+1,len(cs)-1)]-centers[max(i-1,0)]).normalized()
  axis=Vector((0,0,1)) if abs(t.z)<.85 else Vector((0,1,0))
  u=t.cross(axis).normalized();v=u.cross(t).normalized()
  for k in range(n):
   theta=2*math.pi*k/n;vs.append(p+u*row[3]*math.cos(theta)+v*row[4]*math.sin(theta))
 for i in range(len(cs)-1):
  for k in range(n):a=i*n+k;b=i*n+(k+1)%n;fs.append((b,a,a+n,b+n))
 fs+=[tuple(range(n)),tuple(reversed(range((len(cs)-1)*n,len(cs)*n)))]
 o=mesh(name,vs,fs,m)
 import bmesh
 bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(o.data);bm.free()
 for f in o.data.polygons:f.use_smooth=True
 sm=o.modifiers.new('Pressure softened surface','SUBSURF');sm.levels=sub
 return o
sweep('Cuffed sleeve',[(.14,-.32,-.095,.046,.037),(.132,-.27,-.094,.047,.038),(.117,-.19,-.096,.044,.034),(.09,-.126,-.077,.042,.032),(.076,-.105,-.068,.04,.030)],coat)
sweep('Wrist band',[(.092,-.14,-.082,.042,.033),(.09,-.136,-.079,.043,.034),(.073,-.102,-.064,.041,.032),(.07,-.099,-.062,.038,.03)],leather)
sweep('Palm',[(.08,-.133,-.077,.030,.026),(.076,-.112,-.067,.033,.029),(.071,-.074,-.052,.040,.033),(.066,-.035,-.040,.042,.030),(.062,-.005,-.043,.032,.028),(.055,.008,-.048,.011,.017)],fabric)
for i in range(4):
 y=.004-i*.019;z=-.046-i*.0025;r=.0112 if i<3 else .0097
 sweep('Curled finger '+str(i),[(.071,y-.008,z,.013,.012),(.064,y+.013,z-.006,r,r*.99),(.039,y+.022,z-.023,r*.94,r*.92),(.008,y+.022,z-.029,r*.91,r*.88),(-.024,y+.018,z-.022,r*.87,r*.85),(-.036,y+.011,z-.009,r*.76,r*.70),(-.037,y+.008,z-.003,r*.49,r*.45)],fabric)
 path('Finger welt',[(.072,y,z-.003),(.063,y+.018,z-.017),(.037,y+.025,z-.028)],.0009,leather)
sweep('Braced thumb',[(.08,-.092,-.059,.017,.017),(.101,-.069,-.043,.018,.017),(.101,-.049,-.019,.016,.016),(.083,-.040,.009,.015,.014),(.062,-.031,.021,.013,.012),(.053,-.025,.023,.007,.008)],leather)
path('Thumb saddle seam',[(.084,-.091,-.061),(.105,-.063,-.036),(.099,-.046,-.014),(.085,-.039,.005)],.0011,piping)
box('Cuff tag',(.113,-.115,-.069),(.008,.019,.021),piping,.002)
finish('glove')
clear()
for x in [-.032,.032]:
 path('Rail',[(x,.032,.016),(x,.071,.023),(x,.144,.024)],.009,metal)
 body=ell('Range module shell',(x,.137,.033),(.034,.066,.036),fabric)
 for y in [.142,.153,.164]:
  loop=[(x+.032*math.cos(2*math.pi*j/24),y,.034+.034*math.sin(2*math.pi*j/24)) for j in range(25)]
  path('Focus knurl',loop,.002,metal)
 ell('Collector lens',(x,.19,.035),(.025,.012,.026),lens)
 ell('Coaxial pulse ring',(x,.201,.036),(.012,.003,.012),cyan)
finish('optics')
