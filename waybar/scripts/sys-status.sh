#!/usr/bin/env bash
# Indicateur système unique pour waybar : couleur + info la plus importante.
#   sys-status.sh          → JSON pour waybar
#   sys-status.sh --menu   → menu rofi d'actions (alertes en tête, centré si alerte)
PG_UNIT=postgresql@18-main.service
ODOO_UNIT=odoo-dev.service
APT_CACHE="${XDG_RUNTIME_DIR:-/tmp}/waybar-apt-count"
APT_MAX_AGE=1800   # secondes
MENU_THEME="$HOME/.config/waybar/sys-menu.rasi"
# variante centrée et plus grande, utilisée quand il y a une alerte
CENTER_THEME='wrap { children: [ button-close, row, button-close ]; }
row { children: [ button-close, mainbox, button-close ]; }
mainbox { width: 520px; margin: 0px; }
* { font: "JetBrainsMono Nerd Font 15"; }'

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

collect() {
    pg=$(systemctl is-active "$PG_UNIT" 2>/dev/null)
    odoo=$(systemctl is-active "$ODOO_UNIT" 2>/dev/null)
    failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)
    ufailed=$(systemctl --user --failed --no-legend --plain 2>/dev/null | wc -l)
    upd=$(apt_count)
}

# lance une commande dans une fenêtre kitty flottante centrée (règle Hyprland sur la classe)
run_term() {
    kitty --class sys-action --title sys-action sh -c "$1" sh "${@:2}" &
}

menu() {
    local -a items=() urgent=() active=() args=()
    local i_pg="" i_odoo="" i_fail="" i_upd="" choice
    collect

    # 1. alertes en tête (rouge), puis mises à jour (jaune)
    if [ "$pg" != active ];   then urgent+=(${#items[@]}); items+=("  Redémarrer PostgreSQL ($pg)"); i_pg=1; fi
    if [ "$odoo" != active ]; then urgent+=(${#items[@]}); items+=("󰡨  Redémarrer Odoo ($odoo)"); i_odoo=1; fi
    if [ $((failed + ufailed)) -gt 0 ]; then urgent+=(${#items[@]}); items+=("󰒋  Unités en échec ($((failed + ufailed)))"); i_fail=1; fi
    if [ "$upd" -gt 0 ];      then active+=(${#items[@]}); items+=("󰏗  Mettre à jour ($upd)"); i_upd=1; fi
    # 2. le reste
    [ -z "$i_upd" ]  && items+=("󰏗  Mettre à jour (0)")
    [ -z "$i_pg" ]   && items+=("  Redémarrer PostgreSQL")
    [ -z "$i_odoo" ] && items+=("󰡨  Redémarrer Odoo")
    items+=("󰡨  Logs Odoo")
    [ -z "$i_fail" ] && items+=("󰒋  Unités en échec")

    args=(-dmenu -i -no-custom -l "${#items[@]}" -selected-row 0
          -me-select-entry '' -me-accept-entry MousePrimary
          -config "$MENU_THEME")
    [ ${#urgent[@]} -gt 0 ] && args+=(-u "$(IFS=,; echo "${urgent[*]}")" -theme-str "$CENTER_THEME")
    [ ${#active[@]} -gt 0 ] && args+=(-a "$(IFS=,; echo "${active[*]}")")

    choice=$(printf '%s\n' "${items[@]}" | rofi "${args[@]}")
    case "$choice" in
        *"Mettre à jour"*)
            run_term 'sudo apt update && sudo apt full-upgrade; rm -f "$1"; pkill -RTMIN+8 waybar; echo; read -p "Entrée pour fermer " _' "$APT_CACHE" ;;
        *"Redémarrer PostgreSQL"*)
            run_term 'sudo systemctl restart "$1"; systemctl status --no-pager "$1" | head -5; pkill -RTMIN+8 waybar; echo; read -p "Entrée pour fermer " _' "$PG_UNIT" ;;
        *"Redémarrer Odoo"*)
            run_term 'sudo systemctl restart "$1"; systemctl status --no-pager "$1" | head -5; pkill -RTMIN+8 waybar; echo; read -p "Entrée pour fermer " _' "$ODOO_UNIT" ;;
        *"Logs Odoo"*)
            run_term 'sudo tail -n 200 -f /var/log/odoo/odoo-server.log' ;;
        *"Unités en échec"*)
            run_term 'echo "== système"; systemctl --failed --no-pager; echo; echo "== utilisateur"; systemctl --user --failed --no-pager; echo; read -p "Entrée pour fermer " _' ;;
    esac
}

status() {
    local cls text tip name st
    local -a alerts=()
    collect

    cls=ok
    for pair in "PG:$pg" "Odoo:$odoo"; do
        name=${pair%%:*}; st=${pair#*:}
        case $st in
            active) ;;
            activating|reloading) alerts+=("$name"); [ "$cls" = ok ] && cls=warn ;;
            *) alerts+=("$name"); cls=down ;;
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

    tip="PostgreSQL : $pg\\nOdoo : $odoo\\nUnités en échec : $failed système, $ufailed utilisateur\\nMises à jour : $upd\\n\\nClic : actions"
    printf '{"text":"%s","tooltip":"%s","class":"%s"}\n' "$text" "$tip" "$cls"
}

case "${1:-}" in
    --menu) menu ;;
    *)      status ;;
esac
