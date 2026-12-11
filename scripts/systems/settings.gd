extends RefCounted
class_name GameSettings
## Session-only settings (no save system until Phase 6).
## The Settings menu writes these; the player / joystick / HUD read them.
## Static vars survive scene changes within one run.

## Camera & World Visibility (2026-12-11): default zoom 0.85, measured in
## the real engine at 1280x720 — 1506x847 world units visible (47x26 tiles)
## with Ari 41px tall on screen. Zoom 1.25 was too close (only 32x18
## tiles); 0.75 made Ari only 36px tall. Allowed range 0.6-1.25.
static var camera_zoom: float = 0.85
const CAMERA_ZOOM_MIN := 0.6
const CAMERA_ZOOM_MAX := 1.25
static var joystick_scale: float = 1.0
static var show_fps: bool = false
## Phase 4: NEW GAME sets this; the map plays the shipwreck stand-up
## scene once, then clears it. Static vars survive scene changes.
static var play_shipwreck_intro: bool = false
