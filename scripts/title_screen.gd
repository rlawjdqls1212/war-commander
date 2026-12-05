extends Control

signal continue_requested
signal new_campaign_requested
signal tutorial_requested
signal intro_requested
signal settings_requested
signal help_requested
signal exit_requested
signal language_changed(locale : String)

const GameFonts = preload("res://scripts/game_fonts.gd")
const GameLocale = preload("res://scripts/game_locale.gd")
const ArchivePhotos = preload("res://scripts/archive_photos.gd")
const MONO : Font = preload("res://assets/distribution/fonts/IBMPlexMono-Medium.ttf")
const MENU_VIDEO = "res://assets/cinematics/menu_battle_loop.ogv"
const MENU_POSTER = "res://assets/cinematics/menu_battle_poster.png"
const FILM_GRADE := preload("res://shaders/archive_film_grade.gdshader")
const NIGHT := Color("#0d141a")
const PANEL := Color("#152128")
const INK := Color("#f1ece0")
const GOLD := Color("#e7c087")
const MIST := Color("#b6c7c9")
const TEAL := Color("#95bbbd")
const HAIR := Color("#3b4d55")

var has_campaign := false
var locale : String = GameLocale.DEFAULT_LANGUAGE:
	set(value):
		locale = GameLocale.normalize(value)
		if is_node_ready():
			_refresh_text()

var _buttons : Array[Button] = []
var _language_buttons : Dictionary = {}
var _localized : Array[Dictionary] = []
var _archive := ArchivePhotos.new("menu_battle_loop")
var _next_photo_at := 0.0
var _film_index := -1
var _plate : Control
var _poster : TextureRect
var _video : VideoStreamPlayer
var _background : OperationBackdrop
var _brand : Label
var _dateline : Label
var _nameplate : Label
var _installment : Label
var _operation : Label
var _command : Label
var _photo_kind : Label
var _photo_counter : Label
var _info : Control
var _info_title : Label
var _info_body : Label
var _footer_name : Label
var _art : Control
var _surface := Rect2()
var _unit := 1.0
var _style_unit := -1.0


func _ready() -> void:
	set_meta("locale_manual", true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var ui_theme := Theme.new()
	ui_theme.default_font = GameFonts.regular()
	theme = ui_theme
	_build_cinematic()
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_art)
	_art.draw.connect(_draw_details)
	_brand = _copy("한반도 캠페인", "KOREAN CAMPAIGN", INK, true)
	_dateline = _copy("08. 21   /   공동경비구역", "21 AUG   /   JOINT SECURITY AREA", TEAL, true)
	_nameplate = _label("WAR\nCOMMANDER", INK, self, GameFonts.bold())
	_installment = _copy("판문점 1976", "PANMUNJOM 1976", GOLD, true)
	_operation = _copy("폴 버니언 작전", "Operation Paul Bunyan", INK, true)
	_command = _copy("유엔군사령부   ·   대한민국 / 미국", "United Nations Command   ·   Republic of Korea / United States", MIST)
	_photo_kind = _label("", TEAL)
	_photo_counter = _label("", GOLD, self, MONO)
	_photo_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_info = Control.new()
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)
	_info_title = _label("", INK, _info, GameFonts.bold())
	_info_body = _label("", MIST, _info)
	_info_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer_name = _copy("작전 지원", "Operation support", TEAL, true)
	var actions := [
		["작전 계속", "Continue operation", continue_requested],
		["새 작전", "New operation", new_campaign_requested],
		["튜토리얼", "Tutorial", tutorial_requested],
		["작전 서문", "Campaign prologue", intro_requested],
		["설정", "Settings", settings_requested],
		["작전 지침", "Field manual", help_requested],
		["게임 종료", "Exit game", exit_requested],
	]
	for index in range(actions.size()):
		var action : Array = actions[index]
		var button := _make_button(action[0], action[1])
		_buttons.append(button)
		button.pressed.connect(_emit_request.bind(action[2]))
		button.disabled = index == 0 and not has_campaign
		button.visible = not button.disabled
	var lang_group := ButtonGroup.new()
	for entry in [["en", "English"], ["ko", "한국어"]]:
		var button := _make_button(entry[1], entry[1])
		button.toggle_mode = true
		button.button_group = lang_group
		button.pressed.connect(_choose_language.bind(entry[0]))
		_language_buttons[entry[0]] = button
	move_child(_art, -1)
	_refresh_text()
	resized.connect(_layout)
	visibility_changed.connect(_sync_cinematic)
	_sync_cinematic()
	_layout()
	_buttons[0 if has_campaign else 1].grab_focus()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)


