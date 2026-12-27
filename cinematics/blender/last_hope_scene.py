import bpy, math, os
from mathutils import Vector
from math import sin, cos, pi
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
def mat(name,c,metal=0,rough=.5,em=None,strength=0):
 m=bpy.data.materials.new(name); m.diffuse_color=(*c,1); m.use_nodes=True; p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*c,1); p.inputs["Metallic"].default_value=metal; p.inputs["Roughness"].default_value=rough
 if em:
  key="Emission Color" if "Emission Color" in p.inputs else "Emission"
  p.inputs[key].default_value=(*em,1); p.inputs["Emission Strength"].default_value=strength
 return m
asphalt=mat("Wet graphite asphalt",(.018,.025,.04),.35,.22); black=mat("Dara black trousers",(.008,.012,.02),.05,.72); white=mat("Dara white coat",(.78,.82,.86),.05,.38); hoodmat=mat("White hood fabric",(.92,.94,.96),0,.65); hair=mat("Silver white hair",(.72,.78,.86),.25,.3); skin=mat("Skin",(.48,.31,.25),0,.65); cyan=mat("Cyan neon",(.01,.22,.32),.25,.22,(.01,.45,.8),4); mag=mat("Magenta neon",(.35,.015,.18),.2,.25,(.9,.01,.22),3); win=mat("Lit windows",(.22,.35,.48),.15,.25,(.18,.48,.8),1.8); dark=mat("Building shell",(.025,.04,.065),.35,.38)
def cube(n,l,s,m,b=0):
 bpy.ops.mesh.primitive_cube_add(size=1,location=l); o=bpy.context.object; o.name=n; o.dimensions=s; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if m:o.data.materials.append(m)
 if b: mod=o.modifiers.new("Soft edges","BEVEL"); mod.width=b; mod.segments=2
 return o
def uv(n,l,s,m):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=48,ring_count=32,location=l); o=bpy.context.object; o.name=n; o.scale=s; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.data.materials.append(m); bpy.ops.object.shade_smooth(); return o
def cyl(n,l,r,d,m,rot=(0,0,0)):
 bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=r,depth=d,location=l,rotation=rot); o=bpy.context.object; o.name=n; o.data.materials.append(m); return o
cube("Rain soaked street",(0,0,-.18),(34,52,.3),asphalt)
for side in (-1,1):
 for i in range(5):
  y=-15+i*7.4; x=side*(10.5+(i%2)*1.8); h=13+(i%3)*4; cube("Megacity tower",(x,y,h/2-.1),(5.5,7.1,h),dark,.12)
  for z in range(2,int(h)-1,3): cube("Tower cyan light",(x-side*2.78,y,z),(.06,6.3,.055),cyan,.01)
  for yy in (-2.5,-.8,.9,2.6):
   for zz in range(2,int(h)-1,2): cube("Window",(x-side*2.79,y+yy,zz),(.035,.75,.85),win,.015)
 for y in (-11,-2,7,15): cube("Holo sign",(side*7.7,y,5.5),(.12,3.6,1.05),mag if y%2 else cyan,.08)
for y in range(-20,22,5): cube("Lane dash",(0,y,0),(.12,2.2,.018),hoodmat)
for i in range(18):
 x=((i*17)%29)-14; y=((i*13)%43)-21; cube("Puddle reflection",(x,y,.005),(1.2+(i%3),.035,.012),cyan if i%2 else mag)
# Dara: kneeling in grief; hood up, face hidden, white coat, black trousers.
# All limbs are built between joint positions so the pose is readable in silhouette.
def limb(n,a,b,radius,material):
    mid=(Vector(a)+Vector(b))/2
    direction=Vector(b)-Vector(a)
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=radius, depth=direction.length, location=mid)
    o=bpy.context.object; o.name=n; o.rotation_euler=direction.to_track_quat('Z','Y').to_euler()
    o.data.materials.append(material); o.modifiers.new("Soft cloth edges","BEVEL").width=.07
    return o
# Knees rest on the rain-soaked pavement; shins and shoes trail behind.
for x in (-.28,.28):
    uv("Black trouser thigh",(x,.27,.72),(.25,.39,.49),black)
    uv("Kneeling knee",(x,-.02,.30),(.24,.27,.22),black)
    limb("Black lower trouser",(x,-.02,.28),(x,.73,.20),.17,black)
    uv("White shoe",(x,.91,.16),(.23,.43,.15),hoodmat)
# Coat torso pitched forward, with a long split hem.
torso=uv("Dara forward-bent coat",(0,.02,1.18),(.58,.39,.70),white)
torso.rotation_euler[0]=-.20
coat= cube("Long white coat hem",(0,.16,.70),(1.08,.64,.68),white,.16)
coat.rotation_euler[0]=-.12
# Shoulders slope down; arms fold inward and hands meet near the pavement.
for side in (-1,1):
    shoulder=(side*.48,-.01,1.48)
    elbow=(side*.43,-.42,.83)
    wrist=(side*.20,-.48,.36)
    limb("Fallen white sleeve upper",shoulder,elbow,.19,white)
    limb("Fallen white sleeve forearm",elbow,wrist,.15,white)
    uv("White gloved hand",(side*.18,-.50,.28),(.16,.13,.12),hoodmat)
# Bowed head and pulled-forward hood conceal most of Dara's face.
cyl("Neck",(0,-.05,1.77),.15,.24,skin)
head=uv("Dara bowed head",(0,-.20,1.98),(.34,.32,.39),skin)
head.rotation_euler[0]=-.30
bpy.ops.mesh.primitive_torus_add(major_radius=.38,minor_radius=.13,major_segments=40,minor_segments=10,location=(0,-.29,2.04),rotation=(pi/2,0,0))
hood=bpy.context.object; hood.name="Pulled forward white hood"; hood.data.materials.append(hoodmat)
uv("White hood crown",(0,-.02,2.22),(.46,.43,.34),hoodmat)
# Deep shadow under the hood; only a hint of the face is visible.
cube("Deep hood shadow",(0,-.505,1.99),(.40,.025,.22),black,.06)
for j in range(9):
    x=-.25+j*.0625
    strand=uv("Silver white hair strand",(x,-.40,2.12-(j%3)*.035),(.035,.035,.20),hair)
    strand.rotation_euler[1]=(j-4)*.08
for x in (-4.8,4.8): cyl("Street lamp pole",(x,4,4),.055,8,dark); cube("Street lamp head",(x,4,7.9),(.3,.7,.12),cyan,.04)
rain=mat("Rain streaks",(.3,.48,.62),0,.2,(.15,.35,.5),.8)
for i in range(110):
 x=((i*7919)%3000)/100-15; y=((i*3571)%4400)/100-22; z=((i*1877)%900)/100+1; cyl("Rain streak",(x,y,z),.008,.32,rain,rot=(.15,.12,0))

