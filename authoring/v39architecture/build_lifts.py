"""Bespoke cabin families and sliding leaves from the working lifts' actual car and clear-opening dimensions."""
from pathlib import Path
import struct,math,json
import numpy as np
import build_environments as g
from build_environments import solid_box as box,tube,strip,face,finish,iron,alu,lit,base,wood,trim,dark
def template(name):
 g.V=[];g.I=[];g.hashed={};g.O=np.zeros(3);g.B=np.eye(3);g.center=[0,0,0]
def write_template(name):
 with (g.stage/(name+'.bin')).open('wb') as f:f.write(struct.pack('<2I',len(g.V),len(g.I)));f.write(b''.join(g.V));f.write(np.asarray(g.I,dtype='<i4').tobytes())
def cabin(w,dep,wing):
 left,right=-w/2+.058,w/2-.058;back=dep/2-.073;front=-dep/2+.08
 # The satin liner terminates behind the original live cabin display. Recessed joints follow real wall returns.
 for i in range(5):
  xx=left+(i+.5)*(right-left)/5
  box(xx,1.2,back,(right-left)/5-.012,2.12,.027,wood[wing] if i in [0,4] else base[wing])
 for side,x in [(-1,left),(1,right)]:
  panels=4
  for i in range(panels):
   zz=front+(i+.5)*(back-front)/panels
   box(x,1.19,zz,.023,2.14,(back-front)/panels-.014,wood[wing] if i==2 else base[wing])
  box(x-side*.016,.145,0,.024,.155,back-front,dark[wing])
  box(x-side*.016,1.97,0,.022,.028,back-front,trim[wing])
  # Tubular handrails with wall returns and two fixed stanchions per side.
  xrail=x-side*.10
  poly=[(x,.90,front+.34),(xrail+.018*side,.9,front+.34),(xrail,.9,front+.37),(xrail,.9,back-.21),(x-side*.075,.9,back-.18),(x,.9,back-.18)]
  for a,b in zip(poly,poly[1:]):tube(a,b,.023,.023,alu,10)
  for z in [front+.54,back-.43]:
   tube((x,.84,z),(xrail,.9,z),.012,.012,trim[wing],8)
 box(0,.144,back-.018,right-left,.155,.026,dark[wing]);box(0,1.969,back-.018,right-left,.028,.023,trim[wing])
 for x in [left+.24,right-.24]:
  tube((x,.846,back-.01),(x,.90,back-.13),.012,.012,trim[wing],8)
 tube((left+.16,.9,back-.13),(right-.16,.9,back-.13),.023,.023,alu,10)
 # Printed liner panels and luminous plafonds use a 2.18 m minimum head clearance.
 for x in np.linspace(left+.33,right-.33,3):
  box(x,2.266,0,(right-left)*.23,.038,dep-.48,dark[wing])
  box(x,2.241,0,(right-left)*.215,.021,dep-.52,finish('f3e5c9',4,.48))
 for x in [left+.16,right-.16]:
  for z in np.linspace(front+.22,back-.22,12):box(x,2.262,z,.14,.022,.017,iron)
 for x in [left+.16,right-.16]:box(x,.006,0,.017,.008,dep-.20,trim[wing])
 box(0,.006,back-.10,w-.39,.008,.018,trim[wing])
def landing(w,clear,wing):
 # Positive local Z faces out toward arrivals; the existing door leaf face is at +.04.
 width=w+.14
 for side in [-1,1]:
  field=(width-clear)/2-.035
  x=side*(clear/2+field/2+.026)
  box(x,1.16,.106,field,2.28,.016,base[wing])
  box(side*(clear/2+.041),1.135,.115,.066,2.27,.048,trim[wing])
  box(side*(width/2-.024),1.14,.118,.024,2.18,.032,trim[wing])
  box(x,.09,.122,field-.035,.13,.023,dark[wing])
  if wing==1:
   for j in range(3):box(x+(j-1)*field*.20,1.89,.128,.029,.36+.15*(j%2),.016,wood[wing])
  if wing==2:
   for j in range(4):box(x,1.99+j*.058,.121,field*.71,.015,.021,trim[wing])
 box(0,2.43,.104,width,.34,.020,base[wing]);box(0,2.26,.119,width,.037,.048,trim[wing])
 box(0,2.475,.129,min(width-.40,clear+.12),.29,.026,dark[wing]);box(0,2.63,.13,width,.020,.034,trim[wing])
 # Call station and destination display on the fixed jamb clear of the actual sliding and sensor region.
 cx=(width+clear)*.25;cw=min(.46,(width-clear)*.38)
 box(cx,1.42,.127,cw,.53,.031,dark[wing]);box(cx,1.53,.144,cw-.064,.15,.012,iron)
 for a,b in [((cx-.028,1.311,.162),(cx,1.349,.162)),((cx,1.349,.162),(cx+.028,1.311,.162))]:tube(a,b,.0055,.0055,lit,6)
 wid=cw*.64
 for yy in [1.25,1.373]:box(cx,yy,.152,wid,.009,.014,trim[wing])
def sliding(w,h,dep,wing):
 # The machined hollow leaf occupies the same opening and travel envelope as its working collision shape.
 box(0,0,0,w,h,dep,alu)
 for side in [-1,1]:
  z=side*(dep/2+.001)
  box(0,0,z,w-.037,h-.035,.003,finish(['b7b0a7','a5aca8','a6afaf'][wing],0,.39,.71))
  box(-w*.42,0,z+side*.002,.009,h-.11,.003,trim[wing]);box(w*.42,0,z+side*.002,.009,h-.11,.003,trim[wing])
  box(0,-h*.435,z+side*.002,w-.049,.056,.003,dark[wing])
  for j in range(4):
   box(0,h*.216+j*.011,z+side*.002,(w-.11)*(.53+.12*j),.0018,.002,trim[wing])
elev=g.read(g.root/'source/elevators-v7.json');ids={};saved=set()
for d in elev:
 w,depth,clear=map(lambda k:round(d[k],3),('width','depth','door_width'))
 wing='ABC'.index(d['wing']) if d['wing'] in ['A','B','C'] else 2
 family=f'{wing}_{round(w*100)}_{round(depth*100)}_{round(clear*100)}';ids[d['id']]=family
 if family in saved:continue
 saved.add(family)
 for tag,builder in [('cabin',lambda:cabin(w,depth,wing)),('hall',lambda:landing(w,clear,wing)),('slide',lambda:sliding(clear*.5-.008,2.25,.08,wing)),('gate',lambda:sliding(clear*.5-.008,2.2,.06,wing))]:
  template(tag);builder();write_template(tag+'_'+family)
g.save(g.src/'lift-style-map.json',ids);print('Cabin families',len(saved),'for',len(elev),'working lifts and',sum(len(d['stops'])for d in elev),'stops')
