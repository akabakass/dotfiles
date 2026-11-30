#!/usr/bin/env bash
# Capture « en place » avec flameshot, sans que Hyprland déplace le curseur au centre d'un écran :
# on mémorise la position du curseur, on lance flameshot, puis on remet le curseur à sa place
# dès que la fenêtre flameshot est apparue.
set -u

pos=$(hyprctl cursorpos)            # ex. « 2345, 1678 »
x=${pos%%,*}
y=${pos##*, }

flameshot gui -r | wl-copy &

for _ in $(seq 1 40); do            # au plus 2 s
    if hyprctl clients -j | jq -e 'any(.[]; .class == "flameshot")' >/dev/null; then
        sleep 0.1                   # laisser Hyprland faire son déplacement, puis corriger
        hyprctl dispatch movecursor "$x" "$y" >/dev/null
        break
    fi
    sleep 0.05
done
