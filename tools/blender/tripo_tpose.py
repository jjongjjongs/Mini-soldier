# Tripo A-pose -> T-pose: rotate each arm (cylinder around the fitted arm axis) up to horizontal about the shoulder, smooth ramp at the seam
import bpy, math
from mathutils import Vector, Matrix
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=__import__("os").environ.get("TRIPO_IN", "/tmp/up_rookie/in.glb"))
o=[x for x in bpy.data.objects if x.type=="MESH"][0]
for x in list(bpy.data.objects):
    if x != o: bpy.data.objects.remove(x, do_unlink=True)
o.parent=None
me=o.data; mw=o.matrix_world.copy()
for v in me.vertices: v.co = mw @ v.co
o.matrix_world = Matrix.Identity(4)
SH=float(__import__("os").environ.get("SHX","0.15")); R=float(__import__("os").environ.get("ARMR","0.075"))
for side in (1,-1):
    pts=[v.co for v in me.vertices if v.co.x*side>0.20 and 0.40<v.co.z<0.60]
    n=len(pts); mx=sum(p.x for p in pts)/n; mz=sum(p.z for p in pts)/n
    sxx=sum((p.x-mx)**2 for p in pts); sxz=sum((p.x-mx)*(p.z-mz) for p in pts)
    k=sxz/sxx                       # dz/dx
    d=Vector((1,0,k)).normalized() if side>0 else Vector((-1,0,-k)).normalized()
    piv=Vector((SH*side, 0, mz+k*(SH*side-mx)))
    ang=math.atan2(-d.z, abs(d.x))   # how far below horizontal
    print("TPOSE side",side,"pts",n,"angle %.1f"%math.degrees(ang),"pivot",tuple(round(c,3) for c in piv))
    for v in me.vertices:
        p=v.co; rel=Vector((p.x-piv.x,0,p.z-piv.z)); t=rel.dot(d)
        perp=(rel-d*t).length
        if p.x*side < SH-0.03 or t < -0.03 or perp > R + max(0,t)*float(__import__("os").environ.get("ARMG","0.25")): continue
        w=min(1.0,max(0.0,(t+0.03)/0.08)); w=w*w*(3-2*w)
        a=ang*w*side
        c,s=math.cos(a),math.sin(a)
        x,z=rel.x,rel.z
        v.co=Vector((piv.x + x*c - z*s, p.y, piv.z + x*s + z*c))
me.update()
bpy.ops.wm.save_as_mainfile(filepath=__import__("os").environ.get("TOUT", "/tmp/tripo_out/rookieA_T.blend"))
