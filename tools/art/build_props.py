"""Rebuild original V3 prop GLBs: blender -b -P tools/art/build_props.py (from repository root).

Dimensions use metres. The local front is Blender -Y, which exports as Godot +Z.
Stationary parts share a mesh; the fan and awning retain named articulated groups.
"""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parents[2] / "game/art/props"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
materials = {}
groups = {}
group = "Body"


def finish(name):
    global group
    for label, parts in groups.items():
        # Join per functional piece, with one draw surface per material upon import.
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
        parts[0].name = label
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_animations=False,
                             export_cameras=False, export_lights=False, export_yup=True)
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    groups.clear()
    group = "Body"


def mat(name, color, metal=0, rough=.55, emission=0, alpha=1):
    def linear(v):
        v = int(v, 16) / 255
        return v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4
    rgb = [linear(color[i:i+2]) for i in (0, 2, 4)]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    for k, v in {"Base Color": (*rgb, 1), "Metallic": metal, "Roughness": rough,
                 "Emission Color": (*rgb, 1), "Emission Strength": emission, "Alpha": alpha}.items():
        p.inputs[k].default_value = v
    if alpha < 1:
        m.surface_render_method = "BLENDED"
    materials[name] = m
    return name


steel = mat("Satin steel", "adb7b5", .74, .32)
edge = mat("Polished steel", "cfd2c7", .82, .21)
iron = mat("Graphite", "343b38", .32, .42)
rubber = mat("Rubber", "292a29", 0, .87)
cream = mat("Warm enamel", "f0e5c8", .08, .42)
jade = mat("Enamel green", "276045", .18, .39)
red = mat("Chilli red", "ab3233", 0, .35)
leaf = mat("Bottle green", "245748", 0, .38)
brass = mat("Brass", "bc965a", .65, .32)
glass = mat("Case glass", "aed6ce", .05, .13, alpha=.115)
light = mat("Warm diffuser", "ffe4ad", 0, .38, .85)
white = mat("Off-white paint", "d5d5c8", .14, .51)
blue = mat("Smoked window", "475c62", .35, .23)
ochre = mat("Saffron canvas", "e6c36a", 0, .8)
canvas = mat("Bottle green canvas", "3f684c", 0, .8)
wall = mat("Lime plaster", "d6c9a8", 0, .89)
shadow = mat("Weathered reveal", "8c8976", .02, .86)
ceramic = mat("Glazed celadon", "9aaf9b", .05, .33)
timber = mat("Oiled handle", "936442", 0, .54)


