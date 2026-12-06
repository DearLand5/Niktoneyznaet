extends RefCounted

const PATH := "user://nikto.json"
const DEFAULTS := {
	"volume": 0.8, "music": 0.55, "air": 0.75, "radio": 0.8, "sensitivity": 1.0,
	"brightness": 1.0, "fps": 30, "quality": 1.0, "sway": 0.6, "drink": 0.5,
	"blood": 0.7, "vibration": true, "subtitles": 26, "flash": true,
	"left_handed": false, "opacity": 0.68, "button_scale": 1.0
}
var record: Dictionary = {
	"version": 1, "checkpoint": {}, "unlocked": 1, "endings": [], "seen": [], "settings": DEFAULTS.duplicate()
}

func load_data() -> void:
	for path in [PATH, PATH + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if loaded is Dictionary and loaded.get("version") == 1 and loaded.get("settings") is Dictionary:
			var settings: Dictionary = DEFAULTS.duplicate()
			settings.merge(loaded.settings, true)
			record.merge(loaded, true)
			record.settings = settings
			return

func write() -> void:
	var file := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось открыть файл сохранения")
		return
	file.store_string(JSON.stringify(record))
	file.flush()
	if file.get_error() != OK:
		return
	file.close()
	var base := ProjectSettings.globalize_path(PATH)
	if FileAccess.file_exists(PATH):
		DirAccess.copy_absolute(base, base + ".bak")
	if DirAccess.rename_absolute(base + ".tmp", base) != OK:
		push_warning("Не удалось заменить сохранение")

func save_checkpoint(chapter: int, state: Dictionary, position: Vector3, yaw: float) -> void:
	record.checkpoint = {
		"chapter": chapter, "state": state.duplicate(true), "position": [position.x, position.y, position.z], "yaw": yaw
	}
	record.unlocked = maxi(int(record.unlocked), chapter)
	write()
