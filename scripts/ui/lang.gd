class_name Lang
extends RefCounted
## Languages (#335): French is the source, English the first translation (locale/en.po, French
## text as key). Godot translates on its own a Label or Button whose whole text is a key;
## t() is for the rest (formatted text, drawn text, data). tools/i18n.py lists the texts and
## checks that each has its English.

const LANGUAGES := {"fr": "Français", "en": "English"}


## Language of a new player: French if the system is in French, English otherwise. Without a
## window (tests, dedicated server) French, the source text, unless --lang=xx is given.
static func default_code() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			return a.get_slice("=", 1)
	if DisplayServer.get_name() == "headless":
		return "fr"
	return "fr" if OS.get_locale_language() == "fr" else "en"


static func set_code(code: String) -> void:
	TranslationServer.set_locale(code if LANGUAGES.has(code) else "en")


static func code() -> String:
	return TranslationServer.get_locale().substr(0, 2)


## Text in the player's language (unchanged if it has no translation).
static func t(text: String) -> String:
	if text == "":
		return text
	var out := String(TranslationServer.translate(text))
	if out == text and text[0] != text[0].to_upper():
		# a name put in lower case for a sentence ("forêt de fougères"): translate the capitalised one
		var cap := text[0].to_upper() + text.substr(1)
		var tr_cap := String(TranslationServer.translate(cap))
		if tr_cap != cap:
			return tr_cap[0].to_lower() + tr_cap.substr(1)
	return out


## A message built on the host and shown on each machine in its own language: the format and
## every text argument are translated here.
static func fmt(text: String, args: Array = []) -> String:
	var f := t(text)
	if args.is_empty():
		return f
	var a := []
	for x in args:
		a.append(t(x) if x is String else x)
	return f % a
