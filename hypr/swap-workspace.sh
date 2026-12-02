#!/bin/sh
# usage : swap-workspace.sh l|r
# échange le contenu du workspace courant avec le workspace existant précédent/suivant
# du même écran, puis suit le contenu déplacé ; ne fait rien s'il n'y a pas de voisin
case "$1" in l|r) ;; *) echo "usage : $0 l|r" >&2; exit 2 ;; esac

aw=$(hyprctl activeworkspace -j)
cur=$(printf '%s' "$aw" | jq -r '.id')
mon=$(printf '%s' "$aw" | jq -r '.monitor')

if [ "$1" = l ]; then
  tgt=$(hyprctl workspaces -j | jq -r --arg m "$mon" --argjson c "$cur" \
    '[.[] | select(.monitor == $m and .id > 0 and .id < $c) | .id] | max // empty')
else
  tgt=$(hyprctl workspaces -j | jq -r --arg m "$mon" --argjson c "$cur" \
    '[.[] | select(.monitor == $m and .id > 0 and .id > $c) | .id] | min // empty')
fi
[ -n "$tgt" ] || exit 0

clients=$(hyprctl clients -j)
a=$(printf '%s' "$clients" | jq -r --argjson w "$cur" \
  '.[] | select(.workspace.id == $w) | "dispatch movetoworkspacesilent '"$tgt"',address:\(.address);"')
b=$(printf '%s' "$clients" | jq -r --argjson w "$tgt" \
  '.[] | select(.workspace.id == $w) | "dispatch movetoworkspacesilent '"$cur"',address:\(.address);"')

hyprctl --batch "${a} ${b} dispatch workspace $tgt" >/dev/null
