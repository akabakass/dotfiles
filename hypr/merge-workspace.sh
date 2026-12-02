#!/bin/sh
# usage : merge-workspace.sh N
# envoie toutes les fenêtres du workspace courant dans le workspace N, puis y va
n="$1"
case "$n" in ''|*[!0-9]*) echo "usage : $0 N" >&2; exit 2 ;; esac

cur=$(hyprctl activeworkspace -j | jq -r '.id')
[ "$cur" = "$n" ] && exit 0

cmds=$(hyprctl clients -j | jq -r --argjson w "$cur" \
  '.[] | select(.workspace.id == $w) | "dispatch movetoworkspacesilent '"$n"',address:\(.address);"')
hyprctl --batch "${cmds} dispatch workspace $n" >/dev/null
