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
 bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=l); o=bpy.context.object; o.name=n; o.scale=s; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.data.materials.append(m); bpy.ops.object.shade_smooth(); return o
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
# Dara: white hood/coat, black pants, white shoes, silver-white hair
uv("Dara torso",(0,.1,1.55),(.58,.34,.83),white); cube("Coat lower panel",(0,.12,.98),(1.05,.42,.72),white,.18)
for x in (-.27,.27): cube("Black trousers",(x,.08,.48),(.39,.42,.9),black,.12); cube("White shoes",(x,-.16,.12),(.46,.72,.22),hoodmat,.09)
for x in (-.69,.69):
 cyl("White sleeves",(x,.02,1.55),.19,.92,white,rot=(0,pi/2,0)); uv("Gloved hand",(x*1.32,-.02,1.15),(.17,.16,.2),hoodmat)
cyl("Neck",(0,.05,2.35),.18,.3,skin); uv("Face mostly hidden",(0,-.11,2.68),(.34,.29,.43),skin)
bpy.ops.mesh.primitive_torus_add(major_radius=.39,minor_radius=.13,major_segments=48,minor_segments=12,location=(0,-.18,2.76),rotation=(pi/2,0,0)); bpy.context.object.name="Pulled up white hood"; bpy.context.object.data.materials.append(hoodmat)
uv("Hood crown",(0,.08,2.98),(.48,.43,.38),hoodmat)
for j in range(7):
 x=-.23+j*.075; s=uv("Silver white hair strand",(x,-.405,2.88-(j%3)*.035),(.045,.035,.22),hair); s.rotation_euler[1]=(j-3)*.09
cube("Deep hood shadow",(0,-.408,2.7),(.42,.035,.24),black,.06)
for x in (-.105,.105): uv("Eyes",(x,-.432,2.72),(.035,.018,.018),hoodmat)
for x in (-4.8,4.8): cyl("Street lamp pole",(x,4,4),.055,8,dark); cube("Street lamp head",(x,4,7.9),(.3,.7,.12),cyan,.04)
rain=mat("Rain streaks",(.3,.48,.62),0,.2,(.15,.35,.5),.8)
for i in range(110):
 x=((i*7919)%3000)/100-15; y=((i*3571)%4400)/100-22; z=((i*1877)%900)/100+1; cyl("Rain streak",(x,y,z),.008,.32,rain,rot=(.15,.12,0))
world=bpy.context.scene.world or bpy.data.worlds.new("Night atmosphere"); bpy.context.scene.world=world; world.use_nodes=True; world.node_tree.nodes["Background"].inputs[0].default_value=(.008,.014,.03,1); world.node_tree.nodes["Background"].inputs[1].default_value=.28
def area(n,loc,power,color,size,target):
 bpy.ops.object.light_add(type='AREA',location=loc); l=bpy.context.object; l.name=n; l.data.energy=power; l.data.color=color; l.data.shape='DISK'; l.data.size=size; l.rotation_euler=(Vector(target)-l.location).to_track_quat('-Z','Y').to_euler()
area("Cold cyan rim",(-4,-1,7),1800,(.12,.48,1),7,(0,0,1.5)); area("Magenta bounce",(5,3,5),1200,(1,.04,.22),6,(0,0,1.5)); area("Overhead rain light",(0,-4,9),1500,(.55,.68,1),8,(0,0,0))
bpy.ops.object.camera_add(location=(4.8,-10.5,3.2)); cam=bpy.context.object; cam.name="Cinematic camera"
def aim(f,loc,target):
 cam.location=loc; cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler(); cam.keyframe_insert(data_path="location",frame=f); cam.keyframe_insert(data_path="rotation_euler",frame=f)
aim(1,(5.8,-11.8,3.1),(0,0,1.55)); aim(120,(2.9,-7.5,2.75),(0,0,2.0)); cam.data.lens=42; bpy.context.scene.camera=cam
scene=bpy.context.scene
# Workbench is deliberately used for reliable headless rendering on GitHub runners.
# It keeps the designed material palette and avoids the headless EEVEE GPU crash.
scene.render.engine="BLENDER_WORKBENCH"
scene.display.shading.light="STUDIO"
scene.display.shading.studio_light="paint.sl"
scene.display.shading.color_type="MATERIAL"
scene.display.shading.show_shadows=True
scene.display.shading.show_cavity=True
scene.display.shading.cavity_type="BOTH"
scene.display.shading.curvature_ridge_factor=1.2
scene.display.shading.curvature_valley_factor=1.0
scene.display.shading.show_specular_highlight=True
scene.render.resolution_x=int(os.environ.get("RES_X","960")); scene.render.resolution_y=int(os.environ.get("RES_Y","540")); scene.render.resolution_percentage=100; scene.render.fps=24; scene.frame_start=1; scene.frame_end=int(os.environ.get("FRAME_END","120")); scene.view_settings.view_transform='AgX'
scene.use_nodes=True; nodes=scene.node_tree.nodes; links=scene.node_tree.links; nodes.clear(); rl=nodes.new("CompositorNodeRLayers"); glow=nodes.new("CompositorNodeGlare"); glow.glare_type='FOG_GLOW'; glow.threshold=1.4; glow.quality='MEDIUM'; comp=nodes.new("CompositorNodeComposite"); links.new(rl.outputs["Image"],glow.inputs["Image"]); links.new(glow.outputs["Image"],comp.inputs["Image"])
scene.render.image_settings.file_format='PNG'; scene.render.filepath=os.environ.get("FRAME_DIR","/tmp/zm_frames/")+"frame_"; scene.frame_set(1); os.makedirs(os.path.dirname(scene.render.filepath),exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.environ.get("BLEND_OUT","/tmp/zero_mercy_last_hope.blend")); bpy.ops.render.render(animation=True)
