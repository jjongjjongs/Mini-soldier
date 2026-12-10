extends Node
## Language (autoload "Lang"). The game's texts are written in Korean in the code; lang/en.json maps each Korean
## text to English. Labels / Buttons translate their text by themselves (Godot looks the text up), so most screens
## need no code: only texts that are assembled ("웨이브 %d" % n) go through Lang.t() first.
## Tools: tools/i18n.py (what is still untranslated), _dev/i18n_scan.gd (Korean left on a screen in English).
const LANGS := [["ko", "한국어"], ["en", "English"]]
var code := "ko"
var _en := {}

func _ready() -> void:
	var f := FileAccess.open("res://lang/en.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY: _en = d
	var tr_en := Translation.new(); tr_en.locale = "en"
	for k in _en:
		if str(_en[k]) != "": tr_en.add_message(k, str(_en[k]))
	TranslationServer.add_translation(tr_en)
	use(str(Controls.lang))

func use(c: String) -> void:
	code = c if c in ["ko", "en"] else "ko"
	TranslationServer.set_locale(code)

## a text for the current language (Korean in, English out when English is on and a translation exists)
func t(s: String) -> String:
	if code == "ko": return s
	var e = _en.get(s, "")
	return s if str(e) == "" else str(e)
