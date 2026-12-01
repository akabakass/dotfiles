#!/bin/sh
# usage : vpn.sh up|down|toggle — WireGuard wg0 via NetworkManager (sans sudo, polkit),
# repli sur wg-quick si la connexion NM n'existe pas sur la machine
C=wg0
if nmcli -t -f NAME connection show 2>/dev/null | grep -qx "$C"; then
  up()   { nmcli connection up "$C"; }
  down() { nmcli connection down "$C"; }
else
  up()   { sudo wg-quick up "$C"; }
  down() { sudo wg-quick down "$C"; }
fi

case "$1" in
  up)   up ;;
  down) down ;;
  toggle|"")
    if test -d "/proc/sys/net/ipv4/conf/$C"; then down; else up; fi ;;
  *) echo "usage : $0 up|down|toggle" >&2; exit 2 ;;
esac
rc=$?
pkill -RTMIN+9 waybar
exit $rc
