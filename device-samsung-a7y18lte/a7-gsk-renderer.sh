# Shared check: prints "gl" if the installed Mesa has the Mali-G71
# derivative fix, else "cairo". The marker is a log string the fix adds.
a7_gsk_renderer() {
	for f in /usr/lib/libgallium-*.so; do
		[ -f "$f" ] || continue
		if grep -qF "G71 has no cross-lane reads" "$f" 2>/dev/null; then
			echo gl
			return
		fi
	done
	echo cairo
}