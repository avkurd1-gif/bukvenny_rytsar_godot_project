"""Build the original riverside village kit and the articulated knight for Godot."""
from collections import defaultdict
from math import cos, pi, sin, sqrt
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector

TARGET = Path(__file__).resolve().parents[2] / "assets/exploration/tikhiy_brod_3d"
TARGET.mkdir(parents=True, exist_ok=True)
random = Random(762)
parts = {}
batches = defaultdict(lambda: ([], []))

COLORS = {
    "soil": "453f39", "wet": "2b2c35",
    "moss": "343b26", "grass": "273a2b", "drygrass": "6e6445", "fern": "3c4c32",
    "stone": "64616a", "stone_b": "505562", "stone_c": "77777b", "grout": "393737",
    "roof": "363c49", "roof_b": "45444f", "roof_c": "3d4955", "eave": "24252b",
    "wood": "554239", "wood_b": "41302a", "wood_c": "72584a", "plaster": "9a8a76",
    "cobbles": "676169", "cobbles_b": "56565e", "cobbles_c": "797378",
    "charcoal": "181922", "glass": "f8b774", "iron": "4b505c", "steel": "858d97",
    "armor": "414550", "leather": "302d31", "edge": "aca382", "cloth": "303b58",
    "blue": "343c59", "blue_shade": "283149",
}
STONE = ("stone", "stone_b", "stone_c", "stone", "stone_b", "moss")
ROOF = ("roof", "roof_b", "roof_c", "roof_c", "roof", "roof")
WOOD = ("wood", "wood_b", "wood", "wood_c")
COBBLES = ("cobbles", "cobbles", "cobbles_b", "cobbles_c")

WALKABLE = [
    (-3.55, 10.8), (-3.55, 6.55), (-4.48, 4.58), (-4.48, 2.60),
    (-3.37, 1.08), (-3.37, -5.45), (-2.40, -8.76), (-0.81, -14.40),
    (3.95, -14.40), (4.55, -11.05), (3.70, -8.20), (2.79, -6.61),
    (0.94, -4.96), (0.94, -1.55), (2.24, -1.55), (4.14, -0.34),
    (4.35, 2.77), (2.40, 3.18), (2.27, 5.27), (3.18, 7.74), (3.18, 10.8),
]
ROAD = [(-0.25,12),(-0.26,8.4),(-0.79,5.8),(-1.11,3.2),(-1.19,0.2),
        (-1.15,-3.3),(-0.42,-6.3),(0.69,-8.72),(1.58,-10.66)]


def mesh(points, faces, material, part="Town"):
    verts, polys = batches[part, material]
    offset = len(verts)
    verts.extend((x, -z, y) for x, y, z in points)
    polys.extend(tuple(v + offset for v in face) for face in faces)


def chunk(x, y, z, w, h, d, mat, bevel=0.04, yaw=0, part="Town"):
    half = min(w, h, d) * 0.32
    b = min(bevel, half)
    x0, z0 = w / 2, d / 2
    footprint = [(-x0 + b, -z0), (x0 - b, -z0), (x0, -z0 + b),
                 (x0, z0 - b), (x0 - b, z0), (-x0 + b, z0),
                 (-x0, z0 - b), (-x0, -z0 + b)]
    points = []
    for y0, inset in [(-h/2,b),(-h/2+b,0),(h/2-b,0),(h/2,b)]:
        for vx, vz in footprint:
            vx *= 1 - inset / x0
            vz *= 1 - inset / z0
            points.append((x+vx*cos(yaw)+vz*sin(yaw),y+y0,z-vx*sin(yaw)+vz*cos(yaw)))
    faces = [tuple(range(8)), tuple(range(31,23,-1))]
    faces += [(i, i+8, (i//8)*8+(i+1)%8+8, (i//8)*8+(i+1)%8) for i in range(24)]
    mesh(points, faces, mat, part)


def beam(a, b, width, mat, other=None, part="Town"):
    """Square timber from endpoint to endpoint, with long faces aligned to the beam."""
    a, b = Vector(a), Vector(b)
    axis = (b-a).normalized()
    hint = Vector((0, 1, 0)) if abs(axis.y) < 0.92 else Vector((0, 0, 1))
    u = axis.cross(hint).normalized() * (width/2)
    v = axis.cross(u).normalized() * ((other or width)/2)
    verts = [tuple(point+u*i+v*j) for point in (a,b) for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))]
    mesh(verts, [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)], mat, part)