func _build_cinematic() -> void:
	var film_grade := ShaderMaterial.new()
	film_grade.shader = FILM_GRADE
	film_grade.set_shader_parameter("grade_strength", 0.86)
	_plate = Control.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.clip_contents = true
	add_child(_plate)
	_background = OperationBackdrop.new()
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate.add_child(_background)
	_poster = TextureRect.new()
	_poster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_poster.material = film_grade
	if ResourceLoader.exists(MENU_POSTER):
		_poster.texture = load(MENU_POSTER) as Texture2D
	_plate.add_child(_poster)
	if ResourceLoader.exists(MENU_VIDEO):
		var stream := load(MENU_VIDEO) as VideoStream
		if stream != null:
			_video = VideoStreamPlayer.new()
			_video.expand = true
			_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_video.material = film_grade
			_video.stream = stream
			_video.volume_db = -80.0
			_video.finished.connect(_restart_cinematic)
			_plate.add_child(_video)
			_video.play()


func _restart_cinematic() -> void:
	if is_instance_valid(_video) and is_inside_tree():
		_next_photo_at = 0
		_video.play()
		_video.paused = not is_visible_in_tree()


func _sync_cinematic() -> void:
	if is_instance_valid(_video):
		_video.paused = not is_visible_in_tree()
	set_process(is_visible_in_tree() and is_instance_valid(_video))


func _process(_delta : float) -> void:
	if is_instance_valid(_video) and _video.stream_position >= _next_photo_at:
		_refresh_photo(_video.stream_position)


func _refresh_photo(seconds : float) -> void:
	var photo := _archive.at_time(seconds)
	_next_photo_at = _archive.next_cut(seconds)
	_info.visible = not photo.is_empty()
	_photo_kind.visible = _info.visible
	_photo_counter.visible = _info.visible
	if _info.visible:
		_film_index = 0
		for shot in _archive.shots:
			if float(shot.at) > seconds:
				break
			_film_index += 1
		_photo_kind.text = ArchivePhotos.kind_label(photo, locale).to_upper()
		_photo_counter.text = "%02d / %02d" % [_film_index, _archive.shots.size()]
		_info_title.text = ArchivePhotos.caption(photo, locale)
		_info_body.text = ArchivePhotos.source_line(photo, locale)
	_art.queue_redraw()


func _emit_request(requested : Signal) -> void:
	requested.emit()


func set_locale(code : String) -> void:
	locale = code


func _choose_language(code : String) -> void:
	if locale != code:
		set_locale(code)
		language_changed.emit(locale)


func _refresh_text() -> void:
	_background.locale = locale
	_background.queue_redraw()
	for entry in _localized:
		entry.node.text = entry[locale]
	for code in _language_buttons:
		_language_buttons[code].set_pressed_no_signal(code == locale)
	_refresh_photo(_video.stream_position if is_instance_valid(_video) else 0.0)
	_layout()


func _label(value : String, color : Color, parent : Control = null, font : Font = null) -> Label:
	var label := Label.new()
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	if font != null:
		label.add_theme_font_override("font", font)
	(self if parent == null else parent).add_child(label)
	return label


func _copy(ko : String, en : String, color : Color, bold := false) -> Label:
	var label := _label("", color, self, GameFonts.bold() if bold else GameFonts.regular())
	_localized.append({"node": label, "ko": ko, "en": en})
	return label


func _make_button(ko : String, en : String) -> Button:
	var button := Button.new()
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", GameFonts.bold())
	_localized.append({"node": button, "ko": ko, "en": en})
	add_child(button)
	return button


