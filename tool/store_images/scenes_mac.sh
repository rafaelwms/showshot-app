#!/bin/bash
# captures the 4 raw scenes for one language on the Mac: $1 = pt|en
L=$1; if [ "$L" = pt ]; then LANG_=portuguese; else LANG_=english; fi; S=/Users/rafaelwms/Pictures/showshot_store
if [ "$L" = pt ]; then GROW="Crescimento!"; else GROW="Growth!"; fi
D=/tmp/store/dc.sh
/tmp/store/fresh.sh >/dev/null
$D "setting language $LANG_" "home" "sleep 0.8" "winsize 1100 760" "sleep 0.8" "uishot $S/raw_home_$L.png 2" >/dev/null
/tmp/store/fresh.sh >/dev/null
$D "setting language $LANG_" "openimage $S/bg_dash_$L.png 1" "sleep 0.5" "winsize 1440 900" "sleep 0.5" "color FFE5484D" "style 5 1" "tool rect" "draw 296 114 588 258" "tool arrow" "draw 640 352 840 440" "tool number" "draw 296 114 296 114" "draw 1020 290 1020 290" "tool blur" "draw 556 764 760 956" "tool text" "text 330 330 $GROW" "tool select" "sleep 0.8" "uishot $S/raw_editor_$L.png 2" >/dev/null
/tmp/store/fresh.sh >/dev/null
$D "setting language $LANG_" "openimage $S/bg_text_$L.png 1" "sleep 0.5" "winsize 1440 900" "sleep 0.5" "tool ocr" "draw 200 330 1350 780" "sleep 2" "uishot $S/raw_ocr_$L.png 2" >/dev/null
/tmp/store/fresh.sh >/dev/null
$D "setting language $LANG_" "openimage $S/bg_qr_$L.png 1" "sleep 0.5" "winsize 1440 900" "sleep 0.5" "tool qr" "draw 980 220 1460 700" "sleep 2" "uishot $S/raw_qr_$L.png 2" >/dev/null
echo "$L ok"
