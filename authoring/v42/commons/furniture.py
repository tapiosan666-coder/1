"""Model café furniture, staffed temporary retail and small exhibits in local metres."""
import math
from pathlib import Path
import sys
import numpy as np
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'authoring/v41/landmarks'))
from geometry import Builder,v,UP

WOOD='ac7852';LIGHTWOOD='d5ac78';DARKWOOD='583b32';BRASS='ad905f';STEEL='485353'
MILK='eee3cc';INK='283e40';SAGE='628675';BERRY='a45d56';TEAL='356c6b';CLAY='b77453'
LEAF='688053';WARM='ffd798';GLASS='bed6cd';STONE='a4a39a'
CARDS=['PAPER','WRAP','JOURNAL','BISCUIT','SEASON','CLOCK','HERB','CAFE','POT','PRESS','FIELD','TEA']
def ring(x,z,w,d,ch=.06):
 c=min(ch,w*.28,d*.28); a=w*.5;b=d*.5
 return [(x+a-c,z+b),(x+a,z+b-c),(x+a,z-b+c),(x+a-c,z-b),(x-a+c,z-b),(x-a,z-b+c),(x-a,z+b-c),(x-a+c,z+b)]
class Shop:
 def __init__(self,b,quality,variant):
  self.b=b;self.v=variant;self.quality=quality;self.hit=[];self.roles=[]
  self.tint=[TEAL,BERRY,'66739a'][variant%3];self.ink=[INK,'543f44','414751'][variant%3]
 def box(self,x,y,z,w,h,d,c,m='enamel',ch=.035):
  if min(w,h,d)<=.001:return
  q=ring(x,z,w,d,ch)
  self.b.face([v(i,y+h,j) for i,j in q],c,m)
  self.b.face([v(i,y,j) for i,j in reversed(q)],c,m)
  for (a,b),(e,f) in zip(q,q[1:]+q[:1]): self.b.face([v(a,y,b),v(e,y,f),v(e,y+h,f),v(a,y+h,b)],c,m)
 def block(self,x,y,z,w,h,d,c,m='enamel',ch=.035):
  self.box(x,y,z,w,h,d,c,m,ch);self.solid(x,y,z,w,h,d)
 def solid(self,x,y,z,w,h,d): self.hit.append([x,y+h/2,z,w,h,d])
 def pipe(self,a,b,r,col=BRASS,n=8,metal=True):
  self.b.beam(v(*a),v(*b),r,r,col,'metal' if metal else 'enamel',n)
 def lathe(self,x,y,z,profile,c,n=12,mat='enamel',oval=1.):
  rings=[[v(x+r*math.cos(j*math.tau/n),y+h,z+r*oval*math.sin(j*math.tau/n)) for j in range(n)] for h,r in profile]
  for aa,bb in zip(rings,rings[1:]):
   for j in range(n):self.b.face([aa[(j+1)%n],aa[j],bb[j],bb[(j+1)%n]],c,mat)
  self.b.face(rings[-1][::-1],c,mat);self.b.face(rings[0],c,mat)
 def plate(self,x,y,z,w,h,art,back=False):
  # Original printing is mapped exactly to a single atlas panel.
  idx=CARDS.index(art);u=(idx%4)/4;u1=u+.25;v0=(idx//4)/3;v1=v0+1/3
  a=[v(x-w/2,y,z),v(x+w/2,y,z),v(x+w/2,y+h,z),v(x-w/2,y+h,z)]
  if back:a=[a[1],a[0],a[3],a[2]]
  self.b.face(a,'ffffff','print',uv=[(u+.0005,v1-.0005),(u1-.0005,v1-.0005),(u1-.0005,v0+.0005),(u+.0005,v0+.0005)])
 def calendar(self,x,y,z,w,h,row,back=False):
  pts=[v(x-w/2,y,z),v(x+w/2,y,z),v(x+w/2,y+h,z),v(x-w/2,y+h,z)]
  if back:pts=[pts[1],pts[0],pts[3],pts[2]]
  top=row/3+.0008;bottom=(row+1)/3-.0008
  self.b.face(pts,'ffffff','calendar',uv=[(.0008,bottom),(.2492,bottom),(.2492,top),(.0008,top)])
 def pedestal(self,x,z,w,d,h=.93):
  self.block(x,0,z,w-.14,.12,d-.12,self.ink)
  self.block(x,.12,z,w-.055,h-.16,d-.04,WOOD)
  for j in range(1,max(2,int(w/.21))):
   xx=x-w*.48+j*w/max(2,int(w/.21));self.box(xx,.17,z+d/2-.006,.018,h-.27,.016,DARKWOOD)
  self.box(x,h-.045,z,w,.065,d,MILK,ch=.06)
 def vessel(self,x,y,z,r,h,style,c):
  if style==0:p=[(0,.56),(.10,.68),(.48,1.),(.76,.92),(.85,.58),(.99,.55),(1,.59)]
  elif style==1:p=[(0,.49),(.12,.57),(.79,.98),(.97,1.),(1,.96)]
  else:p=[(0,.65),(.14,.77),(.40,.99),(.75,.90),(.96,.32),(1,.37)]
  self.lathe(x,y,z,[(hh*h,rr*r) for hh,rr in p],c)
  self.lathe(x,y+h-.003,z,[(0,p[-1][1]*r*.81),(.005,p[-1][1]*r*.79)],self.ink)
  if style==1:self.b.ring(v(x+r*.92,y+h*.55,z),v(0,0,1),h*.21,h*.065,.012,c,12,'enamel')
 def leafy(self,x,y,z,r,h):
  self.lathe(x,y,z,[(0,r*.70),(.08*h,r*.72),(.38*h,r),(.42*h,r*.97)],CLAY,10)
  if abs(y)<.003:self.solid(x,y,z,r*1.62,h*.42,r*1.62)
  self.lathe(x,y+.42*h,z,[(0,r*.88),(.012,r*.88)],DARKWOOD)
  for j in range(13):
   a=j*2.399+.4;dx=math.cos(a);dz=math.sin(a);l=h*(.33+(j%4)*.075)
   start=v(x+dx*r*.10,y+h*.41,z+dz*r*.10);end=start+v(dx*r*(.9+j%3*.45),l,dz*r*(.9+j%3*.45))
   mid=(start+end)*.5+v(0,l*.20,0);trans=v(-dz*r*.27,0,dx*r*.27)
   self.b.blade([start,mid+trans,end,mid-trans],['658563','8ba663','4e7755'][j%3],thick=.007)
 def lamp(self,x,y,z,r,c):
  self.lathe(x,y,z,[(0,r),(.045,r*1.02),(.285,r*.50),(.31,r*.26)],c,14)
  self.lathe(x,y-.006,z,[(0,r*.83),(.008,r*.82)],WARM,12,'lamp')
 def cup(self,x,y,z):
  self.lathe(x,y,z,[(0,.074),(.009,.078)],MILK,12)
  self.vessel(x,y+.01,z,.054,.085,1,'ead4ab')
 def cafe_table(self,x,z,r=.47):
  self.lathe(x,.008,z,[(0,.30),(.035,.31),(.065,.15)],self.ink,12,'metal');self.pipe((x,.06,z),(x,.69,z),.055,STEEL)
  self.lathe(x,.69,z,[(0,r*.94),(.025,r),(.066,r)],LIGHTWOOD,18)
  self.solid(x,0,z,r*1.48,.75,r*1.48);self.cup(x+.08,.757,z-.05)
  self.box(x-.15,.757,z+.09,.16,.009,.23,self.tint)
 def lounge(self,x,z,w=1.70,back=True):
  self.block(x,.07,z,w-.16,.31,.55,self.ink)
  self.block(x,.38,z,w,.082,.64,[SAGE,'b07b67','7e93a2'][self.v%3],ch=.115)
  if back:
   for s in [-1,1]:self.pipe((x+s*(w*.34),.30,z-.19),(x+s*(w*.34),.89,z-.29),.028,STEEL)
   self.block(x,.63,z-.275,w-.05,.235,.10,LIGHTWOOD,ch=.042)
  for s in [-1,1]:
   self.pipe((x+s*(w/2-.1),.44,z+.12),(x+s*(w/2-.1),.61,z+.14),.022)
   self.pipe((x+s*(w/2-.1),.61,z+.14),(x+s*(w/2-.1),.62,z-.18),.021)
  self.roles.append({'role':'sit','p':[x,.462,z+.045],'dir':[0,1]})
 def barrel_chair(self,x,z):
  self.block(x,.375,z,.55,.074,.52,self.tint,ch=.095)
  for sx in [-1,1]:
   for sz in [-1,1]:self.pipe((x+sx*.245,.012,z+sz*.22),(x+sx*.17,.385,z+sz*.15),.025,DARKWOOD,6,False)
  self.b.blade([v(x-.27,.48,z-.21),v(x+.27,.48,z-.21),v(x+.25,.78,z-.27),v(x-.25,.78,z-.27)],LIGHTWOOD,thick=.056)
  self.solid(x,.45,z-.24,.50,.35,.09);self.roles.append({'role':'sit','p':[x,.449,z+.02],'dir':[0,1]})
 def shade(self,x,z,r,h):
  self.lathe(x,.01,z,[(0,.3),(.06,.31),(.09,.16)],STONE)
  self.pipe((x,.06,z),(x,h,z),.039,DARKWOOD)
  top=v(x,h+.26,z);self.b.beam(top,top+v(0,.13,0),.055,.023,BRASS)
  cloth=[self.tint,MILK,MILK]
  for i in range(10):
   a=i*math.tau/10;b=(i+1)*math.tau/10
   q=lambda a,s,dy: v(x+math.cos(a)*s,h+dy,z+math.sin(a)*s)
   frame=[top,q(a,r*.50,.19),q(a,r,-.17),q(b,r,-.17),q(b,r*.50,.19)]
   self.b.blade(frame,cloth[i%3],thick=.018)
   self.b.blade([frame[2],frame[3],frame[3]-v(0,.10,0),frame[2]-v(0,.10,0)],cloth[i%3],thick=.007)
   if i%2==0:self.pipe((x,h-.05,z),frame[2],.013,BRASS,5)
  self.solid(x,0,z,.44,.1,.44);self.solid(x,0,z,.075,h,.075)
 def backdrop(self,x,z,w,h,art):
  self.block(x,0,z,w*.9,.13,.46,self.ink)
  for sx in [-1,1]:
   self.pipe((x+sx*(w*.43),.11,z),(x+sx*(w*.43),h,z),.044)
  self.box(x,h*.29,z,w,h*.69,.095,LIGHTWOOD)
  self.plate(x,h*.34,z+.051,w*.90,h*.57,art)
  self.solid(x,0,z,w*.90,h,.115)
 def cloth(self,x,y,z,w,h,c):
  for i in range(12):
   xx=x-w/2+i*w/12; dz=.034*math.sin(i*math.pi/2)
   zz=.034*math.sin((i+1)*math.pi/2)
   self.b.blade([v(xx,y,z+dz),v(xx+w/12,y,z+zz),v(xx+w/12,y+h,z),v(xx,y+h,z)],c,thick=.006)
 def stand_here(self,x,z,role,dx=0,dz=-1):self.roles.append({'role':role,'p':[x,0,z],'dir':[dx,dz]})
