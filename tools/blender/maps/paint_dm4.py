# Deathmatch remakes with real interiors (see-through windows, low windows to climb through, upper rooms, props):
#   bazaar4 (사막 시장), cell4 (교도소), harbor4 (컨테이너 항구), snipe2 (협곡 전초기지).  python3 maps/paint_dm4.py [name ...]
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dmkit import Map, Floor, F1, C1, F2, C2
SP = [[3.6, 30], [3.6, 34], [3.6, 38], [6, 32], [6, 36]]

def bazaar():
    m = Map("bazaar4", "desert", 84, 68)
    m.sky("street", 2, 28, 8, 40); m.sky("street", 8, 4, 16, 64)
    m.sky("street", 16, 16, 68, 22, False)                       # market street
    m.sky("plaza", 29, 22, 55, 46, False)                        # fountain square
    m.sky("street", 16, 40, 29, 46); m.sky("street", 29, 46, 33, 52)
    m.sky("street", 16, 52, 68, 56, False)                       # canal street
    m.sky("water", 16, 56, 68, 60, False, -0.8)
    m.sky("street", 20, 56, 24, 60); m.sky("street", 40, 56, 44, 60, False)   # bridges
    m.sky("street", 16, 60, 68, 64, False)                       # south bank
    # covered market: one tall hall right across the north, stalls between short walls
    hall = Floor(F1, 4.2).open(16.5, 4.5, 67.5, 15.5)
    for x in (27, 35, 48.5, 56.5): hall.wall(x, 4.5, x + 0.5, 10.5)
    m.floor(hall, False); m.bld(16, 4, 68, 16, 5.0, 0)
    m.door(23, 15.5, 26, 16); m.door(40, 15.5, 44, 16, False); m.door(16, 9, 16.5, 11.5)
    m.vault(31, 15.5, 33, 16); m.win(28, 15.5, 30, 16); m.win(36, 15.5, 38.5, 16)
    for x, y, i in ((20, 6, "crate"), (22.5, 5.3, "shelf_long"), (31, 5.3, "shelf_long"), (31, 8, "crate"), (38, 6, "pallets"), (24, 12, "sandbags"), (33, 13, "crate")): m.K(i, x, y)
    m.K("shelf_long", 42, 5.3, F1, 0, False); m.K("crate", 42, 11, F1, 0, False)
    # tea house: ground floor + upper room over the square
    t1 = Floor(F1, C1).open(16.5, 22.5, 28.5, 39.5).wall(16.5, 30, 18.5, 37); t2 = Floor(F2, C2).open(16.5, 22.5, 28.5, 39.5)
    m.floor(t1); m.floor(t2); m.ramp(16.5, 30, 18.5, 37, F1, F2, "s", 3.0); m.bld(16, 22, 29, 40, C2 + 0.8, 1, 2)
    m.door(28.5, 30, 29, 32.5); m.door(16, 25, 16.5, 27); m.vault(21, 22, 23, 22.5); m.win(22, 39.5, 24, 40)
    m.win(28.5, 25, 29, 28, F2); m.win(28.5, 34, 29, 37, F2); m.win(22, 22, 25, 22.5, F2); m.win(21, 39.5, 24, 40, F2)
    for i, x, y, z, yaw in (("desk_office", 23, 27, F1, 0), ("crate", 27, 38, F1, 0), ("shelf_tall", 20, 38.8, F1, 0), ("crate", 26.5, 31, F2, 0), ("desk_office", 22, 24.5, F2, 0), ("shelf_long", 23, 38.8, F2, 0)): m.K(i, x, y, z, yaw)
    # arcade between the square and the canal, workshops in the corners
    m.floor(Floor(F1, C1).open(33.5, 46.5, 50.5, 51.5), False); m.bld(33, 46, 51, 52, C1 + 0.8, 3)
    m.door(36, 46, 38, 46.5); m.door(40, 51.5, 44, 52, False); m.vault(33, 48, 33.5, 50); m.win(40.5, 46, 43.5, 46.5, F1, False)
    m.K("crate", 42, 49, F1, 0, False); m.K("pallets", 36, 50, F1, 0)
    m.floor(Floor(F1, C1).open(16.5, 46.5, 28.5, 51.5)); m.bld(16, 46, 29, 52, C1 + 0.8, 4, 5)
    m.door(21, 46, 23, 46.5); m.door(16, 48, 16.5, 50); m.vault(24, 51.5, 26, 52); m.win(28.5, 48, 29, 50)
    m.K("shelf_long", 19, 50.8, F1, 0); m.K("crate", 26.5, 47.5, F1, 0)
    m.B(42, 34, 4.0, 4.0, 1.1, "barrier", False); m.B(34, 28, 2.2, 1.1, 1.1); m.B(34, 40, 1.1, 2.2, 1.1); m.B(12, 18, 1.1, 2.2, 1.1); m.B(11, 50, 2.2, 1.1, 1.1)
    m.B(24, 19, 2.2, 1.1, 1.1); m.B(36, 54, 2.2, 1.1, 1.1); m.B(28, 62, 2.2, 1.1, 1.1); m.B(42, 19, 1.1, 2.2, 1.1, "crate", False); m.B(22, 43, 1.1, 1.1, 1.1)
    m.P("tree", 31, 24); m.P("tree", 31, 44); m.P("barrel", 30, 54); m.P("lamp", 17, 20); m.P("lamp", 17, 58); m.P("barrel", 13, 34); m.P("tree", 12, 60)
    m.save(SP, [[12, 8], [12, 60], [42, 19], [42, 30], [42, 62], [22, 43], [22, 34], [42, 10], [22, 49], [42, 49]], [42, 34])