def add(bm, material, transform=None, bevel=0, smooth=False):
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES",
                        clamp_overlap=True)
    if transform is not None:
        bm.transform(transform)
    if smooth:
        for face in bm.faces:
            face.smooth = True
    me = bpy.data.meshes.new(material)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(material, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(materials[material])
    groups.setdefault(group, []).append(obj)


def box(center, size, material, bevel=.005, angle=0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bm.transform(Matrix.Diagonal((*size, 1)))
    add(bm, material, Matrix.Translation(center) @ Matrix.Rotation(angle, 4, "Z"),
        min(bevel, min(size)*.28))


def rod(a, b, radius, material, top=None, sides=20):
    a, b = Vector(a), Vector(b)
    delta = b-a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides,
                          radius1=radius, radius2=radius if top is None else top, depth=delta.length)
    for face in bm.faces:
        face.smooth = len(face.verts) == 4
    add(bm, material, Matrix.Translation((a+b)/2) @ delta.to_track_quat("Z","Y").to_matrix().to_4x4())


def lathe(x, y, profile, material, sides=36):
    # Outside contour progresses upward. Ends close to the axis when a cap is needed.
    bm = bmesh.new()
    rings = []
    for z, r in profile:
        rings.append([bm.verts.new((x+r*math.cos(i*math.tau/sides),
                                    y+r*math.sin(i*math.tau/sides),z)) for i in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i+1) % sides
            bm.faces.new((a[i],a[j],b[j],b[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    add(bm, material, smooth=True)


def poly(verts, faces, material, bevel=0):
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in verts]
    for f in faces:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    add(bm,material,bevel=bevel)


def slab(corners, thickness, material, bevel=.003):
    # Extruded sloping planar panel. Thickness follows Z.
    n = len(corners)
    vv = list(corners) + [(x,y,z-thickness) for x,y,z in corners]
    ff = [list(range(n)),list(range(n,2*n))]
    ff.extend([(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)])
    poly(vv,ff,material,bevel)


def chair(color):
    # A stackable one-piece moulding. Splayed feet, curved seat, slotted back.
    for s in (-1,1):
        for t in (-1,1):
            a=(s*.207,t*.214,.012)
            b=(s*.163,t*.162,.434)
            rod(a,b,.021,color,.033,12)
            rod((a[0],a[1],0),a,.021,rubber,sides=12)
    seat=[(-.195,-.200,.453),(-.146,-.225,.447),(.146,-.225,.447),(.195,-.200,.453),
          (.204,-.13,.461),(.192,.15,.462),(.154,.192,.462),(-.154,.192,.462),
          (-.192,.15,.462),(-.204,-.13,.461)]
    slab(seat,.035,color,.012)
    for s in (-1,1):
        rod((s*.167,.153,.40),(s*.204,.253,.813),.032,color,.027,12)
    # Rounded horizontal rails and curved vertical ribs leave open ventilation slots.
    heights=[(.473,.165,.175),(.560,.188,.192),(.785,.209,.244),(.842,.197,.249)]
    for z,w,y in (heights[0],heights[2],heights[3]):
        box((0,y,z),(w*2,.047,.034 if z<.8 else .066),color,.015)
    for i in range(-3,4):
        x=i*.046
        curve=.019*(1-(abs(i)/3)**2)
        rod((x*.87,.164+curve,.452),(x*1.10,.245+curve,.813),
            .018 if abs(i)<3 else .022,color,.021,12)
    finish("chair_red" if color==red else "chair_green")


def table():
    box((0,0,.727),(1.22,.75,.046),steel,.011)
    box((0,0,.7),(1.202,.734,.016),edge,.006)
    for x in (-.517,.517):
        for y in (-.294,.294):
            rod((x,y,.018),(x,y,.7),.023,steel)
            rod((x,y,0),(x,y,.032),.024,rubber)
        rod((x,-.29,.59),(x,.29,.59),.014,iron)
    for y in (-.283,.283):
        box((0,y,.654),(1.05,.021,.065),steel)
    finish("dining_table")


def fan():
    global group
    # Origin at lowest point. The mounting canopy is at z=.38.
    lathe(0,0,[(.31,.028),(.33,.063),(.367,.079),(.38,.076)],cream)
    rod((0,0,.095),(0,0,.342),.013,iron)
    group="Rotor"
    lathe(0,0,[(.002,.035),(.017,.074),(.041,.091),(.071,.093),(.097,.068),(.102,.034)],iron)
    for i in range(3):
        a=i*math.tau/3
        points=[(.061,-.020,.066),(.14,-.038,.071),(.543,-.088,.077),(.63,-.069,.078),
                (.652,-.033,.078),(.631,.035,.069),(.187,.048,.057),(.077,.026,.06)]
        slab([(x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a),z)
              for x,y,z in points],.007,iron)
    finish("ceiling_fan")


def cabinet_base(w,d,h):
    box((0,0,.075),(w-.11,d-.12,.145),iron)
    box((0,0,(h+.13)/2),(w-.025,d-.025,h-.13),steel,.012)
    box((0,0,h-.023),(w,d,.046),edge,.009)
    for side in (-1,1):
        box((side*w*.242,-d/2+.003,h*.51),(w*.464,.024,h-.24),steel,.009)
        x=side*.058
        rod((x,-d/2-.026,h*.51),(x,-d/2-.026,h*.68),.009,iron)
        for z in (h*.51,h*.68):
            rod((x,-d/2+.002,z),(x,-d/2-.026,z),.008,iron)


def urn(x,y,z):
    lathe(x,y,[(z,.115),(z+.025,.133),(z+.061,.127),(z+.072,.138),
               (z+.365,.138),(z+.373,.145),(z+.387,.146),(z+.394,.139),
               (z+.417,.10),(z+.424,.029)],steel)
    lathe(x,y,[(z+.419,.023),(z+.439,.023),(z+.449,.015)],rubber)
    for s in (-1,1):
        box((x+s*.151,y,z+.279),(.039,.099,.024),rubber,.009)
    rod((x,y-.125,z+.103),(x,y-.18,z+.103),.015,brass)
    rod((x,y-.18,z+.103),(x,y-.18,z+.075),.010,brass)
    box((x,y-.177,z+.128),(.053,.012,.014),rubber)


def glass_cup(x,y,z):
    lathe(x,y,[(z,.024),(z+.008,.028),(z+.100,.033),(z+.104,.033),
               (z+.104,.030),(z+.015,.024)],glass,20)
    lathe(x,y,[(z+.002,.023),(z+.009,.027)],edge,20)


def jug(x,y,z,drink):
    lathe(x,y,[(z,.061),(z+.013,.072),(z+.19,.079),(z+.226,.066),(z+.235,.077),
               (z+.242,.076),(z+.241,.068),(z+.216,.06)],glass)
    lathe(x,y,[(z+.015,.060),(z+.172,.072),(z+.178,.069)],drink)
    for a,b in [((x+.064,y,z+.20),(x+.112,y,z+.186)),((x+.112,y,z+.186),(x+.101,y,z+.082)),
                ((x+.101,y,z+.082),(x+.066,y,z+.069))]:
        rod(a,b,.009,white)


def drinks():
    cabinet_base(1.82,.65,.88)
    for x in (-.59,-.26):
        urn(x,.074,.88)
    jug(.10,.11,.88,mat("Teh tarik","bd8654",0,.38))
    jug(.39,.11,.88,mat("Sirap","aa3650",0,.33))
    for x in (.39,.49,.59,.69):
        for y in (-.185,-.095):
            glass_cup(x,y,.88)
    box((-.43,-.20,.888),(.64,.125,.016),iron)
    for i in range(18):
        box((-.72+i*.034,-.2,.898),(.009,.111,.006),edge,.001)
    finish("drinks_bar")


def curry_case():
    cabinet_base(1.50,.68,.88)
    for x in (-.715,.715):
        for y in (-.292,.292):
            box((x,y,1.125),(.026,.026,.50),edge)
        box((x,0,1.13),(.006,.565,.44),glass)
    box((0,-.292,1.13),(1.407,.006,.44),glass)
    box((0,0,1.389),(1.49,.65,.042),steel)
    box((0,-.225,1.361),(1.37,.031,.015),light)
    foods = [mat("Dhal","ce9739"),mat("Sambal","a54d34"),mat("Sayur","879447")]
    import random
    rand=random.Random(315)
    ingredients = [
        [mat("Split lentil","e1ad4d"),mat("Fried shallot","a6662b")],
        [mat("Braised potato","bc8252"),mat("Chilli flake","8c3e27")],
        [mat("Leaf green","558148"),mat("Cabbage heart","b1b367")]]
    for row in (-.144,.144):
        for i,x in enumerate((-.457,0,.457)):
            box((x,row,.906),(.42,.252,.046),edge,.013)
            box((x,row,.930),(.387,.221,.013),foods[i],.005)
            for _ in range(30):
                px=x+rand.uniform(-.166,.166)
                py=row+rand.uniform(-.087,.087)
                r=rand.uniform(.004,.009) if i==0 else rand.uniform(.010,.024)
                rod((px,py,.934),(px+.004,py,.942+rand.random()*.013),r,
                    rand.choice(ingredients[i]),r*.70,7)
            lathe(x+.096,row+.005,[(.939,.007),(.942,.023),(.949,.030),(.951,.028),
                                     (.947,.021),(.944,.006)],edge,14)
            rod((x+.105,row+.02,.934),(x+.151,row+.113,1.025),.006,steel)
    # Folded front lip and louvred heating compartment below the bain marie.
    box((0,-.344,.844),(1.453,.018,.039),edge,.003)
    for i in range(15):
        box((-.60+i*.036,-.345,.719),(.019,.009,.044),iron,.003)
    for x in (.46,.56):
        rod((x,-.342,.727),(x,-.360,.727),.027,iron)
        box((x,-.363,.739),(.005,.004,.015),cream,.001)
    finish("curry_case")


def condiments():
    box((0,0,.015),(.254,.154,.030),steel,.007)
    for x in (-.106,.106):
        for y in (-.058,.058):
            rod((x,y,.02),(x,y,.091),.0035,edge)
        rod((x,-.058,.09),(x,.058,.09),.0035,edge)
    for y in (-.058,.058):
        rod((-.107,y,.09),(.107,y,.09),.0035,edge)
    for x,c in [(-.072,red),(0,ochre)]:
        lathe(x,0,[(.024,.019),(.03,.025),(.122,.025),(.14,.014),(.151,.013)],c)
        lathe(x,0,[(.147,.017),(.16,.017),(.161,.009),(.183,.004)],cream)
    lathe(.073,0,[(.024,.019),(.035,.023),(.107,.023),(.112,.021)],cream)
    lathe(.073,0,[(.105,.022),(.118,.024),(.124,.018)],steel)
    finish("condiments")


def awning():
    global group
    rod((-1.74,.005,.58),(1.74,.005,.58),.079,white)
    for x in (-1.51,1.51):
        box((x,.048,.536),(.11,.10,.225),iron)
    group="Canopy"
    for i in range(18):
        x=-1.71+i*.19
        c=canvas if i%2==0 else ochre
        slab([(x,0,.61),(x+.19,0,.61),(x+.19,-1.94,.151),(x,-1.94,.151)],.011,c,.001)
    for x in (-1.51,1.51):
        rod((x,0,.42),(x+.22,-.91,.286),.018,white)
        rod((x+.22,-.91,.286),(x,-1.92,.116),.017,white)
    group="Valance"
    rod((-1.735,-1.926,.129),(1.735,-1.926,.129),.022,white)
    for i in range(18):
        x=-1.71+i*.19
        ribbon=[(x,-1.946,.151),(x+.19,-1.946,.151),(x+.19,-1.946,.041),
                (x+.168,-1.946,.019),(x+.126,-1.946,.006),(x+.063,-1.946,.006),
                (x+.021,-1.946,.019),(x,-1.946,.041)]
        verts=ribbon+[(a,b+.008,c) for a,b,c in ribbon]
        n=len(ribbon)
        poly(verts,[list(range(n)),list(range(n,2*n))]+[(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)],
             canvas if i%2==0 else ochre)
    finish("awning")


def sign_board(w,h,name):
    depth=.17 if name=="shop_sign" else .085
    box((0,depth/2,h/2),(w,depth,h),jade,.018)
    for z in (.018,h-.018):
        box((0,-.006,z),(w-.019,.019,.021),brass,.003)
    for x in (-w*.43,w*.43):
        box((x,depth+.026,h/2),(.066,.064,h*.7),iron)
    if name=="shop_sign":
        box((0,-.010,.063),(w-.024,.024,.039),red,.004)
    finish(name)


def television():
    box((0,.067,.292),(.998,.054,.579),rubber,.013)
    for x in (-.217,.217):
        box((x,.14,.308),(.045,.102,.279),iron,.003)
    box((0,.048,.01),(.996,.038,.02),iron)
    rod((.447,.043,.014),(.447,.037,.014),.003,light)
    finish("wall_tv")


def drain():
    box((0,0,.014),(.76,.306,.028),iron,.008)
    for x in (-.365,.365):
        box((x,0,.034),(.021,.301,.028),steel)
    for y in (-.143,.143):
        box((0,y,.035),(.731,.018,.027),steel)
    for i in range(22):
        box((-.337+i*.032,0,.034),(.014,.269,.024),iron)
    for x in (-.349,.349):
        for y in (-.12,.12):
            rod((x,y,.044),(x,y,.049),.008,edge,sides=6)
    finish("drain_grille")


def crossing():
    paint=mat("Faded road paint","dfddca",0,.93)
    for i in range(7):
        box(((i-3)*.91,0,.003),(.445,2.65,.006),paint,.001)
    finish("zebra_crossing")


def street_lamp():
    lathe(0,0,[(0,.141),(.033,.139),(.042,.103),(.39,.089),(.43,.064),
               (4.48,.041),(4.65,.040)],steel)
    points=[(0,0,4.57),(.065,0,4.81),(.205,0,5.008),(.435,0,5.145),(.72,0,5.224),(.99,0,5.245)]
    for a,b in zip(points,points[1:]):
        rod(a,b,.035,steel,.032)
    box((1.085,0,5.232),(.412,.175,.074),iron,.019)
    box((1.093,0,5.189),(.347,.137,.025),light,.007)
    for x in (-.091,.091):
        for y in (-.091,.091):
            rod((x,y,.017),(x,y,.037),.018,iron,sides=6)
    finish("streetlight")


def ac_unit(x):
    box((x,-.32,.55),(.72,.34,.49),white,.022)
    for xx in (-.23,.23):
        box((x+xx,-.185,.272),(.045,.43,.043),iron)
    rod((x-.089,-.488,.55),(x-.089,-.503,.55),.186,iron,sides=36)
    for i in range(-5,6):
        h=i*.030
        w=2*math.sqrt(.173**2-h*h)
        box((x-.089,-.513,.55+h),(w,.012,.008),white,.002)
    for i in range(5):
        box((x+.199,-.493,.454+.040*i),(.122,.012,.008),shadow,.002)
    rod((x+.36,-.222,.52),(x+.425,-.222,.52),.013,cream)
    rod((x+.425,-.222,.52),(x+.425,-.222,.09),.013,cream)


def upper():
    # Floor band datum, usable independently above an open dining room.
    box((0,.09,1.39),(4.0,.26,2.78),wall)
    box((0,-.03,.115),(4.02,.32,.23),cream)
    for x in (-1.925,1.925):
        box((x,-.073,1.42),(.135,.2,2.75),ceramic)
    for x in (-.946,.946):
        box((x,-.063,1.57),(1.69,.084,1.28),shadow)
        box((x,-.113,1.56),(1.57,.037,1.165),blue)
        for offset in (-.802,-.404,0,.404,.802):
            box((x+offset,-.151,1.566),(.029,.043,1.21),white,.002)
        for i in range(8):
            z=1.013+.154*i
            box((x,-.145,z),(1.622,.061,.014),edge,.002)
        box((x,-.123,.922),(1.73,.191,.062),cream)
        box((x,-.108,2.23),(1.75,.172,.082),cream)
    ac_unit(.88)
    box((0,-.064,2.593),(4.032,.29,.26),jade)
    box((0,-.058,2.76),(4.07,.352,.074),shadow)
    finish("upper_facade")


def ground():
    # A closed neighbouring shop with a set-back shutter and five-foot-way posts.
    box((0,.094,1.64),(4,.24,3.28),wall)
    box((0,-.061,1.24),(3.55,.074,2.45),iron)
    for i in range(39):
        z=.079+i*.060
        box((0,-.111,z),(3.49,.052,.056),white,.009)
    for x in (-1.782,1.782):
        box((x,-.126,1.23),(.068,.11,2.45),steel)
    for x in (-1.888,1.888):
        box((x,-1.12,1.58),(.213,.245,3.16),cream)
        box((x,-1.12,.42),(.218,.25,.84),jade)
    box((0,-.557,3.177),(4.0,1.54,.205),cream)
    box((0,-.116,2.777),(3.89,.126,.503),jade)
    for x in (-.98,.98):
        box((x,-.145,1.012),(.176,.043,.023),iron)
    finish("neighbour_shop")


def scooter():
    # Commuter step-through; front is -Y. Each wheel turns about the X axle.
    paint=mat("Scooter petrol blue","436976",.27,.35)
    for y in (-.616,.592):
        center=.244
        # Tyre profile revolved around X, leaving the alloy rim visible.
        bm=bmesh.new()
        section=[(-.054,.185),(-.060,.216),(-.048,.237),(-.024,.244),
                 (.025,.244),(.047,.237),(.060,.216),(.054,.185)]
        rings=[]
        for x,r in section:
            rings.append([bm.verts.new((x,y+r*math.cos(i*math.tau/32),
                                         center+r*math.sin(i*math.tau/32))) for i in range(32)])
        for i,ring in enumerate(rings):
            follow=rings[(i+1)%len(rings)]
            for j in range(32):
                bm.faces.new((ring[j],follow[j],follow[(j+1)%32],ring[(j+1)%32]))
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        add(bm,rubber,smooth=True)
        rod((-.057,y,center),(.057,y,center),.060,steel)
        for i in range(7):
            a=i*math.tau/7
            rod((0,y,center),(0,y+.193*math.sin(a),center+.193*math.cos(a)),.012,steel,.018,8)
    # Build a sculpted fairing using transverse sections (y, half width, bottom, top).
    def shell(sections,material):
        verts=[]
        for y,w,lo,hi in sections:
            verts.extend([(-w*.67,y,lo),(-w,y,lo+.045),(-w*.9,y,hi-.035),
                          (-w*.62,y,hi),(w*.62,y,hi),(w*.9,y,hi-.035),
                          (w,y,lo+.045),(w*.67,y,lo)])
        faces=[list(range(8)),list(range(len(verts)-8,len(verts)))]
        for i in range(len(sections)-1):
            for j in range(8):
                a=8*i+j;b=8*i+(j+1)%8
                faces.append((a,b,b+8,a+8))
        poly(verts,faces,material,.008)
    shell([(-.13,.105,.275,.47),(.04,.189,.27,.61),(.30,.205,.34,.676),
           (.53,.192,.466,.704),(.77,.135,.53,.68)],paint)
    shell([(-.06,.112,.568,.633),(.15,.178,.582,.684),(.46,.168,.658,.742),
           (.694,.123,.657,.721)],rubber)
    shell([(-.48,.172,.39,.735),(-.40,.194,.34,.735),(-.28,.167,.281,.493),
           (-.15,.141,.273,.365)],paint)
    box((0,-.099,.322),(.302,.32,.035),rubber,.009)
    for x in (-.066,.066):
        rod((x,-.616,.241),(x,-.444,.671),.020,steel)
        rod((x,.587,.24),(x,.326,.555),.025,iron)
    rod((0,-.435,.636),(0,-.419,.865),.028,iron)
    shell([(-.525,.103,.758,.876),(-.444,.147,.747,.902),(-.372,.097,.782,.87)],paint)
    box((0,-.528,.824),(.157,.012,.069),light,.004)
    box((0,.761,.608),(.20,.027,.044),red)
    for side in (-1,1):
        rod((0,-.423,.857),(side*.243,-.398,.879),.018,iron)
        rod((side*.215,-.398,.879),(side*.30,-.386,.88),.021,rubber)
        rod((side*.222,-.403,.889),(side*.269,-.446,1.014),.006,steel)
        box((side*.284,-.451,1.033),(.101,.027,.052),iron,.011)
    rod((.13,.25,.287),(.128,.702,.353),.043,iron,.050)
    box((.144,.497,.342),(.025,.33,.065),steel)
    finish("step_through")


if __name__ == "__main__":
    chair(red)
    chair(leaf)
    table()
    fan()
    drinks()
    curry_case()
    condiments()
    awning()
    sign_board(4.00,.655,"shop_sign")
    sign_board(1.39,.552,"menu_board")
    television()
    upper()
    ground()
    drain()
    crossing()
    street_lamp()
    scooter()
