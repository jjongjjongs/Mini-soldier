extends Node
## Language (autoload "Lang"). The game's texts are written in Korean in the code; lang/en.json maps each Korean
## text to English. Labels / Buttons translate their text by themselves (Godot looks the text up), so most screens
## need no code: only texts that are assembled ("웨이브 %d" % n) go through Lang.t() first.
## Tools: tools/i18n.py (what is still untranslated), _dev/i18n_scan.gd (Korean left on a screen in English).
const LANGS := [["ko", "한국어"], ["en", "English"]]
var code := "ko"
var _en := {}
var _tr_en: Translation
var _added := false

func _ready() -> void:
	var f := FileAccess.open("res://lang/en.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY: _en = d
	_tr_en = Translation.new(); _tr_en.locale = "en"
	for k in _en:
		if str(_en[k]) != "": _tr_en.add_message(k, str(_en[k]))
	use(str(Controls.lang))

func use(c: String) -> void:
	code = c if c in ["ko", "en"] else "ko"
	# Korean = the texts as written: the English table must not be loaded at all, or Godot falls back to it
	# (fallback locale "en") and Labels turn English while assembled texts stay Korean.
	if code == "en" and not _added: TranslationServer.add_translation(_tr_en); _added = true
	elif code != "en" and _added: TranslationServer.remove_translation(_tr_en); _added = false
	TranslationServer.set_locale(code)

## a text for the current language (Korean in, English out when English is on and a translation exists)
func t(s: String) -> String:
	if code == "ko": return s
	var e = _en.get(s, "")
	return s if str(e) == "" else str(e)