def cell():
    m = Map("cell4", "prison", 84, 68)
    m.sky("street", 2, 28, 8, 40); m.sky("street", 8, 4, 16, 64)
    m.sky("plaza", 22, 20, 36, 48); m.sky("plaza", 36, 20, 48, 28, False); m.sky("plaza", 36, 40, 48, 48, False)                        # exercise yard
    m.sky("street", 16, 20, 22, 24); m.sky("street", 16, 44, 22, 48)          # yard gates
    m.sky("plaza", 38, 48, 46, 58, False); m.sky("street", 16, 58, 68, 64, False)
    # cell block: two tiers of cells round an open hall
    void = (24, 9, 60, 15)
    c1 = Floor(F1, C1).open(16.5, 4.5, 67.5, 19.5).wall(*void).wall(16.5, 6, 18.5, 13).wall(65.5, 6, 67.5, 13)
    c2 = Floor(F2, C2).open(16.5, 4.5, 67.5, 19.5).wall(*void)
    for x in (26, 32, 38, 45.5, 51.5, 57.5): c1.wall(x, 4.5, x + 0.5, 7.5); c2.wall(x, 4.5, x + 0.5, 7.5)
    m.floor(c1, False); m.floor(Floor(F1, C2).open(*void), False); m.floor(c2, False)
    m.ramp(16.5, 6, 18.5, 13, F1, F2, "s", 3.0); m.bld(16, 4, 68, 20, C2 + 0.8, 1)
    m.door(26, 19.5, 29, 20); m.door(16, 15, 16.5, 17.5); m.vault(36, 19.5, 38, 20)
    m.win(31, 19.5, 34, 20, F2); m.win(40.5, 19.5, 43.5, 20, F2, False); m.win(16, 15, 16.5, 18, F2)
    for i, x, y, z in (("lockers", 22, 5.2, F1), ("crate", 29, 5.5, F1), ("desk_school", 35, 5.6, F1), ("crate", 30, 12, F1), ("sandbags", 36, 12, F1), ("crate", 29, 5.5, F2), ("lockers", 22, 5.2, F2), ("crate", 22, 17, F2)): m.K(i, x, y, z)
    m.K("desk_office", 42, 12, F1, 0, False)
    # visiting wings on both sides of the yard
    m.floor(Floor(F1, C1).open(16.5, 24.5, 21.5, 43.5)); m.bld(16, 24, 22, 44, C1 + 0.8, 0, 0)
    m.door(16, 27, 16.5, 29.5); m.door(21.5, 38, 22, 40.5); m.vault(21.5, 29, 22, 31); m.win(16, 36, 16.5, 39)
    m.K("desk_school", 19, 34); m.K("lockers", 20.8, 26, F1, 270); m.K("crate", 17.5, 42)
    # watch tower in the middle of the yard: room + look-out above, windows all round
    w1 = Floor(F1, C1).open(36.5, 28.5, 47.5, 39.5).wall(45.5, 30, 47.5, 37); w2 = Floor(F2, C2).open(36.5, 28.5, 47.5, 39.5)
    m.floor(w1, False); m.floor(w2, False); m.ramp(45.5, 30, 47.5, 37, F1, F2, "n", 3.0, False); m.bld(36, 28, 48, 40, C2 + 0.8, 2)
    m.door(41, 39.5, 43, 40, False); m.door(36, 34, 36.5, 36, False); m.door(47.5, 37.3, 48, 39.3, False)   # east door at the stair foot, never in the stair's side
    m.win(36, 31.5, 36.5, 36.5, F2); m.win(39, 39.5, 45, 40, F2, False); m.win(39.5, 28, 44.5, 28.5, F2, False)
    m.K("crate", 42, 36, F1, 0, False); m.K("sandbags", 42, 35, F2, 0, False); m.K("crate", 37.4, 38.6, F2)
    # escape tunnel: yard <-> south gap, under the tower
    m.tunnel(40.5, 27, 43.5, 52); m.ramp(40.5, 21.5, 43.5, 27, -3.0, 0.0, "n", None, False); m.ramp(40.5, 52, 43.5, 57.5, -3.0, 0.0, "s", None, False)
    # mess halls
    mh = Floor(F1, C1).open(16.5, 48.5, 37.5, 57.5); mh.wall(27, 48.5, 27.5, 54)
    m.floor(mh); m.bld(16, 48, 38, 58, C1 + 0.8, 3, 4)
    m.door(30, 48, 32.5, 48.5); m.door(31, 57.5, 33.5, 58); m.door(16, 52, 16.5, 54.5); m.vault(37.5, 52, 38, 54); m.win(22, 48, 24.5, 48.5); m.win(22, 57.5, 25, 58)
    for i, x, y in (("desk_school", 21, 52), ("desk_school", 21, 55), ("crate", 35, 50), ("shelf_long", 24, 49.2), ("pallets", 34, 56)): m.K(i, x, y)
    m.B(28, 26, 2.2, 1.1, 1.1); m.B(30, 40, 1.1, 2.2, 1.1); m.B(26, 34, 2.2, 1.1, 1.1, "barrier"); m.B(33, 33, 1.1, 1.1, 2.2); m.B(12, 14, 1.1, 2.2, 1.1); m.B(11, 46, 2.2, 1.1, 1.1)
    m.B(42, 45, 2.2, 1.1, 1.1, "barrier", False); m.B(26, 61, 2.2, 1.1, 1.1); m.B(42, 62, 1.1, 2.2, 1.1, "crate", False); m.B(24, 22, 1.1, 1.1, 1.1)
    m.P("lamp", 23, 21); m.P("lamp", 23, 47); m.P("barrel", 35, 44); m.P("barrel", 13, 60); m.P("lamp", 17, 62)
    m.save(SP, [[12, 8], [12, 60], [42, 44], [42, 62], [28, 30], [30, 44], [20, 34], [42, 12], [30, 53], [42, 24]], [42, 34])

