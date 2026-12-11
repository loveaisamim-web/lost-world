extends SceneTree
## In-app update tests (2026-12-11).
## Run: godot --headless --path . -s res://tests/test_update.gd
## All network is MOCKED (AppUpdater.mock_mode) — no real HTTP request is
## made here. The real GitHub API shape is reproduced in the mock JSON.
## Verifies: version parsing + comparison, check states, download
## verification (size + APK magic), install-without-plugin behaviour,
## popup states, and that export_presets.cfg matches AppVersion.

var _results := {}


func _record(name: String, ok: bool, detail: String) -> void:
	_results[name] = ok
	print("TEST %s: %s (%s)" % [name, "PASS" if ok else "FAIL", detail])


func _newer_json() -> String:
	return '{"tag_name": "v1.5-update-9", "body": "LOST WORLD v1.5 update.\\n\\nVERSION_CODE: 7\\nVERSION_NAME: 1.5\\n", "assets": [{"name": "lost-world-release.apk", "size": 123456, "browser_download_url": "https://github.com/loveaisamim-web/lost-world/releases/download/v1.5-update-9/lost-world-release.apk"}]}'


func _same_json() -> String:
	return '{"tag_name": "v1.5-update-6", "body": "VERSION_CODE: 6\\nVERSION_NAME: 1.5\\n", "assets": [{"name": "lost-world-release.apk", "size": 123456, "browser_download_url": "https://example.invalid/x.apk"}]}'


func _older_json() -> String:
	return '{"tag_name": "v1.4-camera-3", "body": "VERSION_CODE: 5\\nVERSION_NAME: 1.4\\n", "assets": [{"name": "lost-world-release.apk", "size": 999, "browser_download_url": "https://example.invalid/x.apk"}]}'


