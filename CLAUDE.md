# Mini Soldier (game/) — working rules

The owner tests on an Android phone only (no PC) and reads Korean. These rules come from mistakes
that were made and reported more than once. Follow them on every task.

## Verify the way the player sees it
- Never report a feature as done from a test-only override (`Soldier.test_body`, forced loadouts,
  standalone harness scenes). Before reporting, run the real path: `Profile.equip(...)` / shop item,
  Menu -> loadout screen -> a mode, third person AND first person (`_dev/realpath.gd`).
- A new body / weapon / item is not "in the game" until it is registered (Profile.ITEMS, BODIES,
  Weapons, sortie lists) and reachable from the menus. Say plainly what is and is not wired up.
- When the owner asks "is X implemented?", answer with a table of what exists in the build.

## Grip / hand checklist (third person and first person, every body x every weapon)
- Palm centre (midpoint Hand -> Middle2 bone) must sit on the grip / foregrip anchor:
  run `_dev/gripsheet.gd -- <body>`; every long gun must print R-grip and L-fore <= 0.04
  (pistol L <= 0.06). Look at the close-up sheet too, not only the numbers.
- Hand size is measured from the skeleton (`hand_back` in soldier.gd), never a per-body constant.
- Short arms (chibi bodies): `_fit_reach` slides the gun toward the body; first person moves the arms
  (`fp_shift`) instead. Do not scale guns up to fix looks if the hands stop reaching.
- First person uses the equipped body's own arms (`Soldier.arms_only`). Check `_dev/fpall.gd`
  for all 9 weapons with each shop body before reporting.
- A new gun model needs measured anchors (butt, grip, fore; `vfore` for vertical foregrips).

## Gun and body are separate solids (owner, 2026-12: "총이 왜 파묻혀?")
- The grip numbers (gripsheet) only say the palm is on the grip; they say NOTHING about the gun being inside the body.
  Every body x weapon x pose (aim / ready / run) must also pass `_dev/clipcheck.gd -- <body> "" <pose> <png>`:
  it CPU-skins the posed body and counts gun points inside it (red dots on the close-ups). Target 0; only the butt
  pad resting on the shoulder may touch (depth <= 0.03). Look at the close-ups, not only the numbers.
- Never fix clipping by guessing offsets (PX/PY/PZ, twist) one screenshot at a time. The fix is measured:
  `_build_body_map` (front / back surface of trunk, head, upper + lower arms from the skinned mesh) and
  `_clear_body` (moves the gun forward or forward-up until clear, picking the spot the arms can still reach).
  Do not let `_fit_reach` pull a gun back into the body; if the arms cannot reach a clear spot, say so.
- Hands must really hold: check the rig has finger weights (`grep` the weights / count verts per bone). The Tripo
  scans have the four fingers fused into one lump: per-finger animation tears it, so the finger bones are reset every
  frame and curled together (`_fuse_fingers`). The body's OWN hands hold the gun - no separate glove models.
- Tripo bodies take their hold from measured data, not offsets typed by eye: `_dev/holdfit.gd -- <body> <gun>` searches
  on the real posed mesh (stock seated on the right shoulder, nothing inside the body, both hands reach) and writes
  `assets/soldier/holds.json`. Guns for these bodies are the SD set (`assets/guns/sd`, tools/blender/sd_gun.py).
- If the arms are too short to reach a clear hold, lengthen them IN THE MODEL FILE (Tripo-rigged models: tools/blender/arm_len_rigged.py then tripo_rigged.py, in the
  opened Blender) - never by scaling bones in game code (owner, 2026-12).
- Real holds to copy (photos / well-made TPS games): bladed stance (torso ~35 deg), stock in the shoulder pocket ON the
  chest surface, gun at chest-chin height for big-headed bodies, strong hand high on the grip, support hand
  wrapping the foregrip / handguard (thumb forward), elbows out of the torso.

