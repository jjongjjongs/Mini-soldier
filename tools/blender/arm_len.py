# Lengthen the arms of a T-pose Tripo body IN THE MODEL (run inside the opened Blender session, look at the viewport after).
# globals: D (extra length per arm, model units), X0 (shoulder side where the stretch starts), X1 (cuff: rigid beyond),
#          PTS [(x, share of D), ...] optional piecewise stretch between X0 and X1
#          ZLO / ZHI (arm band), THICK (extra sleeve thickness at the elbow, 0 = none)
import bpy, bmesh
o = [o for o in bpy.data.objects if o.type == "MESH"][0]
bpy.context.view_layer.objects.active = o
if bpy.context.mode != "OBJECT": bpy.ops.object.mode_set(mode="OBJECT")
me = o.data
if "arm_orig_x" not in me.attributes:                       # keep the scan's own shape so the edit can be redone
    a = me.attributes.new("arm_orig_x", "FLOAT_VECTOR", "POINT")
    for i, v in enumerate(me.vertices): a.data[i].vector = v.co
src = me.attributes["arm_orig_x"].data
THICK = globals().get("THICK", 0.0); PTS = globals().get("PTS")
n = 0; band = []
for i, v in enumerate(me.vertices):
    p = src[i].vector.copy(); ax = abs(p.x)
    if ax > X0 and (ZLO if ax < X1 else ZLO - 0.06) < p.z < ZHI:      # past the cuff the whole hand moves (fingers hang lower)
        t = min(1.0, (ax - X0) / (X1 - X0)); n += 1
        if PTS:                                             # piecewise: detailed parts (pauldron, leaves) ride along, plain sleeve / forearm stretches
            t = 1.0
            for (xa, ta), (xb, tb) in zip(PTS, PTS[1:]):
                if ax < xb: t = ta + (tb - ta) * max(0.0, ax - xa) / (xb - xa); break
        s = 1.0 if p.x > 0 else -1.0
        if THICK and ax < X1:                               # a longer sleeve gets a little thicker so it is not a noodle
            k = 1.0 + THICK * (t * (1 - t) * 4)
            p.y = AY + (p.y - AY) * k; p.z = AZ + (p.z - AZ) * k
        p.x = s * (ax + D * t)
    v.co = p
me.update()
xs = [abs(v.co.x) for v in me.vertices]
print("moved %d verts, D %.4f, xmax %.4f" % (n, D, max(xs)))