func _fake_apk(size: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(size)
	b[0] = 0x50 # P
	b[1] = 0x4B # K
	b[2] = 0x03
	b[3] = 0x04
	for i in range(4, size):
		b[i] = 0x41
	return b


func _initialize() -> void:
	# 1. Current version is 1.5 / code 6.
	_record("version_is_1_5_code_6", AppVersion.VERSION_NAME == "1.5" and AppVersion.VERSION_CODE == 6,
		"name=%s code=%d" % [AppVersion.VERSION_NAME, AppVersion.VERSION_CODE])
	# 2. export_presets.cfg carries the same numbers (the APK must too).
	var preset: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_record("preset_version_matches", preset.contains("version/code=6") and preset.contains("version/name=\"1.5\""),
		"preset has code=6 and name 1.5: %s" % str(preset.contains("version/code=6")))
	# 3. Version-name comparison.
	_record("compare_version_names", AppUpdater.compare_version_names("1.5", "1.6") == -1
		and AppUpdater.compare_version_names("1.10", "1.9") == 1
		and AppUpdater.compare_version_names("1.5", "1.5") == 0
		and AppUpdater.compare_version_names("2.0", "1.9") == 1,
		"1.5<1.6, 1.10>1.9, 1.5==1.5, 2.0>1.9")
	# 4. Parse a newer release.
	var newer: Dictionary = AppUpdater.parse_release_json(_newer_json())
	_record("parse_newer_release", bool(newer.get("ok", false)) and int(newer.get("version_code", -1)) == 7
		and str(newer.get("version_name", "")) == "1.5"
		and str(newer.get("apk_url", "")).ends_with(".apk")
		and int(newer.get("apk_size", -1)) == 123456,
		"code=%s name=%s apk=%s size=%s" % [str(newer.get("version_code")), str(newer.get("version_name")), str(newer.get("apk_url", "")).right(20), str(newer.get("apk_size"))])
	_record("newer_is_newer", AppUpdater.is_newer(newer, AppVersion.VERSION_CODE, AppVersion.VERSION_NAME),
		"remote code 7 > current 6")
	# 5. Same / older releases are not updates.
	var same: Dictionary = AppUpdater.parse_release_json(_same_json())
	_record("same_is_not_newer", not AppUpdater.is_newer(same, AppVersion.VERSION_CODE, AppVersion.VERSION_NAME),
		"remote code 6 == current 6")
	var older: Dictionary = AppUpdater.parse_release_json(_older_json())
	_record("older_is_not_newer", not AppUpdater.is_newer(older, AppVersion.VERSION_CODE, AppVersion.VERSION_NAME),
		"remote code 5 < current 6")
	# 6. No VERSION_CODE in the body: fall back to the tag's version name.
	var noname: Dictionary = AppUpdater.parse_release_json('{"tag_name": "v1.6-update-1", "body": "notes only", "assets": [{"name": "lost-world-release.apk", "size": 10, "browser_download_url": "https://example.invalid/x.apk"}]}')
	_record("fallback_to_tag_name", AppUpdater.is_newer(noname, AppVersion.VERSION_CODE, AppVersion.VERSION_NAME),
		"tag v1.6 > current 1.5 without a VERSION_CODE line")
	var noname_same: Dictionary = AppUpdater.parse_release_json('{"tag_name": "v1.5-update-1", "body": "notes only", "assets": [{"name": "lost-world-release.apk", "size": 10, "browser_download_url": "https://example.invalid/x.apk"}]}')
	_record("fallback_same_name_not_newer", not AppUpdater.is_newer(noname_same, AppVersion.VERSION_CODE, AppVersion.VERSION_NAME),
		"tag v1.5 == current 1.5")
	# 7. Malformed JSON / no APK asset are never updates and never crash.
	var bad: Dictionary = AppUpdater.parse_release_json("this is not json")
	_record("malformed_json_not_update", not bool(bad.get("ok", false)) and not AppUpdater.is_newer(bad, AppVersion.VERSION_CODE, AppVersion.VERSION_NAME),
		"ok=%s" % str(bad.get("ok")))
	var noapk: Dictionary = AppUpdater.parse_release_json('{"tag_name": "v1.9-update-1", "body": "VERSION_CODE: 9\\n", "assets": [{"name": "notes.txt", "size": 10, "browser_download_url": "https://example.invalid/n.txt"}]}')
	_record("no_apk_asset_not_ok", not bool(noapk.get("ok", false)),
		"release without an .apk asset is not usable")

	# 8-11. Updater state machine, mocked network.
	var up := AppUpdater.new()
	root.add_child(up)
	up.mock_mode = true
	up.mock_release_json = _newer_json()
	up.check_for_updates()
	_record("check_newer_available", up.state == AppUpdater.State.AVAILABLE,
		"state=%d (AVAILABLE=%d)" % [up.state, AppUpdater.State.AVAILABLE])
	up.dismiss_update()
	_record("later_dismisses", up.dismissed_code == 7 and up.state == AppUpdater.State.IDLE,
		"dismissed_code=%d" % up.dismissed_code)
	up.mock_release_json = _same_json()
	up.check_for_updates()
	_record("check_same_up_to_date", up.state == AppUpdater.State.UP_TO_DATE,
		"state=%d (UP_TO_DATE=%d)" % [up.state, AppUpdater.State.UP_TO_DATE])
	up.mock_release_json = "garbage{"
	up.check_for_updates()
	_record("check_malformed_errors", up.state == AppUpdater.State.ERROR and up.last_error != "",
		"state=%d error='%s'" % [up.state, up.last_error])

	# 12-14. Mock download: good APK verifies, corrupt / wrong-size rejected.
	var up2 := AppUpdater.new()
	root.add_child(up2)
	up2.mock_mode = true
	up2.mock_release_json = _newer_json()
	up2.check_for_updates()
	# The mock release says apk_size 123456; use matching fake bytes.
	var good: PackedByteArray = _fake_apk(123456)
	up2.pending_info["apk_size"] = 123456
	up2.mock_apk_bytes = good
	up2.start_download()
	_record("download_good_apk_verifies", up2.state == AppUpdater.State.READY_TO_INSTALL and FileAccess.file_exists(up2.apk_path()),
		"state=%d file=%s" % [up2.state, up2.apk_path()])
	var up3 := AppUpdater.new()
	root.add_child(up3)
	up3.mock_mode = true
	up3.mock_release_json = _newer_json()
	up3.check_for_updates()
	up3.pending_info["apk_size"] = 100
	var corrupt := PackedByteArray([0x4E, 0x4F, 0x50, 0x45])
	corrupt.resize(100)
	up3.mock_apk_bytes = corrupt
	up3.start_download()
	_record("download_corrupt_rejected", up3.state == AppUpdater.State.ERROR and up3.last_error.contains("not a valid APK"),
		"state=%d error='%s'" % [up3.state, up3.last_error])
	var up4 := AppUpdater.new()
	root.add_child(up4)
	up4.mock_mode = true
	up4.mock_release_json = _newer_json()
	up4.check_for_updates()
	up4.pending_info["apk_size"] = 999999
	up4.mock_apk_bytes = _fake_apk(100)
	up4.start_download()
	_record("download_size_mismatch_rejected", up4.state == AppUpdater.State.ERROR and up4.last_error.contains("does not match"),
		"state=%d error='%s'" % [up4.state, up4.last_error])

	# 15. Install without the Android plugin reports unavailable, no crash.
	_record("installer_absent_on_desktop", not UpdateInstaller.has_plugin() and not UpdateInstaller.is_android(),
		"has_plugin=%s is_android=%s" % [str(UpdateInstaller.has_plugin()), str(UpdateInstaller.is_android())])
	var install_result: String = up2.install_downloaded()
	_record("install_without_plugin_unavailable", install_result.begins_with("error:") and install_result.contains("not present"),
		"result='%s'" % install_result)

	# 16-18. Popup states (drives the same updater the menu uses).
	var popup := UpdatePopup.new()
	root.add_child(popup)
	popup.setup(up2)
	var info: Dictionary = AppUpdater.parse_release_json(_newer_json())
	popup.show_available(info)
	_record("popup_available_shows", popup.visible and popup._title.text.contains("Update"),
		"visible=%s title='%s'" % [str(popup.visible), popup._title.text])
	popup._on_download_progress(61428, 123456)
	_record("popup_progress_updates", popup._percent.text.contains("%"),
		"percent label='%s'" % popup._percent.text)
	popup._on_later()
	_record("popup_later_hides_and_dismisses", not popup.visible and up2.dismissed_code == 7,
		"visible=%s dismissed_code=%d" % [str(popup.visible), up2.dismissed_code])

	_finish()


func _finish() -> void:
	var fails := 0
	for key in _results:
		if not _results[key]:
			fails += 1
	print("TEST_SUMMARY: %d passed, %d failed of %d" % [_results.size() - fails, fails, _results.size()])
	if fails == 0:
		print("ALL_TESTS_PASS")
	else:
		print("TESTS_FAILED")
	# NOTE: quit() called directly from _initialize() does not exit the
	# process (the main loop has not started iterating yet), so the run
	# hangs idle forever. Defer it to the first idle frame instead.
	call_deferred("quit", 0 if fails == 0 else 1)
