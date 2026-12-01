#!/usr/bin/env bash
# Mode avion : coupe / rétablit le wifi (NetworkManager) et le bluetooth, avec notification.
if [ "$(nmcli radio wifi)" = "enabled" ]; then
    nmcli radio all off
    bluetoothctl power off >/dev/null 2>&1
    notify-send -i airplane-mode "Mode avion" "activé (wifi et bluetooth coupés)"
else
    nmcli radio all on
    bluetoothctl power on >/dev/null 2>&1
    notify-send -i network-wireless "Mode avion" "désactivé"
fi
