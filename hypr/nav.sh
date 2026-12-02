#!/bin/sh
# Navigation directionnelle Hyprland (raccourcis communs jc-tubs / jc-T460)
#   nav.sh focus l|r : focus ; au bord, workspace précédent/suivant de l'écran
#   nav.sh move  l|r : déplace la fenêtre ; au bord, workspace précédent/suivant (on la suit)
#   nav.sh to    N   : fenêtre vers le workspace N (on la suit)
# On entre toujours dans un workspace par le côté d'où l'on vient,
# sans jamais faire sauter la fenêtre / le focus sur un autre écran.

win() { hyprctl activewindow -j | jq -r '"\(.address) \(.at[0]) \(.at[1]) \(.workspace.id)"'; }
ws()  { hyprctl activeworkspace -j | jq -r '.id'; }
mon() { hyprctl activeworkspace -j | jq -r '.monitor'; }
opp() { [ "$1" = l ] && echo r || echo l; }

# pousse la fenêtre vers le bord $1 (movewindow), sans changer d'écran
edge() {
  m=$(mon); i=0
  while [ $i -lt 10 ]; do
    s=$(win)
    hyprctl dispatch movewindow "$1" >/dev/null
    sleep 0.05
    if [ "$(mon)" != "$m" ]; then
      hyprctl dispatch movewindow "$(opp "$1")" >/dev/null
      break
    fi
    [ "$(win)" = "$s" ] && break
    i=$((i + 1))
  done
}

# la fenêtre active est-elle au bord $1 de son workspace ? (calcul sur les fenêtres tuilées)
at_edge() {
  a=$(hyprctl activewindow -j)
  case "$(printf '%s' "$a" | jq -r '.address // "null"')" in null) return 0 ;; esac
  [ "$(printf '%s' "$a" | jq -r '.floating')" = true ] && return 1
  w=$(printf '%s' "$a" | jq -r '.workspace.id')
  if [ "$1" = l ]; then
    x=$(printf '%s' "$a" | jq -r '.at[0]')
    lim=$(hyprctl clients -j | jq -r --argjson w "$w" \
      '[.[] | select(.workspace.id == $w and .floating == false) | .at[0]] | min')
    [ "$x" -le "$lim" ]
  else
    x=$(printf '%s' "$a" | jq -r '.at[0] + .size[0]')
    lim=$(hyprctl clients -j | jq -r --argjson w "$w" \
      '[.[] | select(.workspace.id == $w and .floating == false) | .at[0] + .size[0]] | max')
    [ "$x" -ge "$lim" ]
  fi
}

# focus sur la fenêtre tuilée la plus proche du bord d'entrée $1 dans le workspace actif
focus_entry() {
  w=$(ws)
  if [ "$1" = l ]; then
    addr=$(hyprctl clients -j | jq -r --argjson w "$w" \
      '[.[] | select(.workspace.id == $w and .floating == false)] | sort_by(.at[0], .at[1]) | .[0].address // empty')
  else
    addr=$(hyprctl clients -j | jq -r --argjson w "$w" \
      '[.[] | select(.workspace.id == $w and .floating == false)] | sort_by(-(.at[0] + .size[0]), .at[1]) | .[0].address // empty')
  fi
  [ -n "$addr" ] && hyprctl dispatch focuswindow "address:$addr" >/dev/null
}

cmd=$1; arg=$2
case "$cmd:$arg" in
  focus:l|focus:r|move:l|move:r) ;;
  to:*) case "$arg" in ''|*[!0-9]*) echo "usage : $0 to N" >&2; exit 2 ;; esac ;;
  *) echo "usage : $0 focus|move l|r  |  $0 to N" >&2; exit 2 ;;
esac
[ "$arg" = l ] && nb=m-1 || nb=m+1

case "$cmd" in
  focus)
    if at_edge "$arg"; then
      hyprctl dispatch workspace "$nb" >/dev/null
      sleep 0.05
      focus_entry "$(opp "$arg")"
    else
      hyprctl dispatch movefocus "$arg" >/dev/null
    fi
    ;;
  move)
    s=$(win)
    case "$s" in null*|"") exit 0 ;; esac
    hyprctl dispatch movewindow "$arg" >/dev/null
    sleep 0.05
    if [ "$(win)" = "$s" ]; then
      hyprctl dispatch movetoworkspace "$nb" >/dev/null
      sleep 0.05
      edge "$(opp "$arg")"
    fi
    ;;
  to)
    cur=$(ws)
    [ "$cur" = "$arg" ] && exit 0
    case "$(win)" in null*|"") exit 0 ;; esac
    hyprctl dispatch movetoworkspace "$arg" >/dev/null
    sleep 0.05
    if [ "$arg" -gt "$cur" ]; then edge l; else edge r; fi
    ;;
esac