def ring_profile(x,z,rings,material,segments=12,yaw=0,part="Town"):
    verts=[(x+r*cos(i*2*pi/segments+yaw),y,z+r*sin(i*2*pi/segments+yaw))
           for y,r in rings for i in range(segments)]
    faces=[tuple(range(segments)),tuple(range(len(verts)-1,len(verts)-1-segments,-1))]
    for row in range(len(rings)-1):
        for i in range(segments):
            j=row*segments+i
            n=row*segments+(i+1)%segments
            faces.append((j,j+segments,n+segments,n))
    mesh(verts,faces,material,part)


def roof(x,y,z,w,d,peak,variant=0):
    """Lay staggered courses of slate over a continuous roof deck."""
    pitch=0.5*w+0.42
    ridge=x+0.16*variant
    length=d+0.80
    start=z-length/2
    rows=max(4,round(pitch/.29))
    columns=max(4,round(length/.39))

    def height(t):
        return y+peak*(1-t)**1.30+0.10*t**6

    for side in (-1,1):
        for row in range(rows):
            t0,t1=row/rows,(row+1)/rows
            x0,x1=ridge+side*pitch*t0,ridge+side*pitch*t1
            y0,y1=height(t0),height(t1)
            end=start+length
            deck=[(x0,y0-.041,start),(x1,y1-.041,start),
                  (x1,y1-.041,end),(x0,y0-.041,end)]
            mesh(deck,[(0,3,2,1) if side>0 else (0,1,2,3)],"eave")
            step=length/columns
            for column in range(columns+1):
                slot=start+(column-.5*(row%2))*step
                a=max(start,slot+.012)
                b=min(end,slot+step-.012)
                if b-a < .06:
                    continue
                lip=random.uniform(.013,.048)
                tile=[(x0,y0+.007,a),(x1,y1+lip,a+.015),
                      (x1,y1+lip,b),(x0,y0+.007,b),(x1,y1-.030,a+.015),(x1,y1-.030,b)]
                top=(0,3,2,1) if side>0 else (0,1,2,3)
                edge=(1,2,5,4) if side>0 else (1,4,5,2)
                mesh(tile,[top,edge],random.choice(ROOF))
    for side in (-1,1):
        end_z=z+side*(d/2+0.40)
        profile=[(ridge,y+peak+0.04,end_z),(ridge+pitch*.24,y+peak*.72,end_z),
                 (ridge+pitch*.60,y+peak*.29,end_z),(ridge+pitch,y+0.09,end_z)]
        for sign in (-1,1):
            slope=[(ridge+(a-ridge)*sign,b,c) for a,b,c in profile]
            for p,q in zip(slope,slope[1:]):
                beam(p,q,.19,"wood")
    beam((ridge,y+peak+0.055,z-d/2-.51),(ridge,y+peak+0.055,z+d/2+.51),.25,"wood_c")


def facade_gable(x, y, z, w, peak):
    for i in range(max(7,round(w/.22))):
        count=max(7,round(w/.22))
        shift=(i+0.5)/count-0.5
        height=peak*max(.025,1-abs(shift)*2)**1.47
        chunk(x+w*shift,y+height/2,z,w/count-.015,height,.12,random.choice(WOOD),.016)


def windows(x,y,z,w):
    chunk(x,y,z,w,.72,.035,"charcoal",.012)
    for side in (-1,1):
        for slat in range(3):
            yy=y+.19*(slat-1)
            chunk(x+side*w*.30,yy,z+.032,w*.38,.165,.046,WOOD[slat],.011)
    for x1 in (x-w/2,x+w/2):
        chunk(x1,y,z+.03,.075,.81,.07,"wood_c",.014)
    for y1 in (y-.36,y+.36):
        chunk(x,y1,z+.04,w+.12,.10,.10,"wood_b",.013)
    chunk(x,y,z+.03,.045,.70,.035,"wood_b",.005)


