"""Printed shelf cards. Values shown are existing game reference prices; all others are labelled samples."""
from pathlib import Path
import json,math,re,sys
from PIL import Image,ImageDraw,ImageFont
ROOT=Path(__file__).resolve().parents[3]
# The v39 authoring script also rebuilds the store register at import, so read its immutable
# bilingual literal rather than running an unrelated bake.
text=(ROOT/'authoring/v39retail/shop_cards.py').read_text()
NAMES=dict(row.split(' ',1) for row in re.search(r'for line in """(.*?)"""\.splitlines',text,re.S)[1].splitlines())
NAMES.update(apple="りんご",cauliflower="カリフラワー",aubergine="なす",lemon="レモン")
SKUS=sorted(NAMES)
COUNT_X=10
COUNT_Y=math.ceil(len(SKUS)/COUNT_X)
REGISTERED={'laptop':'pc14','tablet':'tablet','phone':'phone','headphones':'audio1','speaker':'speaker','watch':'watch','sandwich':'sandwich'}
def uv(key):
    n=SKUS.index(key);u,v=n%COUNT_X,n//COUNT_X
    left,right=(u+.013)/COUNT_X,(u+.987)/COUNT_X
    top,bottom=(v+.02)/COUNT_Y,(v+.98)/COUNT_Y
    return [(left,bottom),(right,bottom),(right,top),(left,top)]
def build(out):
    w,h=160,102;font_dir=Path('/usr/share/fonts/opentype/noto')
    def face(size,bold=False):
        return ImageFont.truetype(str(font_dir/('NotoSansCJK-'+('Bold' if bold else 'Regular')+'.ttc')),size)
    caps,serif,sku=face(12,True),face(19,True),face(22,True)
    cards=json.loads((ROOT/'source/v294/product-cards.json').read_text())['cards']
    sheet=Image.new('RGB',(w*COUNT_X,h*COUNT_Y),'#e5e3d7');d=ImageDraw.Draw(sheet)
    for i,key in enumerate(SKUS):
        x,y=i%COUNT_X*w,i//COUNT_X*h
        existing=cards.get(REGISTERED.get(key,''))
        d.rectangle((x+2,y+2,x+w-3,y+h-3),fill='#f4f0e3',outline='#b3aa92',width=2)
        d.rectangle((x+4,y+4,x+w-5,y+23),fill='#344944')
        d.text((x+9,y+1),'参考価格' if existing else '展示商品',font=caps,fill='#fff4dc')
        d.text((x+8,y+24),NAMES[key],font=serif,fill='#333a37')
        if existing:d.text((x+8,y+49),'¥'+existing['reference_price_yen'],font=sku,fill='#6c3d2e')
        else:d.text((x+8,y+51),key.upper(),font=caps,fill='#60473a')
        d.line((x+8,y+83,x+w-8,y+83),fill='#bbab8b',width=1)
        d.text((x+8,y+82),'展示見本' if not existing else existing['model'],font=caps,fill='#5f6357')
    sheet.save(out)
if __name__=='__main__':build(sys.argv[1])
