#!/usr/bin/env bash
# Menu alimentation (bouton du centre de notifications swaync) — même thème que le menu système.
# Confirmation avant redémarrage / extinction.
THEME="$HOME/.config/waybar/sys-menu.rasi"
ARGS=(-dmenu -i -no-custom -selected-row 0 -me-select-entry '' -me-accept-entry MousePrimary -config "$THEME")

confirm() {   # $1 = action affichée
    [ "$(printf '%s\n' "Annuler" "$1" | rofi "${ARGS[@]}" -l 2)" = "$1" ]
}

choice=$(printf '%s\n' \
    "󰌾  Verrouiller" \
    "󰤄  Mettre en veille" \
    "󰍃  Se déconnecter" \
    "󰜉  Redémarrer" \
    "󰐥  Éteindre" \
    | rofi "${ARGS[@]}" -l 5)

case "$choice" in
    *Verrouiller*)       loginctl lock-session ;;
    *"Mettre en veille"*) systemctl suspend ;;
    *"Se déconnecter"*)  confirm "󰍃  Confirmer la déconnexion" && hyprctl dispatch exit ;;
    *Redémarrer*)        confirm "󰜉  Confirmer le redémarrage" && systemctl reboot ;;
    *Éteindre*)          confirm "󰐥  Confirmer l'extinction" && systemctl poweroff ;;
esac
