extends Button

const GameLocale = preload("res://scripts/game_locale.gd")
const GameFonts = preload("res://scripts/game_fonts.gd")
const UnitPortraits = preload("res://scripts/unit_portraits.gd")
const UnitVeterancy = preload("res://scripts/unit_veterancy.gd")
const READOUT_FONT = preload("res://assets/distribution/fonts/IBMPlexMono-Medium.ttf")
const INK := Color("e7edf2")
const MUTED := Color("a0b3c3")
const AMBER := Color("e8bf73")
const CYAN := Color("83bdd3")
const PANEL := Color("101b27")
const PLATE := Color("1c2d3e")
const RULE := Color("3f586f")
var definition : Dictionary = {}
var portrait : Texture2D
var slot : int = 1
var available : int = 0
var price : int = 0
var transport_label : String = ""
var platoon_click : bool = false
var pending_count : int = 0
var availability_note : String = ""
var _detail_tooltip : String = ""
var _veterancy_level : int = -1
var _veterancy_label : String = ""


func configure(data : Dictionary, image_path : String, index : int, team : int = 0, kind : String = "") -> void:
	definition = data
	slot = index + 1
	price = int(data.get("cost", 0))
	transport_label = str(data.get("deployment_transport_label", ""))
	set_veterancy_status(data.get("deployment_veterancy_status", UnitVeterancy.get_status({"veterancy" : 1, "experience" : 0.0})))
	var unit_kind : String = kind if not kind.is_empty() else str(data.get("type", data.get("kind", "")))
	portrait = UnitPortraits.texture(unit_kind, team)
	if portrait == null and image_path.begins_with(UnitPortraits.DIRECTORY + "/") and ResourceLoader.exists(image_path):
		portrait = load(image_path)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(180, 116)
	clip_contents = true
	clip_text = true
	add_theme_color_override("font_color", Color.TRANSPARENT)
	add_theme_color_override("font_hover_color", Color.TRANSPARENT)
	add_theme_color_override("font_pressed_color", Color.TRANSPARENT)
	add_theme_color_override("font_disabled_color", Color.TRANSPARENT)
	queue_redraw()


func set_availability(count : int, cost : int, can_buy : bool, reason : String = "") -> void:
	if available == count and price == cost and disabled == not can_buy and availability_note == reason:
		return
	available = count
	price = cost
	disabled = not can_buy
	availability_note = reason
	_refresh_tooltip()
	queue_redraw()


func set_detail_tooltip(details : String) -> void:
	_detail_tooltip = details
	_refresh_tooltip()


func _refresh_tooltip() -> void:
	tooltip_text = _detail_tooltip if availability_note.is_empty() else availability_note + "\n\n" + _detail_tooltip


func _gui_input(event : InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		platoon_click = event.ctrl_pressed


func set_pending_count(count : int) -> void:
	if pending_count != count:
		pending_count = count
		queue_redraw()


func set_veterancy_status(status : Dictionary) -> bool:
	var level : int = int(status.get("level", 1))
	if _veterancy_level == level:
		return false
	_veterancy_level = level
	_veterancy_label = (str(status.get("chevrons", "")) + " " + str(status.get("label", "훈련병"))).strip_edges()
	definition["deployment_veterancy_status"] = status
	queue_redraw()
	return true


func _draw() -> void:
	var font : Font = get_theme_default_font()
	var bold : Font = GameFonts.bold()
	var ink : Color = MUTED if disabled else INK
	draw_rect(Rect2(Vector2.ZERO, size), PANEL)
	_draw_caption(bold, ink)
	var middle := Rect2(2, 28, size.x - 4, size.y - 56)
	_draw_portrait(middle, font, bold)
	_draw_inventory(font, ink)
	var outline : Color = RULE
	var outline_width : float = 1.0
	if pending_count > 0:
		outline = AMBER
		outline_width = 2.0
	elif (is_hovered() or has_focus()) and not disabled:
		outline = CYAN
		outline_width = 2.0
	draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), outline, false, outline_width)


