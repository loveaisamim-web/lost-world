@tool
extends EditorPlugin
## LOST WORLD — EditorExportPlugin for the LostWorldUpdater Android plugin.
##
## Packages the prebuilt AAR (bin/release/LostWorldUpdater-release.aar)
## into Android exports. The AAR is built from
## plugin/LostWorldUpdater (see its README.md).
##
## The plugin only works with the Gradle build: export_presets.cfg must
## have gradle_build/use_gradle_build=true, otherwise the AAR is ignored
## and the in-app installer is silently missing from the APK.

var export_plugin: AndroidExportPlugin


func _enter_tree() -> void:
	export_plugin = AndroidExportPlugin.new()
	add_export_plugin(export_plugin)


func _exit_tree() -> void:
	remove_export_plugin(export_plugin)
	export_plugin = null


class AndroidExportPlugin extends EditorExportPlugin:
	var _plugin_name: String = "LostWorldUpdater"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		if platform is EditorExportPlatformAndroid:
			return true
		return false

	func _get_android_libraries(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		# One prebuilt release AAR is used for both debug and release
		# exports — the plugin has no debug-only code.
		return PackedStringArray([_plugin_name + "/bin/release/" + _plugin_name + "-release.aar"])

	func _get_android_dependencies(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		return PackedStringArray([])

	func _get_name() -> String:
		return _plugin_name
