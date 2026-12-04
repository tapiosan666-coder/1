"""Real hand-filter service counter installed on the original cafe work footprint."""
from interiors import BRASS,METAL,VENEER,LAMP,MATT,PAPER,LUMINOUS,section

def serve(g):
    h=g.shell(.864)
    # Green glazed kick tiles, brass nosings and recessed order-side joinery.
    for j in range(2):
        for i in range(13):
            g.box((i-6)*.196,.261+j*.186,.488,.188,.180,.010,['#84988a','#768b80','#8c9c8d'][(i+j)%3])
    g.box(0,.609,.492,2.50,.026,.017,BRASS,METAL)
    # Two manual filter stations, conical pleated drippers, two carafes and a kettle.
    for i,x in enumerate([-.89,-.49]):
        g.profile(x,h,-.073,[(0,.13),(.014,.14),(.025,.13)],'#777169',(1,.87),16,METAL)
        g.profile(x,h+.025,-.073,[(0,.077),(.016,.090),(.108,.092),(.146,.045),(.151,.051)],'#ad8a66',(1,.82),14)
        g.ring(x+.093,h+.111,-.073,.041,.042,0,.008,'#5b5149',begin=-.25,end=.26,n=9)
        g.tube((x-.13,h,-.170),(x-.13,h+.357,-.170),.009,BRASS)
        g.tube((x-.13,h+.287,-.170),(x,h+.287,-.073),.008,BRASS)
        g.profile(x,h+.184,-.073,[(0,.029),(.019,.027),(.118,.093),(.126,.096),(.130,.089),(.048,.039)],'#e3d4b7',(1,1),18)
        for ring in [h+.245,h+.265,h+.287]:g.profile(x,ring,-.073,[(0,.052+(ring-h-.245)*.78),(.005,.054+(ring-h-.245)*.78)],'#bca78c',(1,1),16)
    g.arrange('grinder',-1.132,h+.002,.147,(.227,.34,.239),.15)
    g.arrange('coffee',-.264,h+.002,.210,(.30,.255,.222),.09)
    # Contact surfaces of cake stands/support pieces use the same shelf datum.
    for i,(x,z,base,key) in enumerate([(.238,.22,h+.039,'croissants'),(.756,.238,h+.039,'cake'),(1.02,-.087,h+.19,'sandwich'),(.38,-.12,h+.19,'cake')]):
        g.slab(x,base,z,.453,.32,.035,g.trim,VENEER)
        if base>h+.05:g.box(x,h+.076,z,.147,.152,.17,g.coat)
        g.arrange(key,x,base+.002,z,(.397,.222,.281),i*.17)
        g.ticket(x+.13,base+.013,z+.131,key)
    # Cantilevered shelf carries ceramic cups and a printed menu. No overhead plate spans the cafe.
    for x in (-1.16,.021):g.tube((x,h,-.401),(x,1.74,-.401),.017,BRASS)
    g.slab(-.568,1.716,-.278,1.258,.297,.039,g.trim,VENEER)
    g.box(-.568,1.675,-.162,1.197,.015,.038,LUMINOUS,LAMP)
    for i in range(6):
        x=-1.044+.173*i
        g.bowl(x,1.719,-.278,.052,.064,['#f3e2c2','#98a495','#ccaa8a'][i%3])
    g.tube((.78,h,-.408),(.78,1.693,-.408),.017,BRASS)
    g.roundbox(.78,1.522,-.373,.815,.343,.035,.013,'#514139',VENEER)
    section(g,.78,1.522,-.353,.772,.302,31)
    g.box(-.764,.443,.502,.381,.130,.013,'#4d6257')
    section(g,-.764,.443,.512,.357,.105,3)