def wall_courses(x,y,z,w,d,rows,height):
    chunk(x,y+height/2-.025,z,w-.03,height,d-.04,"grout",.037)
    for row in range(rows):
        cy=y+(row+.52)*height/rows
        for sx,sz,span in [(0,d/2,w),(w/2,0,d),(-w/2,0,d)]:
            count=round(span/.49)
            for i in range(count):
                t=(i+.5+(0.10 if row%2 else -0.11))/count-.5
                horizontal=not sx
                dx=t*span if horizontal else sx
                dz=sz if horizontal else t*span
                a=span/count-.021
                chunk(x+dx,cy,z+dz,a if horizontal else .17,height/rows-.025,
                      .17 if horizontal else a,random.choice(STONE),.045)


def door(x,y,z,w,h,arch=False):
    span=5
    for i in range(span):
        xx=x+((i+.5)/span-.5)*w
        chunk(xx,y+h/2,z,w/span-.009,h,.13,random.choice(WOOD),.021)
    for yy in (y+.27,y+h-.25):
        chunk(x,yy,z+.075,w,.10,.06,"wood_b",.014)
    if arch:
        radius=w/2+.06
        base=y+h-.38
        for i in range(9):
            angle=(i+.5)*pi/9
            chunk(x+radius*cos(angle),base+radius*sin(angle),z+.1,.30,.28,.21,
                  STONE[i%4],.061)
        for side in (-1,1):
            for j in range(3):
                chunk(x+side*radius,y+.23+j*.44,z+.1,.29,.42,.21,STONE[j],.048)
    else:
        for side in (-1,1):
            chunk(x+side*w*.52,y+h*.5,z+.07,.13,h+.14,.20,"wood",.022)
        chunk(x,y+h+.01,z+.08,w+.24,.17,.21,"wood_c",.03)
    chunk(x+w*.28,y+.91,z+.106,.10,.12,.06,"iron",.02)


def house(x,z,w,d,height,base=0.0,stone=False,tavern=False,variant=0):
    eave=base+height
    front=z+d/2
    if stone:
        wall_courses(x,base,z,w,d,6,height)
    else:
        lower=.63 if height>2.5 else .45
        wall_courses(x,base,z,w,d,3,lower)
        chunk(x,base+(height+lower)/2,z,w,height-lower,d,"plaster",.04)
        for side in (-1,1):
            for j in range(3):
                beam((x+side*w*.5,base+lower,z+(j-1)*d*.48),
                     (x+side*w*.5,eave,z+(j-1)*d*.48),.19,"wood_b")
        for offset in (-.49,-.22,.20,.49):
            beam((x+offset*w,base+lower,front+.032),(x+offset*w,eave,front+.032),.18,"wood_b")
        for side in (-1,1):
            beam((x+side*w*.49,eave-.14,front+.048),(x+side*w*.23,base+lower+.10,front+.048),.15,"wood")
        for level in (base+lower,base+(height+lower)/2,eave-.06):
            beam((x-w/2,level,front+.039),(x+w/2,level,front+.039),.18,"wood_c")
    peak=w*.41+.20
    facade_gable(x,eave,front+.021,w,peak)
    roof(x,eave,z,w,d,peak,variant)
    door(x-.12 if tavern else x,base+.035,front+.04,1.25 if tavern else .83,1.60 if tavern else 1.38,stone or tavern)
    for side in (-1,1):
        windows(x+side*w*.31,base+height*.57,front+.115,.49 if tavern else .42)
    windows(x+.06,eave+.46,front+.10,.58 if tavern else .42)
    if variant%2==0 or tavern:
        px, pz=x+w*.27,z-d*.21
        for row in range(5):
            chunk(px,eave+peak*.49+row*.21,pz,.54,.20,.48,random.choice(STONE),.040)
        chunk(px,eave+peak*.49+.99,pz,.67,.15,.59,"stone_b",.045)
    if tavern:
        chunk(x-.43,base+2.38,front+.14,1.62,.36,.09,"wood_b",.04)
        beam((x-.30,base+2.59,front+.20),(x-.30,base+2.72,front+.20),.039,"iron")
        lamp_x=x+1.04
        beam((lamp_x,base+2.17,front),(lamp_x,base+2.17,front+.24),.074,"iron")
        ring_profile(lamp_x,front+.24,[(base+1.82,.075),(base+1.87,.106),(base+2.08,.106),(base+2.14,.065)],
                     "glass",8)
        for level in (base+1.84,base+2.10):
            ring_profile(lamp_x,front+.24,[(level-.025,.125),(level+.019,.125)],"iron",8)