func _box(color : Color, edge : Color = Color.TRANSPARENT, padding := 0.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(1)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = 0
	box.content_margin_bottom = 0
	return box


func _style_button(button : Button, filled : bool, left : bool = false) -> void:
	var pad := 22 * _unit if left else 4 * _unit
	var fg := NIGHT if filled else INK
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_stylebox_override("normal", _box(GOLD if filled else Color.TRANSPARENT, Color.TRANSPARENT, pad))
	button.add_theme_stylebox_override("hover", _box(Color("#ffd69c") if filled else Color("#263b40"), Color.TRANSPARENT, pad))
	button.add_theme_stylebox_override("pressed", _box(Color("#cca66f") if filled else Color("#314b4e"), Color.TRANSPARENT, pad))
	var focus := _box(Color.TRANSPARENT, INK)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(3 * _unit)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", fg)
	button.add_theme_color_override("font_hover_color", fg)
	button.add_theme_color_override("font_pressed_color", fg)
	button.add_theme_color_override("font_focus_color", fg)


func _place(control : Control, x : float, y : float, w : float, h : float, font_size := 0) -> void:
	if font_size > 0:
		control.add_theme_font_size_override("font_size", maxi(10, roundi(font_size * _unit)))
	control.position = (Vector2(x, y) * _unit).round()
	control.size = (Vector2(w, h) * _unit).round()


func _layout() -> void:
	if _footer_name == null or _language_buttons.size() < 2 or size.x < 2:
		return
	_unit = minf(size.x / 1600.0, size.y / 1000.0)
	var w := size.x / _unit
	var h := size.y / _unit
	var left := 68.0
	var top := (h - 1000) * 0.5
	var right := w - 68.0
	var frame_x := minf(w * 0.414, 720)
	var frame_w := right - frame_x
	var text_w := frame_x - left - 75
	var frame_y := top + 159
	_surface = Rect2(frame_x, frame_y, frame_w, 580)
	_place(_plate, frame_x, frame_y, frame_w, _surface.size.y)
	if is_instance_valid(_video):
		# The cinematic and its poster are mastered at 1280 x 800.
		var video_w := maxf(_plate.size.x, _plate.size.y * 1.6)
		_video.size = Vector2(video_w, video_w / 1.6).ceil()
		_video.position = ((_plate.size - _video.size) * 0.5).floor()
	_place(_brand, left + 62, 23, 415, 42, 21)
	_place(_dateline, left + 44, top + 177, text_w - 44, 30, 17 if locale == "ko" else 15)
	_place(_nameplate, left - 4, top + 207, text_w + 45, 192, 75)
	_place(_installment, left, top + 400, text_w, 62, 42)
	_place(_operation, left, top + 471, text_w, 49, 29)
	_command.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(_command, left, top + 518, text_w, 52, 17 if locale == "ko" else 16)
	var primary := 0 if has_campaign else 1
	var button_w := text_w * 0.62 if has_campaign else text_w
	_place(_buttons[primary], left, top + 610, button_w, 66, 22)
	if has_campaign:
		_place(_buttons[1], left + button_w + 8, top + 610, text_w - button_w - 8, 66, 20)
	for index in range(2, 4):
		var col_w := (text_w - 14) * 0.5
		_place(_buttons[index], left + (index - 2) * (col_w + 14), top + 692, col_w, 58, 18)
	_place(_footer_name, left, h - 86, 154, 54, 16)
	_place(_buttons[4], left + 158, h - 86, 112, 54, 18)
	_place(_buttons[5], left + 287, h - 86, 153, 54, 18)
	_place(_buttons[6], right - 141, h - 86, 141, 54, 18)
	_place(_language_buttons.en, right - 162, 23, 81, 38, 15)
	_place(_language_buttons.ko, right - 76, 23, 76, 38, 15)
	if not is_equal_approx(_style_unit, _unit):
		for i in range(_buttons.size()):
			_style_button(_buttons[i], i == primary, i == primary)
		for code in _language_buttons:
			var btn : Button = _language_buttons[code]
			_style_button(btn, false)
			btn.add_theme_stylebox_override("pressed", _box(Color("#2d4748"), TEAL))
			btn.add_theme_color_override("font_pressed_color", INK)
		_style_unit = _unit
	_place(_photo_kind, frame_x + 26, frame_y - 44, frame_w - 156, 30, 16)
	_place(_photo_counter, right - 120, frame_y - 44, 120, 30, 16)
	_place(_info, frame_x, frame_y + _surface.size.y + 20, frame_w, 93)
	_place(_info_title, 0, 0, frame_w, 49, 26 if locale == "ko" else 22)
	_place(_info_body, 0, 52, frame_w, 34, 15)
	queue_redraw()
	_art.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _unit)
	var w := size.x / _unit
	var h := size.y / _unit
	# Low contrast contour lines are drawn once per layout behind the typesetting.
	var ox := -80.0
	var oy := h * 0.86
	for ring in range(1, 29):
		var points := PackedVector2Array()
		for step in range(100):
			var angle := step * TAU / 99.0
			var radius := ring * 23.0 + 20.0 * sin(2 * angle + ring * 0.035) + 8.0 * cos(4 * angle)
			var at := Vector2(ox + radius * cos(angle), oy + 0.70 * radius * sin(angle) - radius * 0.26 * cos(angle))
			points.append(at)
		draw_polyline(points, Color(0.48, 0.65, 0.70, 0.055), 1.1, true)
	draw_rect(Rect2(0, 0, w, 88), PANEL)
	draw_rect(Rect2(0, h - 117, w, 117), PANEL)
	draw_line(Vector2(0, 88), Vector2(w, 88), HAIR, 1)
	draw_line(Vector2(0, h - 117), Vector2(w, h - 117), HAIR, 1)


