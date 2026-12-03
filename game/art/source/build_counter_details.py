"""Blender -b -P game/art/source/build_counter_details.py (from any directory)."""
import math
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "tools/art"))
import build_props as p

print_mat = p.mat("Counter print atlas", "ffffff", 0, .59)
green = p.mat("Bottle crate green", "345d4e", 0, .55)
milk = p.mat("Coffee milk", "ad6e40", 0, .25)
ivory = p.mat("Kopitiam porcelain", "f3eace", 0, .24)
red = p.mat("Madder enamel", "a44a38", .09, .39)
cloth = p.mat("Woven ecru", "cec5ae", 0, .95)
label_a = (0,0,512,256)
label_b = (512,0,512,256)


def printed_mesh(verts, faces, uvs, region):
    x, y, w, h = region
    mesh = bpy.data.meshes.new("Printed surface")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(p.materials[print_mat])
    layer = mesh.uv_layers.new()
    for face, coords in zip(mesh.polygons, uvs):
        for li, (u,v) in zip(face.loop_indices,coords):
            layer.data[li].uv = ((x+2+u*(w-4))/1024, 1-(y+2+(1-v)*(h-4))/1024)
    obj = bpy.data.objects.new(mesh.name,mesh)
    bpy.context.collection.objects.link(obj)
    p.groups.setdefault(p.group,[]).append(obj)


def card(x,y,z,w,h,region):
    printed_mesh([(x-w/2,y,z-h/2),(x+w/2,y,z-h/2),(x+w/2,y,z+h/2),(x-w/2,y,z+h/2)],
                 [[0,1,2,3]],[[(0,0),(1,0),(1,1),(0,1)]],region)


def wrapper(x,y,z,r,h,region):
    verts, faces, coords = [],[],[]
    segments=48
    for i in range(segments+1):
        a=i*math.tau/segments-math.pi
        for up in (0,1):
            verts.append((x+r*math.sin(a),y-r*math.cos(a),z+h*up))
    for i in range(segments):
        a=2*i
        faces.append([a,a+2,a+3,a+1])
        coords.append([(i/segments,0),((i+1)/segments,0),((i+1)/segments,1),(i/segments,1)])
    printed_mesh(verts,faces,coords,region)


def path(points,r,material,sides=12):
    for start,end in zip(points,points[1:]):
        p.rod(start,end,r,material,sides=sides)


def cup(x,y,z):
    p.lathe(x,y,[(z,.031),(z+.003,.053),(z+.012,.065),(z+.014,.064),(z+.007,.038)],ivory)
    p.lathe(x,y,[(z+.007,.025),(z+.012,.029),(z+.058,.040),(z+.077,.043),
                 (z+.079,.041),(z+.077,.038),(z+.021,.026)],ivory)
    p.lathe(x,y,[(z+.058,.0402),(z+.062,.0411)],green)
    path([(x+.037,y,z+.065),(x+.053,y,z+.068),(x+.061,y,z+.059),
          (x+.056,y,z+.042),(x+.034,y,z+.034)],.005,ivory)
    p.lathe(x,y,[(z+.065,.036),(z+.067,.038)],milk)


