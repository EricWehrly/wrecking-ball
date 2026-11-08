extends RefCounted
## Capture setup (screenshot.sh via CAPTURE_SETUP_SCRIPT): opens the build menu so the capture shows
## the inside-the-ball shot after the blend has finished.


func setup(_scene: Node) -> Variant:
	BogInput.set_build_menu_open(true)
	return null
