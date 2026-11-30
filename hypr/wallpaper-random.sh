#!/usr/bin/env bash
# Fond d'écran aléatoire, une image différente par écran, via l'IPC de hyprpaper.
#   wallpaper-random.sh          -> boucle : change toutes les INTERVAL secondes (lancé par exec-once)
#   wallpaper-random.sh --once   -> change une seule fois (raccourci clavier)
# NB : hyprpaper.conf ne doit PAS contenir de bloc wallpaper {} (il bloque les changements par IPC en 0.8.3)
set -u

DIRS=("$HOME/Pictures/wallpapers" "$HOME/Images/wallpaper")
INTERVAL=1800       # secondes entre deux changements (1800 = 30 min, 3600 = 1 h)
FIT=cover           # contain | cover | tile | fill
MAIN_MON=DP-3       # son fond est aussi lié pour le thème rofi (~/.config/rofi/.current_wallpaper)
ROFI_WP="$HOME/.config/rofi/.current_wallpaper"

pick() {
    find "${DIRS[@]}" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) 2>/dev/null \
        | grep -v ',' \
        | shuf -n 1
}

# hyprctl renvoie toujours 0 : on juge sur la réponse (vide = OK, sinon message d'erreur)
apply() {
    local mon img out ok=1
    for mon in $(hyprctl monitors | awk '/^Monitor /{print $2}'); do
        img=$(pick)
        [ -n "$img" ] || continue
        out=$(hyprctl hyprpaper wallpaper "$mon,$img,$FIT" 2>&1)
        if [ -z "$out" ] || ! grep -qi 'err' <<<"$out"; then
            ok=0
            [ "$mon" = "$MAIN_MON" ] && ln -sf "$img" "$ROFI_WP"
        else
            echo "wallpaper-random: $mon: $out" >&2
        fi
    done
    return $ok
}

if [ "${1:-}" = "--once" ]; then
    apply
    exit $?
fi

# Mode boucle : une seule instance à la fois
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/wallpaper-random.lock"
flock -n 9 || exit 0

# Attendre que hyprpaper réponde (lancé en même temps par exec-once)
for _ in $(seq 1 20); do
    apply && break
    sleep 1
done

while sleep "$INTERVAL"; do
    apply
done
