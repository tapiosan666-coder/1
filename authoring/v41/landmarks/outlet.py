"""Faience canopy edges for C wing. Bolt plates follow the existing concrete soffits."""
from geometry import Builder,math,np,v,UP
def bake(areas,work):
    cells={}
    codes=['CW','CNW','CNE','CE','CSE','CSW']
    main=['61968E','B86D54','56858D','BE9366','7E8598','B47663']
    lip=['A6C6AA','E9B78A','8FB4A5','D8B887','A5B4B5','D9AF93']
    for a in areas:
        if '3.5' not in a['offsets'] or '2.0' not in a['offsets']:continue
        floor,block,n=a['id'].split('-');code=floor+'_'+block+'_arcade'
        x,y,z=a['p'];ang=a['yaw'];h=a['offsets']['3.5']
        if code not in cells:
            g=Builder(work,code,[x,y,z],ang,reach=38)
            g.provenance={'wing':'C','floor':floor[1:],'source_tenants':[],'minimum_soffit_m':h-.62,'support':'existing WorldCollision soffit at depths 2.0 and 3.5m, 5 points per depth and bay'}
            cells[code]=g
        g=cells[code];j=codes.index(block);bay=int(n)
        g.provenance['source_tenants'].append(a['id'])
        gx,_,gz=g.pos;dx=(x-gx)*math.cos(ang)-(z-gz)*math.sin(ang)
        dz=(x-gx)*math.sin(ang)+(z-gz)*math.cos(ang)
        def pt(t,y,m):return v(dx+t,y,dz+m)
        # A solid porcelain fillet wraps the canopy nose. Its rolled or folded edge casts
        # a readable shadow at a distance without lowering the opening below the nameboard.
        def drop(t):
            u=min(1,abs(t)/5.9)
            if j in [0,3]:return .35+.18*math.sin(math.pi*(u+.1))
            if j in [1,4]:return .28+.28*(1-u**1.6)
            return .33+.13*math.cos(math.pi*t/5.9+bay*.6)
        ends=np.linspace(-5.9,5.9,17)
        for k,(l,r) in enumerate(zip(ends,ends[1:])):
            for ix,(d0,d1) in enumerate([(2.06,2.51),(2.51,3.16),(3.16,3.54)]):
                def sy(t,d):
                    f=(d-2.06)/1.48;return h-.085-drop(t)*(.3+.7*f*f)
                corners=[pt(l,sy(l,d0),d0),pt(r,sy(r,d0),d0),pt(r,sy(r,d1),d1),pt(l,sy(l,d1),d1)]
                g.blade(corners,(['A98364','B79976','AA896A'] if floor=='C1F' else ['C4B49B','C6BDAA','A99880'])[ix],thick=.04)
            # High-visibility colour is confined to the sunlit eave. On 2F alternate
            # enamel and patinated zinc sections between the expansion joints.
            low_l=h-.085-drop(l);low_r=h-.085-drop(r)
            col=lip[j] if (j in [0,2,5] and 5<=k<10 and floor=='C2F') else main[j]
            g.blade([pt(l,h-.035,3.56),pt(r,h-.035,3.56),pt(r,low_r,3.56),pt(l,low_l,3.56)],col,thick=.052)
            g.beam(pt(l,low_l,3.58),pt(r,low_r,3.58),.039,.039,lip[j],'metal',6)
        for t in [-5.83,-3.,0.,3.,5.83]:
            for d in [2.,3.5]:
                g.beam(pt(t,h+.035,d),pt(t,h-.27,d),.052,.054,'695F51','metal')
            for k in range(4):
                z0=2.06+1.48*k/4;z1=z0+1.48/4
                y0=h-.13-drop(t)*(.3+.7*(k/4)**2);y1=h-.13-drop(t)*(.3+.7*((k+1)/4)**2)
                g.beam(pt(t,y0,z0),pt(t,y1,z1),.032,.032,'C1AC87','metal',6)
    return [s.write() for s in cells.values()]