def barrel(x,z,base=0.0,scale=1.0):
    r=.24*scale
    ring_profile(x,z,[(base,r*.82),(base+.09*scale,r*.97),(base+.33*scale,r),
                (base+.64*scale,r*.86)],"wood")
    for y in (.13,.48,.60):
        cy=base+y*scale
        ring_profile(x,z,[(cy-.025*scale,r*1.007),(cy+.023*scale,r*1.007)],"iron")


def well(x,z):
    for row in range(3):
        for i in range(11):
            a=(i+row*.47)*2*pi/11
            chunk(x+.62*cos(a),.14+row*.225,z+.62*sin(a),.36,.21,.25,
                  random.choice(STONE),.055,-a-pi/2)
    ring_profile(x,z,[(.075,.59),(.10,.59)],"charcoal")
    for side in (-1,1):
        beam((x+side*.61,.4,z),(x+side*.61,1.93,z),.145,"wood_c")
    beam((x-.62,1.51,z),(x+.62,1.51,z),.15,"wood_b")
    roof(x,1.91,z,1.7,1.05,.47,1)
    beam((x+.12,1.54,z),(x+.12,.79,z+.08),.035,"wood_c")
    barrel(x+.12,z+.08,.65,.42)


def patch(x,z,w,d,height=.013,paint="stone"):
    """An irregular flat-sided stone with a beveled highlight on its higher rim."""
    angles=[i*2*pi/7 for i in range(7)]
    points=[(x+w*.5*cos(a)*random.uniform(.85,1.12),height,
             z+d*.5*sin(a)*random.uniform(.86,1.08)) for a in angles]
    mesh(points,[tuple(reversed(range(len(points))))],paint)


def pathway():
    start_z=ROAD[0][1]
    row_spacing=.26
    for row in range(round((start_z-ROAD[-1][1])/row_spacing)):
        z=start_z-row*row_spacing
        for (x,a),(nx,b) in zip(ROAD, ROAD[1:]):
            if a >= z >= b:
                center=x+(nx-x)*(a-z)/(a-b)
                break
        width=1.42+.46*max(0,min(1,(-z-6)/4))
        paved=min(1,max(.18,(9.9-z)/2.7))
        for column in range(-5,6):
            offset=(column+(row%2)*.48)*.35
            if abs(offset)>width+random.uniform(-.14,.21):
                continue
            if random.random()>paved*(.68 if abs(offset)>width-.21 else 1.0):
                continue
            height=random.uniform(.015,.035)
            chunk(center+offset+random.uniform(-.039,.039),.014,z+random.uniform(-.031,.031),
                  random.uniform(.279,.348),height,random.uniform(.207,.263),
                  random.choice(COBBLES),.020,random.uniform(-.25,.25))
        if row%4==0:
            for side in (-1,1):
                patch(center+side*width*.84,z,random.uniform(.24,.51),.67,.005,"wet")
                patch(center+side*(width+random.uniform(.21,.69)),z,.20,.14,.008,
                      random.choice(COBBLES))


def entrance_gate():
    left,right=-3.09,2.87
    z=7.20
    for x in (left,right):
        for row in range(3):
            chunk(x,.16+.27*row,z,.62,.27,.63,STONE[row],.044)
        beam((x,.70,z),(x,3.25,z),.29,"wood_b")
        beam((x,.93,z+.22),(x,2.24,z+.22),.22,"wood")
        for direction in (-1,1):
            beam((x,2.52,z),(x+direction*.70,3.15,z),.14,"wood")
    beam((left-.32,3.24,z),(right+.32,3.24,z),.26,"wood_b",.31)
    for i in range(15):
        x=left-.35+i*.47
        beam((x,3.29,z-.45),(x+.036,3.45,z+.40),.40,ROOF[i%len(ROOF)],.089)


