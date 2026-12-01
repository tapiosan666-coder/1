"""Blender: bevelled millwork, cut-and-sewn apparel, retail equipment and printed display media."""
import bpy, math, random, sys
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi
out=Path(sys.argv[sys.argv.index('--')+1]);root=out.parents[2];out.mkdir(exist_ok=True,parents=True)
def mat(name,color,rough=.55,metal=0.,image=None,em=0.):
 m=bpy.data.materials.get(name)
 if m:return m
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 if em:p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=em
 if image:
  t=m.node_tree.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(image),check_existing=True)
  m.node_tree.links.new(t.outputs['Color'],p.inputs['Base Color'])
 return m
def mesh(name,vertices,faces,m,uv=None):
 data=bpy.data.meshes.new(name);data.from_pydata(vertices,[],faces);data.materials.append(m);o=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(o)
 if uv:
  u=data.uv_layers.new()
  for f in data.polygons:
   for j in f.loop_indices:u.data[j].uv=uv[data.loops[j].vertex_index]
 return o
def bevel(o,r):
 if r<=0:return
 b=o.modifiers.new('Soft manufactured edge','BEVEL');b.width=r;b.segments=2;b.harden_normals=True
 n=o.modifiers.new('Corner normals','WEIGHTED_NORMAL');n.keep_sharp=True
def block(x,y,z,w,d,h,m,r=.012):
 bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z));o=bpy.context.object;o.dimensions=(w,d,h)
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m);bevel(o,min(r,min(w,d,h)*.34));return o
def rod(start,end,r,m,steps=12):
 v=Vector(end)-Vector(start);bpy.ops.mesh.primitive_cylinder_add(vertices=steps,radius=r,depth=v.length,location=(Vector(end)+Vector(start))*.5)
 o=bpy.context.object;o.rotation_euler=v.to_track_quat('Z','Y').to_euler();o.data.materials.append(m)
 for f in o.data.polygons:f.use_smooth=len(f.vertices)==4
 return o
def revolve(x,y,z,rings,m,ell=(1,1),n=16):
 pts=[(x+r*cos(2*pi*i/n)*ell[0],y+r*sin(2*pi*i/n)*ell[1],z+h) for h,r in rings for i in range(n)]
 faces=[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(len(rings)-1) for i in range(n)]
 faces.extend([tuple(reversed(range(n))),tuple(range(len(pts)-n,len(pts)))])
 o=mesh('Turned profile',pts,faces,m)
 for f in o.data.polygons[:-2]:f.use_smooth=True
 return o
def art(x,y,z,w,h,index):
 a=index%4/4;b=1-index//4/4
 return mesh('Printed matter',[(x-w/2,y,z-h/2),(x+w/2,y,z-h/2),(x+w/2,y,z+h/2),(x-w/2,y,z+h/2)],[(0,1,2,3)],printmat,[(a+.002,b-.248),(a+.248,b-.248),(a+.248,b-.002),(a+.002,b-.002)])
def cover(x,y,z,w,h,i):
 block(x,y,z,w,.045,h,ink,.004);art(x,y-.024,z,w*.975,h*.975,i)
def stitched(x,y,top,kind,col):
 # Elliptical sections build a real hollow garment, back and front draping differently.
 length=[.61,.86,.52,.71][kind%4]
 rings=[(0,.071,.045),(-.047,.15,.07),(-.083,.224,.085),(-.18,.171,.10),(-.32,.154,.097),(-length*.76,.174,.108),(-length,.197,.119)]
 vs=[];n=24
 for h,w,d in rings:
  for i in range(n):
   t=2*pi*i/n;fold=1+.055*sin(7*t+kind)+.026*cos(4*t+h*4)
   vs.append((x+w*cos(t)*fold,y+d*sin(t)*fold,top+h+.012*sin(5*t)*max(0,-h)))
 fs=[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(len(rings)-1) for i in range(n)]
 o=mesh('Soft draped garment',vs,[tuple(reversed(f)) for f in fs],col)
 for f in o.data.polygons:f.use_smooth=True
 for side in [-1,1]:
  length=.345 if kind%2 else .185
  sleeve=rod((x+side*.177,y,top-.09),(x+side*.266,y-.014,top-length),.078,col,14)
 rod((x-.17,y,top-.09),(x,y,top+.002),.012,wood,8);rod((x,y,top+.002),(x+.17,y,top-.09),.012,wood,8)
 rod((x,y,top),(x,y,top+.105),.009,metal,8)
 if kind%2:block(x,y-.103,top-.31,.010,.011,.35,light,.001)