def harbor():
    m = Map("harbor4", "harbor", 84, 68)
    m.sky("street", 2, 28, 8, 40); m.sky("street", 8, 4, 16, 58)
    m.sky("plaza", 16, 18, 68, 40, False); m.sky("plaza", 28, 40, 56, 52, False)   # container yard
    m.sky("street", 8, 52, 76, 58, False)                        # quay
    m.sky("water", 2, 58, 82, 68, False, -0.8)
    m.sky("street", 20, 58, 24, 66); m.sky("street", 40, 58, 44, 66, False)        # piers
    # warehouse: tall hall, a mezzanine along the back wall with stairs at both ends
    tall = Floor(F1, C2).open(16.5, 8.5, 67.5, 17.5).wall(18, 8.5, 27, 10.5).wall(57, 8.5, 66, 10.5)
    und = Floor(F1, C1).open(16.5, 4.5, 67.5, 8.5).open(18, 8.5, 20, 10.5).open(64, 8.5, 66, 10.5)
    mez = Floor(F2, C2).open(16.5, 4.5, 67.5, 8.5).open(18, 8.5, 20, 10.5).open(64, 8.5, 66, 10.5)
    m.floor(tall, False); m.floor(und, False); m.floor(mez, False); m.ramp(20, 8.5, 27, 10.5, F1, F2, "w", 3.0); m.bld(16, 4, 68, 18, C2 + 0.8, 3)
    m.door(24, 17.5, 28, 18, True, 0.0, 2.8); m.door(40, 17.5, 44, 18, False, 0.0, 2.8); m.door(16, 12, 16.5, 14.5); m.vault(32, 17.5, 34, 18)
    m.win(16, 5.5, 16.5, 7.5, F2); m.win(36, 17.5, 38.5, 18)
    for i, x, y, z in (("pallets", 30, 13, F1), ("crate", 34, 11, F1), ("crate", 35.2, 11, F1), ("shelf_tall", 24, 5.2, F1), ("shelf_long", 32, 5.2, F1), ("conc_block", 22, 14, F1), ("crate", 30, 6, F2), ("crate", 38, 7, F2), ("sandbags", 24, 7.6, F2)): m.K(i, x, y, z)
    m.K("pallets", 42, 12, F1, 0, False); m.K("crate", 42, 6, F2, 0, False)
    # port offices: ground floor + upper room over the yard and the quay
    o1 = Floor(F1, C1).open(16.5, 40.5, 27.5, 51.5).wall(16.5, 42, 18.5, 49); o2 = Floor(F2, C2).open(16.5, 40.5, 27.5, 51.5)
    m.floor(o1); m.floor(o2); m.ramp(16.5, 42, 18.5, 49, F1, F2, "s", 3.0); m.bld(16, 40, 28, 52, C2 + 0.8, 4, 5)
    m.door(22, 40, 24, 40.5); m.door(22, 51.5, 24, 52); m.vault(27.5, 45, 28, 47); m.win(16, 44, 16.5, 46.5)
    m.win(21, 40, 25, 40.5, F2); m.win(27.5, 42, 28, 45, F2); m.win(21, 51.5, 25, 52, F2)
    for i, x, y, z, yaw in (("desk_office", 23, 44, F1, 0), ("lockers", 26.8, 50, F1, 270), ("crate", 20, 50.5, F1, 0), ("desk_office", 22, 47, F2, 0), ("shelf_long", 23, 41.2, F2, 0), ("crate", 26.5, 50, F2, 0)): m.K(i, x, y, z, yaw)
    for x, y, w, d, k in ((22, 24, 6.0, 2.6, "cont0"), (22, 32, 6.0, 2.6, "cont2"), (32, 28, 2.6, 6.0, "cont1"), (36, 36, 6.0, 2.6, "cont3"), (34, 46, 6.0, 2.6, "cont0")): m.B(x, y, w, d, 2.6, k)
    m.B(42, 24, 6.0, 2.6, 2.6, "cont1", False); m.B(42, 42, 2.6, 6.0, 2.6, "cont2", False)
    m.B(28, 21, 2.2, 1.1, 1.1); m.B(30, 38, 1.1, 2.2, 1.1); m.B(12, 20, 1.1, 2.2, 1.1); m.B(12, 46, 2.2, 1.1, 1.1); m.B(32, 55, 2.2, 1.1, 1.1); m.B(22, 62, 1.1, 1.1, 1.1); m.B(42, 55, 1.1, 2.2, 1.1, "crate", False)
    m.P("lamp", 17, 53); m.P("barrel", 30, 56.5); m.P("car", 12, 10, 0); m.P("barrel", 18, 20); m.P("lamp", 29, 41)
    m.save(SP, [[12, 8], [12, 55], [42, 20], [42, 32], [42, 55], [42, 64], [22, 28], [22, 62], [30, 44], [42, 12], [22, 46]], [42, 32])

