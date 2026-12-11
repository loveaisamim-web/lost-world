class_name AppUpdater
extends Node
## LOST WORLD — in-app update checker + downloader (no browser).
##
## Flow:
##   1. check_for_updates() asks the GitHub Releases API for the latest
##      release of loveaisamim-web/lost-world, in the background.
##   2. The release is an UPDATE only when its VERSION_CODE (a line in
##      the release body, e.g. "VERSION_CODE: 7") is HIGHER than
##      AppVersion.VERSION_CODE. The tag string alone is never trusted.
##   3. If newer, signal update_available fires; the popup offers
##      [Update Now] / [Later]. Update Now downloads the release's .apk
##      asset INSIDE the game (HTTPRequest -> user://updates/) with a
##      progress bar, verifies it (size + APK zip magic), then hands it
##      to UpdateInstaller, which triggers Android's installer.
##   4. If the "Install unknown apps" permission is missing, the popup
##      sends the user to the system settings screen to allow it once,
##      then they tap Update Now again.
##
## Failures (no internet, bad JSON, interrupted download, corrupt APK)
## never crash the game and never touch the installed game — they end in
## the ERROR state with a message the popup can show.
##
## TEST MODE: set mock_release_json (a fake GitHub API response) and
## mock_mode = true to test check logic without the network; set
## mock_apk_bytes to test the download path without the network.

signal check_completed(available: bool, info: Dictionary)
signal download_progress(downloaded_bytes: int, total_bytes: int)
signal download_completed(apk_path: String)
signal download_failed(reason: String)
signal install_started()

enum State { IDLE, CHECKING, AVAILABLE, DOWNLOADING, READY_TO_INSTALL, INSTALLING, ERROR, UP_TO_DATE }

const RELEASES_API_URL: String = "https://api.github.com/repos/loveaisamim-web/lost-world/releases/latest"
const UPDATE_DIR: String = "user://updates"
const APK_FILE_NAME: String = "lost-world-release.apk"

var state: int = State.IDLE
var pending_info: Dictionary = {}
var dismissed_code: int = -1
var last_error: String = ""
var mock_mode: bool = false
var mock_release_json: String = ""
var mock_apk_bytes: PackedByteArray = PackedByteArray()

var _check_http: HTTPRequest = null
var _dl_http: HTTPRequest = null
var _dl_total: int = -1
var _dl_last_emitted: int = -1


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(UPDATE_DIR)


## --- Pure helpers (unit-tested, no network) --------------------------------

## Parses one GitHub "latest release" JSON document.
## Returns {ok, version_code (-1 if unknown), version_name, tag,
## apk_url, apk_size (-1 if unknown), body}.
static func parse_release_json(json_text: String) -> Dictionary:
	var out: Dictionary = {"ok": false, "version_code": -1, "version_name": "",
		"tag": "", "apk_url": "", "apk_size": -1, "body": ""}
	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Dictionary):
		return out
	var doc: Dictionary = parsed
	out["tag"] = str(doc.get("tag_name", ""))
	out["body"] = str(doc.get("body", ""))
	# Primary source: "VERSION_CODE: <n>" line in the release body.
	var code_rx := RegEx.new()
	code_rx.compile("VERSION_CODE:\\s*(\\d+)")
	var m: RegExMatch = code_rx.search(out["body"])
	if m != null:
		out["version_code"] = int(m.get_string(1))
	var name_rx := RegEx.new()
	name_rx.compile("VERSION_NAME:\\s*([0-9]+\\.[0-9]+)")
	var mn: RegExMatch = name_rx.search(out["body"])
	if mn != null:
		out["version_name"] = mn.get_string(1)
	# Fallback: version name from the tag, e.g. v1.5-update-3 -> "1.5".
	if out["version_name"] == "":
		var tag_rx := RegEx.new()
		tag_rx.compile("^v([0-9]+\\.[0-9]+)")
		var mt: RegExMatch = tag_rx.search(out["tag"])
		if mt != null:
			out["version_name"] = mt.get_string(1)
	# APK asset: first asset whose name ends in .apk.
	var assets: Variant = doc.get("assets", [])
	if assets is Array:
		for asset in assets:
			if not (asset is Dictionary):
				continue
			var aname: String = str(asset.get("name", ""))
			if aname.to_lower().ends_with(".apk"):
				out["apk_url"] = str(asset.get("browser_download_url", ""))
				out["apk_size"] = int(asset.get("size", -1))
				break
	out["ok"] = out["tag"] != "" and out["apk_url"] != ""
	return out


## Compare dotted version names ("1.5" vs "1.6"): -1 / 0 / +1.
static func compare_version_names(a: String, b: String) -> int:
	var pa: PackedStringArray = a.split(".")
	var pb: PackedStringArray = b.split(".")
	var n: int = maxi(pa.size(), pb.size())
	for i in n:
		var va: int = int(pa[i]) if i < pa.size() and pa[i].is_valid_int() else 0
		var vb: int = int(pb[i]) if i < pb.size() and pb[i].is_valid_int() else 0
		if va < vb:
			return -1
		if va > vb:
			return 1
	return 0


## True only when the remote release is really newer than this build.
## Version code wins; version name is the fallback when the release body
## has no VERSION_CODE line. A release with neither is never an update.
static func is_newer(info: Dictionary, current_code: int, current_name: String) -> bool:
	var remote_code: int = int(info.get("version_code", -1))
	if remote_code >= 0:
		return remote_code > current_code
	var remote_name: String = str(info.get("version_name", ""))
	if remote_name == "":
		return false
	return compare_version_names(remote_name, current_name) > 0


