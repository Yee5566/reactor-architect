extends Node
## Global application lifecycle, locale switching, and shared runtime settings.

signal locale_changed(new_locale: String)
signal reactor_preset_requested(reactor_resource_path: String)

const DEFAULT_LOCALE: String = "zh_TW"
const SUPPORTED_LOCALES: Array[String] = ["zh_TW", "en"]

const REACTOR_PRESETS: Dictionary = {
	"nuscale_smr": "res://data/reactors/nuscale_smr.tres",
}

var current_locale: String = DEFAULT_LOCALE
var active_reactor_preset_key: String = "nuscale_smr"
var elapsed_game_seconds: float = 0.0
var is_paused: bool = false
var _bold_font_cache: FontVariation = null


func get_bold_font() -> Font:
	if _bold_font_cache != null:
		return _bold_font_cache
	var base_font := load("res://assets/fonts/NotoSansTC-Regular.otf") as Font
	if base_font == null:
		return ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = base_font
	fv.variation_embolden = 0.65
	_bold_font_cache = fv
	return _bold_font_cache


func _ready() -> void:
	_load_csv_translations_fallback()
	set_locale(DEFAULT_LOCALE)


func _process(delta: float) -> void:
	if not is_paused:
		elapsed_game_seconds += delta


func set_locale(locale_code: String) -> void:
	if locale_code not in SUPPORTED_LOCALES:
		return
	current_locale = locale_code
	TranslationServer.set_locale(locale_code)
	locale_changed.emit(locale_code)


func toggle_locale() -> void:
	var next_locale := "en" if current_locale == "zh_TW" else "zh_TW"
	set_locale(next_locale)


func get_active_reactor_resource_path() -> String:
	return REACTOR_PRESETS.get(active_reactor_preset_key, REACTOR_PRESETS["nuscale_smr"])


func format_sim_time() -> String:
	var total := int(elapsed_game_seconds)
	var mins := total / 60
	var secs := total % 60
	return "%02d:%02d" % [mins, secs]


func _load_csv_translations_fallback() -> void:
	## Ensures translations work cleanly even in headless CLI runs before editor CSV reimport.
	if TranslationServer.translate("APP_TITLE") != "APP_TITLE":
		return
	var csv_path := "res://localization/translations.csv"
	if not FileAccess.file_exists(csv_path):
		return
	var file := FileAccess.open(csv_path, FileAccess.READ)
	if file == null:
		return
	var headers := file.get_csv_line()
	if headers.size() < 2:
		return
	var translations: Array[Translation] = []
	for i in range(1, headers.size()):
		var t := Translation.new()
		t.locale = headers[i].strip_edges()
		translations.append(t)
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 2 or row[0].strip_edges().is_empty():
			continue
		var key := row[0].strip_edges()
		for i in range(1, mini(row.size(), headers.size())):
			translations[i - 1].add_message(key, row[i].c_unescape())
	for t in translations:
		TranslationServer.add_translation(t)
