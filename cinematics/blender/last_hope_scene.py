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
    if hasattr(ev,"taa_render_samples"): ev.taa_render_samples=int(os.environ.get("EEVEE_SAMPLES","64"))
    if hasattr(ev,"taa_samples"): ev.taa_samples=32
    if hasattr(ev,"use_gtao"): ev.use_gtao=True
    if hasattr(ev,"gtao_distance"): ev.gtao_distance=3
    if hasattr(ev,"gtao_factor"): ev.gtao_factor=1.35
    if hasattr(ev,"use_raytracing"): ev.use_raytracing=True
# Add subtle depth-of-field to focus the grief-stricken protagonist.
cam.data.dof.use_dof=True
cam.data.dof.focus_object=head
cam.data.dof.aperture_fstop=5.6

# ---- Character performance and environmental animation pass ----
# Subtle grief movement: a restrained bowed-head tremor and shallow breathing.
for _obj, _rot in ((head, (-.30, 0, -.025)), (torso, (-.20, 0, .008))):
    _obj.rotation_euler = _rot
    _obj.keyframe_insert(data_path="rotation_euler", frame=1)
    _obj.rotation_euler[2] += .018
    _obj.keyframe_insert(data_path="rotation_euler", frame=42)
    _obj.rotation_euler[2] -= .012
    _obj.keyframe_insert(data_path="rotation_euler", frame=86)
    _obj.rotation_euler[2] = _rot[2]
    _obj.keyframe_insert(data_path="rotation_euler", frame=120)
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