def crate(x,z,size,yaw):
    chunk(x,size*.48,z,size,size*.94,size,"wood_b",.04,yaw)
    for level in (.17,.79):
        chunk(x,size*level,z,size*1.03,size*.12,size*1.03,"wood",.02,yaw)


def handcart(x,z):
    chunk(x,.60,z,1.16,.09,1.78,"wood",.034)
    for side in (-1,1):
        px=x+side*.53
        chunk(px,.78,z,.12,.36,1.77,"wood_b",.021)
        beam((px,.54,z+.53),(px+side*.12,.36,z+1.62),.065,"wood")
        hub=x+side*.68
        for i in range(12):
            a=i*2*pi/12
            point=lambda t: (hub,.48+.44*cos(t),z+.44*sin(t))
            beam(point(a),point(a+2*pi/12),.079,"wood_c")
            if i%2==0:
                beam((hub,.48,z),point(a),.047,"wood")
        chunk(hub,.48,z,.155,.155,.15,"iron",.031)


def bank():
    # The ground meets a shallow, separate water mesh along a jagged shore.
    rim=[]
    for row in range(39):
        z=20-row*1.25
        shore=-6.60+.36*sin(z*.58)+.34*cos(z*.31)
        rim.extend(((shore-.51,-.35,z),(shore,-.005,z),(16,-.005,z)))
        for _ in range(3):
            px=shore+random.uniform(-.47,.54)
            pz=z+random.uniform(-.51,.51)
            h=random.uniform(.18,.51)
            chunk(px,-.46+h*.51,pz,random.uniform(.48,1.09),h,random.uniform(.35,1.06),
                  random.choice(STONE),.093,random.uniform(-.6,.6))
            if row%2==0:
                weeds(px+.19,pz+.38,-.12,.58)
    faces=[]
    for row in range(38):
        left=row*3
        faces.extend(((left,left+1,left+4,left+3),(left+1,left+2,left+5,left+4)))
    mesh(rim,faces,"soil")


def footbridge(x,z):
    for i in range(15):
        px=x+(i-7)*.275
        height=.14+.15*sin(i*pi/14)
        chunk(px,height,z,.26,.115,1.52,random.choice(WOOD),.019)
    for side in (-1,1):
        sz=z+side*.74
        for j in range(5):
            px=x+(j-2)*.87
            beam((px,-.62,sz),(px,1.02,sz),.11,"wood_b")
        beam((x-2.0,.83,sz),(x+2.0,.83,sz),.11,"wood_c")


def reeds_or_leaves(x,z,y,scale,paint):
    for _ in range(6):
        a=random.uniform(0,2*pi)
        width=random.uniform(.07,.14)*scale
        lean=random.uniform(.15,.35)*scale
        height=random.uniform(.18,.51)*scale
        dx,dz=cos(a),sin(a)
        verts=[(x,y,z),(x+dx*lean*.43+dz*width,y+height*.63,z+dz*lean*.43-dx*width),
               (x+dx*lean,y+height,z+dz*lean),
               (x+dx*lean*.43-dz*width,y+height*.65,z+dz*lean*.43+dx*width)]
        mesh(verts,[(0,1,2,3)],paint)


def weeds(x,z,y=0.0,scale=1.0):
    reeds_or_leaves(x,z,y,scale,random.choice(("moss","drygrass","fern")))


def fence(a,b,kind="wood"):
    if kind=="stone":
        length=sqrt((a[0]-b[0])**2+(a[1]-b[1])**2)
        count=max(1,round(length/.53))
        yaw=Vector((b[0]-a[0],b[1]-a[1])).angle_signed(Vector((1,0)))
        for row in (0,1):
            for i in range(count):
                t=(i+.5)/count
                chunk(a[0]+(b[0]-a[0])*t,.20+row*.25,a[1]+(b[1]-a[1])*t,
                      length/count-.014,.24,.34,random.choice(STONE),.055,yaw)
        return
    length=sqrt((a[0]-b[0])**2+(a[1]-b[1])**2)
    count=max(1,round(length/1.08))
    for i in range(count):
        t=i/count
        x=a[0]+(b[0]-a[0])*t
        z=a[1]+(b[1]-a[1])*t
        chunk(x,.39,z,.14,.8,.15,"wood_b",.025)
        chunk(x,.797,z,.154,.046,.16,"wood_c",.015)
    for h in (.28,.56):
        beam((a[0],h,a[1]),(b[0],h,b[1]),.081,"wood",.10)


