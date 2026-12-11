class_name UpdateInstaller
extends RefCounted
## LOST WORLD — thin wrapper around the LostWorldUpdater Android plugin.
##
## On Android (real release build) the plugin singleton "LostWorldUpdater"
## is registered by the v2 Android plugin (addons/LostWorldUpdater).
## It does two things GDScript cannot do on its own:
##   1. Check / open the "Install unknown apps" permission for this app.
##   2. Hand a downloaded APK to Android's installer (FileProvider +
##      ACTION_VIEW) so Android installs it as an UPDATE.
##
## On desktop / editor / web the plugin does not exist: every method then
## returns an "unavailable" result instead of crashing. Tests rely on this.
##
## HONEST LIMITS (see DEVELOPMENT_STATUS.md, In-App Update section):
## - Android still shows its own Install confirmation screen once per
##   update. There is no fully silent install for sideloaded apps; the
##   user taps Install once. That is Android's rule, not a bug.
## - The install only succeeds as an UPDATE (keeping save data) when the
##   new APK has the SAME package name, the SAME signing keystore, and a
##   HIGHER version code. Otherwise Android refuses with
##   INSTALL_FAILED_UPDATE_INCOMPATIBLE and the user must uninstall first.

const PLUGIN_NAME: String = "LostWorldUpdater"


static func is_android() -> bool:
	return OS.has_feature("android")


static func has_plugin() -> bool:
	return Engine.has_singleton(PLUGIN_NAME)


static func _plugin() -> Object:
	if Engine.has_singleton(PLUGIN_NAME):
		return Engine.get_singleton(PLUGIN_NAME)
	return null


## True when Android will let this app trigger an APK install right now.
## On Android 8+ this is the per-app "Install unknown apps" switch.
## On older Android / non-Android builds it returns true (nothing to ask).
static func is_install_allowed() -> bool:
	var p: Object = _plugin()
	if p == null:
		return false
	var r: Variant = p.call("isInstallUnknownAppsAllowed")
	return bool(r)


## Opens the system screen where the user allows "Install unknown apps"
## for LOST WORLD. Returns false when there is no plugin to do it with.
static func open_permission_settings() -> bool:
	var p: Object = _plugin()
	if p == null:
		return false
	p.call("openInstallPermissionSettings")
	return true


## Hands the downloaded APK at absolute path `apk_path` to Android's
## installer. Returns "ok" when the installer was started, otherwise an
## error string starting with "error:". The game is backgrounded while
## the system installer is on screen — that is expected Android behaviour.
static func install_apk(apk_path: String) -> String:
	var p: Object = _plugin()
	if p == null:
		return "error: install plugin not present (not an Android release build)"
	if apk_path.is_empty():
		return "error: empty APK path"
	if not FileAccess.file_exists(apk_path):
		return "error: APK file not found: " + apk_path
	var r: Variant = p.call("installApk", apk_path)
	var s: String = str(r)
	if s == "ok" or s.is_empty():
		return "ok"
	return s