def common_low(w=3.08):
 block(0,0,.082,w-.12,.83,.16,ink);block(0,0,.213,w,.94,.11,wood)
def bookwall(v):
 for x in [-1.48,0,1.48]:block(x,.30,1.04,.06,.38,2.04,wood)
 block(0,.47,1.05,3.01,.052,2.07,ink);block(0,.26,2.1,3.08,.51,.11,wood)
 for k in range(4):
  z=.23+.452*k;block(0,.145,z,3.02,.65,.037,wood);block(0,-.152,z-.022,2.94,.018,.019,glow)
  for j in range(6):
   if (j+k+v)%3==0:cover(-1.2+j*.48,-.07,z+.190,.26,.33,(k*5+j+v)%16)
def atelier(v):
 for x in [-1.44,1.44]:
  block(x,0,.07,.33,.71,.085,metal);rod((x,.17,.1),(x,.17,2.07),.026,metal)
 rod((-1.44,.17,2.07),(1.44,.17,2.07),.031,metal)
 for j in range(6):
  x=-1.19+j*.467;stitched(x,.15,1.965,(j+v)%4,[cloth1,cloth2,cloth3,cloth4][(j+v)%4])
 block(.72,-.14,.48,1.17,.56,.07,wood)
 for x in [.26,1.18]:
  for y in [-.34,.05]:rod((x,y,.02),(x,y,.46),.021,metal)
 for j in range(3):
  for k in range(2+j%2):block(.37+j*.34,-.14,.55+k*.052,.28,.36,.048,[cloth2,cloth1,cloth3][j],.018)
def fresh(v):
 block(0,.06,.14,2.98,.76,.16,ink)
 for j in range(3):
  x=(j-1)*.99;h=.69+.10*((j+v)%2)
  block(x,0,h*.5,.95,.90,h,wood)
  for y in [-.41,.40]:block(x,y,h+.07,.95,.052,.14,wood)
  for i in [-1,1]:block(x+i*.454,0,h+.06,.042,.85,.13,wood)
  block(x,-.466,h-.059,.79,.022,.105,ink)
 for x in [-1.43,1.43]:
  rod((x,.36,.66),(x,.36,2.23),.029,metal)
 block(0,.31,2.20,3.09,.27,.13,ink);block(0,.25,2.126,2.91,.08,.018,glow)
def beauty(v):
 for j in range(3):
  x=(j-1)*.98;h=[.78,.91,1.02][(j+v)%3]
  block(x,.04,h/2,.96,.74,h,wood if j==1 else light,.045)
  block(x,.01,h+.028,1.0,.84,.055,stone,.018)
  for i in range(4):
   for q in range(2):
    xx=x+(i-1.5)*.18;yy=.05+q*.17
    if i%2:revolve(xx,yy,h+.057,[(0,.045),(.113,.045),(.12,.027),(.16,.027)],cloth3,n=12)
    else:revolve(xx,yy,h+.057,[(0,.029),(.068,.029),(.069,.021),(.132,.018)],gold,n=12)
  if j!=1:continue
  rod((x,.24,h),(x,.24,1.61),.025,gold)
  revolve(x,.24,1.59,[(0,.23),(.025,.23)],metal,ell=(1,.42))
 block(0,.36,1.63,1.16,.05,.72,gold,.03);block(0,.319,1.63,1.09,.016,.65,mirror,.024)
 for x in [-.55,.55]:block(x,.302,1.63,.016,.022,.61,glow)
def media(v):
 block(0,0,.45,2.99,.74,.84,wood,.028);block(0,-.008,.91,3.08,.92,.095,stone,.023)
 for j in range(3):
  x=(j-1)*.99;w=[.75,.88,.70][(j+v)%3];block(x,.20,1.11,.095,.11,.34,ink)
  block(x,.20,1.45,w,.069,w*.61,ink,.028);art(x,.162,1.45,w-.033,w*.61-.042,(v+j*4+11)%16)
  block(x,-.28,.985,.20,.105,.025,light);block(x,-.305,1.012,.18,.032,.056,metal)
