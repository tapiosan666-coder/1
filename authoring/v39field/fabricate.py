"""Original hand scanner, equipment dispatch case, and animated calico search cat. Z up in Blender."""
import math
from pathlib import Path
import bpy
from mathutils import Vector
from math import pi,cos,sin
OUT=Path(__file__).resolve().parents[2]/'assets/v39field'
def mat(name,color,metal=0,rough=.48,emission=0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough
 if emission:p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=emission
 return m
def mesh(name,verts,faces,m):
 me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update();o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);me.materials.append(m);return o
def bevel(o,r=.006,n=3):
 mod=o.modifiers.new('Rolled edges','BEVEL');mod.width=r;mod.segments=n
 mod=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL');mod.keep_sharp=True
 return o
def box(name,pos,dims,m,r=.004):
 bpy.ops.mesh.primitive_cube_add(size=1,location=pos);o=bpy.context.object;o.name=name;o.scale=dims;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m);return bevel(o,r)
def ell(name,p,scale,m,seg=20):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=12,location=p);o=bpy.context.object;o.name=name;o.scale=scale;o.data.materials.append(m)
 for f in o.data.polygons:f.use_smooth=True
 return o
def path(name,points,r,m):
 c=bpy.data.curves.new(name,'CURVE');c.dimensions='3D';c.resolution_u=6;c.bevel_depth=r;c.bevel_resolution=3;c.use_fill_caps=True
 s=c.splines.new('BEZIER');s.bezier_points.add(len(points)-1)
 for idx,p in enumerate(points):
  v=s.bezier_points[idx];v.co=p[:3];v.radius=p[3] if len(p)>3 else 1;v.handle_left_type='AUTO';v.handle_right_type='AUTO'
 o=bpy.data.objects.new(name,c);bpy.context.collection.objects.link(o);c.materials.append(m);return o
def loft(name,loops,material,seg=32,sub=1):
 vs=[];fs=[]
 for x,y,z,rx,ry in loops:
  for k in range(seg):vs.append((x+rx*cos(2*pi*k/seg),y+ry*sin(2*pi*k/seg),z))
 for i in range(len(loops)-1):
  for k in range(seg):a=i*seg+k;b=i*seg+(k+1)%seg;fs.append((a,b,b+seg,a+seg))
 fs.extend([tuple(reversed(range(seg))),tuple(range((len(loops)-1)*seg,len(loops)*seg))]);o=mesh(name,vs,fs,material)
 for f in o.data.polygons:f.use_smooth=True
 if sub:m=o.modifiers.new('Continuous silhouette','SUBSURF');m.levels=sub
 return o
def root(name):
 o=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(o);return o
def nest(o,parent):
 bpy.context.view_layer.update();w=o.matrix_world.copy();o.parent=parent;o.matrix_world=w;return o
def finish(name):
 bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_apply=True,export_yup=True,export_animations=False,export_cameras=False,export_lights=False)
def clear():bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
clear()
ink=mat('Graphite elastomer',(.032,.048,.068),0,.7);blue=mat('Petrol enamel',(.064,.193,.225),.42,.27);steel=mat('Milled anodised brass',(.66,.448,.184),.73,.24);glass=mat('Polarised display',(.015,.052,.067),.28,.13);cyan=mat('Phosphor mint',(.13,.92,.73),0,.27,1.5);bone=mat('Warm composite shell',(.72,.71,.57),.17,.4)
# Tapered vertical instrument casting with rounded cross-section, battery grip and separate bezel.
for n,m,sc,z in [('Lower shell',ink,1,-.006),('Instrument coat',blue,.95,0)]:
 loft(n,[(0,.015,z,.048*sc,.081*sc),(0,0,.014+z,.057*sc,.102*sc),(0,.006,.032+z,.059*sc,.106*sc),(0,.008,.052+z,.054*sc,.101*sc)],m)
grip=box('Battery grip',(0,-.016,-.031),(.072,.105,.072),ink,.019);grip.rotation_euler.x=-.14
for side in [-1,1]:
 for i in range(5):box('Grip finger rib',(side*.035,-.056+i*.017,-.036),(.006,.008,.046),blue,.002)
 box('Protective side runner',(side*.052,.011,.029),(.009,.137,.022),bone,.004)
box('Display machined bezel',(0,.006,.052),(.085,.113,.012),steel,.005)
box('Transflective lens',(0,.003,.060),(.077,.100,.008),glass)
for j in range(7):
 box('Signal division',(-.028+j*.009,-.030,.065),(.005,.0025,.0014),cyan,.0004)
for j in range(3):box('Tactile select key',(-.025+j*.025,-.069,.056),(.014,.011,.005),bone,.003)
for side in (-1,1):
 ell('Front scan optic',(side*.026,.099,.028),(.013,.005,.013),glass)
 ell('Optic emitter',(side*.026,.103,.028),(.007,.002,.007),cyan)
 path('Lanyard mount',[(.038,-.064,.006),(.048,-.088,.004),(.036,-.095,.006)],.003,steel)
finish('reader')
clear()
for name,p,d,m,r in [('Case shell',(0,0,.22),(.74,.49,.41),blue,.035),('Seal',(0,0,.39),(.75,.497,.025),ink,.009),('Lid',(0,0,.437),(.753,.50,.075),bone,.024),('Base bumper',(0,0,.055),(.755,.51,.07),ink,.018)]:
 box(name,p,d,m,r)