func _draw_details() -> void:
	if _surface.size.x < 1:
		return
	_art.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * _unit)
	var x := _surface.position.x
	var y := _surface.position.y
	var right := _surface.end.x
	var bottom := _surface.end.y
	var center := Vector2(88, 44)
	# A folded-map insignia, drawn at native resolution.
	var glyph := PackedVector2Array([Vector2(-18, -10), Vector2(-7, -15), Vector2(5, -10), Vector2(17, -15), Vector2(17, 10), Vector2(5, 15), Vector2(-7, 10), Vector2(-18, 15), Vector2(-18, -10)])
	for i in range(glyph.size()):
		glyph[i] += center
	_art.draw_polyline(glyph, GOLD, 2.3, true)
	_art.draw_line(center + Vector2(-7, -15), center + Vector2(-7, 10), GOLD, 2, true)
	_art.draw_line(center + Vector2(5, -10), center + Vector2(5, 15), GOLD, 2, true)
	var top := (size.y / _unit - 1000) * 0.5
	_art.draw_line(Vector2(68, top + 192), Vector2(98, top + 192), TEAL, 2)
	var kind_pos := Vector2(x + 1, y - 28)
	_art.draw_rect(Rect2(kind_pos - Vector2(0, 6), Vector2(14, 11)), TEAL, false, 1.6)
	_art.draw_polyline(PackedVector2Array([kind_pos + Vector2(1, 3), kind_pos + Vector2(5, -1), kind_pos + Vector2(9, 2), kind_pos + Vector2(12, -2)]), TEAL, 1.3, true)
	_art.draw_rect(Rect2(x - 1, y - 1, _surface.size.x + 2, _surface.size.y + 2), HAIR, false, 1)
	for corner in [Vector2(x, y), Vector2(right, y), Vector2(x, bottom), Vector2(right, bottom)]:
		var dir := Vector2(1 if corner.x == x else -1, 1 if corner.y == y else -1)
		_art.draw_line(corner, corner + Vector2(dir.x * 18, 0), GOLD, 2)
		_art.draw_line(corner, corner + Vector2(0, dir.y * 18), GOLD, 2)
	var width := (x - 68 - 75 - 14) * 0.5
	for i in range(2):
		var sx := 68 + i * (width + 14)
		_art.draw_line(Vector2(sx, top + 749), Vector2(sx + width, top + 749), HAIR, 1)
	var primary : Button = _buttons[0 if has_campaign else 1]
	var arrow := (primary.position + Vector2(primary.size.x - 30 * _unit, primary.size.y * 0.5)) / _unit
	_art.draw_line(arrow - Vector2(12, 0), arrow + Vector2(6, 0), NIGHT, 2, true)
	_art.draw_polyline(PackedVector2Array([arrow + Vector2(0, -6), arrow + Vector2(6, 0), arrow + Vector2(0, 6)]), NIGHT, 2, true)
	if has_campaign:
		var alt := _buttons[1].get_rect()
		_art.draw_line(alt.position / _unit + Vector2(0, 65), alt.end / _unit, HAIR, 1)
	var foot_y := size.y / _unit - 59
	_art.draw_line(Vector2(215, foot_y - 11), Vector2(215, foot_y + 11), HAIR, 1)
	_art.draw_line(Vector2(343, foot_y - 9), Vector2(343, foot_y + 9), HAIR, 1)


