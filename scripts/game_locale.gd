extends RefCounted

const CATALOG_PATH : String = "res://assets/translations/en.json"
const GAME_TITLE := "War Commander: 판문점 1976"
static var _loaded : bool = false
const DEFAULT_LANGUAGE := "en"
static var _locale : String = DEFAULT_LANGUAGE
static var _catalog : Dictionary = {}
static var _reverse : Dictionary = {}
static var _patterns : Dictionary = {"ko" : [], "en" : []}
static var _fragments : Dictionary = {"ko" : [], "en" : []}
static var _cache : Dictionary = {}
static var _korean : RegEx


static func normalize(code : String) -> String:
	return "ko" if code.to_lower().get_slice("-", 0).get_slice("_", 0) == "ko" else DEFAULT_LANGUAGE


static func set_locale(code : String) -> void:
	_load_catalog()
	_locale = normalize(code)
	TranslationServer.set_locale(_locale)
	_cache.clear()


static func get_locale() -> String:
	return _locale


static func text(source : String) -> String:
	_load_catalog()
	if source.is_empty():
		return source
	if _cache.has(source):
		return _cache[source]
	var result : String = _translate(source, 0)
	if _cache.size() >= 2048:
		_cache.clear()
	_cache[source] = result
	return result


static func apply(root : Node, refresh_draw : bool = false) -> void:
	if root is SubViewport or root is Node3D or bool(root.get_meta("locale_manual", false)):
		return
	if root is Label or root is Button or root is RichTextLabel:
		_refresh_property(root, "text")
	if root is Control:
		_refresh_property(root, "tooltip_text")
		if refresh_draw:
			root.queue_redraw()
	if root is OptionButton or root is PopupMenu:
		for index in range(root.item_count):
			var key : String = "locale_item_%d" % index
			var value : String = root.get_item_text(index)
			var state : Dictionary = root.get_meta(key, {})
			var matches_rendered : bool = value == str(state.get("rendered", ""))
			if matches_rendered and state.get("locale") == _locale:
				continue
			var source : String = str(state.get("source", value)) if matches_rendered else value
			var translated : String = text(source)
			if value != translated:
				root.set_item_text(index, translated)
			root.set_meta(key, {"source" : source, "rendered" : translated, "locale" : _locale})
	for child in root.get_children():
		apply(child, refresh_draw)


static func _refresh_property(node : Node, property : String) -> void:
	var value : String = str(node.get(property))
	var key : String = "locale_" + property
	if value.is_empty():
		if node.has_meta(key):
			node.remove_meta(key)
		return
	var state : Dictionary = node.get_meta(key, {})
	var matches_rendered : bool = value == str(state.get("rendered", ""))
	if matches_rendered and state.get("locale") == _locale:
		return
	var source : String = str(state.get("source", value)) if matches_rendered else value
	var translated : String = text(source)
	if value != translated:
		node.set(property, translated)
	node.set_meta(key, {"source" : source, "rendered" : translated, "locale" : _locale})


static func _load_catalog() -> void:
	if _loaded:
		return
	_loaded = true
	_korean = RegEx.new()
	_korean.compile("[가-힣]")
	var parsed : Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if parsed is Dictionary:
		_catalog = parsed
	var korean := Translation.new()
	korean.locale = "ko"
	var english := Translation.new()
	english.locale = "en"
	var placeholders := RegEx.new()
	placeholders.compile("%[-+0-9.]*[dfs]")
	for source in _catalog:
		var translated : String = str(_catalog[source])
		_reverse[translated] = source
		korean.add_message(source, source)
		korean.add_message(translated, source)
		english.add_message(source, translated)
		english.add_message(translated, translated)
		_add_pattern(str(source), translated, "en")
		_add_pattern(translated, str(source), "ko")
	for code in ["ko", "en"]:
		var entries : Dictionary = _catalog if code == "en" else _reverse
		for source in entries:
			if placeholders.search(str(source)) == null and str(source).length() > 1:
				_fragments[code].append(str(source))
		_fragments[code].sort_custom(func(a : String, b : String) -> bool: return a.length() > b.length())
	TranslationServer.add_translation(korean)
	TranslationServer.add_translation(english)


static func _translate(source : String, depth : int) -> String:
	var entries : Dictionary = _catalog if _locale == "en" else _reverse
	if entries.has(source):
		return str(entries[source])
	if _locale == "ko" and _catalog.has(source):
		return source
	if _locale == "en" and _korean.search(source) == null:
		return source
	if source.begins_with("· ") and depth < 2:
		return "· " + _translate(source.substr(2), depth + 1)
	if source.contains("\n") and depth < 2:
		var lines : PackedStringArray = source.split("\n")
		for index in range(lines.size()):
			lines[index] = _translate(lines[index], depth + 1)
		return "\n".join(lines)
	if depth < 2:
		for entry in _patterns[_locale]:
			var match : RegExMatch = entry.regex.search(source)
			if match == null:
				continue
			var arguments : Array = []
			for index in range(entry.types.size()):
				var captured : String = match.get_string(index + 1)
				match str(entry.types[index]):
					"d": arguments.append(int(captured))
					"f": arguments.append(float(captured))
					_: arguments.append(_translate(captured, depth + 1))
			return str(entry.template) % arguments
	var result : String = source
	for fragment in _fragments[_locale]:
		if result.contains(fragment):
			result = result.replace(fragment, str(entries[fragment]))
	return result


static func _add_pattern(source : String, translated : String, code : String) -> void:
	if not source.contains("%"):
		return
	var tokens := RegEx.new()
	tokens.compile("%(?:[-+0-9.]*[dfs]|%)")
	var pattern : String = "(?s)^"
	var types : Array[String] = []
	var cursor : int = 0
	for token in tokens.search_all(source):
		pattern += _escape_regex(source.substr(cursor, token.get_start() - cursor))
		var kind : String = token.get_string().right(1)
		if kind == "%":
			pattern += "%"
		else:
			types.append(kind)
			pattern += "(-?[0-9]+)" if kind == "d" else "(-?[0-9]+(?:\\.[0-9]+)?)" if kind == "f" else "(.+?)"
		cursor = token.get_end()
	if types.is_empty():
		return
	pattern += _escape_regex(source.substr(cursor)) + "$"
	var regex := RegEx.new()
	if regex.compile(pattern) == OK:
		_patterns[code].append({"regex" : regex, "template" : translated, "types" : types})


static func _escape_regex(value : String) -> String:
	var result : String = ""
	for character in value:
		if character in "\\.^$|?*+()[]{}":
			result += "\\"
		result += character
	return result
