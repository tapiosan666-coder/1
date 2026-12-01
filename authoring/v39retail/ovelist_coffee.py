"""A shallow wall-mounted roastery library for the unusually narrow Ovelis tenancy."""
from services import *
from print_campaign import photo,font
from PIL import Image,ImageDraw
def build(path):
 s=Station('cafe',1)
 # The existing box starts .634 m above the slab. Only its millwork is replaced.
 s.solid(0,.571,-.110,1.514,1.142,.037,'#675346')
 for x in [-.748,.748]:s.solid(x,.576,-.008,.031,1.15,.236,OAK,VENEER)
 for i in range(32):s.box(-.713+i*.046,.597,-.087,.017,1.048,.011,'#81634e',VENEER)
 for y in [.035,.425,.819,1.13]:
  s.solid(0,y,.004,1.528,.031,.252,OAK,VENEER)
  s.box(0,y+.002,.128,1.453,.006,.008,BRASS,METAL)
  if y>.80:s.box(0,y-.017,-.008,1.419,.004,.012,WHITE,LAMP)
 for i in range(6):
  x=-.615+i*.246;c=[s.dark,'#bc9664',s.accent][i%3]
  s.profile(x,.052,.018,[(0,.079),(.015,.082),(.221,.082),(.232,.084),(.245,.080)],c,(1,.86),18)
  s.profile(x,.286,.018,[(0,.086),(.017,.084),(.022,.078)],BRASS,(1,.87),18,METAL)
  s.panel(x,.173,.090,.101,.094,i)
 for i in range(4):
  x=-.565+i*.350;s.item(['coffee','cups','tea','grinder'][i],x,.442,.016,.301,.344,.199,.04 if i%2 else -.03)
 for i in range(3):
  x=-.558+i*.394;s.profile(x,.836,-.010,[(0,.056),(.011,.062),(.092,.070),(.107,.054)],s.light,(1,.88),14)
  s.profile(x,.945,-.010,[(0,.028),(.093,.075),(.101,.078),(.101,.070),(.022,.021)],['#d0a276','#98ada9','#dacca0'][i],(1,.82),18)
 s.cardholder(.561,.837,-.013,.220,.163)
 s.save_bin(path/'ovelisedit-coffee-wall.bin')
 # The illuminated sign above the display is exclusive to this tenant in the v36 ledger.
 im=Image.new('RGB',(1024,384),'#e5d5b5');d=ImageDraw.Draw(im)
 d.rectangle((0,0,259,384),fill='#384943');d.text((26,30),'OVELIS',font=font('Serif',42),fill='#eadcc2');d.text((28,85),'EDIT  /  COFFEE',font=font('Sans',19),fill='#e6c28d')
 d.line((28,132,228,132),fill='#b99e72',width=2);d.text((25,159),'SLOW\nPOUR',font=font('Serif',43),fill='#eae2ce',spacing=1);d.text((29,324),'ROAST LIBRARY',font=font('Sans',14),fill='#ddcaa4')
 for i,(name,sku,price) in enumerate([('HOUSE BLEND','coffee','480'),('ESPRESSO','espresso','390'),('TEA FOR TWO','tea','720')]):
  x=264+i*252;g=Goods('cafe',i);m=photo(g.make_stock(sku),202,((229,213,181),(54,61,54)));im.paste(m,(x+22,32));d=ImageDraw.Draw(im)
  d.line((x+18,254,x+229,254),fill='#6b7668',width=2);d.text((x+18,271),name,font=font('Sans-Bold',19),fill='#384943');d.text((x+18,312),'JPY   '+price,font=font('Serif',23),fill='#865d42')
 im.save(ROOT/'assets/v36/wall_editions/cafe-4d5b09.webp',quality=94,method=5)
if __name__=='__main__':build(Path(sys.argv[1]))