def arcade(v):
 for j in range(3):
  x=(j-1)*.97;col=[cloth1,cloth3,ink][(j+v)%3]
  outline=[(-.43,0),(.39,0),(.42,2.01),(.19,2.23),(-.34,2.23),(-.36,2.03),(-.17,1.96),(.012,1.24),(-.48,1.11),(-.46,.96),(-.29,.92)]
  vs=[(x+side*.431,y,z) for side in [-1,1] for y,z in outline];n=len(outline)
  ob=mesh('Cabinet carcass',vs,[tuple(range(n)),tuple(reversed(range(n,n*2)))]+[(k,(k+1)%n,(k+1)%n+n,k+n) for k in range(n)],col);bevel(ob,.013)
  screen=art(x,-.18,1.65,.73,.53,(11+v+j)%16)
  block(x,-.386,2.12,.79,.027,.12,glow);block(x,-.36,1.091,.76,.31,.032,ink)
  rod((x-.19,-.35,1.10),(x-.19,-.35,1.20),.021,metal)
  revolve(x-.19,-.35,1.19,[(0,.026),(.025,.043),(.053,.02)],cloth3)
  for k in range(4):revolve(x+.05+k*.081,-.34,1.114,[(0,.028),(.016,.03)],gold,n=12)
def market_shelf(v):
 block(0,.373,1.,3.05,.07,1.90,wood)
 for x in [-1.48,1.48]:block(x,.28,1.09,.065,.41,2.13,metal)
 for i in range(4):
  z=.26+i*.44;block(0,.04,z,3.01,.79,.059,wood);block(0,-.354,z-.005,2.99,.015,.035,gold)
 block(0,.22,2.08,3.08,.46,.075,ink)