def snipe():
    m = Map("snipe2", "desert", 108, 72)
    m.sky("street", 2, 30, 8, 42); m.sky("street", 8, 4, 14, 68); m.sky("street", 14, 28, 24, 44)
    m.sky("plaza", 24, 4, 48, 68); m.sky("plaza", 48, 4, 60, 28, False); m.sky("plaza", 48, 44, 60, 68, False)                         # the field
    m.sky("plaza", 34, 10, 42, 20, True, 1.2); m.ramp(36, 20, 40, 23, 0.0, 1.2, "n")       # north ridge
    m.sky("plaza", 34, 52, 42, 62, True, 1.2); m.ramp(36, 49, 40, 52, 0.0, 1.2, "s")       # south ridge
    # sniper houses on both flanks of each side: ground floor + upper room with windows over the field
    n1 = Floor(F1, C1).open(14.5, 8.5, 23.5, 27.5).wall(14.5, 12, 16.5, 19); n2 = Floor(F2, C2).open(14.5, 8.5, 23.5, 27.5)
    m.floor(n1); m.floor(n2); m.ramp(14.5, 12, 16.5, 19, F1, F2, "s", 3.0); m.bld(14, 8, 24, 28, C2 + 0.8, 0, 1)
    m.door(18, 27.5, 20, 28); m.door(14, 22, 14.5, 24); m.vault(23.5, 22, 24, 24); m.win(23.5, 14, 24, 16)
    m.win(23.5, 10.5, 24, 13.5, F2); m.win(23.5, 19, 24, 22, F2); m.win(17, 27.5, 20, 28, F2)
    s1 = Floor(F1, C1).open(14.5, 44.5, 23.5, 63.5).wall(14.5, 53, 16.5, 60); s2 = Floor(F2, C2).open(14.5, 44.5, 23.5, 63.5)
    m.floor(s1); m.floor(s2); m.ramp(14.5, 53, 16.5, 60, F1, F2, "n", 3.0); m.bld(14, 44, 24, 64, C2 + 0.8, 2, 3)
    m.door(18, 44, 20, 44.5); m.door(14, 48, 14.5, 50); m.vault(23.5, 48, 24, 50); m.win(23.5, 56, 24, 58)
    m.win(23.5, 50.5, 24, 53.5, F2); m.win(23.5, 58.5, 24, 61.5, F2); m.win(17, 44, 20, 44.5, F2)
    for i, x, y, z in (("crate", 22, 10, F1), ("desk_office", 20, 18, F1), ("sandbags", 22.3, 16, F2), ("crate", 22.3, 25, F2), ("crate", 19, 10, F2),
                       ("crate", 22, 62, F1), ("desk_office", 20, 54, F1), ("sandbags", 22.3, 56, F2), ("crate", 22.3, 47, F2), ("crate", 19, 62, F2)): m.K(i, x, y, z)
    # ruin in the middle of the field
    ru = Floor(F1, C1).open(48.5, 28.5, 59.5, 43.5); ru.wall(48.5, 35.5, 52, 36); ru.wall(56, 35.5, 59.5, 36)
    m.floor(ru, False); m.bld(48, 28, 60, 44, C1 + 0.8, 4)
    m.door(53, 28, 55, 28.5, False); m.door(53, 43.5, 55, 44, False); m.win(48, 30.5, 48.5, 33.5); m.vault(48, 38, 48.5, 40)
    m.K("crate", 54, 32, F1, 0, False); m.K("sandbags", 54, 40, F1, 0, False)
    # trench tunnel across the field, under the ruin
    m.tunnel(34, 34.5, 74, 37.5); m.ramp(28, 34.5, 34, 37.5, -3.0, 0.0, "w", None)
    for x, y, w, d, h, k in ((30, 14, 2.6, 6.0, 2.6, "cont0"), (30, 56, 2.6, 6.0, 2.6, "cont2"), (44, 26, 6.0, 2.6, 2.6, "cont1"), (44, 46, 6.0, 2.6, 2.6, "cont3"), (38, 30, 2.2, 1.1, 1.1, "barrier"),
                             (38, 42, 2.2, 1.1, 1.1, "barrier"), (28, 30, 1.1, 2.2, 1.1, "crate"), (28, 42, 1.1, 2.2, 1.1, "crate"), (38, 12, 2.2, 1.1, 1.1, "crate"), (38, 60, 2.2, 1.1, 1.1, "crate"),
                             (46, 8, 2.2, 1.1, 1.1, "crate"), (46, 64, 2.2, 1.1, 1.1, "crate"), (11, 20, 1.1, 2.2, 1.1, "crate"), (11, 52, 1.1, 2.2, 1.1, "crate"), (19, 36, 2.2, 1.1, 1.1, "crate")): m.B(x, y, w, d, h, k)
    m.B(54, 12, 6.0, 2.6, 2.6, "cont2", False); m.B(54, 60, 6.0, 2.6, 2.6, "cont0", False); m.B(54, 22, 2.2, 1.1, 1.1, "barrier", False); m.B(54, 50, 2.2, 1.1, 1.1, "barrier", False)
    m.P("tree", 26, 6); m.P("tree", 26, 66); m.P("barrel", 32, 32.5); m.P("lamp", 15, 29); m.P("barrel", 45, 32.5)
    sp = [[3.6, 32], [3.6, 36], [3.6, 40], [6, 34], [6, 38]]
    m.save(sp, [[11, 8], [11, 64], [19, 36], [38, 15], [38, 57], [54, 18], [54, 54], [30, 24], [30, 48], [54, 36]], [54, 36])

MAPS = {"bazaar4": bazaar, "cell4": cell, "harbor4": harbor, "snipe2": snipe}
for n in (sys.argv[1:] or MAPS): MAPS[n]()
