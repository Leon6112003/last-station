# Converts the "Astronaut" .blend (Teh_Bucket, CC0, OpenGameArt) into assets/characters/astronaut.glb.
# The .blend has no material (its texture was painted on directly), so one is added with the packed image.
# Run (Blender 5.x), with scripts in the file disabled:
#   blender -b --disable-autoexec astronaut.blend --python tools/blend_to_glb.py -- /path/to/astronaut.glb
import bpy, sys
out = sys.argv[sys.argv.index("--") + 1]
mesh = bpy.data.objects["afronaut"]

# The backpack is a separate piece behind the body (Blender -Y is the back). It is big enough to
# block the third-person view, so it is shrunk toward the middle of where it meets the back.
BACKPACK_SCALE = (0.68, 0.75, 0.62)   # width, depth, height
BACKPACK_DROP = 0.16                  # metres it is moved down, so the helmet shows above it from behind
import bmesh
from mathutils import Vector
bm = bmesh.new()
bm.from_mesh(mesh.data)
seen = set()
for start in bm.verts:
    if start in seen:
        continue
    island, stack = [], [start]
    seen.add(start)
    while stack:
        vert = stack.pop()
        island.append(vert)
        for edge in vert.link_edges:
            other = edge.other_vert(vert)
            if other not in seen:
                seen.add(other)
                stack.append(other)
    world = mesh.matrix_world
    points = [world @ v.co for v in island]
    if max(p.y for p in points) < -0.15:   # entirely behind the body: the backpack
        front_y = max(p.y for p in points)
        mid_z = (min(p.z for p in points) + max(p.z for p in points)) * 0.5
        anchor = Vector((0.0, front_y, mid_z + 0.08))
        to_local = world.inverted()
        for vert, point in zip(island, points):
            offset = point - anchor
            moved = anchor + Vector((offset.x * BACKPACK_SCALE[0], offset.y * BACKPACK_SCALE[1], offset.z * BACKPACK_SCALE[2] - BACKPACK_DROP))
            vert.co = to_local @ moved
        print("BACKPACK shrunk:", len(island), "vertices")
bm.to_mesh(mesh.data)
bm.free()
img = bpy.data.images["astronaut"]
mat = bpy.data.materials.new("AstronautSuit")
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes.get("Principled BSDF")
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = img
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.6
mesh.data.materials.append(mat)
print("UV layers", [u.name for u in mesh.data.uv_layers])
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_apply=False, use_selection=False, export_cameras=False, export_lights=False)
print("EXPORTED", out)
