#!/usr/bin/env bash
# Calendrier rofi pour l'horloge waybar (mode script de rofi : la fenêtre reste
# ouverte, seul le contenu change à chaque clic).
# Grille cliquable, jours fériés FR, infos sur la date choisie, navigation « ‹ auj. › ».
# Grille toujours complétée à 6 semaines : la ligne de navigation ne bouge pas.
# Même thème que le menu système : clic en dehors / Échap / second clic sur l'heure = fermer.
SELF=$(readlink -f "$0")
THEME="$HOME/.config/waybar/sys-menu.rasi"
FONT="JetBrainsMono Nerd Font Mono 12"
C_DIM='#6c7086'; C_WEEK='#74c7ec'; C_HEAD='#f9e2af'; C_WE='#a6adc8'; C_HOL='#fab387'; C_NAV='#89b4fa'

# ---------- lancement (clic sur l'horloge) ----------
if [ -z "${ROFI_RETV:-}" ]; then
    # un seul calendrier à la fois : un second clic sur l'horloge le ferme
    if pgrep -f "rofi .*-modi calwaybar:" >/dev/null; then
        pkill -f "rofi .*-modi calwaybar:"; exit 0
    fi
    # index de la case du jour dans la grille (8 colonnes : sem + 7 jours, 1 ligne d'en-tête)
    pos=$(( $(date -d "$(date +%Y-%m-01)" +%u) - 1 + $(date +%-d) - 1 ))
    today_idx=$(( 8 + (pos / 7) * 8 + 1 + pos % 7 ))
    exec rofi -show calwaybar -modi "calwaybar:$SELF" -selected-row "$today_idx" \
        -me-select-entry '' -me-accept-entry MousePrimary \
        -config "$THEME" -theme-str "* { font: \"$FONT\"; }
mainbox { width: 440px; children: [ message, listview ]; }
message { padding: 2px 4px 8px 4px; }
textbox { text-color: @text; }
listview { columns: 8; lines: 8; flow: horizontal; fixed-columns: true; fixed-height: true; spacing: 2px; }
element { padding: 5px 0px; border-radius: 6px; }
element-text { horizontal-align: 0.5; }"
fi

# ---------- appelé par rofi : calcule l'état et affiche la grille ----------
today=$(date +%F)
IFS='|' read -r offset sel <<<"${ROFI_DATA:-0|$today}"
if [ "${ROFI_RETV:-0}" = 1 ]; then
    case "${ROFI_INFO:-}" in
        PREVY) offset=$((offset - 12)) ;;
        PREV)  offset=$((offset - 1)) ;;
        NEXT)  offset=$((offset + 1)) ;;
        NEXTY) offset=$((offset + 12)) ;;
        TODAY) offset=0; sel=$today ;;
        ????-??-??) sel=$ROFI_INFO ;;
    esac
fi

# mois affiché : 1 seul appel à date pour l'essentiel
read -r first ndays dow title < <(date -d "$(date +%Y-%m-01) $offset month" '+%Y-%m-01 %-d %u %B_%Y' \
    | { read -r f _ _ t; echo "$f $(date -d "$f +1 month -1 day" +%-d) $(date -d "$f" +%u) $t"; })
ym=${first%-01}; year=${first:0:4}

# jours fériés de l'année affichée (fixes + dépendant de Pâques)
declare -A HOL=(
    ["$year-01-01"]="Jour de l'an" ["$year-05-01"]="Fête du travail" ["$year-05-08"]="Victoire 1945"
    ["$year-07-14"]="Fête nationale" ["$year-08-15"]="Assomption" ["$year-11-01"]="Toussaint"
    ["$year-11-11"]="Armistice 1918" ["$year-12-25"]="Noël" )
y=$year; a=$((y % 19)); b=$((y / 100)); c=$((y % 100)); d=$((b / 4)); e=$((b % 4))
f=$(((b + 8) / 25)); g=$(((b - f + 1) / 3)); h=$(((19 * a + b - d - g + 15) % 30))
i=$((c / 4)); k=$((c % 4)); l=$(((32 + 2 * e + 2 * i - h - k) % 7)); m=$(((a + 11 * h + 22 * l) / 451))
easter=$(printf '%04d-%02d-%02d' "$y" $(((h + l - 7 * m + 114) / 31)) $(((h + l - 7 * m + 114) % 31 + 1)))
while read -r ds name; do HOL[$ds]=$name; done < <(
    date -d "$easter +1 day"  '+%F Lundi de Pâques'
    date -d "$easter +39 day" '+%F Ascension'
    date -d "$easter +50 day" '+%F Lundi de Pentecôte' )