class OperationBackdrop extends Control:
	var locale : String = GameLocale.DEFAULT_LANGUAGE
	var full_map : bool = false
	var _font : Font

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_font = GameFonts.regular()
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x < 1 or _font == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("101e20"))
		var start : float = 0.0 if full_map else size.x * 0.39
		var area := Rect2(Vector2(start, 0), Vector2(size.x - start, size.y))
		var extent := Vector2(area.size.x, minf(area.size.y * 0.52, 560))
		var origin := area.position + Vector2(0, 80)
		for x in range(0, int(size.x), 44):
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color("213b38"), 1)
		for y in range(0, int(size.y), 44):
			draw_line(Vector2(0, y), Vector2(size.x, y), Color("213b38"), 1)
		for index in range(9):
			var center := origin + extent * Vector2(0.18 + fmod(index * 0.213, 0.68), 0.19 + fmod(index * 0.271, 0.67))
			for ring in range(3):
				draw_arc(center, 40 + ring * 23, 0.1 + index * 0.2, 5.0, 44, Color(0.38, 0.48, 0.34, 0.15), 1, true)
		var road := PackedVector2Array([origin + extent * Vector2(0.58, 0.93), origin + extent * Vector2(0.52, 0.69), origin + extent * Vector2(0.55, 0.48), origin + extent * Vector2(0.37, 0.32), origin + extent * Vector2(0.31, 0.07)])
		draw_polyline(road, Color("0a1518"), 25, true)
		draw_polyline(road, Color("748175"), 13, true)
		draw_polyline(road, Color("a6aa8a"), 1, true)
		var boundary := PackedVector2Array([origin + extent * Vector2(0.05, 0.44), origin + extent * Vector2(0.34, 0.46), origin + extent * Vector2(0.59, 0.35), origin + extent * Vector2(0.96, 0.4)])
		for index in range(boundary.size() - 1):
			draw_dashed_line(boundary[index], boundary[index + 1], Color("cb836c"), 2, 12, true)
		var buildings := [Rect2(0.61, 0.27, 0.12, 0.08), Rect2(0.62, 0.4, 0.09, 0.06), Rect2(0.73, 0.4, 0.09, 0.06), Rect2(0.67, 0.51, 0.17, 0.1)]
		for shape in buildings:
			var rect := Rect2(origin + shape.position * extent, shape.size * extent)
			draw_rect(rect, Color("314b47"))
			draw_rect(rect, Color("7c8c75"), false, 1.0)
		var tree := origin + extent * Vector2(0.49, 0.45)
		draw_circle(tree, 24, Color(0.86, 0.69, 0.4, 0.12))
		draw_arc(tree, 25, 0, TAU, 40, Color("dfbc76"), 2, true)
		draw_line(tree - Vector2(9, 0), tree + Vector2(9, 0), Color("dfbc76"), 2)
		draw_line(tree - Vector2(0, 9), tree + Vector2(0, 9), Color("dfbc76"), 2)
		var base := origin + extent * Vector2(0.58, 0.82)
		draw_rect(Rect2(base - Vector2(12, 9), Vector2(24, 18)), Color("73c5cb"), false, 2)
		draw_dashed_line(base, tree + Vector2(0, 32), Color("73c5cb"), 2, 10, true)
		_text("JSA  /  PANMUNJOM", origin + extent * Vector2(0.14, 0.08), 18, Color("c5d2bf"))
		_text("N", origin + extent * Vector2(0.9, 0.14), 18, Color("c5d2bf"))
		_text("1976.08.21  /  07:00", origin + extent * Vector2(0.14, 0.14), 13, Color("819b91"))
		_text("TREE REMOVAL" if locale == "en" else "미루나무 제거 지점", tree + Vector2(34, 5), 14, Color("dfbc76"))
		_text("UNC APPROACH" if locale == "en" else "유엔군 진입 · 철수", base + Vector2(22, 5), 14, Color("73c5cb"))
		_text("SCHEMATIC · NOT TO SCALE" if locale == "en" else "작전 개념도 · 실제 축척 아님", origin + extent * Vector2(0.14, 0.98), 12, Color("8ba397"))

	func _text(value : String, at : Vector2, font_size : int, color : Color) -> void:
		draw_string(_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