## Model work is done in an opened Blender (owner, 2026-12: "블렌더를 화면으로 열어서 손으로 모델링하는게 정상이야")
- Start Blender WITH a screen (`xvfb-run ... blender <file> --python tools/blender/start.py`, then
  `tools/blender/bclient.py`), make one change at a time and look at the viewport screenshot after each step,
  like a person modelling by hand. Blind batch scripts (`blender -b`) are only for re-running a step already checked
  on screen (rig / export).
- Send the viewport picture to the owner as soon as it exists. Do not push until the owner confirms.

## Models
- Keep proportions to the concept turnaround sheets (head incl. helmet ~1/3 of height). Do not
  enlarge heads "for chibi" beyond the sheet.
- Avoid boxy shapes: wide multi-segment bevels, fused soft cloth (build_mini_v3.py).
- After rigging, look at the model from the BACK in game (third person camera is behind the
  player): torso / vest / back pack are skinned to the spine only.

## Characters (five concept classes, one skeleton)
- All player / bot bodies are built in Blender: `tools/blender/make_char.sh <rookie|scout|tech|sniper|heavy>`
  (build_mini_v3.py -> rig_tripo.py OWN, ~45-55k faces). Class gear lives in build_mini_v3.py
  (plate_carrier / light_rig / pack / heavy_extras / ghillie / tech_extras, cap_gear / hood_gear / helmet_gear).
- Rig: every class is scaled and jointed like the Rookie (REF / FIX in make_char.sh) - never let a cap, hood
  or antenna rescale the figure. Rigid gear must sit inside |x| < 0.21 (rides on the chest) or fully on the
  arm; anything straddling the shoulder tears when aiming. Check `_dev/gripsheet.gd -- <class>` close-ups
  (left side, arm across the chest) for stretched wedges, not only the T-pose renders.
- Team colour only on the "Team" material (armbands, patches, tabs) - keep armbands on every class.
- Skins = material colour sets (Profile ITEMS cat "skin", "mats": material -> colour; Soldier.skin applied in
  _team_tint). One equipped skin per character (equip key "skin_<class>"); a skin needs its character owned.

## Zombies / bosses (owner's reference sheet, 2026-12)
- Bosses follow the owner's "보스 좀비 시안" sheet (철근 거한 / 소방관 / 검문소 군인 / 비명꾼): same silhouette, gear,
  colours and props, but built in OUR style (build_zombie_v3.py, v3 clay look like the players), not realistic.
  Do not invent a different design; when unsure, compare side by side with the sheet.
- Silhouette first (readable as a solid black shape, also small / far away), then colours, then details.
  Brute = square/heavy, scream = thin/angular, fire + armor = stocky.
- Thumb: starts low on the palm near the wrist on the index side, angled ~45 deg toward the fingers and lying beside
  / in front of the index finger. In a fist it wraps across the middle segments of index + middle finger. It never
  points up or backward, and never sticks straight out sideways. Check hand close-ups (front + side) every time.
- Show bosses posed (rigged through the game pipeline: rig_tripo) next to the reference, not only T-pose.

## Maps: every object goes into 제작 · 맵 too
- Any object a new built-in map is made of (a Blender builder piece or a prop placed in code) is also added to the
  editor catalogue in the same task: Blender pieces -> `tools/blender/build_mapkit_extra.py` (P dict) or
  `build_mapkit_terrain.py`; ready-made models elsewhere in assets -> a "path" entry (`_dev/citykit.gd`, with "pscale" if
  the map scales it); then thumbnails (`ONLY=<ids> _dev/mapkit_thumbs.gd`) and a category in `MapKit.CATS`.
- Check it in the editor (category lists it, card has a picture) and in a match (solid where it should be).

## Process
- Bump `tools/bump.sh <code> <name>` on every push (project.godot + Android preset together).
- Show a mockup before large features. Send screenshots of the real game, not only Blender renders.
- If something cannot reach the requested quality, say so before starting, not after.