## --- Check ------------------------------------------------------------------

func check_for_updates() -> void:
	if state == State.CHECKING or state == State.DOWNLOADING:
		return
	state = State.CHECKING
	last_error = ""
	if mock_mode:
		_finish_check(mock_release_json)
		return
	_check_http = HTTPRequest.new()
	_check_http.timeout = 15
	add_child(_check_http)
	_check_http.request_completed.connect(_on_check_completed)
	var err: Error = _check_http.request(RELEASES_API_URL,
		["Accept: application/vnd.github+json", "User-Agent: LOST-WORLD-Updater"])
	if err != OK:
		_fail_check("Could not start the update check (error %d)." % err)


func _on_check_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:
		_fail_check("Update check failed (GitHub answered %d). Check your internet and try again." % response_code)
		return
	_finish_check(body.get_string_from_utf8())


func _finish_check(json_text: String) -> void:
	var info: Dictionary = parse_release_json(json_text)
	if not bool(info.get("ok", false)):
		_fail_check("Update check failed (the release info was unreadable).")
		return
	pending_info = info
	if is_newer(info, AppVersion.VERSION_CODE, AppVersion.VERSION_NAME):
		state = State.AVAILABLE
		check_completed.emit(true, info)
	else:
		state = State.UP_TO_DATE
		check_completed.emit(false, info)


func _fail_check(reason: String) -> void:
	state = State.ERROR
	last_error = reason
	pending_info = {}
	check_completed.emit(false, {"error": reason})


## --- Download ---------------------------------------------------------------

func apk_path() -> String:
	return UPDATE_DIR + "/" + APK_FILE_NAME


func start_download() -> void:
	if state != State.AVAILABLE:
		return
	var url: String = str(pending_info.get("apk_url", ""))
	if url == "":
		state = State.ERROR
		last_error = "No APK file in the latest release."
		download_failed.emit(last_error)
		return
	state = State.DOWNLOADING
	_dl_total = int(pending_info.get("apk_size", -1))
	_dl_last_emitted = -1
	if mock_mode and mock_apk_bytes.size() > 0:
		# Test path: write the fake APK bytes, emit progress, finish.
		var f := FileAccess.open(apk_path(), FileAccess.WRITE)
		if f == null:
			_fail_download("Could not write the update file.")
			return
		f.store_buffer(mock_apk_bytes)
		f.close()
		download_progress.emit(mock_apk_bytes.size(), mock_apk_bytes.size())
		_finish_download()
		return
	_dl_http = HTTPRequest.new()
	_dl_http.timeout = 120
	add_child(_dl_http)
	_dl_http.set_download_file(apk_path())
	_dl_http.request_completed.connect(_on_download_completed)
	var err: Error = _dl_http.request(url, ["User-Agent: LOST-WORLD-Updater"])
	if err != OK:
		_fail_download("Could not start the download (error %d)." % err)


func _process(_delta: float) -> void:
	if state != State.DOWNLOADING or _dl_http == null:
		return
	var downloaded: int = _dl_http.get_downloaded_bytes()
	var total: int = _dl_http.get_body_size()
	if total <= 0:
		total = _dl_total
	if downloaded != _dl_last_emitted:
		_dl_last_emitted = downloaded
		download_progress.emit(downloaded, total)


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_fail_download("Download failed (network error %d, HTTP %d). Try again." % [result, response_code])
		return
	_finish_download()


func _finish_download() -> void:
	var expected: int = int(pending_info.get("apk_size", -1))
	var path: String = apk_path()
	if not FileAccess.file_exists(path):
		_fail_download("Download finished but the file is missing.")
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_fail_download("Download finished but the file cannot be read.")
		return
	var size: int = f.get_length()
	var header: PackedByteArray = f.get_buffer(4)
	f.close()
	if size <= 0:
		_fail_download("Downloaded file is empty.")
		return
	if expected > 0 and size != expected:
		_fail_download("Downloaded file size (%d bytes) does not match the release (%d bytes). The file may be corrupt — try again." % [size, expected])
		return
	# An APK is a ZIP: it must start with the PK\x03\x04 magic bytes.
	if header.size() < 4 or header[0] != 0x50 or header[1] != 0x4B:
		_fail_download("Downloaded file is not a valid APK (bad file header). Try again.")
		return
	state = State.READY_TO_INSTALL
	download_completed.emit(path)


func _fail_download(reason: String) -> void:
	state = State.ERROR
	last_error = reason
	download_failed.emit(reason)


func cancel_download() -> void:
	if _dl_http != null:
		_dl_http.cancel_request()
		_dl_http.queue_free()
		_dl_http = null
	state = State.AVAILABLE if pending_info != {} else State.IDLE
	last_error = "Download cancelled."


## --- Install ----------------------------------------------------------------

func dismiss_update() -> void:
	dismissed_code = int(pending_info.get("version_code", -1))
	if dismissed_code < 0:
		dismissed_code = 0
	state = State.IDLE


func install_downloaded() -> String:
	if state != State.READY_TO_INSTALL:
		return "error: no downloaded update ready to install"
	state = State.INSTALLING
	var result: String = UpdateInstaller.install_apk(apk_path())
	if result == "ok":
		install_started.emit()
		return "ok"
	state = State.ERROR
	last_error = result
	return result