def tree(x,z,h):
    beam((x,-.06,z),(x-.18,h*.7,z+.15),h*.095,"wood_b")
    for i, (dx,dz) in enumerate(((.40,.26),(-.31,-.27),(.26,-.41),(-.43,.15))):
        at=(x-.14,h*(.49+.08*(i%2)),z+.1)
        tip=(x+dx*h,h*(.83+.04*i),z+dz*h)
        beam(at,tip,h*.047,"wood_b")
        for j in range(12):
            xx=tip[0]+random.uniform(-.50,.50)
            yy=tip[1]+random.uniform(-.40,.43)
            zz=tip[2]+random.uniform(-.53,.53)
            radius=random.uniform(.18,.42)*h/3.0
            levels=[(yy-radius*.64,radius*.57),(yy,radius),(yy+radius*.61,radius*.49)]
            ring_profile(xx,zz,levels,random.choice(("moss","grass","fern")),6,random.uniform(0,pi))


def village():
    bank()
    pathway()
    footbridge(-6.9,4.5)
    well(-3.5,3.7)
    entrance_gate()
    handcart(4.75,-8.70)
    for x,z,size in [(-3.86,5.38,.45),(-4.10,4.95,.35),(4.13,1.63,.47),
                     (-3.68,-5.32,.54),(3.61,-11.43,.36)]:
        crate(x,z,size,random.uniform(-.32,.32))
    for data in [(-5.20,7.1,2.85,2.65,2.14,0,False,False,1),
                 (5.25,7.10,3.22,2.65,2.22,0,True,False,1),
                 (-5.28,0.73,2.72,2.34,2.23,0,True,False,-1),
                 (5.75,3.10,3.08,2.72,2.12,0,False,False,0),
                 (-5.55,-4.96,3.30,3.06,2.52,0,False,False,-1),
                 (5.65,-4.08,3.40,2.91,2.38,0,True,False,1),
                 (-4.84,-10.88,3.56,3.64,2.66,0,True,False,1),
                 (6.82,-10.93,3.03,3.26,2.33,0,False,False,0),
                 (1.65,-16.47,5.8,4.25,3.06,.69,False,True,0),
                 (-4.75,-19.6,4.3,4.1,2.45,0,False,False,1),
                 (7.25,-18.65,3.3,3.95,2.81,0,True,False,-1)]:
        house(*data)
    for i in range(5):
        chunk(1.58,.072+(i*.138), -10.82-i*.39,4.25,.148+(i*.276),.44,
              "grout",.048)
        for j in range(8):
            chunk(-.31+j*.54,.14+i*.277,-10.82-i*.39,.515,.061,.435,
                  STONE[(j+i)%len(STONE)],.022)
    chunk(1.58,.326,-13.65,4.45,.65,1.84,"grout",.044)
    for row in range(5):
        for column in range(12):
            chunk(-.44+column*.37,.658,-14.37+row*.36,.355,.027,.345,
                  COBBLES[(row+column*3)%len(COBBLES)],.011)
    for x,z in [(3.19,-.47),(3.28,.25),(3.70,-.55),(5.3,4.95),
                (-4.33,1.8),(.38,-14.10),(3.35,-13.88)]:
        barrel(x,z,.65 if z < -12.0 else 0.0, random.uniform(.86,1.15))
    for i,(a,b) in enumerate(zip(WALKABLE,WALKABLE[1:]+WALKABLE[:1])):
        if i in (6,7,8,9):
            continue  # The tavern terrace has its own retaining wall and stair.
        fence(a,b,"stone" if i in (4,5,11,12,13,16) else "wood")
    for x in (-.68,3.91):
        fence((x,-10.94),(x,-14.40),"stone")
    for x,z,h in [(-6,9.2,3.1),(-5.77,5.93,2.4),(-6.35,-7.8,3.85),(-4.3,-2.87,2.5),
                  (4.24,5.42,2.96),(4.24,10.3,3.9),(3.18,-4.45,2.55),
                  (6.98,-13.31,3.70),(-7,-14.7,4.05),(-2.9,-16.1,3.28),
                  (10,-10,4.6),(-6.0,-23,4.7),(-9,-19,3.7),(9,-21,4.9)]:
        tree(x,z,h)
    for i in range(430):
        x=random.uniform(-6.0,10.9)
        z=random.uniform(-21.8,11.2)
        if any(abs(x-rx)<2.32 and abs(z-rz)<2.14 for rx,rz in ROAD):
            continue
        if -.7<x<4.3 and -14.6<z<-10.3 or .75<x<4.4 and -1.55<z<3.2:
            continue
        weeds(x,z,0.0,random.uniform(.69,1.42))
    for i in range(21):
        x=random.uniform(-13.1,15.6)
        z=random.uniform(-26.8,-23.4)
        h=random.uniform(.6,3.6)
        chunk(x,h*.14,z,random.uniform(1.6,3.2),h,random.uniform(1.4,3.4),
              random.choice(STONE),.22,random.uniform(-2,2))


