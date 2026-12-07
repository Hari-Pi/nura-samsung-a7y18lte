# Login shells: same choice as the user environment generator.
if [ -z "$GSK_RENDERER" ] && [ -r /usr/libexec/a7y18lte/a7-gsk-renderer.sh ]; then
	. /usr/libexec/a7y18lte/a7-gsk-renderer.sh
	GSK_RENDERER=$(a7_gsk_renderer)
	export GSK_RENDERER
fi