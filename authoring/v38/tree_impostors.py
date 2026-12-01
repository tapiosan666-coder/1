"""Bake three orthographic tree portraits from the actual CC0 mesh for distant canopies."""
from pathlib import Path
import bpy,math
from mathutils import Vector
p=Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(p/'assets/v38/models/tree_small_02.glb'))
s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=10;s.cycles.use_denoising=False
s.world=bpy.data.worlds.new('Overcast daylight');s.world.use_nodes=True
s.world.node_tree.nodes['Background'].inputs[0].default_value=(.82,.86,1.,1.);s.world.node_tree.nodes['Background'].inputs[1].default_value=.85
s.render.film_transparent=True;s.render.resolution_x=400;s.render.resolution_y=420;s.render.resolution_percentage=100
s.view_settings.view_transform='AgX';s.view_settings.look='AgX - Medium High Contrast'
bpy.ops.object.light_add(type='SUN',location=(0,0,4));sun=bpy.context.object;sun.data.energy=2.3;sun.rotation_euler=(.65,-.45,-.5);sun.data.angle=math.radians(10)
bpy.ops.object.camera_add();camera=bpy.context.object;s.camera=camera;camera.data.type='ORTHO';camera.data.ortho_scale=1.12;camera.data.clip_start=.01
for i in range(3):
 a=i*2.16+.42;camera.location=(3*math.cos(a),3*math.sin(a),.56)
 camera.rotation_euler=(Vector((0,0,.50))-camera.location).to_track_quat('-Z','Y').to_euler()
 s.render.filepath=str(p/'assets/v38/surfaces'/('canopy-%d.png'%i));bpy.ops.render.render(write_still=True)