# ---- Art pass: tailored coat construction, wet-city dressing and character detail ----
def curve_line(name, pts, material, bevel):
    c=bpy.data.curves.new(name,"CURVE"); c.dimensions='3D'; c.bevel_depth=bevel; c.bevel_resolution=3
    sp=c.splines.new('POLY'); sp.points.add(len(pts)-1)
    for p,co in zip(sp.points,pts): p.co=(*co,1)
    ob=bpy.data.objects.new(name,c); bpy.context.collection.objects.link(ob); ob.data.materials.append(material); return ob
seam=mat("Tailoring seam silver",(.34,.40,.48),.25,.42)
rubber=mat("Boot rubber",(.012,.018,.026),.05,.8)
# Layered coat collar and angular lapels, tailored cuffs and visible panel seams.
for side in (-1,1):
    lap=cube("Sculpted coat lapel",(side*.24,-.355,1.40),(.20,.055,.48),hoodmat,.045); lap.rotation_euler[1]=side*.22
    cube("Sleeve cuff",(side*.205,-.495,.42),(.31,.19,.12),hoodmat,.045)
    for k in range(3):
        uv("Glove finger",(side*.18+(k-1)*.055,-.60,.245),(.035,.075,.045),black)
    curve_line("Coat seam",[(side*.43,-.32,1.55),(side*.49,-.34,1.12),(side*.47,-.31,.75)],seam,.012)
    cube("Knee reinforced panel",(side*.28,-.255,.31),(.27,.035,.17),rubber,.04)
    # Shoe sole and heel detail.
    cube("White shoe sole",(side*.28,.91,.075),(.43,.78,.07),rubber,.035)
    for j in range(4):
        curve_line("Shoe lace",[(side*.28-.12+j*.07,.64,.235),(side*.28-.10+j*.07,.78,.24)],seam,.009)
# Hood's structured edge and a layered shoulder yoke.
curve_line("Hood face opening", [(-.34,-.49,2.03),(-.30,-.53,1.88),(0,-.55,1.82),(.30,-.53,1.88),(.34,-.49,2.03)],seam,.025)
cube("Coat shoulder yoke",(0,-.355,1.53),(.78,.07,.12),hoodmat,.05)
for side in (-1,1):
    cube("Shoulder utility tab",(side*.40,-.37,1.52),(.12,.10,.22),white,.025)
# Rainwater drainage, curb, manhole and broken street dressing.
curb=mat("Curb concrete",(.055,.07,.09),.1,.8)
for side in (-1,1):
    cube("Raised curb",(side*15.7,0,.02),(.42,50,.18),curb,.06)
for x,y in [(-5,-3),(6,5),(-8,12),(8,-12)]:
    cyl("Street drain",(x,y,.012),.42,.025,rubber)
    for a in range(8):
        ang=a*pi/4
        cube("Drain slot",(x+math.cos(ang)*.22,y+math.sin(ang)*.22,.03),(.035,.25,.012),seam,.005).rotation_euler[2]=ang
# Dense facade greebles: ledges, vertical ribs, rooftop antennae and holographic billboards.
for side in (-1,1):
    for i in range(5):
        y=-15+i*7.4; x=side*(10.5+(i%2)*1.8); h=13+(i%3)*4
        for z in (3.2,6.4,9.6,12.8):
            if z<h-1: cube("Facade horizontal ledge",(x-side*2.83,y,z),(.13,6.9,.10),seam,.025)
        for yy in (-3.2,3.2):
            cube("Facade vertical rib",(x-side*2.86,y+yy,h*.52),(.12,.12,h*.9),seam,.025)
        cyl("Rooftop antenna",(x,y,h+.65),.035,1.3,cyan)
# More layered city depth: elevated skybridges and distant towers.
for side in (-1,1):
    for y in (-8,8):
        cube("Skybridge",(side*8.7,y,8.4),(4.2,1.1,.32),dark,.10)
        for j in range(9):
            cube("Skybridge illuminated glass",(side*8.7-1.8+j*.45,y-.57,8.42),(.25,.025,.20),cyan,.02)
for i in range(7):
    x=-14+i*4.6
    cube("Distant skyline tower",(x,21,7+(i%3)*2),(3.8,3.0,14+(i%3)*4),dark,.10)
    for z in range(3,17,3): cube("Distant tower windows",(x,19.47,z),(2.9,.025,.75),win,.015)

# ---- FUTURE-CITY AAA ART DIRECTION PASS ----
# Distinctive megastructure silhouettes, elevated transit, holographic interfaces,
# layered facade machinery and restrained luminous character tech.
titanium=mat("Brushed titanium",(.12,.18,.24),.82,.24)
glass=mat("Smart glass",(.012,.055,.085),.72,.12,(.005,.12,.18),.55)
gold=mat("Warm warning LEDs",(.38,.16,.025),.5,.28,(1,.22,.025),2.2)
for side in (-1,1):
    # Tall stepped arcology towers beyond the street canyon.
    for j in range(3):
        x=side*(14.8+j*3.2); y=19+j*2.2; h=27+j*7
        cube("Arcology megastructure",(x,y,h/2),(4.0,5.2,h),dark,.22)
        cube("Arcology glass core",(x-side*2.04,y,h*.55),(.06,3.8,h*.68),glass,.025)
        for z in range(4,h,4):
            cube("Arcology luminous belt",(x,y-side*2.63,z),(4.1,.07,.10),cyan,.025)
        for z in range(3,h,3):
            for xx in (-1.25,0,1.25):
                cube("Arcology window",(x+xx,y-side*2.66,z),(.62,.035,1.05),win,.02)
    # Suspended transit pylons and a glowing maglev guideway.
    for y in (-13,1,15):
        cyl("Transit support",(side*12.5,y,8.2),.19,16.4,titanium)
    cube("Elevated maglev guideway",(side*12.5,1,15.5),(.42,42,.45),titanium,.12)
    cube("Maglev cyan underglow",(side*12.5,1,15.22),(.12,42,.07),cyan,.025)
    for y in range(-17,21,4):
        cube("Transit signal",(side*12.5,y,15.85),(.8,.12,.08),gold,.025)
# Large holographic billboard frames with layered emissive borders.
for side in (-1,1):
    for y,z in [(-5,7.4),(10,9.2)]:
        x=side*7.45
        cube("Holo billboard glass",(x,y,z),(.09,3.1,2.0),glass,.06)
        for dz in (-1.03,1.03):
            cube("Billboard cyan frame",(x-side*.07,y,z+dz),(.07,3.25,.055),cyan,.015)
        for dy in (-1.58,1.58):
            cube("Billboard magenta frame",(x-side*.07,y+dy,z),(.07,.055,2.1),mag,.015)
        for k in range(5):
            cube("Hologram data line",(x-side*.09,y-1.0+k*.16,z-.48),(.035,1.75-(k%2)*.35,.025),cyan,.008)
