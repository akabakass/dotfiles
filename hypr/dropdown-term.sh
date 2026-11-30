#!/usr/bin/env bash
# Terminal déroulant : kitty vit dans le workspace spécial « term ».
# À chaque affichage, il est placé en haut de l'écran actif : 99 % de la largeur utile, centré,
# 1/3 de la hauteur utile — en tenant compte de la rotation, de l'échelle et de la place de waybar.
set -u

CLASS=dropdown_kitty
WIDTH_PCT=99        # largeur en % de la largeur utile de l'écran
HEIGHT_DIV=3        # hauteur = hauteur utile / 3
TOP_GAP=5           # marge sous waybar (même valeur que gaps_out)

client() {
    hyprctl clients -j | jq -c --arg c "$CLASS" 'first(.[] | select(.class == $c)) // empty'
}

# 1. Lancer le terminal s'il n'existe pas (la règle de fenêtre l'envoie dans special:term)
if [ -z "$(client)" ]; then
    kitty --class "$CLASS" bash --rcfile ~/.bashrc >/dev/null 2>&1 &
    disown
    for _ in $(seq 1 50); do
        [ -n "$(client)" ] && break
        sleep 0.1
    done
fi

# 2. Afficher / cacher le workspace spécial sur l'écran actif
hyprctl dispatch togglespecialworkspace term >/dev/null

# 3. S'il est maintenant visible, calculer la géométrie voulue sur cet écran
read -r special x y w h < <(hyprctl monitors -j | jq -r \
    --argjson wp "$WIDTH_PCT" --argjson hd "$HEIGHT_DIV" --argjson gap "$TOP_GAP" '
    .[] | select(.focused) |
    (if (.transform % 2) == 1 then [.height, .width] else [.width, .height] end) as $wh |
    (($wh[0] / .scale | floor) - .reserved[0] - .reserved[2]) as $uw |
    (($wh[1] / .scale | floor) - .reserved[1] - .reserved[3]) as $uh |
    (($uw * $wp / 100) | floor) as $w |
    "\(.specialWorkspace.name) \(.x + .reserved[0] + (($uw - $w) / 2 | floor)) \(.y + .reserved[1] + $gap) \($w) \(($uh / $hd) | floor)"')

[ "$special" = "special:term" ] || exit 0

# 4. Ne déplacer que si nécessaire (évite un saut quand on reste sur le même écran)
read -r cx cy cw ch < <(client | jq -r '"\(.at[0]) \(.at[1]) \(.size[0]) \(.size[1])"')
if [ "$cx $cy $cw $ch" != "$x $y $w $h" ]; then
    hyprctl --batch "dispatch resizewindowpixel exact $w $h,class:^($CLASS)\$ ; dispatch movewindowpixel exact $x $y,class:^($CLASS)\$" >/dev/null
fi
