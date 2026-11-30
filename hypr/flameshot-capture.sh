#!/usr/bin/env bash
set -u
# Taille des boutons flameshot = hauteur de ligne de la police Qt x 2.2 (pas d'option de config)
FS_FONT_DPI=72

pos=$(hyprctl cursorpos)
x=${pos%%,*}
y=${pos##*, }
QT_FONT_DPI=$FS_FONT_DPI flameshot gui &
for _ in $(seq 1 40); do
    if hyprctl clients -j | jq -e 'any(.[]; .class == "flameshot")' >/dev/null; then
        sleep 0.1
        hyprctl dispatch movecursor "$x" "$y" >/dev/null
        break
    fi
    sleep 0.05
done