# infos sur la date sélectionnée
read -r sel_s today_s sel_long_rest <<<"$(date -d "$sel" '+%s') $(date -d "$today" +%s) $(date -d "$sel" '+%V|%j|%A %-d %B %Y')"
IFS='|' read -r sel_w sel_j sel_long <<<"$sel_long_rest"
diff=$(( (sel_s - today_s) / 86400 ))
if [ "$diff" -eq 0 ]; then rel="aujourd'hui"
elif [ "$diff" -gt 0 ]; then rel="dans $diff jour$([ "$diff" -gt 1 ] && echo s)"
else rel="il y a $((-diff)) jour$([ "$diff" -lt -1 ] && echo s)"; fi
title=${title//_/ }
mesg="<b>${title^}</b>
${sel_long^}
<span color='$C_DIM'>semaine $((10#$sel_w)) · jour $((10#$sel_j)) · $rel</span>"
# 4e ligne toujours présente (férié ou vide) : rofi garde la hauteur du 1er affichage
mesg+="
<span color='$C_HOL'>${HOL[$sel]:+férié : ${HOL[$sel]}}</span> "

# grille
SEP=$'\x02'
lbl=(); opt=(); urgent=(); n=0   # opt : "info<TAB>ACTION" ou "nonselectable<TAB>true" (NUL impossible en variable bash)
row()  { lbl+=("$1"); opt+=("info"$'\t'"$2"); n=$((n + 1)); }
deco() { lbl+=("$1"); opt+=("nonselectable"$'\t'"true"); n=$((n + 1)); }

deco "<span color='$C_DIM'>sem</span>"
for j in lu ma me je ve sa di; do deco "<span color='$C_HEAD'>$j</span>"; done
dnum=1; pos=1; weeks=0
while [ "$dnum" -le "$ndays" ]; do
    deco "<span color='$C_WEEK'>$(date -d "$ym-$(printf %02d "$dnum")" +%-V)</span>"
    for col in 1 2 3 4 5 6 7; do
        if [ "$pos" -lt "$dow" ] || [ "$dnum" -gt "$ndays" ]; then
            deco " "
        else
            ds="$ym-$(printf %02d "$dnum")"
            if [ -n "${HOL[$ds]:-}" ]; then txt="<span color='$C_HOL'>$dnum</span>"
            elif [ "$col" -ge 6 ]; then txt="<span color='$C_WE'>$dnum</span>"
            else txt="$dnum"; fi
            [ "$ds" = "$today" ] && urgent+=("$n")
            row "$txt" "$ds"
            dnum=$((dnum + 1))
        fi
        pos=$((pos + 1))
    done
    weeks=$((weeks + 1))
done
# grille complétée à 6 semaines : la ligne de navigation reste à la même place
while [ "$weeks" -lt 6 ]; do
    for _ in 1 2 3 4 5 6 7 8; do deco " "; done
    weeks=$((weeks + 1))
done
row "<span color='$C_NAV'>«</span>" PREVY; row "<span color='$C_NAV'>‹</span>" PREV
deco " "; row "<span color='$C_NAV'>auj.</span>" TODAY; deco " "; deco " "
row "<span color='$C_NAV'>›</span>" NEXT; row "<span color='$C_NAV'>»</span>" NEXTY

# sortie pour rofi (séparateur \x02 pour autoriser les retours à la ligne dans le message)
# delim : uniquement au premier appel (rofi le mémorise ensuite)
[ "${ROFI_RETV:-0}" = 0 ] && printf '\0delim\x1f\x02\n'
printf '\0markup-rows\x1ftrue%s' "$SEP"
printf '\0no-custom\x1ftrue%s' "$SEP"
printf '\0keep-selection\x1ftrue%s' "$SEP"
printf '\0data\x1f%s|%s%s' "$offset" "$sel" "$SEP"
[ ${#urgent[@]} -gt 0 ] && printf '\0urgent\x1f%s%s' "$(IFS=,; echo "${urgent[*]}")" "$SEP"
printf '\0message\x1f%s%s' "$mesg" "$SEP"
for ((x = 0; x < n; x++)); do
    printf '%s\0%s\x1f%s%s' "${lbl[x]}" "${opt[x]%%$'\t'*}" "${opt[x]#*$'\t'}" "$SEP"
done