func _draw_caption(bold : Font, ink : Color) -> void:
	draw_rect(Rect2(1, 1, size.x - 2, 26), PLATE)
	var title : String = GameLocale.text(str(definition.get("deployment_title", definition.get("name", ""))))
	var title_x : float = 11.0
	if slot <= 9:
		draw_rect(Rect2(6, 5, 20, 17), PANEL)
		draw_line(Vector2(6, 5), Vector2(6, 22), RULE if disabled else CYAN)
		draw_string(READOUT_FONT, Vector2(7, 17), str(slot), HORIZONTAL_ALIGNMENT_CENTER, 18, 12, ink)
		title_x = 32.0
	var title_width : float = size.x - title_x - 8.0
	if bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > title_width:
		title = GameLocale.text(str(definition.get("short_name", title)))
	draw_string(bold, Vector2(title_x, 19), title, HORIZONTAL_ALIGNMENT_LEFT, title_width, 14, ink)


func _draw_portrait(middle : Rect2, font : Font, bold : Font) -> void:
	draw_rect(middle, PLATE)
	if portrait != null:
		var image_size : Vector2 = portrait.get_size()
		var image_scale : float = maxf(middle.size.x / image_size.x, middle.size.y / image_size.y)
		var source_size : Vector2 = middle.size / image_scale
		var source : Rect2 = Rect2((image_size - source_size) * 0.5, source_size)
		var tint := Color(0.63, 0.70, 0.78) if disabled else Color(0.94, 0.98, 1.0)
		draw_texture_rect_region(portrait, middle, source, tint)
	else:
		var category : String = str(definition.get("category", "VEH"))
		draw_string(bold, middle.position + Vector2(12, middle.size.y * 0.5 + 7), category, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, MUTED)
	draw_line(middle.position, Vector2(middle.end.x, middle.position.y), RULE)
	draw_line(Vector2(middle.position.x, middle.end.y), middle.end, RULE)
	if not transport_label.is_empty():
		var transport_text : String = GameLocale.text(transport_label)
		var transport_width : float = minf(middle.size.x, font.get_string_size(transport_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0)
		var transport_rect := Rect2(middle.end - Vector2(transport_width, 19), Vector2(transport_width, 18))
		draw_rect(transport_rect, Color(PANEL, 0.96))
		draw_string(font, transport_rect.position + Vector2(6, 13), transport_text, HORIZONTAL_ALIGNMENT_LEFT, transport_width - 12.0, 11, MUTED if disabled else CYAN)
	if not availability_note.is_empty():
		var reason : String = GameLocale.text(availability_note)
		var reason_width : float = minf(middle.size.x - 8.0, bold.get_string_size(reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0)
		var reason_rect := Rect2(middle.position + Vector2(4, 4), Vector2(reason_width, 20))
		draw_rect(reason_rect, Color(PANEL, 0.97))
		draw_line(reason_rect.position, reason_rect.position + Vector2(0.0, reason_rect.size.y), AMBER, 2.0)
		draw_string(bold, reason_rect.position + Vector2(6, 14), reason, HORIZONTAL_ALIGNMENT_LEFT, reason_width - 12.0, 11, AMBER)
	elif pending_count > 0:
		var pending_text : String = GameLocale.text("배치") + " ×%d" % pending_count
		var pending_width : float = bold.get_string_size(pending_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
		var pending_rect := Rect2(middle.position + Vector2(4, 4), Vector2(pending_width, 20))
		draw_rect(pending_rect, AMBER)
		draw_string(bold, pending_rect.position + Vector2(6, 14), pending_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PANEL)


func _draw_inventory(font : Font, ink : Color) -> void:
	var reserve : String = "×%d" % available
	var rank : String = GameLocale.text(_veterancy_label)
	var cost_label : String = GameLocale.text("비용")
	var cost : String = str(price)
	var cost_width : float = READOUT_FONT.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var cost_label_width : float = font.get_string_size(cost_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var cost_x : float = size.x - cost_width - 9.0
	var cost_label_x : float = cost_x - cost_label_width - 6.0
	var divider_x : float = cost_label_x - 8.0
	var rank_x : float = 14.0 + READOUT_FONT.get_string_size(reserve, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_rect(Rect2(divider_x, size.y - 27, size.x - divider_x - 1, 26), PLATE)
	draw_line(Vector2(divider_x, size.y - 27), Vector2(divider_x, size.y - 1), RULE)
	draw_string(READOUT_FONT, Vector2(8, size.y - 8), reserve, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	draw_string(font, Vector2(rank_x, size.y - 9), rank, HORIZONTAL_ALIGNMENT_LEFT, divider_x - rank_x - 4.0, 11, MUTED)
	draw_string(font, Vector2(cost_label_x, size.y - 9), cost_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED)
	draw_string(READOUT_FONT, Vector2(cost_x, size.y - 8), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, MUTED if disabled else CYAN)
