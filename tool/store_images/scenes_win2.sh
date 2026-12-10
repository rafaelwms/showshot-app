#!/bin/bash
# $1 = pt|en ; $2.. = scenes to (re)do: home editor ocr qr
L=$1; shift; if [ "$L" = pt ]; then LG=portuguese; else LG=english; fi; if [ "$L" = pt ]; then GROW="Crescimento!"; else GROW="Growth!"; fi
S='C:/Users/rafaelwms/store'
run() { args=""; for c in "$@"; do args="$args \"$c\""; done; ssh rafaelwms@q6a-win11 "powershell -NoProfile -ExecutionPolicy Bypass -File dcw.ps1 $args" 2>&1 | grep -a -v -e '^\*\*' -e '^$'; }
fresh() { ssh rafaelwms@q6a-win11 'powershell -NoProfile -ExecutionPolicy Bypass -File launchw.ps1' 2>&1 | grep -a -v -e '^\*\*' -e AVISO >/dev/null; }
scene() { # name, commands...
  name=$1; shift
  for try in 1 2 3 4; do fresh; out=$(run "$@"); if echo "$out" | grep -a -q "uishot.*-> [0-9]*x[0-9]"; then echo "$L $name ok (try $try)"; return; fi; done; echo "$L $name FALHOU"; }
# language change crashes the Windows ARM64 app once (cnativeapi); it persists, so relaunch after
ssh rafaelwms@q6a-win11 "powershell -NoProfile -ExecutionPolicy Bypass -File setlang.ps1 $LG" 2>&1 | grep -a -v "^\*\*"
for sc in "$@"; do case $sc in
 home) scene home "home" "sleep 0.8" "winsize 1100 760" "sleep 0.8" "uishot $S/raw_home_$L.png 2 1100 760";;
 editor) scene editor "openimage $S/bg_dash_$L.png 1" "sleep 0.5" "winsize 1440 900" "sleep 0.5" "color FFE5484D" "style 5 1" "tool rect" "draw 296 114 588 258" "tool arrow" "draw 640 352 840 440" "tool number" "draw 296 114 296 114" "draw 1020 290 1020 290" "tool blur" "draw 556 764 760 956" "tool text" "text 330 330 $GROW" "tool select" "sleep 0.8" "uishot $S/raw_editor_$L.png 2 1440 900";;
 ocr) scene ocr "openimage $S/bg_text_$L.png 1" "sleep 0.5" "winsize 1440 900" "sleep 0.5" "tool ocr" "sleep 1" "uishot $S/raw_ocr_$L.png 2 1440 900";;
 qr) scene qr "openimage $S/bg_qr_$L.png 1" "sleep 0.5" "winsize 1440 900" "sleep 0.5" "tool qr" "draw 980 220 1460 700" "sleep 2" "uishot $S/raw_qr_$L.png 2 1440 900";;
esac; done
