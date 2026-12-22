"""CC0 rigged deer (OpenGameArt) -> game GLB.  blender -b --disable-autoexec deer1.blend --python build_deer.py -- <out.glb>"""
import bpy, sys
out = sys.argv[-1]; keep = {'Body', 'Eyes', 'Head', 'Horns', 'Armature'}
for o in list(bpy.data.objects):
    if o.name not in keep: bpy.data.objects.remove(o)
def mat(n, col, nrm, c=None):
    m = bpy.data.materials.new(n); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .85
    if c: b.inputs['Base Color'].default_value = c; b.inputs['Roughness'].default_value = .1; return m
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images[col]; nt.links.new(t.outputs[0], b.inputs['Base Color'])
    if nrm: q = nt.nodes.new('ShaderNodeTexImage'); q.image = bpy.data.images[nrm]; q.image.colorspace_settings.name = 'Non-Color'; k = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(q.outputs[0], k.inputs[1]); nt.links.new(k.outputs[0], b.inputs['Normal'])
    return m
M = dict(Body=mat('body', 'body', 'deer-body-normal.png'), Head=mat('head', 'head', 'deer-head-normal.png'), Horns=mat('horns', 'deer-antlers.png', 'deer-antlers-normal.png'), Eyes=mat('eyes', '', '', (.01, .008, .005, 1)))
for n, m in M.items():
    o = bpy.data.objects[n]; o.data.materials.clear(); o.data.materials.append(m); o.hide_viewport = o.hide_render = False; o.data.polygons.foreach_set('use_smooth', [True] * len(o.data.polygons)); print('##', n, 'uv', len(o.data.uv_layers), 'loc', o.matrix_world.translation, 'parent', o.parent)
ren = {'Idle.000': 'idle', 'Eat.001': 'eat', 'LookAround.000': 'look', 'Run': 'run'}
for a in list(bpy.data.actions):
    if a.name in ren: a.name = ren[a.name]
    else: bpy.data.actions.remove(a)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animation_mode='ACTIONS', export_image_format='JPEG', export_yup=True); print('## ok')
