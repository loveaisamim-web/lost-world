extends RefCounted
class_name GameSettings
## Session-only settings (no save system until Phase 6).
## The Settings menu writes these; the player / joystick / HUD read them.
## Static vars survive scene changes within one run.

static var camera_zoom: float = 1.25
static var joystick_scale: float = 1.0
static var show_fps: bool = false
