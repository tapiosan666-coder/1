"""Original nested basket, bent steel chassis, handle and swivel wheels."""
from pathlib import Path
exec(compile(Path(__file__).with_name('fabricate.py').read_text().split('\nclear()\nink=')[0],'fabricate.py','exec'))
clear()
chrome=mat('Satin steel',(.47,.54,.55),.85,.29);rubber=mat('Brake rubber',(.038,.041,.044));blue=mat('Petrol handgrip',(.045,.23,.22),.21,.37)
def rectwire(w,yl,yh,h):
 points=[(-w,yl,h),(w,yl,h),(w,yh,h),(-w,yh,h),(-w,yl,h)]
 for a,b in zip(points,points[1:]):path('Perimeter',[a,b],.007,chrome)
for i in range(6):
 k=i/5;rectwire(.215+.046*k,-.22-.07*k,.22+.095*k,.43+.32*k)
for side in [-1,1]:
 for k in range(11):
  t=k/10;path('Basket side rod',[(side*.215,-.22+t*.44,.43),(side*.261,-.29+t*.605,.75)],.0038,chrome)
 for k in range(9):
  t=k/8
  path('Basket end rod',[(-.215+t*.43,.22*side,.43),(-.261+t*.522,(.315 if side==1 else -.29),.75)],.0038,chrome)
 path('Chassis',[(side*.214,.30,.12),(side*.21,-.20,.14),(side*.212,-.27,.38),(side*.245,-.28,.70),(side*.245,-.37,.90)],.016,chrome)
 for y in [-.225,.255]:
  path('Castor fork',[(side*.207,y,.115),(side*.207,y+.021,.074)],.015,chrome)
  o=ell('Wheel',(side*.21,y+.028,.052),(.022,.050,.050),rubber)
path('Rear top handle',[(-.245,-.37,.90),(.245,-.37,.90)],.021,blue)
for x in range(-3,4):path('Deck',[(x*.054,-.218,.43),(x*.054,.216,.43)],.006,chrome)
finish('trolley')
