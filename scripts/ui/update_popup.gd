class_name UpdatePopup
extends PanelContainer
## LOST WORLD — in-app update popup (built in code, no .tscn).
##
## Used on the Main Menu (auto-check on launch) and from Settings
## (manual "Check for Updates"). All install work happens inside the
## game — no browser is ever opened by this popup.
##
## States: AVAILABLE -> (PERMISSION?) -> DOWNLOADING -> READY ->
## INSTALLING. Any failure lands in ERROR with a plain-language message
## and a Retry button. "Later" dismisses for this session only.

var _updater: AppUpdater = null
var _title: Label = null
var _body: Label = null
var _status: Label = null
var _progress: ProgressBar = null
var _percent: Label = null
var _btn_update: Button = null
var _btn_later: Button = null
var _btn_cancel: Button = null
var _btn_install: Button = null
var _btn_settings: Button = null
var _btn_allowed: Button = null
var _btn_retry: Button = null
var _btn_close: Button = null
var _permission_pending: bool = false


# NOTE: the UI is built in _init(), not _ready(). A node's _ready does
# NOT run immediately when it is added during SceneTree._initialize()
# (verified 2026-12-11: ready_ran=false right after add_child), so any
# caller that creates the popup and shows it in the same frame would hit
# Nil labels. Building in _init() makes show_*() safe from the first call.
func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 0.5
	anchor_top = 0.5
	anchor_right = 0.5
	anchor_bottom = 0.5
	offset_left = -320
	offset_top = -210
	offset_right = 320
	offset_bottom = 210
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.10, 0.98)
	style.border_color = Color(0.16, 0.50, 0.44)
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	_title = _make_label("", 26, Color(0.50, 0.85, 0.41), true)
	v.add_child(_title)
	_body = _make_label("", 18, Color(0.95, 0.95, 0.95), false)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_body)
	_progress = ProgressBar.new()
	_progress.min_value = 0
	_progress.max_value = 100
	_progress.value = 0
	_progress.custom_minimum_size = Vector2(0, 28)
	_progress.show_percentage = false
	v.add_child(_progress)
	_percent = _make_label("", 16, Color(0.75, 0.75, 0.75), true)
	v.add_child(_percent)
	_status = _make_label("", 16, Color(0.75, 0.75, 0.75), false)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	_btn_update = _make_button("Update Now", v, _on_update_now)
	_btn_later = _make_button("Later", v, _on_later)
	_btn_cancel = _make_button("Cancel Download", v, _on_cancel)
	_btn_install = _make_button("Install Now", v, _on_install_now)
	_btn_settings = _make_button("Open Settings", v, _on_open_settings)
	_btn_allowed = _make_button("I Allowed It — Continue", v, _on_allowed_continue)
	_btn_retry = _make_button("Retry", v, _on_retry)
	_btn_close = _make_button("Close", v, _on_close)