# Roadside kiosks, charging pillars, bollards and illuminated pavement strips.
for side in (-1,1):
    for y in (-14,-6,3,12):
        x=side*5.8
        cube("Autonomous city kiosk",(x,y,1.35),(.52,.55,2.7),dark,.12)
        cube("Kiosk glass display",(x-side*.27,y,1.65),(.025,.38,1.25),glass,.025)
        cube("Kiosk status light",(x-side*.29,y,2.28),(.025,.25,.035),mag,.01)
        cyl("Smart street bollard",(side*3.4,y,.48),.095,.92,titanium)
        cyl("Bollard cyan cap",(side*3.4,y,.96),.11,.08,cyan)
    cube("Road edge light strip",(side*2.8,0,.025),(.045,48,.035),cyan,.01)
# Technical detailing on Dara's coat: modular fasteners, utility harness,
# wrist beacon and luminous seam accents, without changing the white/black palette.
for side in (-1,1):
    for z in (1.18,1.34,1.50):
        uv("Coat magnetic clasp",(side*.37,-.405,z),(.035,.025,.035),titanium)
    cube("Sleeve wrist interface",(side*.30,-.53,.47),(.19,.06,.10),titanium,.025)
    cube("Wrist interface cyan display",(side*.30,-.565,.48),(.12,.012,.035),cyan,.008)
    curve_line("Coat luminous piping",[(side*.49,-.37,1.52),(side*.53,-.38,1.10),(side*.49,-.36,.72)],cyan,.008)
# A few physically scaled aerial drones in the far skyline add life and scale.
for i in range(4):
    x=-9+i*6; y=11+(i%2)*4; z=10+(i%3)*2
    uv("Distant patrol drone",(x,y,z),(.32,.13,.09),titanium)
    for side2 in (-1,1):
        cyl("Drone rotor",(x+side2*.38,y,z+.04),.16,.025,cyan)
        cube("Drone navigation light",(x+side2*.22,y-.02,z-.06),(.07,.035,.035),mag,.01)

# ---- HERO CHARACTER DETAIL PASS: refined face, hair, fabric and gear ----
# The hood remains pulled low; facial anatomy is only partly revealed in shadow.
skin_shadow=mat("Facial shadow warm",(.16,.095,.085),0,.78)
skin_light=mat("Facial highlight",(.58,.39,.32),0,.48)
lipmat=mat("Muted natural lips",(.24,.105,.10),0,.55)
eye_white=mat("Eye ivory",(.42,.39,.36),0,.32)
iris=mat("Dark hazel iris",(.12,.075,.045),.08,.24)
pupil=mat("Pupil",(.006,.008,.012),.05,.12)
# Move the hood shadow behind the facial plane so the eyes and nose read subtly.
shadow_obj=bpy.data.objects.get("Deep hood shadow")
if shadow_obj: shadow_obj.location.y=-.465
# Facial features face toward the camera (-Y), with a lowered, grieving gaze.
for side in (-1,1):
    eye=uv("Dara partially visible eye",(side*.125,-.505,2.035),(.055,.025,.031),eye_white)
    uv("Dara iris",(side*.125,-.528,2.029),(.022,.010,.022),iris)
    uv("Dara pupil",(side*.125,-.537,2.029),(.010,.006,.013),pupil)
    brow=uv("Dara lowered eyebrow",(side*.125,-.505,2.092),(.075,.018,.022),hair)
    brow.rotation_euler[1]=side*.10
    uv("Dara cheek plane",(side*.19,-.48,1.94),(.105,.045,.12),skin_light)
# Nose bridge and tip are softly shaped rather than a single sharp primitive.
nose=uv("Dara nose bridge",(0,-.505,1.99),(.055,.055,.13),skin_light)
nose.rotation_euler[0]=-.12
uv("Dara nose tip",(0,-.548,1.925),(.052,.045,.045),skin_light)
uv("Dara upper lip",(0,-.525,1.875),(.075,.018,.018),lipmat)
uv("Dara lower lip",(0,-.523,1.855),(.062,.018,.016),skin_shadow)
# Fine ear forms mostly concealed by the hood.
for side in (-1,1):
    ear=uv("Dara ear",(side*.315,-.19,1.99),(.055,.085,.115),skin)
    uv("Ear inner shadow",(side*.35,-.245,1.99),(.018,.025,.055),skin_shadow)
# Hair is layered into swept silver-white locks emerging under the hood.
for i in range(13):
    x=-.29+i*.048
    start=(x,-.36,2.28-(abs(i-6)*.012))
    end=(x*.72,-.47,2.12-(i%4)*.018)
    curve_line("Layered silver hair lock",[start,(x*.92,-.43,2.20),end],hair,.018+(i%3)*.003)
# Fine textile seams and folded fabric: narrow curves follow sleeves and coat hem.
foldmat=mat("White fabric fold shadow",(.48,.54,.60),0,.72)
for side in (-1,1):
    for j in range(4):
        z=.82+j*.13
        curve_line("Sleeve fabric fold",[(side*.49,-.20,z),(side*.57,-.29,z+.035),(side*.53,-.37,z+.055)],foldmat,.012)
    curve_line("Coat hem stitch",[(side*.48,-.20,.43),(side*.25,-.24,.39),(0,-.245,.38)],seam,.009)
# Layered hood construction: outer shell, inner lining and stitched perimeter.
hood_inner=mat("Hood inner graphite lining",(.10,.13,.17),.05,.82)
bpy.ops.mesh.primitive_torus_add(major_radius=.345,minor_radius=.035,major_segments=64,minor_segments=12,location=(0,-.515,2.035),rotation=(pi/2,0,0))
hood_edge=bpy.context.object; hood_edge.name="Tailored hood reinforced rim"; hood_edge.data.materials.append(hoodmat)
# Compact shoulder-mounted identity light, kept subtle and integrated into the coat.
for side in (-1,1):
    cube("Shoulder armor insert",(side*.40,-.405,1.49),(.16,.035,.10),titanium,.025)
    cube("Shoulder micro status light",(side*.40,-.428,1.49),(.075,.012,.018),cyan,.006)
# Micro-details on boots and knee fabric improve close-up silhouette.
for side in (-1,1):
    cube("Boot ankle reinforcement",(side*.28,.62,.20),(.32,.18,.13),rubber,.035)
    for j in range(3):
        cube("Trouser knee stitch",(side*.28-.09+j*.09,-.278,.31),(.012,.012,.10),seam,.004)
# Add physically layered street signage with readable fictional glyph-like typography.
def add_sign_text(body, loc, size, material, rot=(pi/2,0,0)):
    cu=bpy.data.curves.new("Futurist signage type","FONT"); cu.body=body; cu.size=size; cu.extrude=.002
    ob=bpy.data.objects.new("Futurist signage typography",cu); bpy.context.collection.objects.link(ob); ob.location=loc; ob.rotation_euler=rot; ob.data.materials.append(material); return ob
