"""Waterjet stone inlays authored with an open center and individually cut sections."""
import math
Y=.023  # replacement slab finish is 18 mm above structural floor in both galleries
def flat(m,coords,col,finish="stone",extra=0):
    m.facet([(x,Y+extra,z) for x,z in coords],col,finish,[[0,1,0]]*len(coords))
def arc(m,r,th,a,b,col,finish="stone",extr=0,squash=1):
    count=max(2,math.ceil((b-a)*r/.18))
    for i in range(count):
        a1=a+(b-a)*i/count;a2=a+(b-a)*(i+1)/count
        flat(m,[(math.cos(t)*rr,math.sin(t)*rr*squash) for rr,t in [(r-th/2,a1),(r+th/2,a1),(r+th/2,a2),(r-th/2,a2)]],col,finish,extr)
def line(m,x,y,xx,yy,w,col,extra=.001):
    dx,dy=xx-x,yy-y;L=math.hypot(dx,dy);ex=-dy/L*w/2;ey=dx/L*w/2
    flat(m,[(x+ex,y+ey),(xx+ex,yy+ey),(xx-ex,yy-ey),(x-ex,y-ey)],col,"stone",extra)
def a_medallion(m,w,d):
    # Woven fan motif in warm shell limestone, muted green serpentine and brass.
    for r,t,c in [(3.35,.042,"ab8c57"),(3.23,.12,"687a73"),(3.04,.037,"a88d60"),(.97,.034,"92754e")]:
        arc(m,r,t,0,math.tau,c,"metal" if t<.05 else "stone")
    for i in range(20):
        theta=(i+.5)*math.tau/20
        def p(rr,aa):return (rr*math.cos(aa),rr*math.sin(aa))
        if i%5!=0:
            col=["9bafa0","b0a58b","be9d82","94a198"][i%4]
            jade=[p(1.8,theta-.06),p(2.88,theta-.11),p(2.83,theta-.025),p(1.82,theta+.06)]
            flat(m,jade,col)
            a,b=jade[0],jade[1];line(m,*a,*b,.023,"a88a56")
        else:
            blade=[p(.99,theta),p(2.49,theta-.085),p(2.91,theta),p(2.49,theta+.085)]
            flat(m,blade,"79897c")
            a,b=blade[0],blade[2];line(m,*a,*b,.024,"c3a678")
    for q in range(4):
        t=q*math.pi/2
        flat(m,[p(rr,t+shift) for rr,shift in [(.74,0),(.18,.50),(.01,0),(.18,-.50)]],"b19a74")
def b_medallion(m,w,d):
    # Hour scale, compass needles and fine circular track are flush with the renewed floor.
    for r,t,c in [(3.03,.037,"af8a52"),(2.93,.11,"768885"),(2.76,.037,"af8a52"),(1.62,.029,"958464"),(.29,.067,"ad8b55")]:
        arc(m,r,t,0,math.tau,c,"metal" if t<.07 else "stone")
    for j in range(60):
        a=j*math.tau/60-math.pi/2;r=2.48 if j%5==0 else 2.67
        line(m,r*math.cos(a),r*math.sin(a),2.76*math.cos(a),2.76*math.sin(a),.068 if j%5==0 else .023,"7a806f")
        if j%5==0:
            a1=a-.045;a2=a+.045
            flat(m,[(2.14*math.cos(a),2.14*math.sin(a)),(2.35*math.cos(a1),2.35*math.sin(a1)),(2.48*math.cos(a),2.48*math.sin(a)),(2.35*math.cos(a2),2.35*math.sin(a2))],"a68e62")
    for a,r in [(-math.pi*.63,1.98),(.19,1.44)]:
        u=(math.cos(a),math.sin(a));v=(-u[1],u[0]);wid=.100
        for s,c in [(-1,"708884"),(1,"ad9370")]:
            flat(m,[(u[0]*.32,u[1]*.32),(u[0]*.82+v[0]*wid*s,u[1]*.82+v[1]*wid*s),(u[0]*r,u[1]*r)],c)
