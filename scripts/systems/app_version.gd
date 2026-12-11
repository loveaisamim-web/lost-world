class_name AppVersion
extends RefCounted
## LOST WORLD — single source of truth for the app version.
##
## RULES (in-app update depends on these being right):
## - VERSION_CODE must increase with EVERY release. The updater compares
##   the remote release's VERSION_CODE against this number; the tag string
##   alone is never enough.
## - VERSION_NAME is the human version shown in the menu / update popup.
## - export_presets.cfg (Android preset) MUST carry the same numbers
##   (version/code and version/name) — test_update.gd checks this file.
## - The GitHub Actions workflow publishes releases whose BODY contains
##   "VERSION_CODE: <n>" and "VERSION_NAME: <x.y>" lines; the updater
##   reads those first and falls back to parsing the tag (vX.Y-...).

const VERSION_NAME: String = "1.5"
const VERSION_CODE: int = 6
