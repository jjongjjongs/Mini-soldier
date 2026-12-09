# A Tripo model that already has Tripo's own rig (+ its "fire" pose) -> the game's body format.
# Run in the opened Blender session after importing the GLB (look at the viewport before exporting).
# globals: OUT (glb path), MESH_NAME
import bpy, math
from mathutils import Matrix, Vector
arm = bpy.data.objects["Armature"]
mesh = next(o for o in bpy.data.objects if o.type == "MESH" and o.name != "Icosphere")
ico = bpy.data.objects.get("Icosphere")
if ico: bpy.data.objects.remove(ico, do_unlink=True)
MAP = {"BoneRoot": "Root", "Hip": "Hips", "Waist": "Abdomen", "Spine01": "Torso", "Spine02": "Chest", "NeckTwist01": "Neck", "Head": "Head"}
for s in ("L", "R"):
    MAP.update({s + "_Clavicle": "Shoulder." + s, s + "_Upperarm": "UpperArm." + s, s + "_Forearm": "LowerArm." + s, s + "_Hand": "Hand." + s,
                s + "_Thigh": "UpperLeg." + s, s + "_Calf": "LowerLeg." + s, s + "_Foot": "Foot." + s, s + "_ToeBase": "Toe." + s,
                s + "_Thumb1": "Thumb1." + s, s + "_Thumb2": "Thumb2." + s, s + "_Thumb3": "Thumb3." + s})
    for a, b in (("Index", "Index"), ("Mid", "Middle"), ("Ring", "Ring"), ("Pinky", "Pinky")):
        for i in (1, 2, 3): MAP["%s_%s%d" % (s, a, i)] = "%s%d.%s" % (b, i + 1, s)
arm.data.pose_position = "POSE"
for b in arm.data.bones:
    if b.name in MAP: b.name = MAP[b.name]
mesh.name = MESH_NAME; mesh.data.name = MESH_NAME
# game size: 2.1 tall, feet on the ground (scale at the armature so the skin follows)
arm.scale = Vector((2.1, 2.1, 2.1))
for a in bpy.data.actions: a.name = "fire"
bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); mesh.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_animations=True, export_yup=True, export_apply=False)
print("exported", OUT, len(arm.data.bones))