for side in (-1,1):
    add_sign_text("N E O  /  09",(side*7.62,-3.5,7.45),.28,hoodmat)
    add_sign_text("TRANSIT  //  04",(side*7.62,10.0,9.22),.20,cyan)


# ---- DARA: replace primitive stand-in with continuous sculpted character meshes ----
# The earlier block is retained as scene history, but its primitive character pieces
# are removed here. The replacement is built from dense quad surface meshes.
_hero_prefixes = (
    "Black trouser", "Kneeling knee", "White shoe", "Dara forward-bent coat",
    "Long white coat hem", "Fallen white sleeve", "White gloved hand", "Neck",
    "Dara bowed head", "Pulled forward white hood", "White hood crown",
    "Deep hood shadow", "Silver white hair", "Sculpted coat lapel", "Sleeve cuff",
    "Glove finger", "Coat seam", "Knee reinforced panel", "White shoe sole",
    "Shoe lace", "Hood face opening", "Coat shoulder yoke", "Shoulder utility tab",
    "Coat magnetic clasp", "Sleeve wrist interface", "Wrist interface cyan",
    "Coat luminous piping", "Dara partially visible eye", "Dara iris", "Dara pupil",
    "Dara lowered eyebrow", "Dara cheek plane", "Dara nose", "Dara upper lip",
    "Dara lower lip", "Dara ear", "Ear inner shadow", "Layered silver hair lock",
    "Sleeve fabric fold", "Coat hem stitch", "Tailored hood reinforced rim",
    "Shoulder armor insert", "Shoulder micro status light", "Boot ankle reinforcement",
    "Trouser knee stitch",
)
for _obj in list(bpy.data.objects):
    if _obj.name.startswith(_hero_prefixes):
        bpy.data.objects.remove(_obj, do_unlink=True)

def _smooth_mesh_object(name, verts, faces, material, subdiv=1):
    mesh=bpy.data.meshes.new(name+"_quad_surface")
    mesh.from_pydata(verts,[],faces); mesh.materials.append(material); mesh.update()
    ob=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(ob)
    for poly in mesh.polygons: poly.use_smooth=True
    if subdiv:
        mod=ob.modifiers.new("Sculpt surface refinement","SUBSURF")
        mod.levels=subdiv; mod.render_levels=subdiv
    return ob

def _loft_character(name, control, material, sides=40, steps=5, subdiv=1):
    # Smooth interpolated centerline with elliptical cross-sections creates a
    # continuous anatomical/cloth surface rather than stacked geometric primitives.
    samples=[]
    for i in range(len(control)-1):
        p0=control[max(0,i-1)]; p1=control[i]; p2=control[i+1]; p3=control[min(len(control)-1,i+2)]
        for j in range(steps):
            t=j/steps; t2=t*t; t3=t2*t
            vals=[]
            for k in range(5):
                vals.append(.5*((2*p1[k])+(-p0[k]+p2[k])*t+(2*p0[k]-5*p1[k]+4*p2[k]-p3[k])*t2+(-p0[k]+3*p1[k]-3*p2[k]+p3[k])*t3))
            samples.append(vals)
    samples.append(list(control[-1]))
    verts=[]; faces=[]
    for i,s in enumerate(samples):
        prev=Vector(samples[max(0,i-1)][:3]); nxt=Vector(samples[min(len(samples)-1,i+1)][:3])
        tangent=(nxt-prev).normalized()
        ref=Vector((0,1,0))
        if abs(tangent.dot(ref))>.92: ref=Vector((1,0,0))
        axis_a=tangent.cross(ref).normalized()
        axis_b=tangent.cross(axis_a).normalized()
        center=Vector(s[:3]); rx=max(.002,s[3]); ry=max(.002,s[4])
        for q in range(sides):
            ang=2*pi*q/sides
            point=center+axis_a*(rx*cos(ang))+axis_b*(ry*sin(ang))
            verts.append(tuple(point))
    for i in range(len(samples)-1):
        for q in range(sides):
            a=i*sides+q; b=i*sides+(q+1)%sides
            faces.append((a,b,b+sides,a+sides))
    faces.append(tuple(range(sides-1,-1,-1)))
    faces.append(tuple((len(samples)-1)*sides+q for q in range(sides)))
    return _smooth_mesh_object(name,verts,faces,material,subdiv)

def _sculpted_head(name, center, scale, material, forward=-1):
    # Dense deformed latitude/longitude surface: narrower jaw, broad temples,
    # rounded cranium and a gently projected facial plane.
    # Dense quad head surface with anatomically shaped jaw, cheekbones,
    # brow, eye sockets, nose bridge, philtrum and chin. This is a sculpted
    # procedural base mesh, not a purchased character asset.
    seg=128; rings=96; verts=[]; faces=[]
    cx,cy,cz=center; sx,sy,sz=scale
    for r in range(rings+1):
        phi=.001+(pi-.002)*r/rings
        z=cos(phi); radial=sin(phi)
        jaw=.78+.22*((z+1)*.5)
        for q in range(seg):
            th=2*pi*q/seg
            x=sx*radial*cos(th)*jaw
            y=sy*radial*sin(th)
            front=max(0,sin(th)*forward)
            # Facial planes are blended smoothly into the cranium.
            cheek=.040*math.exp(-(((abs(x/sx)-.48)/.22)**2+((z+.10)/.20)**2))*front
            brow=.026*math.exp(-(((abs(x/sx)-.38)/.25)**2+((z-.31)/.09)**2))*front
            socket=.018*math.exp(-(((abs(x/sx)-.39)/.22)**2+((z-.20)/.10)**2))*front
            nose=.072*math.exp(-((x/sx)/.17)**2-((z-.02)/.32)**2)*front
            tip=.045*math.exp(-((x/sx)/.20)**2-((z+.12)/.10)**2)*front
            chin=.025*math.exp(-((x/sx)/.42)**2-((z+.62)/.12)**2)*front
            philtrum=.010*math.exp(-((x/sx)/.12)**2-((z+.34)/.09)**2)*front
            y -= cheek+brow+nose+tip+chin+philtrum
            y += socket
            verts.append((cx+x,cy+y,cz+sz*z))
    for r in range(rings):
        for q in range(seg):
            a=r*seg+q; b=r*seg+(q+1)%seg
            faces.append((a,b,b+seg,a+seg))
    return _smooth_mesh_object(name,verts,faces,material,1)