for x in [-.295,.295]:
 for y in [-.219,.219]:
  box('Corner rail',(x,y,.225),(.06,.045,.34),ink,.009)
 for z in [.37,.415]:box('Latch',(x*.73,-.258,z),(.078,.022,.043),steel,.005)
for y in [-.15,.15]:box('Lid pressing',(0,y,.479),(.57,.024,.013),blue)
path('Leather handle',[(-.115,-.265,.278),(-.098,-.307,.308),(0,-.312,.318),(.098,-.307,.308),(.115,-.265,.278)],.015,ink)
box('Dispatch plate',(0,-.251,.190),(.27,.014,.082),steel)
finish('case')
clear()
fur=mat('Milk sable coat',(.80,.74,.60),0,.86);red=mat('Ginger markings',(.43,.155,.05),0,.84);dark=mat('Smoke tabby',(.067,.061,.057),0,.85);blush=mat('Ear velvet',(.62,.30,.25));nose=mat('Rose brown',(.24,.094,.081));iris=mat('Olive eye',(.42,.55,.20),.1,.21);onyx=mat('Pupil',(.018,.023,.018),.08,.20)
torso=loft('Body',[(0,.032,.14,.065,.18),(0,.015,.175,.093,.245),(0,.015,.23,.115,.264),(0,.008,.317,.099,.25),(0,.012,.355,.065,.20),(0,.01,.369,.016,.105)],fur)
# Coat patches follow the torso silhouette. They are material assignments, never stacked patches.
torso.data.materials.append(red);torso.data.materials.append(dark)
for f in torso.data.polygons:
 x,y,z=f.center;f.material_index=2 if x<-.03 and y>.02 and z>.225 else (1 if ((x>.01 and y<.03 and z>.225) or (x<0 and y<-.14)) else 0)
head=root('Head');head.location=(0,.211,.338)
for n,p,s,m in [('Cranium',(0,.233,.389),(.107,.090,.094),red),('White blaze',(0,.291,.38),(.052,.04,.055),fur),('Cheek L',(-.044,.305,.353),(.046,.035,.032),fur),('Cheek R',(.044,.305,.353),(.046,.035,.032),fur),('Chin',(0,.29,.322),(.039,.031,.025),fur),('Nose',(0,.337,.365),(.021,.008,.012),nose)]:
 nest(ell(n,p,s,m),head)
for side in [-1,1]:
 x=side*.066
 def ear(name,p0,p1,p2,p3,m):
  o=mesh(name,[p0,p1,p2,p3],[(0,2,1),(0,1,3),(1,2,3),(2,0,3)],m);return nest(bevel(o,.004),head)
 ear('Outer ear',(x-.039,.235,.436),(x+.039,.235,.436),(side*.096,.21,.521),(x,.185,.439),dark if side<0 else red)
 ear('Inner ear',(x-.022,.239,.445),(x+.022,.239,.445),(side*.092,.218,.499),(x,.227,.451),blush)
 nest(ell('Eyelid',(side*.052,.303,.393),(.030,.013,.018),dark),head);nest(ell('Iris',(side*.052,.314,.393),(.022,.009,.014),iris),head)
 nest(ell('Slit pupil',(side*.051,.322,.395),(.006,.003,.011),onyx),head)
 nest(ell('Catchlight',(side*.049,.325,.400),(.003,.002,.003),bone),head)
 for h in range(3):
  nest(path('Whisker',[(side*.05,.329,.351+h*.004),(side*.092,.347,.347+h*.007),(side*(.14+h*.005),.35,.344+h*.01,.18)],.00085,bone),head)
for side in [-1,1]:
 for fore in [0,1]:
  y=.165 if fore else -.157;x=side*.064;leg=root(('Fore' if fore else 'Hind')+('Left' if side<0 else 'Right'));leg.location=(x,y,.235)
  nest(loft('Forearm' if fore else 'Haunch',[(x,y+.017,.027,.025,.041),(x,y+.004,.050,.025,.032),(x,y-.019,.120,.025,.032),(x,y+.001,.19,.035 if fore else .05,.044 if fore else .065),(x,y,.26,.031 if fore else .05,.039 if fore else .06)],fur if side>0 else red),leg)
  nest(ell('Paw',(x,y+.027,.027),(.031,.048,.025),fur),leg)
tail=root('Tail');tail.location=(0,-.205,.27)
nest(path('Plume',[(0,-.19,.26,1.1),(.011,-.29,.32,1),(.037,-.343,.433,.82),(.06,-.359,.50,.66),(.095,-.354,.53,.4)],.025,red),tail)
nest(path('Tail tip',[(.059,-.358,.50,.66),(.079,-.36,.521,.53),(.096,-.353,.53,.28)],.0255,dark),tail)
# A soft collar and a small triangular brass tag distinguish the helper at player distance.
path('Survey collar',[(-.06,.188,.323),(-.054,.236,.318),(0,.262,.309),(.054,.236,.318),(.06,.188,.323)],.009,blue)
tag=mesh('Identification tag',[(-.014,.261,.306),(.014,.261,.306),(0,.264,.28)],[(0,1,2),(2,1,0)],steel)
finish('search_cat')
