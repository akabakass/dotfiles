#!/usr/bin/env bash
set -u
# Capture flameshot « en place » sur tous les écrans (commun jc-tubs / jc-T460)
# Taille des boutons flameshot = hauteur de ligne de la police Qt x 2.2 (pas d'option de config)
FS_FONT_DPI=72

# zone couverte par tous les écrans branchés (coordonnées logiques : rotation et échelle comprises)
read -r bx by bw bh < <(hyprctl monitors -j | jq -r '
  map({x, y,
       w: ((if (.transform % 2) == 1 then .height else .width end) / .scale | floor),
       h: ((if (.transform % 2) == 1 then .width else .height end) / .scale | floor)})
  | (map(.x) | min) as $x0 | (map(.y) | min) as $y0
  | (map(.x + .w) | max) as $x1 | (map(.y + .h) | max) as $y1
  | "\($x0) \($y0) \($x1 - $x0) \($y1 - $y0)"')

pos=$(hyprctl cursorpos)
x=${pos%%,*}
y=${pos##*, }

QT_FONT_DPI=$FS_FONT_DPI flameshot gui &
for _ in $(seq 1 40); do
    if hyprctl clients -j | jq -e 'any(.[]; .class == "flameshot")' >/dev/null; then
        hyprctl --batch "dispatch resizewindowpixel exact $bw $bh,class:^(flameshot)\$ ; dispatch movewindowpixel exact $bx $by,class:^(flameshot)\$" >/dev/null
        sleep 0.1
        hyprctl dispatch movecursor "$x" "$y" >/dev/null
        break
    fi
    sleep 0.05
done
