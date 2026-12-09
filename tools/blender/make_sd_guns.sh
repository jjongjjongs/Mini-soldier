#!/bin/sh
# SD (chibi-proportioned) guns for the short-armed bodies: tools/blender/sd_gun.py, layout from tools/hold_solve.py
# (butt -> grip 0.19 m, grip -> foregrip 0.15 m, grips as tall as the fist).  $1 = folder with the source models
cd "$(dirname "$0")/../.." || exit 1
SRC=${1:?source folder}
blender -b --python tools/blender/sd_gun.py -- "$SRC/m4_tripo.glb" game/assets/guns/sd/m4.glb 2.4 \
  "0:0,0.022:0.045,0.058:0.155,0.096:0.225,0.121:0.255,0.171:0.312,0.202:0.372,0.230:0.50,0.269:0.70" \
  zs=-0.013:0.056:0.098:1.35 zs=-0.013:0.120:0.171:0.62 zt=0.050:0.080:0.160:0.45 zs=0.004:0.171:0.203:1.5 \
  an=butt:0.0:0.011 an=grip:0.077:-0.031 an=fore:0.1865:-0.018 pts=tools/holds/m4.json meta=game/assets/guns/sd/guns.json:m4 2>&1 | grep "^SRC\|^OUT \|^ANCHOR\|Error\|rror:"
