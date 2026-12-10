# Zombie (survival) remakes with real interiors: school4 (폐교), reststop4 (폐휴게소).  python3 maps/paint_zm4.py [name ...]
# Not mirrored. Low windows ("vault") are ways in for the zombies as well (Zombie.use_jump_links on plan survival maps).
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dmkit import Map, Floor, F1, C1, F2, C2
N = False

class ZMap(Map):
    lights = ()
    def zsave(s, players, zombies, mid):
        s.save([], [], mid)
        p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../game/assets/maps/%s.json" % s.name)
        d = json.load(open(p)); d.update({"mode": "survival", "att_spawns": [], "def_spawns": [], "ffa_spawns": players, "zombie_spawns": zombies, "lights": [list(l) for l in s.lights],
                                          "_note": "written by tools/blender/maps/paint_zm4.py + dmkit.py (metres; x east, y south)"})
        json.dump(d, open(p, "w"))

def school():
    m = ZMap("school4", "dusk", 76, 60)
    for r in ((2, 2, 74, 8), (2, 8, 10, 58), (70, 8, 74, 58), (54, 8, 58, 26), (10, 52, 70, 58)): m.sky("street", *r, N)
    for r in ((10, 26, 70, 36), (24, 36, 70, 46), (10, 36, 12, 46), (10, 46, 70, 52)): m.sky("plaza", *r, N)      # yard (round the club room)
    m.sky("plaza", 40, 40, 52, 44, N, 1.2); m.ramp(36, 40.5, 40, 43.5, 0.0, 1.2, "e", None, N)                  # stand
    # main block: classrooms north, corridor along the yard, stairs at both ends; same again upstairs
    def lay(fl):
        for r in ((10.5, 8.5, 15.5, 20), (16, 8.5, 27.5, 20), (28, 8.5, 39.5, 20), (40, 8.5, 49.5, 20), (50, 8.5, 53.5, 20), (10.5, 20.5, 53.5, 25.5),
                  (11, 20, 15, 20.5), (18, 20, 20, 20.5), (24.5, 20, 26.5, 20.5), (30, 20, 32, 20.5), (36, 20, 38, 20.5), (42, 20, 44, 20.5), (50.5, 20, 53, 20.5)): fl.open(*r)
        return fl
    s1 = lay(Floor(F1, C1)).wall(10.5, 10, 12.5, 17).wall(51.5, 10, 53.5, 17); s2 = lay(Floor(F2, C2))
    s2.open(27.5, 12, 28, 14)                                                                                    # upstairs: A and B knocked through
    m.floor(s1, N); m.floor(s2, N); m.ramp(10.5, 10, 12.5, 17, F1, F2, "s", 3.0, N); m.ramp(51.5, 10, 53.5, 17, F1, F2, "s", 3.0, N)
    m.bld(10, 8, 54, 26, C2 + 0.8, 1)
    m.door(30, 25.5, 33, 26, N); m.door(10, 22, 10.5, 24.5, N); m.door(53.5, 22, 54, 24.5, N)                    # front door, west + east ends
    for x in (14, 40): m.vault(x, 25.5, x + 2, 26, N)                                                            # corridor low windows (yard)
    for x in (19, 24, 36, 44, 48): m.win(x, 25.5, x + 2.5, 26, F1, N)
    m.vault(21, 8, 23, 8.5, N); m.win(32, 8, 35, 8.5, F1, N); m.vault(44, 8, 46, 8.5, N)                         # classrooms: back street
    for x in (14, 20, 26, 36, 42, 48): m.win(x, 25.5, x + 3, 26, F2, N)
    for x in (19, 31, 43): m.win(x, 8, x + 3, 8.5, F2, N)
    m.win(10, 22, 10.5, 24.5, F2, N); m.win(53.5, 22, 54, 24.5, F2, N)
    for i, x, y, z, yaw in (("desk_school", 19, 12, F1, 0), ("desk_school", 23, 12, F1, 0), ("desk_school", 19, 16, F1, 0), ("lockers", 26.8, 10, F1, 270), ("desk_school", 31, 12, F1, 0),
                            ("desk_school", 35, 15, F1, 0), ("shelf_long", 33, 9.2, F1, 0), ("desk_office", 44, 13, F1, 0), ("shelf_tall", 48.5, 10, F1, 270), ("lockers", 22, 21.2, F1, 0),
                            ("lockers", 34, 21.2, F1, 0), ("crate", 46, 24.5, F1, 0), ("desk_school", 20, 13, F2, 0), ("desk_school", 24, 16, F2, 0), ("desk_school", 33, 12, F2, 0),
                            ("sandbags", 36, 24, F2, 0), ("crate", 44, 10, F2, 0), ("desk_office", 45, 15, F2, 0), ("lockers", 26, 21.2, F2, 0), ("crate", 16, 24.5, F2, 0)): m.K(i, x, y, z, yaw, N)
    # gym: one tall hall, stage end, doors to the yard and the gap
    g = Floor(F1, C2).open(58.5, 8.5, 69.5, 25.5); m.floor(g, N); m.bld(58, 8, 70, 26, C2 + 0.8, 3)
    m.door(62, 25.5, 66, 26, N, 0.0, 2.8); m.door(58, 14, 58.5, 16.5, N); m.vault(69.5, 18, 70, 20, N); m.win(60, 8, 63, 8.5, F1, N); m.win(65, 8, 68, 8.5, F1, N)
    for i, x, y in (("pallets", 61, 11), ("crate", 67, 10.5), ("crate", 68, 12), ("sandbags", 64, 20)): m.K(i, x, y, F1, 0, N)
    # club room in the yard
    c = Floor(F1, C1).open(12.5, 36.5, 23.5, 45.5); m.floor(c, N); m.bld(12, 36, 24, 46, C1 + 0.8, 4)
    m.door(23.5, 40, 24, 42.5, N); m.door(16, 36, 18, 36.5, N); m.vault(19, 45.5, 21, 46, N); m.win(12, 39, 12.5, 42, F1, N)
    for i, x, y in (("lockers", 14, 37.2), ("desk_office", 18, 42), ("crate", 22, 44.5)): m.K(i, x, y, F1, 0, N)
    for b in ((30, 30, 2.2, 1.1, 1.1), (46, 31, 1.1, 2.2, 1.1), (60, 32, 2.2, 1.1, 1.1), (30, 48, 2.2, 1.1, 1.1, "barrier"), (56, 48, 2.2, 1.1, 1.1, "barrier"), (64, 42, 1.1, 2.2, 1.1),
              (6, 20, 1.1, 2.2, 1.1), (56, 12, 1.1, 1.1, 1.1), (28, 5, 2.2, 1.1, 1.1), (72, 30, 1.1, 2.2, 1.1), (40, 55, 2.2, 1.1, 1.1)): m.B(*b[:5], b[5] if len(b) > 5 else "crate", N)
    for k, x, y in (("tree", 28, 38), ("tree", 60, 38), ("tree", 34, 50), ("lamp", 26, 27), ("lamp", 56, 27), ("lamp", 20, 55), ("lamp", 60, 55), ("barrel", 44, 5), ("car", 6, 40), ("barrel", 68, 50)): m.P(k, x, y, 0, N)
    m.lights = [(x, y, z, k) for x, y, z, k in ((22, 14, 2.8, 1), (34, 14, 2.8, 0), (45, 14, 2.8, 1), (20, 23, 2.8, 0), (32, 23, 2.8, 1), (46, 23, 2.8, 0), (13, 14, 2.8, 0), (52, 19, 2.8, 1), (22, 14, 6.2, 0), (34, 14, 6.2, 1), (45, 14, 6.2, 0), (24, 23, 6.2, 1), (40, 23, 6.2, 0), (64, 17, 5.8, 0), (18, 41, 2.8, 1))]
    m.zsave([[30, 34], [36, 34], [42, 34], [34, 38]], [[4, 4], [72, 4], [4, 56], [72, 56], [38, 4], [38, 56], [4, 30], [72, 30]], [36, 32])