def table_service():
    # Small pressed-steel napkin rack with uneven fan of folded paper.
    p.box((0,0,.005),(.118,.061,.010),p.edge)
    for i in range(6):
        y=-.012+i*.004
        page=[(-.047,y,.023),(.047,y,.023),(.043,y+.002,.11+i*.0018),(-.035,y+.002,.095+i*.002)]
        p.poly(page+[(x,py+.001,z) for x,py,z in page],
               [(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],ivory)
    for y in (-.025,.025):
        path([(-.05,y,.008),(-.049,y,.061),(-.036,y,.075),(.036,y,.075),
              (.049,y,.061),(.05,y,.008)],.0036,p.edge)
    cup(-.14,.002,0)
    p.finish("kopitiam_tableware")


def shelf():
    p.box((0,0,.015),(.98,.26,.030),p.steel,.006)
    p.box((0,.121,.051),(.98,.016,.09),p.edge)
    for x in [-.37,.37]:
        path([(x,.10,-.116),(x,.106,.002),(x,-.09,.002),(x,.10,-.116)],.009,p.iron)
    for i,(x,r,h) in enumerate([(-.38,.059,.153),(-.243,.059,.153),(-.09,.067,.186)]):
        p.lathe(x,.002,[(.030,r-.004),(.036,r+.002),(.045,r),(.03+h,r),(.037+h,r+.002),(.040+h,r-.003)],p.edge)
        wrapper(x,.002,.052,r+.001,h-.029,label_b if i==2 else label_a)
        for z in (.044,.028+h):
            p.lathe(x,.002,[(z,r),(z+.003,r+.0015)],p.edge)
    for i in range(3):
        cup(.084+i*.147,.002,.03)
    p.finish("tea_shelf")


def tools():
    # A service rail including two S-hooks, a ladle and a perforated turner.
    for x in (-.385,.385):
        p.rod((x,.056,0),(x,-.014,0),.016,p.steel)
    p.rod((-.42,-.011,0),(.42,-.011,0),.011,p.edge)
    for i,x in enumerate([-.27,-.11,.10,.27]):
        path([(x,.007,.008),(x,-.012,.017),(x,-.028,.001),(x,-.028,-.037),
              (x,-.041,-.048),(x,-.055,-.035)],.004,p.edge)
        if i==3: continue
        p.rod((x,-.045,-.041),(x,-.071,-.27),.008,p.edge)
        p.rod((x,-.045,-.058),(x,-.053,-.13),.014,p.timber,top=.011)
        if i==1:
            # Three separated tines give the turner a slotted silhouette.
            for dx in [-.027,0,.027]:
                p.box((x+dx,-.074,-.308),(.020,.007,.09),p.steel,.003)
            p.box((x,-.074,-.267),(.073,.007,.022),p.steel)
        else:
            rad=.047 if i==0 else .039
            p.lathe(x,-.093,[(-.319,rad*.28),(-.31,rad*.70),(-.289,rad),
                              (-.286,rad),(-.288,rad*.91),(-.313,rad*.28)],p.edge)
    # Switched UK socket with live / neutral shutters and routed appliance lead.
    p.box((.56,.049,-.088),(.134,.021,.089),ivory)
    for x,z in [(.547,-.083),(.574,-.083),(.561,-.064)]:
        p.box((x,.037,z),(.007,.002,.014),p.iron,.001)
    p.box((.601,.035,-.063),(.014,.006,.022),red)
    p.box((.522,.025,-.094),(.042,.031,.039),p.iron)
    path([(.522,.018,-.108),(.519,.014,-.204),(.502,.013,-.269),(.467,.014,-.31),
          (.429,.014,-.32),(.388,.014,-.314),(.366,.014,-.29)],.004,p.iron)
    # Fly swatter hanging from the last hook, with an open mesh head.
    p.rod((.27,-.043,-.04),(.29,-.045,-.24),.006,green)
    path([(.29,-.045,-.24),(.25,-.045,-.27),(.243,-.045,-.34),(.257,-.045,-.375),
          (.326,-.045,-.375),(.34,-.045,-.34),(.333,-.045,-.27),(.29,-.045,-.24)],.004,green)
    for i in range(6):
        z=-.274-i*.017
        p.rod((.251,-.045,z),(.331,-.045,z),.0016,green,sides=6)
    for i in range(5):
        x=.259+i*.016
        p.rod((x,-.045,-.269),(x,-.045,-.373),.0016,green,sides=6)
    p.finish("kitchen_rail")


def spice_shelf():
    p.box((0,0,0),(.72,.32,.026),p.steel)
    p.box((0,.15,.026),(.72,.016,.076),p.edge)
    for x in [-.25,.25]:
        path([(x,.13,-.08),(x,.13,0),(x,-.10,0),(x,.13,-.08)],.007,p.steel)
    p.lathe(-.12,0,[(.014,.123),(.022,.137),(.065,.14),(.069,.14),(.069,.135),(.023,.131)],p.edge)
    spices=[p.mat("Turmeric","bb8231"),p.mat("Chilli powder","8e4831"),p.mat("Coriander","917849")]
    for i in range(7):
        dx,dz=(0,0) if i==6 else (.084*math.cos(i*math.tau/6),.084*math.sin(i*math.tau/6))
        x,y=-.12+dx,dz
        p.lathe(x,y,[(.025,.036),(.07,.041),(.073,.041),(.074,.038),(.033,.034)],p.steel,20)
        p.lathe(x,y,[(.049,.035),(.06,.036),(.068,.018)],spices[i%3],20)
    p.lathe(.162,.02,[(.014,.048),(.018,.062),(.139,.062),(.147,.064),(.15,.060)],ivory)
    path([(.158,.02,.146),(.153,.012,.21),(.14,-.017,.264)],.005,p.edge)
    p.finish("masala_shelf")


def pelita_shelf():
    # A small wall niche with a pierced geometric panel, brass pelita and flowers.
    p.box((0,0,0),(.45,.20,.027),p.timber)
    p.box((0,.077,.167),(.374,.025,.315),p.timber)
    p.box((0,.062,.17),(.343,.018,.281),green)
    for k in range(2):
        pts=[]
        for i in range(5):
            a=math.tau*i/4+k*math.pi/4
            pts.append((.09*math.cos(a),.05,.183+.09*math.sin(a)))
        path(pts,.004,p.brass)
    p.lathe(-.074,-.01,[(.014,.033),(.024,.043),(.035,.023),(.07,.014),(.076,.032),
                          (.093,.052),(.096,.052),(.096,.047),(.085,.027)],p.brass)
    p.rod((-.073,-.016,.088),(-.07,-.026,.104),.0025,p.iron)
    p.lathe(.092,-.012,[(.014,.020),(.027,.031),(.067,.035),(.092,.015),(.099,.017)],p.brass)
    for i in range(4):
        a=i*2.4
        x=.092+.029*math.cos(a)
        y=-.012+.021*math.sin(a)
        z=.12+i*.008
        p.rod((.092,-.012,.088),(x,y,z),.002,green)
        for j in range(5):
            t=j*math.tau/5
            p.rod((x,y,z),(x+.010*math.cos(t),y+.010*math.sin(t),z+.006),.004,ivory,sides=7)
    p.finish("pelita_shelf")


def crate():
    # Open injection-moulded lattice; see through to the wall and shelf.
    p.box((0,0,.012),(.52,.34,.024),green)
    for s in (-1,1):
        for z,h in [(.027,.024),(.085,.013),(.154,.027)]:
            p.box((0,s*.162,z),(.52,.019,h),green)
            p.box((s*.252,0,z),(.018,.326,h),green)
        for i in range(9):
            p.box((-.24+i*.06,s*.162,.085),(.011,.018,.136),green)
        for i in range(6):
            p.box((s*.251,-.15+i*.06,.085),(.018,.012,.136),green)
    for x in (-.12,.02,.16):
        p.lathe(x,.015,[(.025,.030),(.03,.047),(.139,.045),(.16,.020),(.187,.018)],p.leaf,20)
        p.lathe(x,.015,[(.184,.020),(.198,.020)],p.cream,20)
    p.finish("bottle_crate")


def dial():
    # Face and hands point out from the wall (-Y).
    p.rod((0,.02,0),(0,-.025,0),.192,green,sides=72)
    p.rod((0,-.025,0),(0,-.031,0),.180,p.brass,sides=72)
    verts=[(0,-.032,0)]
    coords=[(.5,.5)]
    for j in range(65):
        a=j*math.tau/64
        verts.append((.176*math.cos(a),-.032,.176*math.sin(a)))
        coords.append((.5+.5*math.cos(a),.5+.5*math.sin(a)))
    faces=[[0,j+1,j+2] for j in range(64)]
    printed_mesh(verts,faces,[[coords[i] for i in f] for f in faces],(256,256,384,384))
    # Named hands rotate about the spindle in Godot with the game's business clock.
    p.group="HourHand"
    p.box((0,-.036,.042),(.011,.003,.095),p.iron,.002)
    p.group="MinuteHand"
    p.box((0,-.039,.061),(.006,.003,.132),p.iron,.001)
    p.group="Body"
    p.rod((0,-.042,0),(0,-.045,0),.009,red)
    p.finish("wall_clock")


def calendar_page():
    p.box((0,.013,0),(.305,.019,.453),p.timber)
    p.box((0,0,0),(.29,.011,.435),ivory)
    card(0,-.0065,0,.286,.431,(0,256,256,384))
    p.box((0,-.009,.218),(.298,.014,.012),p.edge)
    p.finish("wall_calendar")


def bench_parts():
    p.box((0,0,0),(2.04,1.14,.04),p.steel,.008)
    p.finish("rolled_worktop")
    p.box((0,0,0),(2,.045,.11),p.steel,.008)
    p.finish("rolled_splashback")
    # Mounted on the customer-facing side of the griddle cabinet.
    p.box((0,0,0),(1.84,.018,.59),p.steel,.008)
    for s in (-1,1):
        p.box((s*.45,-.009,-.007),(.88,.014,.54),p.steel,.008)
        for x in [s*.08,s*.82]:
            for z in [-.237,.235]:
                p.rod((x,-.016,z),(x,-.02,z),.008,p.edge,sides=12)
        for i in range(6):
            p.box((s*.46,-.020,-.155+i*.037),(.49,.016,.014),p.iron,.003)
            p.box((s*.46,-.029,-.15+i*.037),(.496,.012,.009),p.steel,.003)
    card(.45,-.021,.194,.158,.048,(640,256,384,128))
    p.finish("griddle_panels")
    for name, rect in [("oil_band",(640,384,384,128)),("ghee_band",(640,512,384,128))]:
        wrapper(0,0,0,.0556,.084,rect)
        p.finish(name)


def folded_towel():
    for i in range(3):
        p.box((i*.003,0,i*.006+.004),(.276-i*.005,.162,.008),cloth,.003)
    # Top fold settles over the folded hems with a slightly curled corner.
    verts,faces,uvs = [],[],[]
    nx,ny=18,12
    for j in range(ny+1):
        for i in range(nx+1):
            u,v=i/nx,j/ny
            z=.022+.004*math.sin(8*u+2*v)+.002*math.sin(19*v+8*u)-.005*abs(2*v-1)**4
            verts.append(((u-.5)*.273,(v-.5)*.16,z))
    for j in range(ny):
        for i in range(nx):
            a=j*(nx+1)+i
            faces.append([a,a+1,a+nx+2,a+nx+1])
            uvs.append([(i/nx,j/ny),((i+1)/nx,j/ny),((i+1)/nx,(j+1)/ny),(i/nx,(j+1)/ny)])
    printed_mesh(verts,faces,uvs,(0,640,512,384))
    p.finish("checked_towel")


def ghee_mug():
    # Lidded stainless steel oil/ghee mug with side D-handle and short ladle for the griddle bench.
    p.lathe(0,0,[(0,.043),(.006,.048),(.098,.049),(.104,.052),(.106,.047),(.096,.044)],p.edge,32)
    # Flanged lid and turned finial knob.
    p.lathe(0,0,[(.102,.050),(.108,.050),(.112,.042),(.115,.018),(.117,.007),(.124,.013),(.127,.006)],p.steel,32)
    # Side D-handle.
    path([(.047,0,.088),(.074,0,.086),(.082,0,.066),(.076,0,.032),(.047,0,.025)],.0055,p.edge)
    # Short ghee spoon handle peeking out of the lid notch.
    p.rod((-.018,.012,.108),(-.044,.026,.156),.0042,p.edge)
    p.box((-.047,.028,.160),(.014,.005,.018),p.edge,.002)
    p.finish("ghee_mug")


def napkin_holder():
    # Standalone pressed-steel napkin rack with folded paper fan for dining tables.
    p.box((0,0,.005),(.118,.061,.010),p.edge)
    for i in range(6):
        y=-.012+i*.004
        page=[(-.047,y,.023),(.047,y,.023),(.043,y+.002,.11+i*.0018),(-.035,y+.002,.095+i*.002)]
        p.poly(page+[(x,py+.001,z) for x,py,z in page],
               [(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],ivory)
    for y in (-.025,.025):
        path([(-.05,y,.008),(-.049,y,.061),(-.036,y,.075),(.036,y,.075),
              (.049,y,.061),(.05,y,.008)],.0036,p.edge)
    p.finish("napkin_holder")


def prep_storage():
    # Red slatted plastic kitchen basket with folded cloths for the bench under-shelf.
    basket_red = p.mat("Basket red", "b23c34", 0, .44)
    p.box((0,0,.008),(.26,.34,.016),basket_red,.004)
    for s in (-1,1):
        for z,h in [(.024,.016),(.068,.010),(.112,.018)]:
            p.box((s*.124,0,z),(.014,.34,h),basket_red,.003)
            p.box((0,s*.164,z),(.25,.014,h),basket_red,.003)
        for i in range(6):
            p.box((s*.124,-.135+i*.054,.068),(.012,.010,.095),basket_red,.002)
        for i in range(5):
            p.box((-.10+i*.05,s*.164,.068),(.010,.012,.095),basket_red,.002)
    # Neatly folded spare cloths nestled inside the basket.
    for k,(z,ang) in enumerate([(.028,.04),(.052,-.05),(.076,.02)]):
        p.box((0,0,z),(.21,.27,.022),cloth if k!=1 else ivory,.005,ang)
    p.finish("prep_basket")

    # Stack of three beveled stainless prep trays + flour scoop for opposite end of under-shelf.
    for k,ang in enumerate((.0, .035, -.025)):
        z = .008 + k * .022
        p.box((0,0,z),(.21,.31,.010),p.steel,.003,ang)
        for sx in (-1,1):
            p.box((sx*.101,0,z+.010),(.010,.31,.020),p.edge,.003,ang)
        for sy in (-1,1):
            p.box((0,sy*.150,z+.010),(.21,.010,.020),p.edge,.003,ang)
    # Small stainless scoop resting inside top tray.
    p.lathe(.01,-.03,[(.070,.026),(.076,.032),(.118,.034),(.122,.030)],p.edge,20)
    p.rod((.01,-.03,.098),(.01,.075,.118),.008,p.edge)
    p.finish("prep_trays")


def syrup_shelf():
    # Narrow stainless wall shelf above the curry case holding colourful cordial and sauce bottles.
    p.box((0,0,.012),(1.16,.15,.024),p.steel,.005)
    p.box((0,.068,.036),(1.16,.014,.068),p.edge,.003)
    # Thin front retaining guard rail so bottles cannot slide off.
    p.rod((-.56,-.065,.058),(.56,-.065,.058),.0045,p.edge)
    for x in (-.55,0,.55):
        p.rod((x,-.065,.024),(x,-.065,.058),.0045,p.edge)
    for x in (-.44,.44):
        path([(x,.066,-.092),(x,.068,.004),(x,-.055,.004),(x,.066,-.092)],.007,p.iron)
    bottles = [
        (-.47,.034,.215,p.mat("Sirap rose","b92c46",0,.22),ivory),
        (-.35,.033,.205,p.mat("Pandan syrup","2e7d47",0,.24),ivory),
        (-.23,.035,.225,p.mat("Barley amber","c47c2b",0,.24),p.iron),
        (-.11,.032,.195,p.mat("Kicap dark","281b15",0,.20),red),
        (.02,.034,.220,p.mat("Orange cordial","d46c26",0,.24),ivory),
        (.15,.033,.210,p.mat("Lime cordial","6ea338",0,.24),ivory),
        (.28,.035,.225,p.mat("Sirap rose","b92c46",0,.22),p.iron),
        (.41,.032,.195,p.mat("Kicap dark","281b15",0,.20),red),
    ]
    for x,r,h,bmat,cap in bottles:
        p.lathe(x,-.006,[(.024,r*.92),(.030,r),(.024+h*.62,r),(.024+h*.78,r*.44),
                         (.024+h*.92,r*.42)],bmat,20)
        p.lathe(x,-.006,[(.024+h*.91,r*.46),(.024+h,r*.45)],cap,20)
        # Paper neck/body label strip for close-up readability.
        p.lathe(x,-.006,[(.024+h*.22,r+.0012),(.024+h*.48,r+.0012)],ivory,20)
    p.finish("syrup_shelf")


def exhaust_fan():
    # Classic Malaysian square kitchen wall extraction fan with shutter louvres and pull chain.
    housing = p.mat("Fan enamel","dcd9cc",.08,.45)
    p.box((0,0,0),(.44,.044,.44),housing,.008)
    p.box((0,-.016,0),(.36,.024,.36),p.iron,.004)
    # Recessed circular shroud, central hub and 5 radial impeller blades facing -Y.
    p.rod((0,.008,0),(0,-.018,0),.044,p.iron,sides=20)
    for i in range(5):
        a = i * math.tau / 5
        p.rod((.035*math.cos(a),-.008,.035*math.sin(a)),
              (.150*math.cos(a),-.012,.150*math.sin(a)),.022,p.steel,top=.030,sides=8)
    # Six tilted horizontal safety louvres across the front opening.
    for i in range(6):
        z = -.14 + i * .056
        p.box((0,-.028,z),(.345,.020,.010),housing,.002)
    # Pull-cord chain hanging on the right.
    p.rod((.18,-.020,-.22),(.18,-.022,-.56),.0022,p.edge,sides=8)
    p.lathe(.18,-.022,[(-.58,.009),(-.56,.011),(-.55,.006)],ivory,12)
    p.finish("exhaust_fan")


def sink_fittings():
    # Under-sink PVC waste drop, U-trap and wall supply valves (origin at floor under basin).
    pvc = p.mat("PVC grey","b7bbb8",0,.48)
    p.rod((0,0,.66),(0,0,.43),.022,pvc,sides=18)
    p.rod((0,0,.43),(0,.06,.39),.022,pvc,sides=18)
    p.rod((0,.06,.39),(0,.11,.44),.022,pvc,sides=18)
    p.rod((0,.11,.44),(0,.29,.44),.021,pvc,sides=18)
    # Wall flange collar and twin braided supply risers with brass angle valves.
    p.rod((0,.275,.44),(0,.295,.44),.042,p.edge,sides=20)
    for dx in (-.09,.09):
        p.rod((dx,.27,.54),(dx,.295,.54),.024,p.edge,sides=14)
        p.rod((dx,.23,.54),(dx,.27,.54),.011,p.brass,sides=12)
        p.rod((dx,.23,.54),(dx,.18,.68),.007,p.steel,sides=10)
    p.finish("sink_plumbing")

    # Wall-mounted stainless wire soap caddy above the dishwashing sink.
    soap_green = p.mat("Dish soap","2f8d57",0,.24)
    p.box((0,0,.010),(.42,.13,.020),p.steel,.004)
    p.box((0,.058,.034),(.42,.014,.064),p.edge,.003)
    p.rod((-.20,-.058,.054),(.20,-.058,.054),.004,p.edge)
    for x in (-.19,.19):
        p.rod((x,-.058,.020),(x,-.058,.054),.004,p.edge)
    # Dishwashing detergent squeeze bottle with flip nozzle.
    p.lathe(-.10,-.005,[(.020,.028),(.026,.034),(.148,.034),(.172,.016),(.184,.015)],soap_green,20)
    p.lathe(-.10,-.005,[(.182,.018),(.202,.016),(.212,.007)],ivory,16)
    p.lathe(-.10,-.005,[(.065,.0352),(.125,.0352)],ivory,20)
    # Wooden-backed scrubbing brush resting on the right.
    p.box((.09,-.005,.032),(.13,.046,.020),p.timber,.005,.18)
    p.box((.09,-.005,.048),(.122,.040,.014),ivory,.003,.18)
    p.finish("sink_rack")


if __name__=="__main__":
    shelf()
    table_service()
    tools()
    spice_shelf()
    pelita_shelf()
    crate()
    dial()
    calendar_page()
    bench_parts()
    folded_towel()
    ghee_mug()
    napkin_holder()
    prep_storage()
    syrup_shelf()
    exhaust_fan()
    sink_fittings()
