#!/bin/sh
# Reconnect the USB gadget when a host has not configured it.
# - No cable (kernel's s2mu005-usb supply says offline): do nothing. Without that
#   supply (older kernel) behave as before.
# - Cable but never configured (a wall charger): back off from 30 s up to 5 min.
G=/sys/kernel/config/usb_gadget/g1
VBUS=${A7_VBUS:-/sys/class/power_supply/s2mu005-usb/online}
n=0
need=3
while sleep 10; do
	[ -d "$G" ] || continue
	if [ -r "$VBUS" ] && [ "$(cat "$VBUS")" = 0 ]; then
		n=0
		need=3
		continue
	fi
	s=$(cat /sys/class/udc/*/state 2>/dev/null | head -n 1)
	if [ "$s" = "configured" ]; then
		n=0
		need=3
		continue
	fi
	n=$((n + 1))
	[ "$n" -ge "$need" ] || continue
	u=$(ls /sys/class/udc 2>/dev/null | head -n 1)
	[ -n "$u" ] || continue
	echo "a7-usb-watch: usb not configured ($s), reconnecting $u"
	echo "" > "$G/UDC" 2>/dev/null || true
	sleep 2
	echo "$u" > "$G/UDC" 2>/dev/null || true
	n=0
	need=$((need * 2))
	[ "$need" -le 30 ] || need=30
done
