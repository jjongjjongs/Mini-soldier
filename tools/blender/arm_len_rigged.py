# Lengthen the arms of a Tripo-RIGGED model in the model itself (opened Blender session, after importing the GLB):
# the upper arm + forearm bones get longer along their own axis (sleeve / forearm stretch with their twist bones),
# the hand keeps its size; the result is applied to the mesh and becomes the new rest pose.   globals: K
import bpy
arm = bpy.data.objects["Armature"]
mesh = next(o for o in bpy.data.objects if o.type == "MESH" and o.name != "Icosphere")
act = arm.animation_data.action if arm.animation_data else None
if arm.animation_data: arm.animation_data.action = None
arm.data.pose_position = "POSE"
for pb in arm.pose.bones:
    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)
for s in ("L", "R"):
    arm.data.bones[s + "_Hand"].inherit_scale = "NONE"
    arm.pose.bones[s + "_Upperarm"].scale = (1, K, 1)
bpy.context.view_layer.update()
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = mesh; mesh.select_set(True)
if bpy.context.mode != "OBJECT": bpy.ops.object.mode_set(mode="OBJECT")
mod = next(m for m in mesh.modifiers if m.type == "ARMATURE")
bpy.ops.object.modifier_apply(modifier=mod.name)
m2 = mesh.modifiers.new("Armature", "ARMATURE"); m2.object = arm
mesh.select_set(False); bpy.context.view_layer.objects.active = arm; arm.select_set(True)
bpy.ops.object.mode_set(mode="POSE"); bpy.ops.pose.armature_apply(selected=False); bpy.ops.object.mode_set(mode="OBJECT")
for s in ("L", "R"): arm.data.bones[s + "_Hand"].inherit_scale = "FULL"
if act:                                     # the fire pose keeps working: drop its scale / arm-bone location keys (rest changed)
    for fc in list(act.fcurves):
        if fc.data_path.endswith("scale") or (fc.data_path.endswith("location") and ("arm" in fc.data_path or "Hand" in fc.data_path or "Elbow" in fc.data_path)): act.fcurves.remove(fc)
    arm.animation_data.action = act
xs = [abs((mesh.matrix_world @ v.co).x) for v in mesh.data.vertices]
print("arms x%.2f, half span now %.3f" % (K, max(xs)))
