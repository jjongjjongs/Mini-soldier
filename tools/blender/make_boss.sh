#!/bin/bash
# zombie / boss concept -> rigged glb (game pipeline) -> posed renders: tools/blender/make_boss.sh <zombie|brute|fire|armor|scream> [outglb]
set -e
declare -A SXS=([brute]=0.30 [fire]=0.25 [armor]=0.25 [scream]=0.15 [zombie]=0.20); SX=${SX:-${SXS[$1]}}
C=$1; R="$(cd "$(dirname "$0")/../.." && pwd)"; O=${2:-/tmp/zv3/$C.glb}
mkdir -p /tmp/zv3 /tmp/bwork
[ -n "$RIG_ONLY" ] || blender -b --python "$R/tools/blender/build_zombie_v3.py" -- "$C" > /tmp/zv3/build_$C.log 2>&1
blender -b --python-expr "OWN='/tmp/zv3/$C.blend'; OUT='$O'; MESH_NAME='Z_${C}_Body'; TARGET=${T:-50000}; SHOULDER_X=${SX:-0}; PROP_MATS=('Z_Concrete','Z_ConcDark','Z_Rebar'); CLOTH=tuple(['Z_Skin','Z_SkinPale','Z_Bruise','Z_Tee','Z_Jeans','Z_Shirt','Z_Turnout','Z_Olive','Z_Gown','Z_Glove']); exec(open('$R/tools/blender/rig_tripo.py').read())" > /tmp/zv3/rig_$C.log 2>&1
grep -E "figure faces|H [0-9]|exported" /tmp/zv3/rig_$C.log
[ -n "$NO_POSE" ] || blender -b --python "$R/tools/blender/pose_boss.py" -- "$C" "$O" /tmp/zv3 > /tmp/zv3/pose_$C.log 2>&1
grep -E "POSED|Error|BBOX" /tmp/zv3/pose_$C.log || tail -5 /tmp/zv3/pose_$C.log
