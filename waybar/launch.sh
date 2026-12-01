#!/bin/sh
# Lance waybar avec la config de la machine : hosts/<hostname>.jsonc (inclut modules.jsonc)
# et hosts/<hostname>.css (importe style.css). Relance si déjà lancé.
D="$HOME/.config/waybar"
H=$(hostname)
pkill -x waybar
exec waybar -c "$D/hosts/$H.jsonc" -s "$D/hosts/$H.css"
