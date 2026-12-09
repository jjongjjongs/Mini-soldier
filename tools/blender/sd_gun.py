# blender -b --python sd_gun.py -- SRC.glb OUT.glb SCALE "x0:d0,x1:d1,..." [flat=x0:x1:z]
# Re-proportion a (Tripo-textured) gun for the short-armed chibi bodies: the gun is straightened (muzzle +X,
# butt at x = 0), scaled, and its length is re-mapped piecewise (source x in metres from the butt -> final x in
# metres), so the stock / grip / foregrip land where the measured arms can reach (tools/hold_solve.py).
# UVs are untouched, so the painted texture stays. Prints the profile and the anchors for Soldier.WEAPONS.
import bpy, sys, math
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT, K = a[0], a[1], float(a[2])
CP = [tuple(float(v) for v in p.split(":")) for p in a[3].split(",")]
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=SRC)
ms = [o for o in bpy.data.objects if o.type == "MESH"]
for o in bpy.context.selected_objects: o.select_set(False)
for o in ms: o.select_set(True)
bpy.context.view_layer.objects.active = ms[0]
if len(ms) > 1: bpy.ops.object.join()
g = bpy.context.active_object
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = g.data
co = np.array([v.co[:] for v in me.vertices])
# straighten: the generated gun lies a little askew on its sheet (yaw about Z)
n = 30; lo, hi = co[:, 0].min(), co[:, 0].max(); xs = []; ys = []
for i in range(n):
    s = co[(co[:, 0] >= lo + (hi - lo) * i / n) & (co[:, 0] < lo + (hi - lo) * (i + 1) / n)]
    if len(s): xs.append(s[:, 0].mean()); ys.append((s[:, 1].min() + s[:, 1].max()) / 2)
yaw = math.atan(np.polyfit(xs, ys, 1)[0])
c, s = math.cos(-yaw), math.sin(-yaw)
co = np.stack([co[:, 0] * c - co[:, 1] * s, co[:, 0] * s + co[:, 1] * c, co[:, 2]], 1)
co[:, 0] -= co[:, 0].min(); co[:, 1] -= (co[:, 1].min() + co[:, 1].max()) / 2
print("SRC len %.3f width %.3f height %.3f yaw %.1f deg" % (co[:, 0].max(), co[:, 1].max() - co[:, 1].min(), co[:, 2].max() - co[:, 2].min(), math.degrees(yaw)))
if "--profile" in a:
    L = co[:, 0].max()
    for i in range(60):
        sl = co[(co[:, 0] >= L * i / 60) & (co[:, 0] < L * (i + 1) / 60)]
        if len(sl): print("PROF x %.4f  z[%.4f %.4f]  y[%.4f %.4f]" % (L * (i + 0.5) / 60, sl[:, 2].min(), sl[:, 2].max(), sl[:, 1].min(), sl[:, 1].max()))
for f in a[4:]:
    if f.startswith("flat="):          # press an unused hanging part (a foregrip nobody holds) up into the body
        x0, x1, z = (float(v) for v in f[5:].split(":"))
        m = (co[:, 0] > x0) & (co[:, 0] < x1) & (co[:, 2] < z)
        co[m, 2] = z - (z - co[m, 2]) * 0.05
ZS = [tuple(float(v) for v in f[3:].split(":")) for f in a[4:] if f.startswith("zs=")]      # z0:xa:xb:factor
ZT = [tuple(float(v) for v in f[3:].split(":")) for f in a[4:] if f.startswith("zt=")]
def zmap(x, z):          # parts hanging below z0 (grips, magazine) made taller / shorter between xa..xb (soft edges)
    z = np.array(z, dtype=float); x = np.array(x, dtype=float)
    for z0, xa, xb, f in ZS:
        e = 0.004
        w = np.clip((x - xa) / e, 0, 1) * np.clip((xb - x) / e, 0, 1)
        k = 1 + (f - 1) * w
        z = np.where(z < z0, z0 + (z - z0) * k, z)
    for z0, xa, xb, f in ZT:          # parts standing above z0 (a tall optic) made lower
        e = 0.004
        w = np.clip((x - xa) / e, 0, 1) * np.clip((xb - x) / e, 0, 1)
        z = np.where(z > z0, z0 + (z - z0) * (1 + (f - 1) * w), z)
    return z
src = np.array([p[0] for p in CP]); dst = np.array([p[1] for p in CP])
AN = [f[3:].split(":") for f in a[4:] if f.startswith("an=")]                                   # name:srcx:srcz
anx = np.interp([float(v[1]) for v in AN], src, dst); anz = zmap([float(v[1]) for v in AN], [float(v[2]) for v in AN]) * K
co[:, 2] = zmap(co[:, 0], co[:, 2])
x = np.interp(co[:, 0], src, dst)
co = np.stack([x, co[:, 1] * K, co[:, 2] * K], 1)
zc = (co[:, 2].min() + co[:, 2].max()) / 2
co[:, 2] -= zc
for i, v in enumerate(AN): print("ANCHOR %s x %.3f z %.3f  -> [%.3f, %.3f]" % (v[0], anx[i], anz[i] - zc, anx[i] / co[:, 0].max(), (anz[i] - zc) / co[:, 0].max()))
me.vertices.foreach_set("co", co.reshape(-1).astype(np.float32)); me.update()
L = co[:, 0].max()
print("OUT len %.3f width %.3f height %.3f tris %d" % (L, co[:, 1].max() - co[:, 1].min(), co[:, 2].max() - co[:, 2].min(), len(me.polygons)))
for i in range(40):
    sl = co[(co[:, 0] >= L * i / 40) & (co[:, 0] < L * (i + 1) / 40)]
    if len(sl): print("OUTPROF x %.3f (%.3f)  z[%.3f %.3f]" % (L * (i + 0.5) / 40, (i + 0.5) / 40, sl[:, 2].min(), sl[:, 2].max()))
for f in a[4:]:
    if f.startswith("pts="):         # sample points + anchors for tools/hold_solve.py (x from the butt, y left, z up; metres)
        import json
        idx = np.random.RandomState(1).choice(len(co), min(len(co), 900), replace=False)
        json.dump({"len": float(L), "pts": np.round(co[idx], 4).tolist(), "anchors": {v[0]: [float(anx[i]), float(anz[i] - zc)] for i, v in enumerate(AN)}}, open(f[4:], "w"))
    if f.startswith("meta="):        # anchors as Soldier.WEAPONS fractions -> the table the game reads (assets/guns/sd/guns.json)
        import json, os
        path, gid = f[5:].rsplit(":", 1)
        cur = json.load(open(path)) if os.path.exists(path) else {}
        e = {"len": round(float(L), 3), "kind": "long", "vfore": True, "fp": 0.8, "sd": True}
        for i, v in enumerate(AN): e[v[0]] = [round(float(anx[i] / L), 3), round(float((anz[i] - zc) / L), 3)]
        cur[gid] = e; json.dump(cur, open(path, "w"), indent=1, sort_keys=True)
bpy.ops.object.shade_smooth()
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_materials="EXPORT")
