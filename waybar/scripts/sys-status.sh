#!/usr/bin/env bash
# Indicateur système unique pour waybar : couleur + info la plus importante.
#   sys-status.sh          → JSON pour waybar
#   sys-status.sh --menu   → menu rofi d'actions, centré (alertes en tête, plus grand si alerte)
# Services surveillés : ~/.config/waybar/hosts/<hostname>.units (SYS_UNITS, ODOO_LOG)
HOST_UNITS="$HOME/.config/waybar/hosts/$(hostname).units"
SYS_UNITS=(); ODOO_LOG=""
[ -r "$HOST_UNITS" ] && . "$HOST_UNITS"

APT_CACHE="${XDG_RUNTIME_DIR:-/tmp}/waybar-apt-count"
APT_MAX_AGE=1800   # secondes
MENU_THEME="$HOME/.config/waybar/sys-menu.rasi"
# menu centré (toujours) ; police plus grande si alerte
CENTER_THEME='wrap { children: [ button-close, row, button-close ]; }
row { children: [ button-close, mainbox, button-close ]; }
mainbox { width: 420px; margin: 0px; }'
ALERT_THEME='mainbox { width: 520px; } * { font: "JetBrainsMono Nerd Font 15"; }'

# Nombre de mises à jour, en cache : recalculé si > 30 min ou si le cache apt a changé
apt_count() {
    local pkgcache=/var/cache/apt/pkgcache.bin
    if [ ! -f "$APT_CACHE" ] \
       || [ $(( $(date +%s) - $(stat -c %Y "$APT_CACHE") )) -gt "$APT_MAX_AGE" ] \
       || [ "$pkgcache" -nt "$APT_CACHE" ]; then
        apt-get -s -o Debug::NoLocking=1 full-upgrade 2>/dev/null | grep -c '^Inst ' > "$APT_CACHE"
    fi
    cat "$APT_CACHE"
}

# état de chaque service (même ordre que SYS_UNITS), unités en échec, mises à jour
collect() {
    local u
    states=()
    for u in "${SYS_UNITS[@]}"; do
        states+=("$(systemctl is-active "${u%%|*}" 2>/dev/null)")
    done
    failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)
    ufailed=$(systemctl --user --failed --no-legend --plain 2>/dev/null | wc -l)
    upd=$(apt_count)
}

# lance une commande dans une fenêtre kitty flottante centrée (règle Hyprland sur la classe)
run_term() {
    kitty --class sys-action --title sys-action sh -c "$1" sh "${@:2}" &
}

menu() {
    local -a items=() urgent=() active=() rest=() args=()
    local i unit name short icon st choice u fail_done="" upd_done=""
    collect

    # 1. alertes en tête (rouge) : services arrêtés, unités en échec ; puis mises à jour (jaune)
    for i in "${!SYS_UNITS[@]}"; do
        IFS='|' read -r unit name short icon <<<"${SYS_UNITS[i]}"
        st=${states[i]}
        if [ "$st" != active ]; then
            urgent+=(${#items[@]}); items+=("$icon  Redémarrer $name ($st)")
        else
            rest+=("$icon  Redémarrer $name")
        fi
    done
    if [ $((failed + ufailed)) -gt 0 ]; then
        urgent+=(${#items[@]}); items+=("󰒋  Unités en échec ($((failed + ufailed)))"); fail_done=1
    fi
    if [ "$upd" -gt 0 ]; then
        active+=(${#items[@]}); items+=("󰏗  Mettre à jour ($upd)"); upd_done=1
    fi
    # 2. le reste
    [ -z "$upd_done" ] && items+=("󰏗  Mettre à jour (0)")
    items+=("${rest[@]}")
    [ -n "$ODOO_LOG" ] && items+=("󰡨  Logs Odoo")
    [ -z "$fail_done" ] && items+=("󰒋  Unités en échec")

    args=(-dmenu -i -no-custom -l "${#items[@]}" -selected-row 0
          -me-select-entry '' -me-accept-entry MousePrimary
          -config "$MENU_THEME" -theme-str "$CENTER_THEME")
    [ ${#urgent[@]} -gt 0 ] && args+=(-u "$(IFS=,; echo "${urgent[*]}")" -theme-str "$ALERT_THEME")
    [ ${#active[@]} -gt 0 ] && args+=(-a "$(IFS=,; echo "${active[*]}")")

    choice=$(printf '%s\n' "${items[@]}" | rofi "${args[@]}")
    case "$choice" in
        *"Mettre à jour"*)
            run_term 'sudo apt update && sudo apt full-upgrade; rm -f "$1"; pkill -RTMIN+8 waybar; echo; read -p "Entrée pour fermer " _' "$APT_CACHE" ;;
        *"Logs Odoo"*)
            run_term 'sudo tail -n 200 -f "$1"' "$ODOO_LOG" ;;
        *"Unités en échec"*)
            run_term 'echo "== système"; systemctl --failed --no-pager; echo; echo "== utilisateur"; systemctl --user --failed --no-pager; echo; read -p "Entrée pour fermer " _' ;;
        *"Redémarrer "*)
            for u in "${SYS_UNITS[@]}"; do
                IFS='|' read -r unit name short icon <<<"$u"
                case "$choice" in
                    *"Redémarrer $name"*)
                        run_term 'sudo systemctl restart "$1"; systemctl status --no-pager "$1" | head -5; pkill -RTMIN+8 waybar; echo; read -p "Entrée pour fermer " _' "$unit"
                        break ;;
                esac
            done ;;
    esac
}

status() {
    local i unit name short icon st cls text tip=""
    local -a alerts=()
    collect

    cls=ok
    for i in "${!SYS_UNITS[@]}"; do
        IFS='|' read -r unit name short icon <<<"${SYS_UNITS[i]}"
        st=${states[i]}
        tip+="$name : $st\\n"
        case $st in
            active) ;;
            activating|reloading) alerts+=("$short"); [ "$cls" = ok ] && cls=warn ;;
            *) alerts+=("$short"); cls=down ;;
        esac
    done
    if [ $((failed + ufailed)) -gt 0 ]; then
        alerts+=("$((failed + ufailed))"); cls=down
    fi

    if [ ${#alerts[@]} -gt 0 ]; then
        text="󰒋 ${alerts[*]}"
    elif [ "$upd" -gt 0 ]; then
        text="󰒋 󰏗 $upd"; cls=pending
    else
        text="󰒋"
    fi

    tip+="Unités en échec : $failed système, $ufailed utilisateur\\nMises à jour : $upd\\n\\nClic : actions"
    printf '{"text":"%s","tooltip":"%s","class":"%s"}\n' "$text" "$tip" "$cls"
}

case "${1:-}" in
    --menu) menu ;;
    *)      status ;;
esac