def reststop():
    m = ZMap("reststop4", "dusk", 64, 56)
    for r in ((2, 2, 62, 6), (2, 6, 6, 54), (58, 6, 62, 54), (6, 50, 58, 54), (22, 6, 26, 32), (44, 6, 46, 50)): m.sky("street", *r, N)
    for r in ((26, 6, 44, 22), (6, 32, 26, 50), (26, 34, 44, 50), (6, 6, 22, 8)): m.sky("plaza", *r, N)          # forecourt, car park
    m.sky("plaza", 28, 9, 38, 14, N, 3.2); m.ramp(38, 10, 44, 13, 0.0, 3.2, "w", None, N)                    # pump island roof (climb up)
    # shop: sales floor, store room behind, office upstairs over the back half
    s1 = Floor(F1, C1).open(6.5, 8.5, 21.5, 20).open(6.5, 20.5, 21.5, 31.5).open(9, 20, 11.5, 20.5).open(17, 20, 19, 20.5).wall(6.5, 23, 9, 29.5)
    s2 = Floor(F2, C2).open(6.5, 20.5, 21.5, 31.5)
    m.floor(s1, N); m.floor(s2, N); m.ramp(6.5, 23, 9, 29.5, F1, F2, "s", 3.0, N); m.bld(6, 8, 22, 32, C2 + 0.8, 2)
    m.door(21.5, 12, 22, 15, N); m.door(12, 31.5, 14, 32, N); m.vault(21.5, 17, 22, 19, N); m.win(21.5, 9, 22, 11.5, F1, N); m.win(6, 14, 6.5, 16.5, F1, N); m.win(21.5, 24, 22, 27, F1, N)
    m.win(21.5, 23, 22, 26, F2, N); m.win(21.5, 27.5, 22, 30.5, F2, N); m.win(12, 31.5, 16, 32, F2, N); m.win(6, 24, 6.5, 27, F2, N)
    for i, x, y, z, yaw in (("shelf_long", 11, 12, F1, 0), ("shelf_long", 11, 16, F1, 0), ("shelf_long", 17, 14, F1, 0), ("desk_office", 19.5, 10, F1, 0), ("shelf_tall", 7.2, 10, F1, 90),
                            ("pallets", 15, 27, F1, 0), ("crate", 19, 29.5, F1, 0), ("crate", 20.2, 29.5, F1, 0), ("lockers", 14, 21.2, F1, 0), ("desk_office", 17, 26, F2, 0),
                            ("sandbags", 19.8, 25, F2, 90), ("crate", 12, 30, F2, 0), ("shelf_long", 15, 21.2, F2, 0)): m.K(i, x, y, z, yaw, N)
    # diner: dining room + kitchen
    d = Floor(F1, C1).open(26.5, 22.5, 37, 33.5).open(37.5, 22.5, 43.5, 33.5).open(37, 26, 37.5, 28.5); m.floor(d, N); m.bld(26, 22, 44, 34, C1 + 0.8, 0)
    m.door(30, 22, 33, 22.5, N); m.door(40, 33.5, 42, 34, N); m.vault(28, 33.5, 30, 34, N); m.win(34, 22, 36.5, 22.5, F1, N); m.win(26, 26, 26.5, 29, F1, N); m.vault(43.5, 24, 44, 26, N)
    for i, x, y in (("desk_school", 29, 26), ("desk_school", 33, 26), ("desk_school", 29, 30), ("desk_school", 34, 31), ("shelf_long", 40.5, 23.2), ("crate", 42.5, 31)): m.K(i, x, y, F1, 0, N)
    # motel: corridor on the forecourt side, rooms behind, both floors, stairs at both ends
    def lay(fl):
        fl.open(46.5, 6.5, 49.5, 49.5)
        for y in (6.5, 15.5, 24.5, 33.5, 42.5): fl.open(50, y, 57.5, y + 7 if y < 42 else 49.5).open(49.5, y + 2.5, 50, y + 4.5)
        return fl
    r1 = lay(Floor(F1, C1)).wall(50, 6.5, 57.5, 14).open(50, 6.5, 57.5, 8.5).open(55.5, 8.5, 57.5, 14).open(49.5, 6.5, 50, 8.5)
    r2 = lay(Floor(F2, C2))
    m.floor(r1, N); m.floor(r2, N); m.ramp(50, 9, 55.5, 11, F1, F2, "w", 3.0, N); m.bld(46, 6, 58, 50, C2 + 0.8, 5)
    m.door(46, 26, 46.5, 29, N); m.door(48, 49.5, 49.5, 50, N); m.door(48, 6, 49.5, 6.5, N); m.vault(46, 18, 46.5, 20, N); m.vault(46, 38, 46.5, 40, N); m.vault(57.5, 27, 58, 29, N)
    for y in (12, 22, 33, 43): m.win(46, y, 46.5, y + 3, F2, N)
    for y in (17, 35, 44): m.win(57.5, y, 58, y + 2.5, F2, N)
    m.win(57.5, 18, 58, 20.5, F1, N); m.win(57.5, 36, 58, 38.5, F1, N)
    for i, x, y, z, yaw in (("desk_office", 54, 19, F1, 0), ("lockers", 56.8, 26, F1, 270), ("crate", 52, 37, F1, 0), ("shelf_tall", 56.8, 45, F1, 270), ("desk_office", 54, 28, F2, 0),
                            ("crate", 52, 19, F2, 0), ("sandbags", 54, 31, F2, 0), ("crate", 55, 46, F2, 0), ("lockers", 56.8, 36, F2, 270)): m.K(i, x, y, z, yaw, N)
    for b in ((10, 38, 2.2, 1.1, 1.1), (18, 45, 1.1, 2.2, 1.1), (32, 40, 2.2, 1.1, 1.1, "barrier"), (38, 46, 2.2, 1.1, 1.1), (30, 18, 1.1, 2.2, 1.1), (38, 18, 2.2, 1.1, 1.1, "barrier"),
              (24, 28, 1.1, 2.2, 1.1), (34, 11.5, 2.2, 1.1, 1.1), (4, 30, 1.1, 2.2, 1.1), (30, 52, 2.2, 1.1, 1.1), (60, 20, 1.1, 2.2, 1.1)): m.B(*b[:5], b[5] if len(b) > 5 else "crate", N)
    for k, x, y, yaw in (("car", 12, 42, 20), ("car", 20, 36, 90), ("car", 34, 44, 0), ("car", 40, 38, 110), ("barrel", 27, 8, 0), ("barrel", 42, 20, 0), ("lamp", 25, 33, 0), ("lamp", 45, 22, 0),
                         ("lamp", 8, 49, 0), ("tree", 8, 34, 0), ("tree", 42, 49, 0), ("car", 4, 44, 0)): m.P(k, x, y, yaw, N)
    m.lights = [(14, 14, 2.8, 0), (14, 26, 2.8, 1), (14, 26, 6.2, 0), (32, 28, 2.8, 0), (40.5, 28, 2.8, 1), (48, 12, 2.8, 0), (48, 28, 2.8, 1), (48, 44, 2.8, 0), (54, 19, 2.8, 1), (54, 37, 2.8, 0), (48, 20, 6.2, 1), (48, 38, 6.2, 0), (54, 28, 6.2, 0), (54, 46, 6.2, 1)]
    m.zsave([[30, 28], [33, 28], [30, 30], [34, 25], [32, 20]], [[3, 3], [61, 3], [3, 53], [61, 53], [32, 3], [32, 53], [3, 28], [61, 30]], [32, 28])

MAPS = {"school4": school, "reststop4": reststop}
for n in (sys.argv[1:] or MAPS): MAPS[n]()
