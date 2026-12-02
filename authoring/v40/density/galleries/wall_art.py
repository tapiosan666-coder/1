"""Continuous fitted elevations. All panels are backed by surveyed existing solid wall."""
import math
INK="294947"; IVORY="e9d9bd"; BRONZE="ac8855"; OAK="a77950"; WOOD="765744"; CLAY="ad6248"; TEAL="537d77"; PALE="c6b89f"; LIGHT="f2d9ac"
def artwork(m,x,y,z,w,h,tile):
    u=.002;v=tile*.25
    m.facet([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],"ffffff","graphic",[[0,0,1]]*4,[(u,v+.249),(1-u,v+.249),(1-u,v+.001),(u,v+.001)])
def panel(m,w,tile):
    # Oiled timber frame and a high continuous cornice tie the two elevations across the corner.
    m.box((0,1.99,.036),(w,3.92,.072),PALE,"stone")
    m.collider((0,1.98,.071),(w,3.92,.142))
    m.box((0,.095,.077),(w,.16,.075),WOOD,"timber")
    for h,depth,finish in [(.65,.13,WOOD),(.72,.17,BRONZE),(3.25,.137,WOOD),(3.93,.17,INK),(3.985,.13,BRONZE)]:
        m.box((0,h,depth/2),(w,.061 if h!=3.93 else .11,depth),finish,"metal" if finish==BRONZE else "timber")
    m.box((0,3.84,.11),(w-.12,.019,.035),LIGHT,"luminous")
    for i in range(13):
        x=(i/12-.5)*(w-.15)
        m.box((x,.37,.082),(.025,.46,.04),OAK,"timber")
    # Lithographic bookplate, sample drawers, tea-bowl cross sections and books share one built-in bay.
    for end in [-1,1]:m.box((end*(w/2-.06),2.02,.103),(.10,3.75,.13),WOOD,"timber")
    m.box((0,3.52,.085),(w-.22,.57,.077),INK if tile==0 else IVORY,"timber")
    artwork(m,0,3.52,.125,4.50,.54,tile)
def samples(m,w,d):
    panel(m,w,0)
    for i,(x,width,kind) in enumerate([(-w*.33,w*.275,0),(0,w*.285,1),(w*.33,w*.275,2)]):
        m.box((x,1.95,.10),(width,2.24,.08),INK if kind!=1 else WOOD,"timber")
        m.box((x,1.95,.15),(width-.13,2.11,.04),[PALE,"65827a","c79971"][i],"fabric")
        for y in [.88,3.025]:
            m.box((x,y,.158),(width+.06,.068,.115),BRONZE,"metal")
        for ex in [-1,1]:m.box((x+ex*(width/2-.016),1.95,.158),(.035,2.1,.09),BRONZE,"metal")
        if kind==0:
            # Actual bound volumes face-out and stacked; spines, jackets and visible paper blocks.
            for j in range(7):
                xx=x-width*.36+(j%4)*width*.23;yy=1.24+(j//4)*.88
                bw=[.39,.29,.33,.42][j%4];bh=[.53,.66,.51,.63][j%4]
                m.box((xx,yy+.21,.18),(bw,bh,.11),IVORY)
                m.box((xx,yy+.21,.243),(bw+.015,bh+.012,.019),[INK,CLAY,OAK,TEAL][j%4])
                m.print(xx,yy+.21,.254,bw*.85,bh*.62,[0,1,2,3][j%4])
            for yy in [.96,1.85]:m.box((x,yy,.216),(width-.20,.055,.27),WOOD,"timber")
        elif kind==1:
            # Ceramic glaze studies mounted by hue and firing temperature.
            for j in range(12):
                xx=x+(j%4-1.5)*width*.22;yy=1.29+(j//4)*.59
                m.box((xx,yy,.197),(.39,.39,.065),[INK,TEAL,"adc0a7",IVORY,"8d6b4f",CLAY,"bd896b","ebc69a","837460","7d9994","c2ad82","ce916e"][j],"glaze")
        else:
            m.print(x,2.01,.177,1.50,1.50,2)
            for j in range(8):
                xx=x-width*.42+j*.066;m.box((xx,1.95,.185),(.023,1.92,.07),OAK,"timber")
def editions(m,w,d):
    panel(m,w,1)
    for i,x in enumerate([-w*.32,0,w*.32]):
        sz=2.02 if i==1 else 1.60
        m.box((x,1.92,.116),(sz+.22,sz+.20,.10),WOOD,"timber")
        m.box((x,1.92,.171),(sz+.095,sz+.095,.04),IVORY,"stone")
        m.print(x,1.92,.195,sz,sz,[3,0,1][i])
        m.box((x,1.01,.17),(.63,.076,.048),BRONZE,"metal")
    for sx in [-w*.165,w*.166]:
        for j in range(6):
            m.box((sx+(j-2.5)*.12,1.99,.105),(.033,2.18,.106),OAK,"timber")
def frieze(m,w,tile):
    # This strip begins above the existing v39 gallery cladding (which reaches 3.05m).
    m.box((0,3.69,.052),(w,.96,.104),INK if tile==2 else WOOD,"timber")
    for y in [3.19,4.18]:m.box((0,y,.076),(w,.052,.155),BRONZE,"metal")
    m.box((0,3.225,.113),(w-.10,.017,.035),LIGHT,"luminous")
    s=min(7.0,w-.21)
    artwork(m,0,3.69,.107,s,s/8,tile)
    for side in [-1,1]:
        rest=(w-s)/2-.22
        if rest<=.25:continue
        mid=side*(s/2+.12+rest*.5)
        if tile==2:
            for j in range(math.floor(rest/.12)):
                x=mid+(j*.12-rest/2+.10)
                ht=.22+.47*(.5+.5*math.cos(j*.34))
                m.box((x,3.64,.11),(.041,ht,.059),BRONZE,"metal")
        else:
            for j in range(3):
                x=mid+(j-1)*rest*.29
                m.gear(x,3.69,.116,.18+j%2*.10,.018,13+j*2,BRONZE, j)
def frieze_a(m,w,d):frieze(m,w,2)
def frieze_b(m,w,d):frieze(m,w,3)