# Legs: tapered continuous meshes following the exact kneeling silhouette.
for _side in (-1,1):
    _x=_side*.285
    _loft_character("Dara | continuous tailored trouser leg",[
        (_x,.18,.91,.205,.245),(_x,.04,.69,.225,.235),
        (_x,-.035,.40,.205,.205),(_x,.00,.27,.165,.17),
        (_x,.34,.225,.145,.16),(_x,.70,.18,.135,.15)],black,48,7,2)
    _loft_character("Dara | sculpted white shoe upper",[
        (_x,.53,.205,.13,.14),(_x,.68,.19,.19,.25),
        (_x,.88,.16,.205,.30),(_x,1.06,.14,.17,.22)],hoodmat,48,7,2)
    _loft_character("Dara | shoe sole profile",[
        (_x,.48,.075,.14,.16),(_x,.72,.065,.205,.27),
        (_x,.94,.065,.21,.28),(_x,1.08,.075,.16,.19)],rubber,40,6,1)

# Coat torso: a single shaped shell with a forward-bent spine and tailored waist.
torso=_loft_character("Dara | continuous sculpted coat torso",[
    (0,.19,.48,.49,.29),(0,.11,.72,.54,.32),
    (0,.00,1.02,.55,.34),(0,-.075,1.28,.58,.35),
    (0,-.10,1.48,.49,.31),(0,-.075,1.60,.36,.27)],white,64,8,2)
# Long split coat panels flow from the waist to the pavement.
for _side in (-1,1):
    _loft_character("Dara | long coat side panel",[
        (_side*.28,.12,.94,.18,.22),(_side*.38,.15,.70,.19,.20),
        (_side*.42,.16,.43,.20,.17),(_side*.39,.13,.20,.17,.13)],white,40,7,2)
# Bent sleeves are tapered, continuous meshes with broad shoulder and wrist transitions.
for _side in (-1,1):
    _loft_character("Dara | anatomical coat sleeve",[
        (_side*.43,-.015,1.48,.205,.22),(_side*.49,-.16,1.25,.19,.19),
        (_side*.46,-.34,1.02,.155,.16),(_side*.37,-.43,.78,.135,.14),
        (_side*.22,-.48,.53,.115,.12),(_side*.18,-.50,.39,.105,.105)],hoodmat,48,7,2)
    _loft_character("Dara | hand and joined fingers",[
        (_side*.18,-.50,.39,.105,.09),(_side*.18,-.55,.31,.095,.07),
        (_side*.18,-.60,.255,.075,.055)],skin_light,40,6,2)
    for _finger in range(4):
        _fx=_side*.18+(_finger-1.5)*.038
        _loft_character("Dara | individual sculpted finger",[
            (_fx,-.59,.27,.021,.024),(_fx,-.625,.235,.019,.022),
            (_fx,-.64,.205,.014,.017)],skin_light,16,5,1)

# Neck and head are modeled as smooth anatomy; the lowered head remains shaded by hood.
_loft_character("Dara | neck anatomy",[(0,-.055,1.52,.13,.14),(0,-.12,1.68,.14,.15),(0,-.16,1.79,.15,.15)],skin,40,6,2)
head=_sculpted_head("Dara | high density sculpted head",(0,-.205,1.96),(.295,.285,.365),skin)
# Face planes and nose bridge are custom loft meshes, not primitive spheres.
_loft_character("Dara | nose bridge and tip",[
    (0,-.455,2.075,.035,.032),(0,-.49,2.015,.043,.04),
    (0,-.535,1.955,.052,.047),(0,-.548,1.93,.038,.035)],skin_light,32,6,2)
for _side in (-1,1):
    _loft_character("Dara | subtle cheek contour",[
        (_side*.13,-.445,1.99,.075,.045),(_side*.19,-.445,1.94,.082,.048),
        (_side*.18,-.43,1.90,.055,.035)],skin_light,32,5,1)
    _loft_character("Dara | lowered eyelid",[
        (_side*.065,-.472,2.055,.045,.016),(_side*.12,-.475,2.05,.052,.018),
        (_side*.17,-.46,2.055,.035,.014)],skin_shadow,24,5,1)

# Hood shell: dense smooth surface with a deep face opening and layered cloth thickness.
hood_outer=mat("Dara hood | rain-shedding white technical fabric",(.88,.91,.94),0,.48)
hood_inner=mat("Dara hood | dark inner lining",(.075,.09,.12),.02,.82)
_hood=_sculpted_head("Dara | sculpted oversized hood shell",(0,-.105,2.105),(.405,.385,.43),hood_outer)
_hood.scale=(1.10,1.08,1.06)
# Hood brow projects forward, hiding most of the face while preserving the silhouette.
_loft_character("Dara | structured hood brow",[
    (0,-.285,2.20,.31,.075),(0,-.325,2.16,.35,.065),
    (0,-.345,2.105,.33,.055)],hood_outer,48,6,2)
# Separate layered locks create fine silver-white hair beneath the hood.
for _i in range(25):
    _x=-.255+_i*.021
    _z=2.275-abs(_i-12)*.003
    curve_line("Dara | individual silver-white hair strand",[
        (_x,-.22,_z),(_x*.96,-.34,_z-.045),(_x*.82,-.435,2.12-(_i%5)*.012)],hair,.008+(_i%3)*.0015)
# Tailoring details follow the new sculpted silhouette.
for _side in (-1,1):
    curve_line("Dara | coat seam",[
        (_side*.48,-.18,1.49),(_side*.54,-.24,1.14),
        (_side*.50,-.21,.77),(_side*.42,-.06,.43)],seam,.009)
    for _k in range(5):
        _z=.80+_k*.105
        curve_line("Dara | sleeve cloth compression fold",[
            (_side*.40,-.40,_z),(_side*.49,-.43,_z+.035),
            (_side*.54,-.37,_z+.055)],foldmat,.009)
# Fine textile displacement for close-up cloth and skin response.
for _m in (white,hoodmat,hood_outer,black):
    _bsdf=_m.node_tree.nodes.get("Principled BSDF")
    if _bsdf and not any(n.bl_idname=="ShaderNodeBump" for n in _m.node_tree.nodes):
        _noise=_m.node_tree.nodes.new("ShaderNodeTexNoise"); _noise.inputs["Scale"].default_value=95
        _noise.inputs["Detail"].default_value=4
        _bump=_m.node_tree.nodes.new("ShaderNodeBump"); _bump.inputs["Strength"].default_value=.12
        _bump.inputs["Distance"].default_value=.018
        _m.node_tree.links.new(_noise.outputs["Fac"],_bump.inputs["Height"])
        _m.node_tree.links.new(_bump.outputs["Normal"],_bsdf.inputs["Normal"])
print("DARA_SCULPT_MESH_PASS_COMPLETE", len([o for o in bpy.data.objects if o.name.startswith("Dara |")]), "custom character mesh parts")

