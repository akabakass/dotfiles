#!/bin/sh
# jc-T460 : écran externe branché/débranché (n'importe quelle prise)
#  - refait ce que faisait le rechargement manuel (CTRL+ALT+SHIFT+r) : hyprctl reload + waybar
#  - au branchement : le workspace 1 va sur l'écran externe
INTERNAL=eDP-1
WS=1
sock="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"

refresh() {
  sleep 1                                   # laisse Hyprland détecter l'écran
  hyprctl reload >/dev/null
  sleep 0.5
  ~/.config/waybar/launch.sh >/dev/null 2>&1 &
}

to_external() {
  ext=$(hyprctl monitors -j | jq -r --arg i "$INTERNAL" '[.[] | select(.name != $i) | .name][0] // empty')
  [ -n "$ext" ] && hyprctl dispatch moveworkspacetomonitor "$WS" "$ext" >/dev/null
}

to_external   # écran déjà branché à l'ouverture de session

# événements v1 seulement : « monitoraddedv2>> » ne correspond pas à « monitoradded>> »
nc -U "$sock" | while IFS= read -r line; do
  case "$line" in
    "monitoradded>>$INTERNAL"|"monitorremoved>>$INTERNAL") ;;
    "monitoradded>>"*)   refresh; to_external ;;
    "monitorremoved>>"*) refresh ;;
  esac
done
