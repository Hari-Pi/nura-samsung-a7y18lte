#!/bin/sh
# a7y18lte: at login, put the built-in display back to transform "normal" if it
# came up rotated (seen after power cuts). Runs once per session as the user.
# Only touches outputs whose transform is not "normal"; logs what it did.
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-0}"
sock="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/$WAYLAND_DISPLAY"
i=0
while [ ! -S "$sock" ] && [ $i -lt 60 ]; do sleep 1; i=$((i + 1)); done
[ -S "$sock" ] || { echo "no wayland socket $sock, giving up"; exit 0; }
sleep 8 # let phosh finish its own output setup first

# Respect a user who turned auto-rotation on: then rotation is intended.
lock=$(gsettings get org.gnome.settings-daemon.peripherals.touchscreen orientation-lock 2>/dev/null)
[ "$lock" = "false" ] && { echo "auto-rotate is on, leaving orientation alone"; exit 0; }

wlr-randr | awk '/^[^ ]/{out=$1} /Transform:/{print out, $2}' | while read -r out tr; do
	if [ "$tr" != "normal" ]; then
		echo "output $out transform is $tr, setting normal"
		wlr-randr --output "$out" --transform normal || echo "failed to set $out"
	else
		echo "output $out transform is normal"
	fi
done
exit 0