# High-detail visible eye construction, subtle brow ridges and ear anatomy.
eye_white=mat("Dara eye | warm ivory",(.72,.66,.59),0,.24)
iris=mat("Dara eye | deep hazel iris",(.12,.075,.045),.05,.22)
pupil=mat("Dara eye | black pupil",(.004,.006,.009),.02,.12)
browmat=mat("Dara brow | silver ash",(.38,.42,.48),.08,.5)
for _side in (-1,1):
    _cx=_side*.112
    _loft_character("Dara | sculpted almond eye",[
        (_cx-.065,-.455,2.045,.012,.018),(_cx-.035,-.476,2.052,.027,.026),
        (_cx,-.482,2.051,.031,.028),(_cx+.035,-.476,2.052,.027,.026),
        (_cx+.065,-.455,2.045,.012,.018)],eye_white,32,5,2)
    _loft_character("Dara | iris",[
        (_cx-.022,-.487,2.048,.008,.009),(_cx,-.493,2.048,.019,.013),
        (_cx+.022,-.487,2.048,.008,.009)],iris,24,5,1)
    _loft_character("Dara | pupil",[
        (_cx-.008,-.499,2.048,.004,.005),(_cx,-.502,2.048,.009,.007),
        (_cx+.008,-.499,2.048,.004,.005)],pupil,20,4,1)
    curve_line("Dara | sculpted brow ridge",[
        (_cx-.075,-.45,2.105),(_cx-.035,-.477,2.115),
        (_cx+.02,-.478,2.112),(_cx+.07,-.45,2.098)],browmat,.012)
    curve_line("Dara | upper eyelid contour",[
        (_cx-.065,-.478,2.05),(_cx,-.493,2.075),
        (_cx+.065,-.478,2.05)],skin_shadow,.008)
    curve_line("Dara | lower eyelid contour",[
        (_cx-.06,-.476,2.04),(_cx,-.49,2.027),
        (_cx+.06,-.476,2.04)],skin_light,.006)
    _loft_character("Dara | ear outer cartilage",[
        (_side*.285,-.19,2.02,.025,.045),(_side*.315,-.20,1.98,.045,.07),
        (_side*.30,-.19,1.92,.025,.04)],skin,24,5,1)
    _loft_character("Dara | ear inner fold",[
        (_side*.31,-.235,2.00,.012,.025),(_side*.33,-.24,1.97,.018,.035),
        (_side*.31,-.23,1.94,.01,.02)],skin_shadow,20,4,1)


# ---- DARA DEFORMATION RIG: skeletal animation and facial expression controls ----
# A real armature is added; custom quad surfaces receive region-based skin weights.
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.object.armature_add(enter_editmode=True, location=(0,0,0))
_rig=bpy.context.object; _rig.name="Dara | performance armature"
_arm=_rig.data; _arm.name="Dara | humanoid skeleton"
_root=_arm.edit_bones[0]; _root.name="root"; _root.head=(0,0,0); _root.tail=(0,0,.35)
def _bone(name,head_pos,tail_pos,parent,connected=False):
    b=_arm.edit_bones.new(name); b.head=head_pos; b.tail=tail_pos
    if parent: b.parent=_arm.edit_bones.get(parent)
    b.use_connect=connected
    return b
_bone("pelvis",(0,.10,.72),(0,.08,1.02),"root")
_bone("spine",(0,.08,1.02),(0,-.04,1.34),"pelvis")
_bone("chest",(0,-.04,1.34),(0,-.10,1.57),"spine")
_bone("neck",(0,-.10,1.57),(0,-.16,1.79),"chest")
_bone("head",(0,-.16,1.79),(0,-.20,2.18),"neck")
for _side,_label in ((-1,"L"),(1,"R")):
    _bone("upper_arm."+_label,(_side*.42,-.02,1.48),(_side*.46,-.34,1.02),"chest")
    _bone("forearm."+_label,(_side*.46,-.34,1.02),(_side*.22,-.49,.53),"upper_arm."+_label)
    _bone("hand."+_label,(_side*.22,-.49,.53),(_side*.18,-.59,.27),"forearm."+_label)
    _bone("thigh."+_label,(_side*.285,.16,.92),(_side*.285,-.02,.39),"pelvis")
    _bone("shin."+_label,(_side*.285,-.02,.39),(_side*.285,.65,.18),"thigh."+_label)
    _bone("foot."+_label,(_side*.285,.65,.18),(_side*.285,1.03,.14),"shin."+_label)
bpy.ops.object.mode_set(mode='OBJECT')
_rig.show_in_front=True
_rig.data.display_type='STICK'

def _bind_dara_mesh(ob):
    if ob.type!="MESH" or not ob.name.startswith("Dara |"): return
    name=ob.name.lower()
    center_x=sum((ob.matrix_world @ v.co).x for v in ob.data.vertices)/max(1,len(ob.data.vertices))
    side="L" if center_x<0 else "R"
    groups={}
    def get_group(bn):
        if bn not in groups: groups[bn]=ob.vertex_groups.new(name=bn)
        return groups[bn]
    # Side-aware weights prevent left/right limbs from being driven by one bone.
    if "head" in name or "hood" in name or "hair" in name or "eyelid" in name or "eye" in name or "brow" in name or "ear" in name or "cheek" in name or "nose" in name:
        get_group("head")
        for v in ob.data.vertices: groups["head"].add([v.index],1.0,'REPLACE')
    elif "neck" in name:
        get_group("neck")
        for v in ob.data.vertices: groups["neck"].add([v.index],1.0,'REPLACE')
    elif "finger" in name or "hand" in name:
        get_group("hand."+side)
        for v in ob.data.vertices: groups["hand."+side].add([v.index],1.0,'REPLACE')
    elif "sleeve" in name:
        get_group("upper_arm."+side); get_group("forearm."+side)
        for v in ob.data.vertices:
            z=(ob.matrix_world @ v.co).z
            w=max(0,min(1,(z-.72)/.42))
            if w>0: groups["upper_arm."+side].add([v.index],w,'REPLACE')
            if w<1: groups["forearm."+side].add([v.index],1-w,'REPLACE')
    elif "trouser" in name:
        get_group("thigh."+side); get_group("shin."+side)
        for v in ob.data.vertices:
            z=(ob.matrix_world @ v.co).z
            w=max(0,min(1,(z-.30)/.40))
            if w>0: groups["thigh."+side].add([v.index],w,'REPLACE')
            if w<1: groups["shin."+side].add([v.index],1-w,'REPLACE')
    elif "shoe" in name:
        get_group("foot."+side)
        for v in ob.data.vertices: groups["foot."+side].add([v.index],1.0,'REPLACE')
    elif "torso" in name or "coat side panel" in name:
        get_group("pelvis"); get_group("spine"); get_group("chest")
        for v in ob.data.vertices:
            z=(ob.matrix_world @ v.co).z
            pelvis_w=max(0,min(1,(1.18-z)*2.8))
            chest_w=max(0,min(1,(z-1.05)*2.5))
            spine_w=max(.05,1-pelvis_w-chest_w)
            for bn,w in (("pelvis",pelvis_w),("spine",spine_w),("chest",chest_w)):
                if w>.001: groups[bn].add([v.index],w,'REPLACE')
    else:
        get_group("spine")
        for v in ob.data.vertices: groups["spine"].add([v.index],1.0,'REPLACE')
    mod=ob.modifiers.new("Dara skeletal deformation","ARMATURE"); mod.object=_rig
    mod.use_vertex_groups=True

