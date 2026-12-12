extends RefCounted
## lädt die texte einer sprache in godots übersetzungssystem. danach gilt tr("SCHLUESSEL").


static func install(path: String, locale: String) -> PackedStringArray:
	var errors: PackedStringArray = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("%s: Texte nicht lesbar" % path)
		return errors
	var translation := Translation.new()
	translation.locale = locale
	for key: String in parsed:
		translation.add_message(key, str(parsed[key]))
	TranslationServer.add_translation(translation)
	TranslationServer.set_locale(locale)
	return errors
