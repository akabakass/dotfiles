#!/usr/bin/env bash
# Menu bluetooth rofi (clic sur le module bluetooth waybar, bouton du centre de notifications).
# Reprise de rofi-bluetooth (Nick Clyde, clydedroid) — wofi remplacé par rofi, même thème
# centré que le menu système. Dépend de bluetoothctl (bluez).

divider="---------"
goback="Retour"
THEME="$HOME/.config/waybar/sys-menu.rasi"
CENTER_THEME='wrap { children: [ button-close, row, button-close ]; }
row { children: [ button-close, mainbox, button-close ]; }
mainbox { width: 420px; margin: 0px; children: [ message, listview ]; }
message { padding: 2px 6px 8px 6px; }
textbox { text-color: @blue; }'

# menu rofi : $1 = titre affiché
rofi_menu() {
    rofi -dmenu -i -no-custom -me-select-entry '' -me-accept-entry MousePrimary \
        -config "$THEME" -theme-str "$CENTER_THEME" -mesg "$1"
}

power_on()        { bluetoothctl show | grep -q "Powered: yes"; }
scan_on()         { if bluetoothctl show | grep -q "Discovering: yes"; then echo "Recherche : oui"; return 0; else echo "Recherche : non"; return 1; fi; }
pairable_on()     { if bluetoothctl show | grep -q "Pairable: yes"; then echo "Appairable : oui"; return 0; else echo "Appairable : non"; return 1; fi; }
discoverable_on() { if bluetoothctl show | grep -q "Discoverable: yes"; then echo "Visible : oui"; return 0; else echo "Visible : non"; return 1; fi; }
device_connected(){ bluetoothctl info "$1" | grep -q "Connected: yes"; }
device_paired()   { if bluetoothctl info "$1" | grep -q "Paired: yes"; then echo "Appairé : oui"; return 0; else echo "Appairé : non"; return 1; fi; }
device_trusted()  { if bluetoothctl info "$1" | grep -q "Trusted: yes"; then echo "De confiance : oui"; return 0; else echo "De confiance : non"; return 1; fi; }

toggle_power() {
    if power_on; then
        bluetoothctl power off
    else
        if rfkill list bluetooth | grep -q 'blocked: yes'; then
            rfkill unblock bluetooth && sleep 3
        fi
        bluetoothctl power on
    fi
    show_menu
}

toggle_scan() {
    if scan_on >/dev/null; then
        pkill -f "bluetoothctl scan on"
        bluetoothctl scan off
    else
        bluetoothctl scan on &
        notify-send -i bluetooth "Bluetooth" "Recherche d'appareils (5 s)…"
        sleep 5
    fi
    show_menu
}

toggle_pairable()     { if pairable_on >/dev/null; then bluetoothctl pairable off; else bluetoothctl pairable on; fi; show_menu; }
toggle_discoverable() { if discoverable_on >/dev/null; then bluetoothctl discoverable off; else bluetoothctl discoverable on; fi; show_menu; }
toggle_connection()   { if device_connected "$1"; then bluetoothctl disconnect "$1"; else bluetoothctl connect "$1"; fi; device_menu "$device"; }
toggle_paired()       { if device_paired "$1" >/dev/null; then bluetoothctl remove "$1"; else bluetoothctl pair "$1"; fi; device_menu "$device"; }
toggle_trust()        { if device_trusted "$1" >/dev/null; then bluetoothctl untrust "$1"; else bluetoothctl trust "$1"; fi; device_menu "$device"; }

# sous-menu d'un appareil : connecter, appairer, faire confiance
device_menu() {
    device=$1
    local device_name mac connected paired trusted options chosen
    device_name=$(echo "$device" | cut -d ' ' -f 3-)
    mac=$(echo "$device" | cut -d ' ' -f 2)

    if device_connected "$mac"; then connected="Connecté : oui"; else connected="Connecté : non"; fi
    paired=$(device_paired "$mac")
    trusted=$(device_trusted "$mac")
    options="$connected\n$paired\n$trusted\n$divider\n$goback"

    chosen="$(echo -e "$options" | rofi_menu "$device_name")"
    case "$chosen" in
        "" | "$divider") ;;
        "$connected") toggle_connection "$mac" ;;
        "$paired")    toggle_paired "$mac" ;;
        "$trusted")   toggle_trust "$mac" ;;
        "$goback")    show_menu ;;
    esac
}

# menu principal : appareils connus + état du contrôleur
show_menu() {
    local power devices scan pairable discoverable options chosen
    if power_on; then
        power="Alimentation : oui"
        devices=$(bluetoothctl devices | grep Device | cut -d ' ' -f 3-)
        scan=$(scan_on)
        pairable=$(pairable_on)
        discoverable=$(discoverable_on)
        options="$devices\n$divider\n$power\n$scan\n$pairable\n$discoverable"
    else
        power="Alimentation : non"
        options="$power"
    fi

    chosen="$(echo -e "$options" | rofi_menu "Bluetooth")"
    case "$chosen" in
        "" | "$divider") ;;
        "$power")        toggle_power ;;
        "$scan")         toggle_scan ;;
        "$discoverable") toggle_discoverable ;;
        "$pairable")     toggle_pairable ;;
        *)
            device=$(bluetoothctl devices | grep -F "$chosen")
            [ -n "$device" ] && device_menu "$device"
            ;;
    esac
}

show_menu