for _ob in list(bpy.context.scene.objects):
    if _ob.name.startswith("Dara |"):
        _bind_dara_mesh(_ob)

# Facial expression shape keys on the dense head surface: restrained grief,
# a subtle lower-lip drop and brow tension, keyed as a cinematic performance.
if head.type=="MESH":
    head.shape_key_add(name="Basis")
    _mouth=head.shape_key_add(name="Grief_Mouth")
    _brow=head.shape_key_add(name="Inner_Brow_Tension")
    for _v in head.data.vertices:
        _co=_v.co
        # Mesh vertices are authored in scene space; expression is localized to face.
        if _co.z < 1.91 and _co.z > 1.82 and _co.y < -.37:
            _mouth.data[_v.index].co.y -= .018
            _mouth.data[_v.index].co.z -= .012
        if _co.z > 2.06 and _co.z < 2.15 and _co.y < -.36 and abs(_co.x)<.12:
            _brow.data[_v.index].co.z += .012


world=bpy.context.scene.world or bpy.data.worlds.new("Night atmosphere"); bpy.context.scene.world=world; world.use_nodes=True; world.node_tree.nodes["Background"].inputs[0].default_value=(.008,.014,.03,1); world.node_tree.nodes["Background"].inputs[1].default_value=.28
def area(n,loc,power,color,size,target):
 bpy.ops.object.light_add(type='AREA',location=loc); l=bpy.context.object; l.name=n; l.data.energy=power; l.data.color=color; l.data.shape='DISK'; l.data.size=size; l.rotation_euler=(Vector(target)-l.location).to_track_quat('-Z','Y').to_euler()
area("Cold cyan rim",(-4,-1,7),1800,(.12,.48,1),7,(0,0,1.5)); area("Magenta bounce",(5,3,5),1200,(1,.04,.22),6,(0,0,1.5)); area("Overhead rain light",(0,-4,9),1500,(.55,.68,1),8,(0,0,0))
bpy.ops.object.camera_add(location=(4.8,-10.5,3.2)); cam=bpy.context.object; cam.name="Cinematic camera"
def aim(f,loc,target):
 cam.location=loc; cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler(); cam.keyframe_insert(data_path="location",frame=f); cam.keyframe_insert(data_path="rotation_euler",frame=f)
aim(1,(5.1,-10.4,2.75),(0,0.15,1.48)); aim(120,(2.5,-7.2,2.45),(0,0.15,1.85)); cam.data.lens=38; bpy.context.scene.camera=cam
scene=bpy.context.scene
# Workbench is deliberately used for reliable headless rendering on GitHub runners.
# It keeps the designed material palette and avoids the headless EEVEE GPU crash.
# Switch to Blender's physically based Eevee renderer now that EGL libraries
# are installed on the runner. This enables node materials, real scene lighting,
# shadows, reflections and volumetric atmosphere (unlike Workbench).
if bpy.app.version >= (4, 2, 0):
    scene.render.engine = "BLENDER_EEVEE_NEXT"
else:
    scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x=int(os.environ.get("RES_X","960")); scene.render.resolution_y=int(os.environ.get("RES_Y","540")); scene.render.resolution_percentage=100; scene.render.fps=24; scene.frame_start=int(os.environ.get("FRAME_START","1")); scene.frame_end=int(os.environ.get("FRAME_END","120")); scene.view_settings.view_transform='AgX'

# Physically softer skin response with fine pore-scale surface breakup.
_bsdf_skin=skin.node_tree.nodes.get("Principled BSDF")
if _bsdf_skin:
    if "Subsurface Weight" in _bsdf_skin.inputs:
        _bsdf_skin.inputs["Subsurface Weight"].default_value=.12
    elif "Subsurface" in _bsdf_skin.inputs:
        _bsdf_skin.inputs["Subsurface"].default_value=.12
    if "Subsurface Radius" in _bsdf_skin.inputs:
        _bsdf_skin.inputs["Subsurface Radius"].default_value=(1.0,.42,.22)
    _skin_noise=skin.node_tree.nodes.new("ShaderNodeTexNoise")
    _skin_noise.inputs["Scale"].default_value=235
    _skin_noise.inputs["Detail"].default_value=4.5
    _skin_bump=skin.node_tree.nodes.new("ShaderNodeBump")
    _skin_bump.inputs["Strength"].default_value=.045
    _skin_bump.inputs["Distance"].default_value=.004
    skin.node_tree.links.new(_skin_noise.outputs["Fac"],_skin_bump.inputs["Height"])
    skin.node_tree.links.new(_skin_bump.outputs["Normal"],_bsdf_skin.inputs["Normal"])

# ---- High-fidelity Eevee cinematic quality profile ----
# Keep quality scalable: CI preview uses 1280x720; final renders can override via env.
for _mat in (asphalt, white, hoodmat, black, dark):
    _bsdf=_mat.node_tree.nodes.get("Principled BSDF")
    if _bsdf:
        _noise=_mat.node_tree.nodes.new("ShaderNodeTexNoise")
        _noise.inputs["Scale"].default_value=145 if _mat==asphalt else 48
        _noise.inputs["Detail"].default_value=3.0
        _bump=_mat.node_tree.nodes.new("ShaderNodeBump")
        _bump.inputs["Strength"].default_value=.16 if _mat==asphalt else .07
        _bump.inputs["Distance"].default_value=.025 if _mat==asphalt else .012
        _mat.node_tree.links.new(_noise.outputs["Fac"],_bump.inputs["Height"])
        _mat.node_tree.links.new(_bump.outputs["Normal"],_bsdf.inputs["Normal"])
# Filmic-quality camera and render controls.
scene.render.resolution_percentage=100
# Cinematic realism pass: tighter portrait framing, richer filmic contrast,
# finer textile response and less exaggerated skin micro-bump.
cam.data.lens = 48
try:
    scene.view_settings.look = 'AgX - Medium High Contrast'
except Exception:
    pass
scene.render.image_settings.color_mode='RGB'
scene.render.image_settings.file_format='PNG'
scene.render.film_transparent=False
scene.render.use_motion_blur=True
scene.render.motion_blur_shutter=.35
scene.render.image_settings.color_depth='8'
scene.render.resolution_percentage=100
if hasattr(scene.render, "tile_x"): scene.render.tile_x=256
if hasattr(scene.render, "tile_y"): scene.render.tile_y=256
scene.render.use_persistent_data=True
# Enable supported Eevee quality switches without breaking older Blender builds.
if hasattr(scene, "eevee"):
    ev=scene.eevee
    if hasattr(ev,"taa_render_samples"): ev.taa_render_samples=int(os.environ.get("EEVEE_SAMPLES","128"))
    if hasattr(ev,"taa_samples"): ev.taa_samples=32
    if hasattr(ev,"use_gtao"): ev.use_gtao=True
    if hasattr(ev,"gtao_distance"): ev.gtao_distance=3
    if hasattr(ev,"gtao_factor"): ev.gtao_factor=1.35
    if hasattr(ev,"use_raytracing"): ev.use_raytracing=True