def knight():
    parts.update({
        "Body":(0,0,0),"Head":(0,1.414,0),"Cape":(0,1.282,.215),
        "ArmL":(-.276,1.238,0),"ArmR":(.276,1.238,0),
        "LegL":(-.131,.745,0),"LegR":(.131,.745,0),
    })
    chunk(0,1.078,0,.454,.414,.345,"armor",.090,part="Body")
    chunk(0,1.186,-.079,.429,.084,.24,"steel",.039,part="Body")
    chunk(0,.891,0,.36,.15,.31,"leather",.033,part="Body")
    chunk(0,.873,-.19,.14,.074,.037,"edge",.015,part="Body")
    for j in range(3):
        chunk(0,.762-j*.035,-.032,.386+j*.016,.071,.30,"armor",.023,part="Body")
    chunk(0,1.326,0,.207,.084,.235,"iron",.031,part="Body")
    ring_profile(0,0,[(1.275,.126),(1.31,.145),(1.44,.157),(1.56,.149),(1.61,.102),(1.62,.052)],
                 "armor",10,pi/10,"Head")
    chunk(0,1.414,-.136,.237,.101,.051,"iron",.032,part="Head")
    chunk(0,1.457,-.165,.196,.030,.024,"charcoal",.009,part="Head")
    chunk(0,1.462,-.178,.034,.024,.021,"edge",.007,part="Head")
    for side,name in ((-1,"ArmL"),(1,"ArmR")):
        x=side*.285
        chunk(x,1.20,0,.174,.171,.244,"steel",.061,part=name)
        chunk(x,1.144,.014,.179,.034,.233,"edge",.017,part=name)
        chunk(x,1.088,0,.123,.21,.145,"armor",.029,part=name)
        chunk(x,.957,-.025,.128,.145,.154,"iron",.024,part=name)
        chunk(x,.887,-.041,.095,.079,.112,"leather",.025,part=name)
    for side,name in ((-1,"LegL"),(1,"LegR")):
        x=side*.128
        chunk(x,.592,.016,.175,.31,.196,"armor",.040,part=name)
        chunk(x,.422,-.032,.181,.118,.188,"steel",.034,part=name)
        chunk(x,.261,.004,.147,.282,.163,"iron",.038,part=name)
        chunk(x,.095,-.080,.159,.14,.254,"leather",.029,part=name)
        chunk(x,.122,-.142,.150,.075,.135,"armor",.026,part=name)

    cape=[[(-.233,1.283,.136),(-.094,1.266,.18),(.078,1.279,.175),(.23,1.273,.149)],
          [(-.24,1.055,.211),(-.089,1.059,.25),(.091,1.055,.233),(.233,1.06,.210)],
          [(-.286,.777,.255),(-.12,.777,.296),(.071,.806,.273),(.263,.809,.237)],
          [(-.294,.442,.379),(-.12,.402,.390),(.063,.426,.363),(.266,.472,.342)]]
    verts=[v for row in cape for v in row]
    cells=[]
    for row in range(3):
        for col in range(3):
            k=row*4+col
            cells += [(k,k+1,k+5),(k,k+5,k+4)]
    mesh(verts,cells,"cloth","Cape")

    outline=[(-.465,1.15),(-.277,1.19),(-.147,1.116),(-.17,.904),(-.227,.777),(-.308,.704),(-.42,.791),(-.473,.942)]
    def shield_layer(points,z,material):
        arr=[(x,y,z) for x,y in points]
        mesh(arr,[tuple(range(len(arr)))],material,"ArmL")
    shield_layer(outline,-.173,"edge")
    shield_layer([(-.303+(x+.303)*.89,.967+(y-.967)*.88) for x,y in outline],-.184,"blue")
    for a,b in [((-.397,.866,-.193),(-.318,1.081,-.193)),
                ((-.318,1.081,-.193),(-.234,.867,-.193)),
                ((-.366,.936,-.193),(-.263,.936,-.193))]:
        beam(a,b,.027,"edge",.012,"ArmL")

    guard=(.325,.830,-.085)
    tip=(.502,.212,-.385)
    beam((.281,.944,-.022),guard,.042,"leather",.045,"ArmR")
    beam((.235,.803,-.118),(.412,.851,-.059),.034,"edge",.036,"ArmR")
    axis=(Vector(tip)-Vector(guard)).normalized()
    across=axis.cross(Vector((0,0,1))).normalized()
    ridge=axis.cross(across).normalized()*.010
    root=Vector(guard)+axis*.027
    end=Vector(tip)-axis*.128
    blade=[root-across*.037,root+ridge,root+across*.037,
           end+across*.027,end+ridge,end-across*.027,Vector(tip)]
    mesh([tuple(v) for v in blade],[(0,1,4,5),(1,2,3,4),(5,4,6),(4,3,6),
                                    (5,6,3,2,0)],"steel","ArmR")