func _make_label(text: String, size: int, color: Color, centered: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _make_button(text: String, parent: Control, callable: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(callable)
	parent.add_child(b)
	return b


func setup(updater: AppUpdater) -> void:
	_updater = updater
	updater.download_progress.connect(_on_download_progress)
	updater.download_completed.connect(_on_download_completed)
	updater.download_failed.connect(_on_download_failed)


func _show_only(buttons: Array[Button]) -> void:
	for b in [_btn_update, _btn_later, _btn_cancel, _btn_install,
			_btn_settings, _btn_allowed, _btn_retry, _btn_close]:
		b.visible = buttons.has(b)
	_progress.visible = buttons.has(_btn_cancel)


func show_available(info: Dictionary) -> void:
	var vname: String = str(info.get("version_name", ""))
	var vcode: int = int(info.get("version_code", -1))
	var vtext: String = vname
	if vcode >= 0:
		vtext += " (code %d)" % vcode
	_title.text = "New Update Available"
	_body.text = "Version %s is ready.\nYou have %s (code %d).\n\nThe update downloads inside the game — no browser." % [
		vtext, AppVersion.VERSION_NAME, AppVersion.VERSION_CODE]
	_status.text = ""
	_percent.text = ""
	_show_only([_btn_update, _btn_later])
	visible = true


func show_up_to_date() -> void:
	_title.text = "No Update Available"
	_body.text = "You are up to date — version %s (code %d)." % [
		AppVersion.VERSION_NAME, AppVersion.VERSION_CODE]
	_status.text = ""
	_percent.text = ""
	_show_only([_btn_close])
	visible = true


func show_check_error(message: String) -> void:
	_title.text = "Could Not Check for Updates"
	_body.text = message
	_status.text = "Your game is fine — nothing was changed."
	_percent.text = ""
	_show_only([_btn_retry, _btn_close])
	visible = true


func show_downloading() -> void:
	_title.text = "Downloading Update…"
	_body.text = "Keep the game open until the download finishes."
	_status.text = ""
	_percent.text = "0%"
	_progress.value = 0
	_show_only([_btn_cancel])
	visible = true


func _show_permission() -> void:
	_permission_pending = true
	_title.text = "Permission Needed"
	_body.text = "Android needs your permission once: allow LOST WORLD to install apps (\"Install unknown apps\").\n\nTap Open Settings, turn it on, come back here, and tap \"I Allowed It\"."
	_status.text = ""
	_percent.text = ""
	_show_only([_btn_settings, _btn_allowed, _btn_later])
	visible = true


func _show_ready() -> void:
	_title.text = "Download Complete"
	_body.text = "The update is downloaded and checked.\n\nTap Install Now. Android will show its Install screen once — tap Install there. The game will close while it installs, then open the new version."
	_status.text = ""
	_percent.text = ""
	_show_only([_btn_install, _btn_later])
	visible = true


func _show_error(message: String) -> void:
	_title.text = "Update Failed"
	_body.text = message
	_status.text = "Your installed game is untouched — try again."
	_percent.text = ""
	_show_only([_btn_retry, _btn_close])
	visible = true


# --- Button handlers ---------------------------------------------------------

func _on_update_now() -> void:
	if _updater == null:
		return
	# On a real Android build, check the install permission FIRST so we
	# do not waste a download the installer could never use.
	if UpdateInstaller.is_android() and UpdateInstaller.has_plugin() and not UpdateInstaller.is_install_allowed():
		_show_permission()
		return
	show_downloading()
	_updater.start_download()


func _on_allowed_continue() -> void:
	_permission_pending = false
	if UpdateInstaller.is_android() and UpdateInstaller.has_plugin() and not UpdateInstaller.is_install_allowed():
		_status.text = "Still not allowed — check the switch in Settings and try again."
		return
	show_downloading()
	_updater.start_download()


func _on_open_settings() -> void:
	UpdateInstaller.open_permission_settings()


func _on_install_now() -> void:
	if _updater == null:
		return
	_title.text = "Installing…"
	_body.text = "Opening Android's installer. The game will close — tap Install on the Android screen."
	_show_only([])
	var result: String = _updater.install_downloaded()
	if result != "ok":
		_show_error(result)


func _on_later() -> void:
	if _updater != null:
		_updater.dismiss_update()
	visible = false


func _on_cancel() -> void:
	if _updater != null:
		_updater.cancel_download()
	visible = false


func _on_retry() -> void:
	if _updater == null:
		return
	_title.text = "Checking for Updates…"
	_body.text = ""
	_status.text = ""
	_show_only([])
	visible = true
	_updater.check_for_updates()


func _on_close() -> void:
	visible = false


# --- Updater signals ---------------------------------------------------------

func _on_download_progress(downloaded: int, total: int) -> void:
	if total > 0:
		var pct: float = 100.0 * float(downloaded) / float(total)
		_progress.value = pct
		_percent.text = "%d%% — %.1f MB of %.1f MB" % [int(pct), downloaded / 1048576.0, total / 1048576.0]
	else:
		_percent.text = "%.1f MB downloaded…" % (downloaded / 1048576.0)


func _on_download_completed(_path: String) -> void:
	_show_ready()


func _on_download_failed(reason: String) -> void:
	_show_error(reason)