# Add subtle depth-of-field to focus the grief-stricken protagonist.
cam.data.dof.use_dof=True
cam.data.dof.focus_object=head
cam.data.dof.aperture_fstop=5.6

# ---- Cinematic character performance: breathing, grief, hand tremor, face ----
_pose=_rig.pose.bones
def _pose_key(bone,frame,rotation):
    pb=_pose[bone]; pb.rotation_mode='XYZ'; pb.rotation_euler=rotation
    pb.keyframe_insert(data_path="rotation_euler",frame=frame,group="Dara performance")
for _frame,_breath in ((1,0),(30,.012),(60,0),(90,.014),(120,0)):
    _pose_key("spine",_frame,(-.008-_breath,0,0))
    _pose_key("chest",_frame,(-.012-_breath*1.4,0,0))
for _frame,_tilt in ((1,0),(38,.025),(78,-.012),(120,0)):
    _pose_key("head",_frame,(-.012,_tilt,-.018+_tilt*.3))
for _label in ("L","R"):
    for _frame,_tremor in ((1,0),(32,.012),(64,-.008),(96,.006),(120,0)):
        _pose_key("forearm."+_label,_frame,(0,_tremor,0))
# Animate the facial grief shape keys with restrained emotional intensity.
if head.data.shape_keys:
    _grief=head.data.shape_keys.key_blocks.get("Grief_Mouth")
    _brow=head.data.shape_keys.key_blocks.get("Inner_Brow_Tension")
    for _frame,_value in ((1,.15),(42,.75),(82,.45),(120,.25)):
        if _grief:
            _grief.value=_value; _grief.keyframe_insert(data_path="value",frame=_frame)
        if _brow:
            _brow.value=_value*.7; _brow.keyframe_insert(data_path="value",frame=_frame)
# Falling rain streaks move continuously through the shot.
for _obj in [o for o in scene.objects if o.name.startswith("Rain streak")]:
    _start = _obj.location.copy()
    _obj.keyframe_insert(data_path="location", frame=1)
    _obj.location.z = _start.z - 5.0
    _obj.keyframe_insert(data_path="location", frame=120)
# A faint, irregular neon pulse gives the street a living city atmosphere.
for _obj in [o for o in scene.objects if "Holo sign" in o.name]:
    _obj.scale.z *= .985
    _obj.keyframe_insert(data_path="scale", frame=1)
    _obj.scale.z *= 1.03
    _obj.keyframe_insert(data_path="scale", frame=60)
    _obj.scale.z /= 1.03
    _obj.keyframe_insert(data_path="scale", frame=120)
# Smooth interpolation prevents mechanical stops between key poses.
for _obj in scene.objects:
    if _obj.animation_data and _obj.animation_data.action:
        for _fc in _obj.animation_data.action.fcurves:
            for _kp in _fc.keyframe_points:
                _kp.interpolation = 'BEZIER'


# ---- CI performance pass: merge static city meshes by material ----
# The scene contains hundreds of repeated facade/window/road props. Keeping each
# as a separate Blender object causes heavy Eevee dependency-graph synchronization.
# Convert static city props (including their bevel modifiers) to mesh once, then
# join each material family. Animated rain, signs, protagonist, camera and lights
# stay separate so their motion and focus remain intact.
_city_prefixes = (
    "Rain soaked street", "Megacity tower", "Tower cyan light", "Window",
    "Holo sign", "Lane dash", "Puddle reflection", "Street lamp",
    "Street lamp head", "Raised curb", "Street drain", "Drain slot",
    "Facade horizontal ledge", "Facade vertical rib", "Rooftop antenna",
    "Skybridge", "Skybridge illuminated glass", "Distant skyline tower",
    "Distant tower windows", "Arcology", "Transit support",
    "Elevated maglev guideway", "Maglev cyan underglow", "Transit signal",
    "Holo billboard", "Billboard", "Hologram data line",
    "Autonomous city kiosk", "Kiosk", "Smart street bollard",
    "Bollard", "Road edge light strip", "Distant patrol drone",
    "Drone rotor", "Drone navigation light",
)
_city_objects = [
    o for o in scene.objects
    if o.type == "MESH"
    and o.name.startswith(_city_prefixes)
    and not (o.animation_data and o.animation_data.action)
    and len(o.data.materials) > 0
]
# Apply bevels before joining so every facade prop retains its designed edges.
if _city_objects:
    bpy.ops.object.select_all(action='DESELECT')
    for _o in _city_objects:
        _o.select_set(True)
    bpy.context.view_layer.objects.active = _city_objects[0]
    bpy.ops.object.convert(target='MESH')
    _buckets = {}
    for _o in list(bpy.context.selected_objects):
        _mat = _o.data.materials[0] if _o.data.materials else None
        if _mat is not None:
            _buckets.setdefault(_mat.name, []).append(_o)
    for _mat_name, _group in _buckets.items():
        if len(_group) < 2:
            continue
        bpy.ops.object.select_all(action='DESELECT')
        for _o in _group:
            if _o.name in bpy.data.objects:
                _o.select_set(True)
        _active = next((o for o in _group if o.name in bpy.data.objects), None)
        if _active is not None:
            bpy.context.view_layer.objects.active = _active
            bpy.ops.object.join()
            bpy.context.object.name = "CITY_BATCH_" + _mat_name.replace(" ", "_")
    bpy.ops.object.select_all(action='DESELECT')
print("CITY_BATCHING_COMPLETE", len(_city_objects), "source city meshes", len(_buckets) if _city_objects else 0, "material batches")

scene.use_nodes=True; nodes=scene.node_tree.nodes; links=scene.node_tree.links; nodes.clear(); rl=nodes.new("CompositorNodeRLayers"); glow=nodes.new("CompositorNodeGlare"); glow.glare_type='FOG_GLOW'; glow.threshold=1.4; glow.quality='MEDIUM'; comp=nodes.new("CompositorNodeComposite"); links.new(rl.outputs["Image"],glow.inputs["Image"]); links.new(glow.outputs["Image"],comp.inputs["Image"])
scene.render.image_settings.file_format='PNG'; scene.render.filepath=os.environ.get("FRAME_DIR","/tmp/zm_frames/")+"frame_"; scene.frame_set(1); os.makedirs(os.path.dirname(scene.render.filepath),exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.environ.get("BLEND_OUT","/tmp/zero_mercy_last_hope.blend")); bpy.ops.render.render(animation=True)