def linear(value):
    return value/12.92 if value <= .04045 else ((value+.055)/1.055)**2.4


def export(path):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    mats={}
    for name, text in COLORS.items():
        value=[linear(int(text[i:i+2],16)/255) for i in (0,2,4)]
        mat=bpy.data.materials.new(name.replace("_"," ").title())
        mat.use_nodes=True
        mat.use_backface_culling = name not in ("cloth", "edge", "blue", "fern", "moss", "drygrass")
        bsdf=mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value=(*value,1)
        bsdf.inputs["Roughness"].default_value=.43 if name in ("steel","iron","edge") else .85
        bsdf.inputs["Metallic"].default_value=.27 if name in ("steel","iron","edge") else .0
        if name=="glass":
            bsdf.inputs["Emission Color"].default_value=(*value,1)
            bsdf.inputs["Emission Strength"].default_value=2.0
        mats[name]=mat
    nodes={}
    for name, (x,y,z) in parts.items():
        node=bpy.data.objects.new(name,None)
        bpy.context.collection.objects.link(node)
        node.location=(x,-z,y)
        nodes[name]=node
    for part in sorted({name for name,_ in batches}):
        vertices,faces=[],[]
        mat_indices=[]
        used=[]
        pivot=parts.get(part,(0,0,0))
        for (name,material),(verts,polys) in batches.items():
            if name!=part:
                continue
            offset=len(vertices)
            vertices.extend((x-pivot[0],y+pivot[2],z-pivot[1]) for x,y,z in verts)
            faces.extend(tuple(i+offset for i in face) for face in polys)
            mat_indices.extend([len(used)]*len(polys))
            used.append(mats[material])
        geometry=bpy.data.meshes.new(part+" Geometry")
        geometry.from_pydata(vertices,[],faces)
        for material in used:
            geometry.materials.append(material)
        for face,index in zip(geometry.polygons,mat_indices):
            face.material_index=index
        obj=bpy.data.objects.new(part+"Mesh",geometry)
        bpy.context.collection.objects.link(obj)
        if part in nodes:
            obj.parent=nodes[part]
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",export_cameras=False,export_lights=False)
    batches.clear()
    parts.clear()


village()
export(TARGET/"village.glb")
knight()
export(TARGET/"knight.glb")