def shoes(v):
 for x in [-1.36,0,1.36]:block(x,.34,1.02,.071,.085,2.01,metal)
 for j in range(6):
  x=(j%3-1)*1.01;z=.73+(j//3)*.66+.085*((j+v)%2)
  block(x,.02,z,.84,.63,.047,wood);block(x,.26,z-.12,.25,.13,.24,metal)
  for k in range(2):
   xx=x+(k-.5)*.34
   revolve(xx,-.02,z+.024,[(0,.128),(.038,.138),(.069,.128),(.076,.107)],light,(.66,1.35))
   revolve(xx,-.008,z+.084,[(0,.121),(.061,.107),(.105,.071),(.118,.061)], [cloth1,cloth2,cloth3][(j+k+v)%3],(.59,1.41))
   for h in range(3):block(xx,-.059+h*.036,z+.164,.114,.013,.011,light)
def foodservice(v):
 block(0,.07,.46,2.99,.76,.87,wood,.035)
 for i in range(25):block(-1.425+i*.119,-.328,.47,.038,.044,.73,walnut,.009)
 block(0,-.012,.936,3.1,.98,.09,stone,.027)
 block(-.65,.19,1.22,1.36,.37,.48,metal,.053);block(-.65,-.004,1.25,1.21,.02,.23,ink)
 for x in [-1.05,-.71,-.38]:rod((x,-.015,1.23),(x,-.138,1.13),.023,metal)
 for i in range(3):
  revolve(.32+i*.315,-.065,.99,[(0,.073),(.014,.074),(.025,.056),(.122,.082),(.130,.079),(.115,.067)],light)
 cover(.92,.30,1.52,.74,.84,(v+7)%16)
def open_fixture(v):market_shelf(v)
def deli(v):
    block(0,.07,.33,3.02,.78,.64,ink,.03)
    for j in range(24):block(-1.40+j*.122,-.332,.43,.069,.043,.48,wood,.007)
    block(0,0,.69,3.09,.94,.095,stone,.023)
    for y,z in [(-.38,.78),(.34,1.14)]:block(0,y,z,3.03,.28,.048,light,.012)
    # Open customers' side: a real overhanging sneeze guard, not an opaque box.
    for x in [-1.47,1.47]:rod((x,.36,.71),(x,.15,1.48),.026,metal)
    block(0,.13,1.49,3.06,.58,.042,glass,.008)
    block(0,-.13,1.488,3.08,.025,.055,gold)
    block(0,.37,.94,3.0,.045,.39,stone)
def music(v):
    block(0,.06,.50,3.02,.78,.91,wood,.037)
    for j in range(3):
        x=(j-1)*.99
        block(x,-.075,.97,.9,.64,.074,ink)
        revolve(x,-.10,1.008,[(0,.222),(.016,.222)],metal)
        revolve(x,-.10,1.027,[(0,.194),(.013,.194)],ink)
        revolve(x,-.10,1.04,[(0,.062),(.004,.062)],cloth3)
        rod((x+.27,.073,1.05),(x+.12,-.076,1.07),.009,metal)
        cover(x,.34,1.26,.49,.49,(j+v*3)%16)
    for x in [-1.29,1.29]:
        block(x,.33,1.30,.32,.21,.61,ink)
def cookshop(v):
    block(0,0,.42,3.03,.82,.82,wood,.022)
    for j in range(4):
        x=-1.12+j*.745
        block(x,-.422,.47,.69,.037,.67,light,.008)
        block(x,-.454,.70,.20,.033,.025,metal)
    block(0,0,.878,3.09,.95,.10,stone,.022)
    for x in [-1.4,1.4]:rod((x,.31,.89),(x,.31,1.99),.026,metal)
    rod((-1.4,.31,1.98),(1.4,.31,1.98),.03,metal)
    for j in range(5):
        x=(j-2)*.49;rod((x,.30,1.92),(x,.30,1.71),.016,metal)
        utensil=revolve(x,.30,1.60,[(0,.074),(.03,.090),(.16,.069)],metal,(1,.39))
def stadium(v):
    for x in [-1.44,1.44]:
        rod((x,.35,.04),(x,.35,2.0),.033,metal)
    for i in range(12):
        z=.17+i*.151;rod((-1.44,.34,z),(1.44,.34,z),.014,metal)
    for j in range(6):
        x=(j%3-1)*.98;z=.61+(j//3)*.77
        block(x,.025,z,.79,.70,.058,wood)
        block(x,.27,z-.09,.11,.15,.18,metal)
    block(0,.32,2.06,3.04,.14,.14,ink)
def playroom(v):
    for j in range(3):
        x=(j-1)*.99;z=[.58,.80,.68][(v+j)%3]
        block(x,.075,z*.5,.94,.82,z,[cloth1,cloth3,cloth4][(v+j)%3],.09)
        block(x,.075,z+.032,.96,.86,.063,light,.028)
        cover(x,.34,z+.43,.54,.62,(j+v*4)%16)
def pharmacy(v):
    block(0,.37,.98,3.05,.067,1.94,light)
    for i in range(4):
        z=.244+i*.436;block(0,.049,z,3.04,.74,.057,metal)
        block(0,-.325,z-.015,3.05,.033,.073,cloth1)
        for j in range(13):
            x=-1.34+j*.224;h=.17+.044*((j//3+i+v)%3)
            if (j//3+i+v)%2==0:
                block(x,.047,z+h*.5+.031,.157,.123,h,light,.007)
                block(x,-.019,z+h*.46,.151,.006,.039,cloth2 if i%2 else cloth3,.001)
            else:
                revolve(x,.047,z+.03,[(0,.060),(h*.72,.061),(h*.85,.041),(h,.04)],cloth4 if j%3==0 else cloth2)
                revolve(x,.047,z+h+.03,[(0,.042),(.033,.042)],light)
def magazine(v):
    block(0,.29,.82,3.04,.30,1.53,wood)
    for i in range(3):
        z=.29+i*.40;y=-.34+i*.20
        block(0,y+.03,z,3.01,.27,.055,wood)
        for j in range(7):
            x=(j-3)*.416;cover(x,y,z+.223,.324+(j%2)*.036,.385,(j+i*5+v*3)%16)
        block(0,y-.039,z+.06,3.04,.031,.06,gold)

def civic(v):
    # Bent laminated seat sweeps from the back rail towards the walking lane.
    # Identical footprint to the surveyed three-person rest bay, with an open transfer end.
    if v==0:
        for x in (-1.24,.22):
            block(x,.06,.215,.32,.61,.43,stone,.04)
        block(-.51,.06,.49,2.54,.74,.14,wood,.065)
        for j in range(3):
            x=-1.31+j*.79;block(x,-.012,.586,.72,.55,.09,cloth4,.042)
            back=block(x,.315,.817,.72,.11,.50,cloth4,.044);back.rotation_euler.x=-.085
        for x in [-1.68,.66]:rod((x,.30,.48),(x,.31,1.04),.024,gold)
        block(1.05,.04,.302,.53,.63,.60,stone,.028)
    elif v==1:
        for t in (-1.22,.35):block(t,.12,.22,.37,.72,.44,ink,.025)
        for j in range(7):
            y=-.34+j*.113;verts=[]
            for k in range(17):
                x=-1.75+k*.151;dt=.09*sin((k/16)*pi)
                for ddy,dz in [(-.041,0),(.041,0),(.041,.061),(-.041,.061)]:verts.append((x,y+ddy+dt,.445+dz))
            faces=[(k*4+i,k*4+(i+1)%4,(k+1)*4+(i+1)%4,(k+1)*4+i) for k in range(16) for i in range(4)]
            o=mesh('Laminated seat slat',verts,faces,wood);bevel(o,.007)
        for x in [-1.40,.28]:rod((x,.28,.15),(x,.38,.89),.031,metal)
        for j in range(3):block(-.54,.361+j*.011,.67+j*.105,2.29,.074,.078,wood,.012)
        revolve(1.04,.04,0,[(0,.24),(.36,.17),(.45,.32),(.49,.32)],stone,n=32)
    else:
        for x in (-1.24,.26):
            block(x,.04,.21,.29,.62,.42,stone,.034)
        for j in range(6):block(-.54,-.29+j*.113,.465,2.46,.096,.082,walnut,.011)
        for x in [-1.64,.52]:
            rod((x,.24,.42),(x,.24,.79),.025,metal)
            rod((x,.24,.77),(x,-.16,.77),.03,metal)
        block(1.02,.04,.23,.50,.57,.46,wood,.016)
def awning(v):
    foodservice(v)
    for x in [-1.40,1.40]:
        for y in [-.33,.35]:rod((x,y,.95),(x,y,2.39+y*.18),.026,metal)
    for j in range(12):
        x=-1.53+j*.255;coords=[]
        for xx in [x,x+.255]:
            for k in range(7):
                t=k/6;y=-.62+t*1.15;coords.append((xx,y,2.36+.15*t+.065*sin(pi*t)))
        o=mesh('Woven canopy',coords,[(k,k+7,k+8,k+1) for k in range(6)],cloth2 if j%2 else cloth1)
        so=o.modifiers.new('Sewn edge','SOLIDIFY');so.thickness=.012
        block(x+.128,-.621,2.306,.255,.018,.105,cloth2 if j%2 else cloth1,.005)
    for y,z in [(-.60,2.345),(.51,2.49)]:rod((-1.52,y,z),(1.52,y,z),.022,metal)

jobs={'atelier':atelier,'library':bookwall,'produce':fresh,'cosmetics':beauty,'digital':media,'arcade':arcade,'footwear':shoes,'bar':foodservice,'gallery':open_fixture,'deli':deli,'music':music,'cookshop':cookshop,'sport':stadium,'play':playroom,'pharmacy':pharmacy,'press':magazine,'civic':civic,'awning':awning}
for style,builder in jobs.items():
 if len(sys.argv)>sys.argv.index('--')+2 and style not in sys.argv[sys.argv.index('--')+2:]:continue
 for variant in range(3):
  bpy.ops.wm.read_factory_settings(use_empty=True)
  hue=[(.095,.22,.18),(.22,.16,.12),(.13,.16,.24)][variant]
  ink=mat('Kiln enamel',(.049,.062,.066));wood=mat('Quartersawn ash',(.57,.37,.19),.45,image=root/'assets/v38/surfaces/wood_floor-color.webp');walnut=mat('Smoked oak',(.26,.14,.071))
  stone=mat('Honed stone',(.76,.72,.62),.33);metal=mat('Satin nickel',(.48,.5,.50),.31,.8);gold=mat('Anodised brass',(.54,.34,.14),.32,.7);mirror=mat('Silver mirror',(.75,.80,.80),.10,.94)
  light=mat('Earthenware',(.84,.80,.71),.39);glow=mat('Opal diffuser',(1,.84,.62),.38,em=2.15)
  cloth1=mat('Woven forest',hue,.91);cloth2=mat('Woven ivory',(.69,.64,.50),.90);cloth3=mat('Woven clay',(.53,.17,.106),.85);cloth4=mat('Woven indigo',(.095,.14,.24),.88)
  sheet={'bar':'service-editions.jpg','awning':'service-editions.jpg','arcade':'arcade-editions.jpg','digital':'device-editions.jpg'}.get(style,'editions.jpg')
  printmat=mat('Printed stock',(1,1,1),.47,image=root/'assets/v38/surfaces'/sheet)
  glass=mat('Safety glass',(.59,.74,.74),.15)
  if style=='deli':
   p=glass.node_tree.nodes.get('Principled BSDF');p.inputs['Alpha'].default_value=.24
  builder(variant)
  bpy.ops.object.select_all(action='SELECT');bpy.ops.object.convert(target='MESH')
  bpy.context.view_layer.objects.active=next(o for o in bpy.context.scene.objects if o.type=='MESH');bpy.ops.object.join()
  obj=bpy.context.object;bpy.ops.object.transform_apply(location=True,rotation=True,scale=True);obj.name=style
  bpy.ops.export_scene.gltf(filepath=str(out/(style+'-'+str(variant)+'.glb')),export_format='GLB',use_selection=True,export_animations=False,export_image_format='AUTO',export_lights=False,export_cameras=False)
