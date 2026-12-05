extends Control

const Battle = preload("res://scripts/battle_sim.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const Campaign = preload("res://scripts/campaign_state.gd")
const Divisions = preload("res://scripts/campaign_divisions.gd")
const OperationsMap = preload("res://scripts/operations_map.gd")
const Settings = preload("res://scripts/game_settings.gd")
const CombatAudio = preload("res://scripts/combat_audio.gd")
const CampaignScore = preload("res://scripts/campaign_score.gd")
const ReinforcementCard = preload("res://scripts/reinforcement_card.gd")
const TitleScreen = preload("res://scripts/title_screen.gd")
const IntroPlayer = preload("res://scripts/intro_player.gd")
const GameFonts = preload("res://scripts/game_fonts.gd")
const UnitPortraits = preload("res://scripts/unit_portraits.gd")
const BattleLoadingScreen = preload("res://scripts/battle_loading_screen.gd")
const UnitVeterancy = preload("res://scripts/unit_veterancy.gd")
const GameLocale = preload("res://scripts/game_locale.gd")
const MissionObjectiveOverlay = preload("res://scripts/mission_objective_overlay.gd")
const TutorialScreen = preload("res://scripts/tutorial_screen.gd")
const READOUT_FONT = preload("res://assets/distribution/fonts/IBMPlexMono-Medium.ttf")
const BG = Color("10181e")
const PANEL = Color("1b272d")
const PANEL_ALT = Color("26363d")
const LINE = Color("50626a")
const INK = Color("f0ece0")
const MUTED = Color("bdc9ca")
const BLUE = Color("a3cdd6")
const RED = Color("e5a391")
const GOLD = Color("e4c18b")
const HUD_SURFACE := Color("101b27")
const HUD_RAISED := Color("1c2d3e")
const HUD_RULE := Color("3f586f")
const HUD_INK := Color("e7edf2")
const HUD_MUTED := Color("aabac9")
const HUD_CYAN := Color("83bdd3")
const HUD_AMBER := Color("e8bf73")

var sim = Battle.new()
var campaign = Campaign.new()
var tactical : bool = false
var map_view : Control
var shell : VBoxContainer
var content : HBoxContainer
var left_stack : VBoxContainer
var right_stack : VBoxContainer
var center_stack : VBoxContainer
var modal : Control
var top_status : Label
var top_resource : Label
var mode_label : Label
var map_title : Label
var map_subtitle : Label
var notice_label : Label
var footer_label : Label
var left_status : Label
var blue_score_label : Label
var red_score_label : Label
var blue_progress : ProgressBar
var red_progress : ProgressBar
var objective_label : Label
var log_label : Label
var detail_title : Label
var detail_subtitle : Label
var detail_body : Label
var detail_health : ProgressBar
var weapon_panel_label : Label
var weapon_list_box : VBoxContainer
var _weapon_buttons : Array[Button] = []
var _weapon_signature : String = ""
var primary_button : Button
var support_button : Button
var pause_button : Button
var speed_button : Button
var deployment_buttons : Dictionary = {}
var action_buttons : Dictionary = {}
var ui_elapsed : float = 0.0
var report_shown : bool = false
var smoke_mode : bool = false
var group_list : VBoxContainer
var group_summary : Label
var group_buttons : Dictionary = {}
var move_group_button : Button
var refit_button : Button
var end_day_button : Button
var fuel_bar : ProgressBar
var morale_bar : ProgressBar
var unit_status : Label
var deck_cards : GridContainer
var deck_category : String = "LOG"
var _entry_view_index : int = 0
var deck_types : Array[String] = []
var category_buttons : Dictionary = {}
var control_groups : Dictionary = {}
var _control_group_panel : PanelContainer
var _control_group_buttons : Array[Button] = []
var begin_combat_button : Button
var battle_rules : Label
var preferences = Settings.new()
var audio_controller : Node
var score := CampaignScore.new()
var _quitting : bool = false
var battle_canvas : Control
var inspector_panel : PanelContainer
var fps_label : Label
var inspector_enabled : bool = true
var _fps_accumulator : float = 0.0
var campaign_photo : TextureRect
var campaign_order_hint : Label
var campaign_rest_button : Button
var _modal_dismiss : Callable
var _modal_return_focus : Control
var _campaign_battlefield : Label
var title_screen : Control
var intro_player : Control
var _intro_return : Callable
var _intro_background_suspended : bool = false
var _intro_map_state : Dictionary = {}
var _intro_viewport_states : Array[Dictionary] = []
var _battle_loading : bool = false
var _loading_screen : CanvasLayer
var aircraft_panel : PanelContainer
var aircraft_list : VBoxContainer
var _aircraft_rows : Dictionary = {}
var concealment_label : Label
var _concealed_selection : bool = false
var _concealment_clock : float = 0.0
var _veterancy_progress : ProgressBar
var _mission_panel : PanelContainer
var _battle_log_panel : PanelContainer
var _reinforcement_panel : PanelContainer
var _reinforcement_tabs : GridContainer
var _reinforcement_cards : ScrollContainer
var _reinforcement_toggle : Button
var _reinforcement_hint : Label
var _reinforcements_open : bool = false
var _inspector_details : ScrollContainer
var _inspector_expanded : bool = false
var _inspector_expand_button : Button
var _selected_formation : Label
var _selection_strip : HBoxContainer
var _selection_slots : Array[Button] = []
var _selection_back : Button
var _selection_next : Button
var _selection_page : int = 0
var _selection_rank : VBoxContainer
var _unit_context_button : Button
var _aircraft_toggle : Button
var _aircraft_details : ScrollContainer
var _aircraft_expanded : bool = false
var _elimination_label : Label
var _battle_formations_button : Button
var _battle_territory_row : HBoxContainer
var _battle_objective_cue : Label
var _battle_phase_label : Label
var _unit_meter_values : Array[Label] = []
var _battle_notice_panel : PanelContainer
var _notice_lifetime : float = 0.0
var _notice_in_deployment : bool = false
var tutorial_screen : Control
var _tutorial_previous_pause : bool = false
var _campaign_stage_label : Label
var _campaign_group_title : Label
var _campaign_group_portrait : TextureRect
var _campaign_inventory : GridContainer
var _campaign_roster_list_open := true
var _campaign_roster_panel : Control
var _campaign_info_panel : Control
var _contact_cycle : Button
var _contact_sides : Array[Label] = []
var _campaign_command_bar : HBoxContainer
var _campaign_map_tools : HBoxContainer
var _campaign_region_label : Label
var _sector_line_labels : Array[Label] = []
var _division_placement_bar : PanelContainer
var _division_placement_title : Label
var _division_placement_hint : Label
var _campaign_info_button : Button
var _campaign_roster_button : Button
var _campaign_info_open : bool = false
var _has_campaign_save := false
var _campaign_save_failed := false
var _objective_focus_button : Button
var _mission_location_button : Button
const BATTLEFIELD_NAMES = {"jsa" : "판문점 공동경비구역", "kaesong_outskirts" : "개성 외곽", "kaesong_city" : "개성 시가지"}
const CATEGORIES = ["LOG", "INF", "REC", "TNK", "SUP", "VEH", "HEL", "AIR"]
const CATEGORY_NAMES = ["군수", "보병", "정찰", "전차", "지원", "차량", "헬기", "항공"]
const CONTROL_GROUP_SLOTS := 9


func _ready() -> void:
	preferences.load_settings()
	get_window().title = GameLocale.text(GameLocale.GAME_TITLE)
	add_child(score)
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(_request_quit)
	audio_controller = CombatAudio.new()
	add_child(audio_controller)
	_build_theme()
	campaign.reset()
	smoke_mode = "--smoke-test" in OS.get_cmdline_user_args()
	if not smoke_mode:
		_has_campaign_save = campaign.load_game()
	var normal_launch : bool = DisplayServer.get_name() != "headless" and not "--script" in OS.get_cmdline_args() and not smoke_mode
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-"): normal_launch = false
	if not normal_launch:
		_enter_campaign()
	if smoke_mode:
		call_deferred("_run_smoke_test")
	elif "--capture-campaign" in OS.get_cmdline_user_args():
		campaign.reset()
		_enter_campaign()
		call_deferred("_capture", "campaign")
	elif "--capture-battle" in OS.get_cmdline_user_args():
		campaign.reset()
		await _start_battle()
		call_deferred("_capture", "battle")
	elif "--capture-menu" in OS.get_cmdline_user_args():
		_show_main_menu(false)
		call_deferred("_capture_presentation", "menu")
	elif normal_launch:
		_show_main_menu(false)
		if OS.has_feature("web"):
			await RenderingServer.frame_post_draw
			JavaScriptBridge.eval("if (typeof window.panmunjomFirstFrame === 'function') window.panmunjomFirstFrame();")


func _build_theme() -> void:
	var ui_theme = Theme.new()
	ui_theme.default_font = GameFonts.regular()
	ui_theme.default_font_size = 14
	ui_theme.set_color("font_color", "Label", INK)
	ui_theme.set_color("font_color", "Button", INK)
	ui_theme.set_color("font_hover_color", "Button", INK)
	ui_theme.set_color("font_disabled_color", "Button", Color("94a2a7"))
	ui_theme.set_stylebox("normal", "Button", _box(PANEL_ALT, LINE))
	ui_theme.set_stylebox("hover", "Button", _box(Color("344954"), Color("819ba4")))
	ui_theme.set_stylebox("pressed", "Button", _box(Color("37484e"), GOLD))
	ui_theme.set_stylebox("focus", "Button", _box(Color.TRANSPARENT, GOLD))
	ui_theme.set_stylebox("disabled", "Button", _box(Color("202b30"), Color("45535a")))
	ui_theme.set_stylebox("panel", "PopupMenu", _box(PANEL, LINE))
	ui_theme.set_stylebox("hover", "PopupMenu", _box(PANEL_ALT, GOLD))
	ui_theme.set_stylebox("panel", "TooltipPanel", _box(PANEL, Color("71858d")))
	ui_theme.set_color("font_color", "TooltipLabel", INK)
	ui_theme.set_font_size("font_size", "TooltipLabel", 15)
	ui_theme.set_constant("line_spacing", "TooltipLabel", 4)
	ui_theme.set_color("font_color", "PopupMenu", INK)
	ui_theme.set_constant("v_separation", "PopupMenu", 7)
	ui_theme.set_constant("h_separation", "HBoxContainer", 12)
	ui_theme.set_constant("v_separation", "VBoxContainer", 12)
	ui_theme.set_stylebox("background", "ProgressBar", _box(BG))
	ui_theme.set_stylebox("fill", "ProgressBar", _box(BLUE))
	theme = ui_theme


func _box(color : Color, border : Color = Color.TRANSPARENT, radius : int = 0) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0.0 else 0)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _label(text : String, font_size : int = 14, color : Color = INK, parent : Node = null) -> Label:
	var item = Label.new()
	item.text = GameLocale.text(text)
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	if parent != null:
		parent.add_child(item)
	return item


func _heading(caption : String, font_size : int, color : Color, parent : Node) -> Label:
	var label := _label(caption, font_size, color, parent)
	label.add_theme_font_override("font", GameFonts.bold())
	return label


func _readout(caption : String, font_size : int, color : Color, parent : Node) -> Label:
	var label := _label(caption, font_size, color, parent)
	label.add_theme_font_override("font", READOUT_FONT)
	return label


func _compass_mark(parent : Control, diameter : int) -> void:
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(diameter, diameter)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(mark)
	mark.draw.connect(func ():
		var origin := mark.size * 0.5
		var radius := diameter * 0.37
		mark.draw_arc(origin, radius, 0, TAU, 48, Color("8c805e"), 1, true)
		mark.draw_line(origin - Vector2(radius + 3, 0), origin + Vector2(radius + 3, 0), Color("8c805e"), 1, true)
		var north := origin + Vector2(0, -radius - 3)
		var south := origin + Vector2(0, radius + 3)
		mark.draw_colored_polygon(PackedVector2Array([north, origin + Vector2(radius * 0.35, 0), origin]), GOLD)
		mark.draw_colored_polygon(PackedVector2Array([south, origin - Vector2(radius * 0.35, 0), origin]), BLUE)
		mark.draw_line(north, south, GOLD, 1, true))


func _paragraph(text : String, parent : Node, font_size : int = 14, color : Color = MUTED) -> Label:
	var item = _label(text, font_size, color, parent)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_constant_override("line_spacing", 6)
	return item


func _button(text : String, callback : Callable, parent : Node, accent : bool = false) -> Button:
	var button = Button.new()
	button.text = GameLocale.text(text)
	button.custom_minimum_size.y = 42
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_ALL if is_instance_valid(modal) and modal.is_ancestor_of(parent) else Control.FOCUS_NONE
	button.pressed.connect(callback)
	button.pressed.connect(func ():
		if is_instance_valid(audio_controller):
			audio_controller.play_ui())
	if accent:
		button.add_theme_stylebox_override("normal", _box(GOLD, Color("e9d2a5")))
		button.add_theme_stylebox_override("hover", _box(Color("ebd3a6"), GOLD))
		button.add_theme_stylebox_override("pressed", _box(Color("bea274"), GOLD))
		var focus_style := _box(Color.TRANSPARENT, BG)
		focus_style.set_border_width_all(2)
		button.add_theme_stylebox_override("focus", focus_style)
		button.add_theme_color_override("font_color", BG)
		button.add_theme_color_override("font_focus_color", BG)
		button.add_theme_color_override("font_hover_color", BG)
		button.add_theme_color_override("font_hover_pressed_color", BG)
		button.add_theme_color_override("font_pressed_color", BG)
		button.add_theme_font_override("font", GameFonts.bold())
	parent.add_child(button)
	return button


func _spacer(parent : Node, stretch : bool = false, height : float = 0.0) -> Control:
	var item = Control.new()
	item.custom_minimum_size.y = height
	if stretch:
		item.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(item)
	return item


func _divider(parent : Node) -> void:
	var line = ColorRect.new()
	line.color = LINE
	line.custom_minimum_size.y = 1
	parent.add_child(line)


func _panel(parent : Node, width : float = 0, scrollable : bool = false) -> VBoxContainer:
	var panel = PanelContainer.new()
	var style := _box(PANEL, LINE)
	style.set_content_margin_all(9)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = width
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	if scrollable:
		var scroll = ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		margin.add_child(scroll)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(column)
	else :
		margin.add_child(column)
	return column


func _rebuild() -> void:
	if is_instance_valid(audio_controller):
		audio_controller.unbind_battle()
	if is_instance_valid(shell):
		remove_child(shell)
		shell.queue_free()
	deployment_buttons.clear()
	action_buttons.clear()
	group_buttons.clear()
	category_buttons.clear()
	_aircraft_rows.clear()
	_concealed_selection = false
	var background = get_node_or_null("Background")
	if background == null:
		background = ColorRect.new()
		background.name = "Background"
		background.color = BG
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(background)
	if tactical:
		_build_tactical_layout()
		return
	shell = VBoxContainer.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.offset_left = 12
	shell.offset_top = 8
	shell.offset_right = -12
	shell.offset_bottom = -8
	shell.add_theme_constant_override("separation", 5)
	add_child(shell)
	_build_header()
	content = HBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(content)
	center_stack = VBoxContainer.new()
	center_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_stack.add_theme_constant_override("separation", 5)
	content.add_child(center_stack)
	var command_rail := VBoxContainer.new()
	command_rail.custom_minimum_size.x = 286
	command_rail.add_theme_constant_override("separation", 5)
	content.add_child(command_rail)
	left_stack = _panel(command_rail, 286, true)
	left_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_campaign_roster_panel = command_rail.get_child(-1)
	right_stack = _panel(command_rail, 286, true)
	_campaign_info_panel = command_rail.get_child(-1)
	_build_center()
	if tactical:
		_build_battle_left()
		_build_battle_right()
		_build_deployment()
	else :
		_build_campaign_left()
		_build_campaign_right()
		_build_campaign_commands()
		_contact_cycle = _campaign_button("", _next_engagement, command_rail)
		end_day_button = _campaign_button(GameLocale.text("턴 종료  →"), _advance_day, command_rail, true)
		end_day_button.custom_minimum_size.y = 47
		end_day_button.add_theme_stylebox_override("normal", _box(Color("38543b"), Color("789566")))
		end_day_button.add_theme_stylebox_override("hover", _box(Color("526e46"), Color("bdd893")))
		end_day_button.add_theme_stylebox_override("pressed", _box(Color("314831"), Color("92ac77")))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			end_day_button.add_theme_color_override(state, Color("f1f4df"))
	_build_footer()
	_update_ui()


func _build_header() -> void:
	var row = HBoxContainer.new()
	row.custom_minimum_size.y = 48
	row.add_theme_constant_override("separation", 10)
	shell.add_child(row)
	var bank := PanelContainer.new()
	var bank_style := _box(Color("152632"), Color("587084"))
	bank_style.border_width_left = 3
	bank_style.content_margin_top = 2
	bank_style.content_margin_bottom = 2
	bank.add_theme_stylebox_override("panel", bank_style)
	row.add_child(bank)
	var balance := VBoxContainer.new()
	balance.add_theme_constant_override("separation", 0)
	balance.alignment = BoxContainer.ALIGNMENT_CENTER
	bank.add_child(balance)
	_heading("정치 포인트", 11, HUD_CYAN, balance)
	top_resource = _heading("", 20, INK, balance)
	_hud_button("사단·비행단 배치", _show_recruitment, row).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title_col = VBoxContainer.new()
	title_col.add_theme_constant_override("separation", 0)
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_col)
	_label(GameLocale.GAME_TITLE, 12, GOLD, title_col)
	map_title = _heading("", 21, INK, title_col)
	map_title.clip_text = true
	map_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_campaign_map_tools = HBoxContainer.new()
	_campaign_map_tools.add_theme_constant_override("separation", 3)
	_campaign_map_tools.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_campaign_map_tools)
	var status_col = VBoxContainer.new()
	status_col.alignment = BoxContainer.ALIGNMENT_CENTER
	status_col.add_theme_constant_override("separation", 0)
	row.add_child(status_col)
	top_status = _readout("", 16, INK, status_col)
	var badge = PanelContainer.new()
	var badge_style := _box(PANEL, LINE)
	badge_style.set_content_margin_all(6)
	badge.add_theme_stylebox_override("panel", badge_style)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	mode_label = _label("", 12, MUTED, badge)
	_hud_button("도움말  H", _show_help, row).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hud_button("메인 메뉴", _show_main_menu.bind(false), row).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_divider(shell)


func _build_center() -> void:
	_hud_button("위치 초기화", func () : map_view.reset_camera(), _campaign_map_tools)
	_hud_button("선택 전투단", func () : map_view.focus_selection(), _campaign_map_tools)
	_campaign_roster_button = _hud_button("전투단",_toggle_campaign_roster,_campaign_map_tools)
	_campaign_info_button = _hud_button("지역 정보",_toggle_campaign_info,_campaign_map_tools)
	var frame = PanelContainer.new()
	var edge := _box(PANEL, LINE)
	edge.set_content_margin_all(1)
	frame.add_theme_stylebox_override("panel", edge)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_stack.add_child(frame)
	map_view = OperationsMap.new()
	map_view.custom_minimum_size = Vector2(400, 390)
	map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_view.sim = sim
	map_view.campaign = campaign
	map_view.tactical = tactical
	map_view.sector_selected.connect(_select_sector)
	map_view.order_issued.connect(_notice)
	map_view.selection_changed.connect(_update_ui)
	map_view.support_requested.connect(_request_support)
	map_view.tactical_order_requested.connect(_tactical_order)
	map_view.unit_placement_requested.connect(_place_units)
	map_view.aircraft_sortie_requested.connect(_dispatch_aircraft)
	map_view.transport_boarding_requested.connect(_load_transport)
	map_view.group_selected.connect(_select_group)
	if not tactical:
		map_view.campaign_move_requested.connect(_campaign_map_move)
		map_view.engagement_requested.connect(_focus_engagement)
		map_view.division_deployment_requested.connect(_place_division)
		map_view.division_deployment_changed.connect(_sync_division_placement)
		map_view.sector_formations_requested.connect(_show_sector_formations)
	frame.add_child(map_view)
	if not tactical:
		var sector_strip := HBoxContainer.new()
		sector_strip.add_theme_constant_override("separation", 14)
		center_stack.add_child(sector_strip)
		_campaign_region_label = _label("", 14, GOLD, sector_strip)
		_campaign_region_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_sector_line_labels.clear()
		for team in [0, 1]:
			var line := _paragraph("", sector_strip, 14, BLUE if team == 0 else RED)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.max_lines_visible = 2
			line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_sector_line_labels.append(line)
		_campaign_command_bar = HBoxContainer.new()
		_campaign_command_bar.add_theme_constant_override("separation",6)
		center_stack.add_child(_campaign_command_bar)


func _build_campaign_left() -> void:
	_heading("전투단 사령부", 14, GOLD, left_stack)
	_campaign_group_title = _heading("", 19, INK, left_stack)
	_campaign_group_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 7)
	left_stack.add_child(identity)
	_campaign_group_portrait = TextureRect.new()
	_campaign_group_portrait.custom_minimum_size = Vector2(76, 66)
	_campaign_group_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_campaign_group_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	identity.add_child(_campaign_group_portrait)
	group_summary = _paragraph("", identity, 13, INK)
	group_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group_summary.add_theme_constant_override("line_spacing", 2)
	var upkeep := HBoxContainer.new()
	upkeep.add_theme_constant_override("separation", 4)
	left_stack.add_child(upkeep)
	refit_button = _campaign_button(GameLocale.text("재정비 · %d AP") % campaign.refit_ap_cost, _refit_group, upkeep)
	campaign_rest_button = _campaign_button(GameLocale.text("휴식 · %d AP") % campaign.rest_ap_cost, _rest_group, upkeep)
	refit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campaign_rest_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_divider(left_stack)
	_heading("잔존 편제", 13, GOLD, left_stack)
	_campaign_inventory = GridContainer.new()
	_campaign_inventory.columns = 1
	_campaign_inventory.add_theme_constant_override("h_separation", 4)
	_campaign_inventory.add_theme_constant_override("v_separation", 3)
	left_stack.add_child(_campaign_inventory)
	_spacer(left_stack, true)
	_divider(left_stack)
	_heading("현재 임무", 13, GOLD, left_stack)
	_campaign_stage_label = _heading("", 18, INK, left_stack)
	_campaign_stage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_status = _label("", 13, BLUE, left_stack)
	objective_label = _paragraph("", left_stack, 14, INK)
	objective_label.max_lines_visible = 3
	objective_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_build_map_roster()
	_campaign_button(GameLocale.text("임무 지시"), _show_current_operation_briefing, left_stack)
	if campaign.campaign_stage > 0:
		_campaign_button(GameLocale.text("증원 전문"), _show_reinforcement_dispatch, left_stack)
	if not campaign.last_mission_report.is_empty():
		_campaign_button(GameLocale.text("최근 전투 결과"), _show_last_battle_report, left_stack)
	var bottom = HBoxContainer.new()
	left_stack.add_child(bottom)
	_campaign_button(GameLocale.text("저장"), _save_campaign, bottom).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campaign_button(GameLocale.text("새 작전"), _confirm_reset, bottom).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_campaign_commands() -> void:
	var formations := _campaign_button(GameLocale.text("배치 부대 보기"), func(): _show_sector_formations(campaign.selected_sector), _campaign_command_bar)
	formations.custom_minimum_size.x = maxf(100, formations.get_theme_font("font").get_string_size(formations.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 20)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campaign_command_bar.add_child(spacer)
	move_group_button.reparent(_campaign_command_bar)
	primary_button.reparent(_campaign_command_bar)
	move_group_button.custom_minimum_size.x = 150
	primary_button.custom_minimum_size.x = 190
	_division_placement_bar = PanelContainer.new()
	_division_placement_bar.custom_minimum_size.y = 44
	var placement_style := _box(PANEL, GOLD)
	placement_style.border_width_left = 3
	placement_style.set_content_margin_all(6)
	_division_placement_bar.add_theme_stylebox_override("panel", placement_style)
	_division_placement_bar.hide()
	center_stack.add_child(_division_placement_bar)
	var placement_row := HBoxContainer.new()
	placement_row.add_theme_constant_override("separation", 14)
	_division_placement_bar.add_child(placement_row)
	_division_placement_title = _heading("", 15, GOLD, placement_row)
	_division_placement_hint = _label("", 14, INK, placement_row)
	_division_placement_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_division_placement_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cancel := _campaign_button("배치 취소 (Esc)", _cancel_division_placement, placement_row)
	cancel.custom_minimum_size.x = 146
	_sync_campaign_panels()


func _build_map_roster() -> void:
	var tray := PanelContainer.new()
	var plate := _box(Color("12202bea"), Color("59707d"))
	plate.set_content_margin_all(4)
	tray.add_theme_stylebox_override("panel", plate)
	tray.position = Vector2(12, 12)
	tray.custom_minimum_size.x = 246
	map_view.add_child(tray)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	tray.add_child(column)
	var toggle := _hud_button("", func():
		_campaign_roster_list_open = not _campaign_roster_list_open
		_sync_map_roster(), column)
	toggle.name = "RosterToggle"
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var scroll := ScrollContainer.new()
	scroll.name = "RosterScroll"
	scroll.custom_minimum_size.y = 260
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	group_list = VBoxContainer.new()
	group_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group_list.add_theme_constant_override("separation", 2)
	scroll.add_child(group_list)
	_sync_map_roster()


func _sync_map_roster() -> void:
	var scroll := group_list.get_parent() as ScrollContainer
	scroll.visible = _campaign_roster_list_open
	var toggle := scroll.get_parent().get_node("RosterToggle") as Button
	toggle.text = GameLocale.text("전투단 선택") + ("   ▴" if scroll.visible else "   ▾")
	scroll.get_parent().get_parent().reset_size()


func _update_campaign_inventory(group : Dictionary) -> void:
	var counts := {}
	for record in Divisions.Transport.flatten(group.get("roster", [])):
		counts[record.type] = int(counts.get(record.type, 0)) + 1
	var key := [counts, GameLocale.get_locale(), group.get("team", 0)]
	if _campaign_inventory.get_meta("shown", []) == key:
		return
	_campaign_inventory.set_meta("shown", key)
	for child in _campaign_inventory.get_children():
		_campaign_inventory.remove_child(child)
		child.queue_free()
	for kind in counts:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 3)
		_campaign_inventory.add_child(row)
		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(41, 27)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture = UnitPortraits.texture(kind, int(group.team))
		row.add_child(portrait)
		var title := GameLocale.text(str(sim.get_unit_definition(kind, int(group.team)).name))
		var label := _label(title, 12, INK, row)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_readout("×%d" % counts[kind], 13, BLUE, row)
		row.tooltip_text = title + "  ×%d" % counts[kind]
		for child in row.get_children():
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _toggle_campaign_roster() -> void:
	_campaign_info_open = false
	_sync_campaign_panels()


func _toggle_campaign_info() -> void:
	_campaign_info_open = true
	_sync_campaign_panels()


func _sync_campaign_panels() -> void:
	if tactical: return
	if is_instance_valid(_campaign_roster_panel): _campaign_roster_panel.visible = not _campaign_info_open
	if is_instance_valid(_campaign_info_panel): _campaign_info_panel.visible = _campaign_info_open
	if is_instance_valid(_campaign_roster_button): _campaign_roster_button.disabled = not _campaign_info_open
	if is_instance_valid(_campaign_info_button): _campaign_info_button.disabled = _campaign_info_open


func _campaign_button(text : String, callback : Callable, parent : Node, accent : bool = false) -> Button:
	var button : Button = _button(text, callback, parent, accent)
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text = text
	button.custom_minimum_size.y = 36
	button.add_theme_font_size_override("font_size", 13)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style : StyleBox = button.get_theme_stylebox(state).duplicate()
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		style.content_margin_left = 8
		style.content_margin_right = 8
		button.add_theme_stylebox_override(state, style)
	return button


func _build_campaign_right() -> void:
	_label(GameLocale.text("지역 명령"), 12, GOLD, right_stack)
	detail_title = _label("", 20, INK, right_stack)
	detail_title.clip_text = true
	detail_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail_subtitle = _label("", 12, BLUE, right_stack)
	detail_body = _paragraph("", right_stack, 12, INK)
	detail_body.add_theme_constant_override("line_spacing", 3)
	_contact_sides.clear()
	for team in [0, 1]:
		_contact_sides.append(_paragraph("", right_stack, 14, BLUE if team == 0 else RED))
	campaign_order_hint = _paragraph("", right_stack, 13, GOLD)
	campaign_order_hint.add_theme_constant_override("line_spacing", 3)
	move_group_button = _campaign_button(GameLocale.text("이동 · 2 AP"), _move_group, right_stack)
	primary_button = _campaign_button("", _campaign_primary_action, right_stack, true)
	_divider(right_stack)
	_label("전술 전장", 12, MUTED, right_stack)
	_campaign_battlefield = _paragraph("", right_stack, 13, INK)
	campaign_photo = TextureRect.new()
	campaign_photo.custom_minimum_size = Vector2(220, 90)
	campaign_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	campaign_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	campaign_photo.clip_contents = true
	campaign_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_stack.add_child(campaign_photo)
	_divider(right_stack)
	_label(GameLocale.text("작전 기록"), 11, MUTED, right_stack)
	log_label = _paragraph("", right_stack, 12, MUTED)
	log_label.add_theme_constant_override("line_spacing", 3)


func _build_battle_left() -> void:
	_label(GameLocale.text("01  /  전투 상황"), 11, GOLD, left_stack)
	_label(GameLocale.text("전선을 유지하라"), 21, INK, left_stack)
	left_status = _label("", 13, BLUE, left_stack)
	_divider(left_stack)
	var blue_row = HBoxContainer.new()
	left_stack.add_child(blue_row)
	_label(GameLocale.text("연합군"), 13, BLUE, blue_row)
	blue_score_label = _label("0", 20, BLUE, blue_row)
	blue_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blue_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	blue_progress = _progress(left_stack, BLUE)
	var red_row = HBoxContainer.new()
	left_stack.add_child(red_row)
	_label(GameLocale.text("북한군"), 13, RED, red_row)
	red_score_label = _label("0", 20, RED, red_row)
	red_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	red_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	red_progress = _progress(left_stack, RED)
	battle_rules = _paragraph("", left_stack, 12)
	_divider(left_stack)
	_label(GameLocale.text("전선 통제"), 11, GOLD, left_stack)
	objective_label = _paragraph("", left_stack, 13, INK)
	_spacer(left_stack, true)
	_label(GameLocale.text("전술 통신"), 11, MUTED, left_stack)
	log_label = _paragraph("", left_stack, 11, MUTED)
	_divider(left_stack)
	var row = HBoxContainer.new()
	left_stack.add_child(row)
	pause_button = _button(GameLocale.text("일시정지"), _toggle_pause, row)
	pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_button = _button("×1", _cycle_speed, row)
	_button(GameLocale.text("전투 철수"), _retreat, left_stack)


func _build_battle_right() -> void:
	_label(GameLocale.text("02  /  부대 통제"), 11, GOLD, right_stack)
	detail_title = _label(GameLocale.text("부대를 선택하세요"), 19, INK, right_stack)
	detail_subtitle = _label(GameLocale.text("좌클릭 · 드래그 선택"), 12, BLUE, right_stack)
	detail_health = _progress(right_stack, BLUE)
	fuel_bar = _progress(right_stack, GOLD)
	morale_bar = _progress(right_stack, Color("a4bb8e"))
	unit_status = _label("", 11, MUTED, right_stack)
	concealment_label = _label("", 12, Color("9dd3a1"), right_stack)
	concealment_label.visible = false
	detail_body = _paragraph("", right_stack, 12, INK)
	weapon_panel_label = _label(GameLocale.text("장착 무장 · 클릭하여 ON/OFF"), 11, GOLD, right_stack)
	weapon_panel_label.visible = false
	weapon_list_box = VBoxContainer.new()
	weapon_list_box.add_theme_constant_override("separation", 4)
	weapon_list_box.visible = false
	right_stack.add_child(weapon_list_box)
	_divider(right_stack)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	right_stack.add_child(grid)
	var commands = [
		[GameLocale.text("전투부대 선택"), _select_combat], [GameLocale.text("가시선  O"), func () : map_view.show_optics = not map_view.show_optics],
		[GameLocale.text("공격 이동  Q"), _attack_mode], [GameLocale.text("정지  X"), _stop_selected],
		[GameLocale.text("도로 이동  G"), _target_mode.bind("fast")], [GameLocale.text("후진  V"), _target_mode.bind("reverse")],
		[GameLocale.text("지점 사격  T"), _target_mode.bind("fire")], [GameLocale.text("연막  B"), _target_mode.bind("smoke")],
		[GameLocale.text("하차  U"), _unload], [GameLocale.text("탑승  L"), _load_transport],
		[GameLocale.text("레이더  R"), _toggle_radar], [GameLocale.text("무장 통제  Z"), _toggle_weapons],
		[GameLocale.text("항공 귀환  E"), _evacuate], [GameLocale.text("부대 위치  F"), _focus_selected],
		[GameLocale.text("시가지 이탈  J"), _leave_urban]
	]
	for item in commands:
		var button = _button(item[0], item[1], grid)
		button.custom_minimum_size = Vector2(113, 28)
		button.add_theme_font_size_override("font_size", 11)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_divider(right_stack)
	_label(GameLocale.text("화력 지원"), 11, GOLD, right_stack)
	support_button = _button(GameLocale.text("포격 좌표 지정"), _support_mode, right_stack)
	_paragraph(GameLocale.text("전투부대를 전진시키면 전선이 이동합니다. 보병으로 시가지를 확보하고 포병·보급으로 진격을 지원하세요."), right_stack, 11)


func _progress(parent : Node, color : Color) -> ProgressBar:
	var bar = ProgressBar.new()
	bar.custom_minimum_size.y = 5
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", _box(color, Color.TRANSPARENT, 2))
	if tactical:
		var fill = _box(color, Color.TRANSPARENT, 0)
		fill.set_content_margin_all(0)
		var background = _box(Color("0c151f"))
		background.set_content_margin_all(0)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", background)
	parent.add_child(bar)
	return bar


func _build_deployment(parent : Node = null) -> void:
	var area = VBoxContainer.new()
	area.add_theme_constant_override("separation", 6)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(parent if parent != null else shell).add_child(area)
	if is_instance_valid(_reinforcement_panel):
		_reinforcement_toggle = _hud_button("", _toggle_reinforcements, area)
		_reinforcement_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_reinforcement_toggle.add_theme_color_override("font_color", HUD_AMBER)
		_reinforcement_toggle.add_theme_font_override("font", GameFonts.bold())
		_reinforcement_toggle.add_theme_font_size_override("font_size", 14)
		_reinforcement_toggle.tooltip_text = GameLocale.text("증원 카드 열기 / 접기 · F1–F8 분류 선택")
	var tabs = GridContainer.new()
	tabs.columns = 4
	tabs.add_theme_constant_override("h_separation", 4)
	tabs.add_theme_constant_override("v_separation", 3)
	area.add_child(tabs)
	_reinforcement_tabs = tabs
	if is_instance_valid(_reinforcement_panel):
		tabs.visible = _reinforcements_open
	for index in range(CATEGORIES.size()):
		var category : String = CATEGORIES[index]
		var tab = _hud_button("F%d  %s" % [index + 1, GameLocale.text(CATEGORY_NAMES[index])], _request_category.bind(category), tabs, 4.0)
		tab.custom_minimum_size.y = 31
		tab.clip_text = true
		tab.tooltip_text = tab.text
		tab.add_theme_font_size_override("font_size", 12)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		category_buttons[category] = tab
	_reinforcement_hint = _paragraph("", area, 13, INK)
	_reinforcement_hint.add_theme_constant_override("line_spacing", 2)
	_reinforcement_hint.custom_minimum_size.y = 36
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.add_child(scroll)
	if is_instance_valid(_reinforcement_panel):
		_reinforcement_cards = scroll
		scroll.visible = _reinforcements_open
	deck_cards = GridContainer.new()
	deck_cards.columns = 2
	deck_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_cards.add_theme_constant_override("h_separation", 6)
	deck_cards.add_theme_constant_override("v_separation", 6)
	scroll.add_child(deck_cards)
	_set_category(deck_category)


func _set_category(category : String) -> void:
	deck_category = category
	deck_types.clear()
	deployment_buttons.clear()
	for item in deck_cards.get_children():
		deck_cards.remove_child(item)
		item.queue_free()
	for key in sim.catalog:
		var definition : Dictionary = sim.catalog[key]
		if key in ["reserve_tank", "field_engineers", "k1"] and not sim.stock.has(key):
			continue
		if bool(definition.get("story_only", false)) and not campaign.get_battle_stock().has(key):
			continue
		if bool(definition.get("deployable", true)) and not bool(definition.get("package_only", false)) and str(definition.get("category", "TNK")) == category:
			deck_types.append(str(key))
	for index in range(deck_types.size()):
		var kind : String = deck_types[index]
		var card = ReinforcementCard.new()
		var image_path : String = UnitPortraits.path(kind, 0)
		var card_definition : Dictionary = sim.get_unit_definition(kind).duplicate()
		card_definition["cost"] = sim.get_deployment_cost(kind)
		card_definition["deployment_veterancy_status"] = sim.get_deployment_veterancy_status(kind)
		if kind in ["plane", "fighter"]:
			var air_role := "%s (제공)" if kind == "fighter" else "%s (지상지원)"
			card_definition["deployment_title"] = air_role % str(card_definition.get("short_name", "F-4E"))
		var transport_type : String = sim.get_transport_type(kind)
		if not transport_type.is_empty():
			card_definition["deployment_transport_label"] = str(sim.get_unit_definition(transport_type).get("short_name", "APC")) + GameLocale.text(" 탑승")
		card.configure(card_definition, image_path, index, 0, kind)
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.pressed.connect(func(): _deploy(kind, card.platoon_click))
		card.pressed.connect(func () : audio_controller.play_ui())
		deck_cards.add_child(card)
		card.set_detail_tooltip(_unit_tooltip(card_definition))
		deployment_buttons[kind] = card
	if deck_types.is_empty():
		_label(GameLocale.text("이 분류에 가용한 카드가 없습니다."), 13, MUTED, deck_cards)
	for key in category_buttons:
		var tab : Button = category_buttons[key]
		var selected_tab : bool = key == category
		var normal : StyleBoxFlat = tab.get_theme_stylebox("normal")
		normal.bg_color = Color("253e51") if selected_tab else HUD_RAISED
		normal.border_color = HUD_CYAN if selected_tab else HUD_RULE
		normal.border_width_bottom = 2 if selected_tab else 1
		var hover : StyleBoxFlat = tab.get_theme_stylebox("hover")
		hover.border_width_bottom = normal.border_width_bottom
		var ink := HUD_CYAN.lightened(0.25) if selected_tab else HUD_INK
		tab.add_theme_color_override("font_color", ink)
		tab.add_theme_color_override("font_hover_color", ink)
	_update_ui()


func _request_category(category : String) -> void:
	if is_instance_valid(map_view) and category != deck_category:
		map_view.cancel_targeting()
	_reinforcements_open = true
	_mission_panel.hide()
	_battle_log_panel.hide()
	_set_category(category)
	_layout_tactical_panels()


func _unit_tooltip(definition : Dictionary) -> String:
	var armor : Dictionary = definition.get("armor", {})
	var lines : Array[String] = [str(definition.get("name", "")), GameLocale.text("%s · %d 포인트") % [definition.get("category", ""), definition.get("cost", 0)], GameLocale.text("장갑 전 %s / 측 %s / 후 %s / 상 %s") % [armor.get("front", 0), armor.get("side", 0), armor.get("rear", 0), armor.get("top", 0)], GameLocale.text("이동 %d / 도로 %d km/h · 광학 %s") % [definition.get("real_speed", 0), definition.get("real_road_speed", 0), str(definition.get("optical_strength", "—"))]]
	var rank : Dictionary = definition.get("deployment_veterancy_status", UnitVeterancy.get_status({"veterancy" : 1, "experience" : 0.0}))
	lines.insert(2, GameLocale.text("전개 숙련 %s %s\n%s") % [str(rank.chevrons), str(rank.label), str(rank.effect_summary)])
	if definition.has("role_description"):
		lines.insert(1, GameLocale.text(str(definition.role_description)))
	lines.append(GameLocale.text("공항에 1대 등록 · 교전 시간 %d초 준비 후 출격 가능") % int(sim.AIRCRAFT_PREPARATION_TIME) if str(definition.domain) == "plane" else GameLocale.text("카드를 선택한 뒤 지도에서 배치 지점을 클릭하세요. Ctrl+카드로 소대 선택 · Shift+지도로 반복 배치"))
	if int(definition.get("squad_size", 0)) > 0:
		lines.insert(2, GameLocale.text("분대 정원 %d명") % int(definition.squad_size))
	if not str(definition.get("transport_type", "")).is_empty():
		lines.insert(2, GameLocale.text("%s 탑승 전개 · 차량 포함 가격 · U 하차") % str(sim.get_unit_definition(str(definition.transport_type)).get("short_name", GameLocale.text("수송차"))))
	if bool(definition.get("towed", false)):
		lines.insert(2, GameLocale.text("정지 후 %.1f초 방열 · 이동 중 사격 불가") % float(definition.get("setup_time", 2.0)))
		if not bool(definition.get("radar", false)):
			lines.insert(3, GameLocale.text("포반 %d명 · 차량으로 전개 · 하차 후 근거리 이동") % int(definition.get("crew_size", 0)))
	var preview_unit : Dictionary = {"veterancy" : int(rank.level), "suppression" : 0.0, "moving" : false}
	for weapon in definition.get("weapons", []):
		var performance : Dictionary = sim.get_weapon_performance(preview_unit, weapon)
		lines.append(GameLocale.text("%s · %dm · %d발\nAP %s / HE %s / 명중 %d%%\n정지·안정 상태 · 재장전 %.2f초 / 조준 %.2f초") % [weapon.get("name", ""), weapon.get("real_range", 0), _display_ammo(weapon, true), str(weapon.get("ap", 0)), str(weapon.get("he", 0)), roundi(float(performance.accuracy) * 100.0), float(performance.reload_seconds), float(performance.aim_seconds)])
	if float(definition.get("supply", 0)) > 0.0:
		lines.append(GameLocale.text("보급 적재량 %d · 체력 수리 / 연료 / 모든 무장 탄약 보충") % definition.supply)
	return "\n".join(lines)


func _build_footer() -> void:
	_divider(shell)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	shell.add_child(row)
	_label("● 아군", 11, BLUE, row)
	_label("● 적군", 11, RED, row)
	_label("◇ 공동 관리", 11, GOLD, row)
	map_subtitle = _label("", 11, MUTED, row)
	map_subtitle.tooltip_text = GameLocale.text("청록 경로 이동  ·  금색 경로 작전")
	footer_label = _label("", 11, MUTED, row)
	footer_label.clip_text = true
	footer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice_label = _label("", 12, GOLD, row)
	notice_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	notice_label.clip_text = true
	notice_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _enter_campaign() -> void:
	_hide_presentation()
	score.play_operations()
	tactical = false
	report_shown = false
	_close_modal()
	_rebuild()
	if campaign.is_sector_contested(campaign.selected_sector):
		_toggle_campaign_info()
		_notice(GameLocale.text("교전 지역에서 참가 전투단을 확인하고 전투를 시작하십시오."))
	elif not campaign.campaign_over:
		_notice(GameLocale.text("전투단을 선택하고 연결된 지역을 우클릭해 이동하십시오."))


func _select_sector(id : String) -> void:
	campaign.selected_sector = id
	_toggle_campaign_info()
	_update_ui()


func _show_engagement(id : String) -> void:
	if campaign.is_sector_contested(id):
		_select_sector(id)


func _focus_engagement(id : String) -> void:
	map_view.focus_sector(id)
	_show_engagement(id)


func _next_engagement() -> void:
	var contacts : Array = campaign.contested_sectors()
	if contacts.is_empty():
		return
	var index := (contacts.find(campaign.selected_sector) + 1) % contacts.size()
	var id := str(contacts[index])
	_focus_engagement(id)


func _campaign_primary_action() -> void:
	var id : String = campaign.selected_sector
	var path : Array[String] = campaign.mission_entry_route(id)
	if not path.is_empty():
		var lead : Dictionary = campaign.get_group(str(_current_mission().group_id))
		var origin : String = lead.sector
		if campaign.prepare_mission_contact(id):
			map_view.animate_group_move(str(lead.id), origin, id, path)
			_after_campaign_move(id)
	elif campaign.can_attack(id):
		_start_battle()


func _start_battle() -> void:
	if _battle_loading or tactical or not campaign.begin_battle(campaign.selected_sector):
		return
	_hide_presentation()
	_close_modal()
	_battle_loading = true
	var sector : Dictionary = campaign.get_sector(campaign.selected_sector)
	_loading_screen = BattleLoadingScreen.new()
	_loading_screen.location = str(sector.get("name", GameLocale.text("전투 구역")))
	_loading_screen.terrain_profile = _chosen_battlefield()
	add_child(_loading_screen)
	await _show_loading_stage(GameLocale.text("전장과 지형을 준비하는 중"), 12.0)
	score.play_deployment()
	sim.start_battle(campaign.selected_sector, int(sector.get("difficulty", 0)))
	await _show_loading_stage(GameLocale.text("전투단과 보급 상태를 불러오는 중"), 38.0)
	var settings : Dictionary = campaign.get_battle_settings()
	settings["deployment_phase"] = true
	sim.configure_roster(campaign.get_battle_roster(), campaign.get_battle_stock(), settings)
	await _show_loading_stage(GameLocale.text("전투 장면과 부대 모델을 준비하는 중"), 65.0)
	control_groups.clear()
	tactical = true
	report_shown = false
	_rebuild()
	if map_view.has_signal("loading_progress"):
		map_view.loading_progress.connect(_battlefield_loading_progress)
	if map_view.has_signal("battlefield_loaded") and not bool(map_view.get("loading_complete")):
		await map_view.battlefield_loaded
	await _show_loading_stage(GameLocale.text("전투 화면을 준비하는 중"), 94.0)
	await _show_loading_stage(GameLocale.text("전개 준비 완료"), 100.0)
	_loading_screen.queue_free()
	_loading_screen = null
	_battle_loading = false
	_update_ui()
	_notice(GameLocale.text("작전 개시 · %s") % _battle_caption())


func _show_loading_stage(message : String, percentage : float) -> void:
	_loading_screen.set_stage(message, percentage)
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


func _battlefield_loading_progress(percentage : float, message : String) -> void:
	if is_instance_valid(_loading_screen):
		_loading_screen.set_stage(message, 65.0 + percentage * 28.0)


func _process(delta : float) -> void:
	if _battle_loading:
		return
	_concealment_clock += delta
	if _concealed_selection and is_instance_valid(concealment_label):
		concealment_label.modulate.a = 0.48 + 0.52 * (0.5 + 0.5 * sin(_concealment_clock * TAU * 1.2))
	if tactical:
		_notice_lifetime = maxf(0.0, _notice_lifetime - delta)
		if is_instance_valid(notice_label):
			_battle_notice_panel.visible = _notice_lifetime > 0.0 and (not sim.deployment_phase or _notice_in_deployment)
		sim.tick(delta)
		if sim.finished and not report_shown:
			report_shown = true
			_show_battle_result()
	ui_elapsed += delta
	if tactical and ui_elapsed >= 0.15:
		ui_elapsed = 0.0
		_update_ui()
	_fps_accumulator += delta
	if _fps_accumulator >= 0.5:
		_fps_accumulator = 0
		if is_instance_valid(fps_label):
			fps_label.visible = preferences.show_fps
			fps_label.text = "%d FPS · %s" % [Engine.get_frames_per_second(), {"low" : GameLocale.text("낮음"), "balanced" : GameLocale.text("균형"), "high" : GameLocale.text("높음")}.get(preferences.quality, GameLocale.text("균형"))]


func _update_ui() -> void:
	if _battle_loading or not is_instance_valid(top_status):
		return
	if tactical:
		_update_battle_ui()
	else :
		_update_campaign_ui()
	GameLocale.apply(self)


func _update_campaign_ui() -> void:
	var mission : Dictionary = _current_mission()
	_campaign_battlefield.text = GameLocale.text(str(BATTLEFIELD_NAMES.get(_chosen_battlefield(), "임무 지정 지형")))
	var stage : int = int(campaign.get("campaign_stage"))
	var start_date : int = int(Time.get_unix_time_from_datetime_dict({"year" : 1976, "month" : 8, "day" : 18, "hour" : 0, "minute" : 0, "second" : 0}))
	var date : Dictionary = Time.get_datetime_dict_from_unix_time(start_date + (campaign.day - 1) * 86400)
	top_status.text = "%04d. %02d. %02d  /  DAY %02d" % [date.year, date.month, date.day, campaign.day]
	var phase_label : String = "방어전 대기" if campaign.phase == "defend" else "명령 단계"
	if campaign.campaign_over:
		phase_label = "작전 성공" if campaign.campaign_won else "작전 종료"
	var income : int = campaign.daily_political_income()
	top_resource.text = GameLocale.text("%d PP  +%d/일") % [campaign.political_points, income]
	top_resource.tooltip_text = GameLocale.text("연결된 지역 수입 +%d PP / 일") % income
	mode_label.text = GameLocale.text("난이도 · %s") % GameLocale.text(campaign.difficulty_label())
	var mission_date := str(mission.date).substr(5).replace("-", ".")
	var days_to_mission : int = int(mission.day) - campaign.day
	if days_to_mission > 0:
		mission_date += "  D−%d" % days_to_mission
	left_status.text = GameLocale.text("임무 %d / 4 · %s") % [stage + 1, mission_date]
	if stage > 0:
		left_status.text += "  ·  " + GameLocale.text("가상역사")
	_campaign_stage_label.text = GameLocale.text(str(mission.get("title", "폴 버니언 작전")))
	_campaign_stage_label.tooltip_text = _campaign_stage_label.text
	var objective_text : String = campaign.campaign_objective
	if campaign.campaign_over:
		objective_text = "개성 확보를 완료했습니다. 캠페인이 종료되었습니다." if campaign.campaign_won else "작전이 종료되었습니다. 새 작전을 시작할 수 있습니다."
	objective_label.text = GameLocale.text(objective_text)
	objective_label.tooltip_text = objective_label.text
	_sync_group_buttons()
	var group : Dictionary = campaign.get_selected_group()
	_update_campaign_inventory(group)
	if is_instance_valid(campaign_photo):
		campaign_photo.hide()
	if group.is_empty():
		_campaign_group_portrait.texture = null
		_campaign_group_title.text = GameLocale.text("전투단")
		group_summary.text = GameLocale.text("전투단을 선택하십시오.")
	else :
		_campaign_group_title.text = GameLocale.text(str(group.name))
		_campaign_group_portrait.texture = Divisions.map_texture(Divisions.representative(group), int(group.team))
		var moves : Array[String] = []
		var attacks : Array[String] = []
		for destination in campaign.sectors:
			if campaign.can_move_group(str(group.id), str(destination.id)) : moves.append(_campaign_short_sector(str(destination.name)))
			if campaign.can_attack(str(destination.id)) : attacks.append(_campaign_short_sector(str(destination.name)))
		group_summary.tooltip_text = GameLocale.text("현재 %s\n행동력 %d / %d · 잔존 %d개 부대\n사기 %d%% · 결속 %d%% · 준비 %d%%\n이동  %s\n임무  %s") % [campaign.get_sector(group.sector).name, group.action_points, group.get("max_action_points", 5), campaign.group_strength(group), group.morale, group.cohesion, group.get("readiness", 0), " · ".join(moves) if not moves.is_empty() else GameLocale.text("대상 없음"), " · ".join(attacks) if not attacks.is_empty() else GameLocale.text("대상 없음")]
		group_summary.text = GameLocale.text("%s · %d개 부대\n행동력 %d / %d · 준비 %d%%\n사기 %d%% · 결속 %d%%") % [GameLocale.text(str(campaign.get_sector(group.sector).name)),campaign.group_strength(group),group.action_points,group.get("max_action_points",5),group.get("readiness",0),group.morale,group.cohesion]
	refit_button.disabled = group.is_empty() or not campaign.can_refit_group(str(group.get("id", "")))
	campaign_rest_button.disabled = group.is_empty() or not campaign.can_rest_group(str(group.get("id", "")))
	refit_button.tooltip_text = GameLocale.text("%d AP · %d PP · 캠프 키티호크 또는 문산으로 이어지는 보급로 필요") % [campaign.refit_ap_cost, campaign.refit_cost]
	campaign_rest_button.tooltip_text = GameLocale.text("%d AP · 보급로 연결 시 사기와 보급 회복") % campaign.rest_ap_cost
	var contacts : Array = campaign.contested_sectors()
	var contact_names : Array[String] = []
	for contact_id in contacts:
		contact_names.append(GameLocale.text(str(campaign.get_sector(contact_id).name)))
	_contact_cycle.visible = not contacts.is_empty() and not campaign.campaign_over
	_contact_cycle.text = GameLocale.text("교전 지역 %d곳  →") % contacts.size()
	_contact_cycle.tooltip_text = "\n".join(contact_names)
	end_day_button.disabled = not campaign.can_advance_day()
	end_day_button.tooltip_text = top_resource.tooltip_text + "\n" + GameLocale.text(phase_label)
	if end_day_button.disabled and not contacts.is_empty() and not campaign.campaign_over:
		end_day_button.tooltip_text = GameLocale.text("남은 교전 지역") + "\n" + "\n".join(contact_names)
	var sector : Dictionary = campaign.get_sector(campaign.selected_sector)
	var contested : bool = campaign.is_sector_contested(campaign.selected_sector)
	map_title.text = GameLocale.text("판문점–개성 작전 지도")
	map_title.tooltip_text = map_title.text
	map_subtitle.text = GameLocale.text("지형 위 병력 선택 · 우클릭 이동 · 휠 확대")
	detail_title.text = str(sector.get("name", GameLocale.text("지역 선택")))
	detail_title.tooltip_text = str(sector.get("subtitle", "")) + "\n\n" + str(sector.get("description", ""))
	var owner : int = int(sector.get("owner", -1))
	detail_subtitle.text = GameLocale.text("교전 지역" if contested else "연합군 통제" if owner == 0 else "북한군 통제" if owner == 1 else "공동 관리")
	detail_subtitle.add_theme_color_override("font_color", GOLD if contested or owner < 0 else BLUE if owner == 0 else RED)
	if is_instance_valid(_campaign_region_label):
		_campaign_region_label.text = GameLocale.text(str(sector.get("name",""))) + "\n" + detail_subtitle.text
		_campaign_region_label.tooltip_text = detail_title.tooltip_text
		for team in [0, 1]:
			var names := _formation_names(campaign.groups_in_sector(campaign.selected_sector, team))
			var line := _sector_line_labels[team]
			line.text = GameLocale.text("아군 주둔" if team == 0 else "상대군 주둔") + "  " + (", ".join(names) if not names.is_empty() else GameLocale.text("없음"))
			line.tooltip_text = line.text
	var stationed : Array[String] = []
	for formation in campaign.groups_in_sector(campaign.selected_sector):
		stationed.append(GameLocale.text("%s · %d개 부대") % [formation.name, campaign.group_strength(formation)])
	detail_body.text = GameLocale.text("정치 수입 +%d PP / 일\n%s") % [sector.get("income", 0), "\n".join(stationed) if not stationed.is_empty() else GameLocale.text("주둔 전투단 없음")]
	detail_body.visible = not contested
	for team in [0, 1]:
		var side := _contact_sides[team]
		side.visible = contested
		if contested:
			var local_groups : Array = campaign.battle_formations(team, campaign.selected_sector)
			var lines : Array[String] = [GameLocale.text("%s · %d개 편성") % [GameLocale.text("아군" if team == 0 else "상대군"), local_groups.size()]]
			for formation in local_groups:
				var origin : Dictionary = campaign.get_sector(str(formation.get("entry_sector", "")))
				var entry := GameLocale.text("기존 주둔") if origin.is_empty() else GameLocale.text("%s에서 진입") % GameLocale.text(str(origin.name))
				lines.append("%s · %s" % [GameLocale.text(str(formation.name)), entry])
			side.text = "\n".join(lines)
	log_label.text = _recent_lines(campaign.history, 3)
	var can_stage : bool = campaign.can_prepare_mission_contact(campaign.selected_sector)
	var fought_today : bool = campaign.contact_fought_today(campaign.selected_sector)
	var resuming : bool = contested and not campaign.is_mission_battle(campaign.selected_sector) and sector.has("contact_field")
	var defending : bool = contested and int(sector.get("contact_attacker", 0)) == 1
	primary_button.disabled = not (can_stage or campaign.can_attack(campaign.selected_sector))
	var action := "임무 개시  →"
	if fought_today and contested:
		action = "이번 턴 교전 종료"
	elif can_stage:
		action = "임무 전투단 진입  →"
	elif resuming:
		action = "전투 재개  →"
	elif defending:
		action = "방어 배치  →"
	elif contested:
		action = "전투 배치  →"
	primary_button.text = GameLocale.text(action)
	primary_button.tooltip_text = GameLocale.text(str(mission.objective)) if campaign.is_mission_battle(campaign.selected_sector) else detail_title.text + " · " + GameLocale.text("교전 지역")
	move_group_button.disabled = group.is_empty() or not campaign.can_move_group(str(group.get("id", "")), campaign.selected_sector)
	move_group_button.text = GameLocale.text("이 지역으로 이동 · %d AP") % campaign.move_ap_cost
	move_group_button.tooltip_text = _campaign_move_reason(group, sector) if move_group_button.disabled else GameLocale.text("이동 후 행동력 %d AP") % (int(group.action_points) - campaign.move_ap_cost)
	if contested and fought_today:
		campaign_order_hint.text = GameLocale.text("양측이 지역에 남아 있습니다. 다음 턴에 다시 교전할 수 있습니다.")
		campaign_order_hint.add_theme_color_override("font_color", MUTED)
	elif can_stage:
		var lead : Dictionary = campaign.get_group(str(mission.group_id))
		campaign_order_hint.text = GameLocale.text("%s 진입 대기") % GameLocale.text(str(lead.name))
		campaign_order_hint.add_theme_color_override("font_color", GOLD)
	elif primary_button.disabled and campaign.is_mission_battle(campaign.selected_sector):
		var lead : Dictionary = campaign.get_group(str(mission.group_id))
		campaign_order_hint.text = GameLocale.text("%s의 현 위치는 %s입니다. 연결된 도로를 따라 임무 지역으로 이동하십시오.") % [GameLocale.text(str(lead.name)), GameLocale.text(str(campaign.get_sector(lead.sector).name))]
		campaign_order_hint.add_theme_color_override("font_color", MUTED)
	elif contested and not primary_button.disabled:
		campaign_order_hint.text = GameLocale.text("생존 부대가 지난 교전의 위치와 점령 구역에서 시작합니다." if resuming else "적 전투단이 도착했습니다. 현지 주둔 부대로 방어합니다." if defending else "현지 편성으로 전투 배치를 시작할 수 있습니다.")
		campaign_order_hint.add_theme_color_override("font_color", GOLD)
	elif not move_group_button.disabled:
		campaign_order_hint.text = GameLocale.text("이동 가능 · 행동력 %d → %d") % [group.action_points, int(group.action_points) - campaign.move_ap_cost]
		campaign_order_hint.add_theme_color_override("font_color", BLUE)
	elif not primary_button.disabled:
		campaign_order_hint.text = GameLocale.text("임무 준비 완료 · %s") % str(mission.get("date", ""))
		campaign_order_hint.add_theme_color_override("font_color", GOLD)
	else :
		campaign_order_hint.text = _campaign_move_reason(group, sector)
		campaign_order_hint.add_theme_color_override("font_color", MUTED)
	if campaign.campaign_over:
		primary_button.disabled = true
		primary_button.text = GameLocale.text(phase_label)
		primary_button.tooltip_text = objective_label.text
		campaign_order_hint.text = GameLocale.text("작전 기록을 확인하거나 새 작전을 시작할 수 있습니다.")
		campaign_order_hint.add_theme_color_override("font_color", MUTED)
	_update_campaign_footer()
	map_view.queue_redraw()


func _update_campaign_footer() -> void:
	if _campaign_save_failed:
		footer_label.text = GameLocale.text("저장 실패 · Ctrl+S로 다시 시도")
		footer_label.tooltip_text = GameLocale.text("작전을 저장하지 못했습니다. 저장 폴더를 확인한 뒤 다시 시도하십시오.")
	else:
		footer_label.text = GameLocale.text("이동 %d AP · 임무 %d AP · 명령 종료 시 준비 진행 · Ctrl+S 저장 · H 지침") % [campaign.move_ap_cost, campaign.battle_ap_cost]
		footer_label.tooltip_text = footer_label.text
	footer_label.add_theme_color_override("font_color", RED if _campaign_save_failed else MUTED)


func _campaign_short_sector(text : String) -> String:
	for suffix in [" 군수항", " 방어선", " 교두보", " 시가지", " 집결지", " 보급항", " 해안"]:
		text = text.trim_suffix(suffix)
	return GameLocale.text(text)


func _campaign_move_reason(group : Dictionary, sector : Dictionary) -> String:
	if group.is_empty() : return GameLocale.text("왼쪽에서 전투단을 선택하십시오.")
	if sector.is_empty() : return GameLocale.text("지도에서 목적 지역을 선택하십시오.")
	if campaign.campaign_over : return GameLocale.text("작전이 종료되었습니다.")
	if not campaign.pending_battle.is_empty() : return GameLocale.text("예정된 방어전을 먼저 해결하십시오.")
	var destination := str(sector.id)
	if str(group.sector) == destination : return GameLocale.text("현재 주둔 지역입니다. 연결된 목적지를 선택하십시오.")
	if not campaign.get_sector(str(group.sector)).connections.has(destination) : return GameLocale.text("현재 위치와 연결된 인접 지역을 선택하십시오.")
	if int(group.action_points) < campaign.move_ap_cost : return GameLocale.text("이동에 필요한 행동력 %d AP가 부족합니다.") % campaign.move_ap_cost
	if str(group.kind) == "aviation" and not campaign.can_stage_division(destination):
		return GameLocale.text("비행단의 이동 목적지는 보급로가 연결된 아군 지역 또는 현재 임무 지역입니다.")
	return GameLocale.text("지금은 이동 명령을 내릴 수 없습니다.")


func _sync_group_buttons() -> void:
	var active_ids : Array[String] = []
	for group in campaign.battlegroups:
		if group.team != 0 or group.destroyed or group.get("withdrawn", false):
			continue
		var id : String = str(group.id)
		active_ids.append(id)
		if not group_buttons.has(id):
			var button = _campaign_button("", _select_group.bind(id), group_list)
			var row := HBoxContainer.new()
			row.name = "Formation"
			row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			row.offset_left = 6
			row.offset_right = -4
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_theme_constant_override("separation", 6)
			button.add_child(row)
			var picture := TextureRect.new()
			picture.texture = Divisions.map_texture(Divisions.representative(group), 0)
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.custom_minimum_size.x = 42
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(picture)
			var caption := VBoxContainer.new()
			caption.name = "Caption"
			caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			caption.alignment = BoxContainer.ALIGNMENT_CENTER
			caption.add_theme_constant_override("separation", 1)
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(caption)
			var name_label := _heading("", 14, INK, caption)
			name_label.name = "Name"
			name_label.clip_text = true
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var location := _label("", 12, MUTED, caption)
			location.name = "Location"
			location.clip_text = true
			location.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			group_buttons[id] = button
		var selected : bool = campaign.selected_group == id
		var short_name : String = GameLocale.text(str(group.name)).replace(" 전투단", "").replace("전투단", "").replace("지원단", "지원")
		var roster_button : Button = group_buttons[id]
		var name_label : Label = roster_button.get_node("Formation/Caption/Name")
		name_label.text = short_name
		name_label.add_theme_color_override("font_color", BLUE if selected else INK)
		var location_label : Label = roster_button.get_node("Formation/Caption/Location")
		location_label.text = "%s · %d AP · ×%d" % [_campaign_short_sector(str(campaign.get_sector(group.sector).get("name", ""))), group.action_points, campaign.group_strength(group)]
		roster_button.accessibility_name = short_name + " · " + location_label.text
		roster_button.custom_minimum_size.y = 46
		group_buttons[id].tooltip_text = GameLocale.text("%s\n현재 %s · 행동력 %d / %d\n주도권 %d · 준비태세 %d%%") % [group.name, campaign.get_sector(group.sector).name, group.action_points, group.get("max_action_points", 5), group.initiative, group.get("readiness", 0)]
		var roster_style := _box(Color("32474e") if selected else PANEL_ALT, BLUE if selected else LINE)
		roster_style.border_width_left = 3 if selected else 1
		roster_style.content_margin_left = 8
		roster_style.content_margin_right = 5
		roster_style.content_margin_top = 3
		roster_style.content_margin_bottom = 3
		group_buttons[id].add_theme_stylebox_override("normal", roster_style)
	for id in group_buttons.keys():
		if not active_ids.has(id):
			group_list.remove_child(group_buttons[id])
			group_buttons[id].queue_free()
			group_buttons.erase(id)


func _chosen_battlefield() -> String:
	return campaign.get_sector_terrain(campaign.selected_sector)


func _battle_caption() -> String:
	if campaign.is_mission_battle(campaign.selected_sector):
		return GameLocale.text(str(_current_mission().title))
	return GameLocale.text("%s 지역 교전") % GameLocale.text(str(campaign.get_sector(campaign.selected_sector).name))


func _update_battle_ui() -> void:
	var remaining : int = maxi(0, int(sim.time_limit - sim.elapsed))
	top_status.text = "%02d:%02d" % [remaining / 60, remaining % 60]
	var phase : String = GameLocale.text("초기 배치" if sim.deployment_phase else "전투 종료" if sim.finished else "일시정지" if sim.paused else "교전 중")
	_battle_phase_label.text = phase
	_battle_phase_label.add_theme_color_override("font_color", HUD_AMBER if sim.deployment_phase or sim.paused else HUD_CYAN)
	top_status.tooltip_text = GameLocale.text("전투 잔여 시간 · ") + phase
	top_resource.text = GameLocale.text("배치 %d P") % floori(sim.requisition)
	top_resource.tooltip_text = GameLocale.text("전개 포인트 · 초당 %.1f 획득") % sim.income_rate
	_update_reinforcement_caption()
	left_status.text = "%s · ×%s" % [GameLocale.text("일시정지") if sim.paused else GameLocale.text("정찰 · 교전 통제 중"), str(sim.speed)]
	if sim.deployment_phase:
		left_status.text = GameLocale.text("초기 배치 단계 · 시간 정지")
	begin_combat_button.visible = sim.deployment_phase
	var mission : Dictionary = _mission_state()
	var friendly_names := _formation_names(campaign.battle_formations(0))
	var opposing_names := _formation_names(campaign.battle_formations(1))
	var caption := GameLocale.text("참가 부대")
	if not friendly_names.is_empty():
		caption += "  ·  " + friendly_names[0]
		if friendly_names.size() > 1:
			caption += "  +%d" % (friendly_names.size() - 1)
	_battle_formations_button.text = caption
	var participants := GameLocale.text("아군") + "  " + ", ".join(friendly_names) + "\n" + GameLocale.text("상대군") + "  " + ", ".join(opposing_names)
	_battle_formations_button.tooltip_text = participants
	_battle_territory_row.visible = mission.is_empty()
	_battle_objective_cue.visible = not mission.is_empty()
	if mission.is_empty():
		var blue_share : float = sim.get_control_share(0) * 100.0
		var red_share : float = sim.get_control_share(1) * 100.0
		blue_score_label.text = "%.1f%%" % blue_share
		red_score_label.text = "%.1f%%" % red_share
		blue_progress.value = blue_share
		red_progress.value = red_share
		blue_progress.tooltip_text = GameLocale.text("영토 통제")
		red_progress.tooltip_text = blue_progress.tooltip_text
		var elimination : Dictionary = sim.get_enemy_elimination_progress()
		if is_instance_valid(_elimination_label):
			_elimination_label.text = GameLocale.text("적 섬멸 %.0f%% / 80%%") % (float(elimination.ratio) * 100.0)
			_elimination_label.tooltip_text = GameLocale.text("%d / %d개 부대 섬멸 · 적 병력 80%% 이상 섬멸 시 승리") % [int(elimination.destroyed), int(elimination.total)]
		battle_rules.text = GameLocale.text("영토 50%% 초과 시 승리 진행\n연합군 %.1f / %d · 북한군 %.1f / %d\n%d점 도달 또는 적 80%% 섬멸 시 승리\n적 섬멸 %.0f%% · %d / %d개 부대") % [sim.blue_score, sim.blue_victory_target, sim.red_score, sim.red_victory_target, sim.blue_victory_target, float(elimination.ratio) * 100.0, int(elimination.destroyed), int(elimination.total)]
		objective_label.text = GameLocale.text("전투부대로 영토를 확보하세요.\n20분 후 통제 영토로 판정합니다.\n후방 화살표에서 증원이 진입합니다.\n적 부대는 정찰해야 보입니다.")
	else:
		_update_mission_ui(mission, "\n\n" + participants)
	var battle_messages : Array[String] = []
	for index in range(mini(4, sim.messages.size())):
		battle_messages.append("· " + sim.messages[index])
	log_label.text = "\n\n".join(battle_messages)
	map_title.text = str(campaign.get_sector(campaign.selected_sector).get("name", ""))
	map_title.tooltip_text = GameLocale.text(map_title.text)
	map_subtitle.text = _battle_caption()
	pause_button.disabled = sim.deployment_phase or sim.finished
	pause_button.text = GameLocale.text("초기 배치" if sim.deployment_phase else "계속 진행" if sim.paused else "일시정지")
	pause_button.tooltip_text = GameLocale.text("초기 배치 단계 · 시간 정지" if sim.deployment_phase else "계속 진행 · Space" if sim.paused else "일시정지 · Space")
	speed_button.text = "×%s" % str(sim.speed)
	var selected : Array[Dictionary] = sim.get_selected()
	_sync_control_groups(selected)
	_sync_selection_strip(selected)
	var concealed_count : int = 0
	for unit in selected:
		if sim.is_unit_concealed(unit):
			concealed_count += 1
	_concealed_selection = concealed_count > 0
	if is_instance_valid(concealment_label):
		concealment_label.visible = _concealed_selection
		if _concealed_selection:
			concealment_label.text = GameLocale.text("은신 중 · %s") % _terrain_name(sim.terrain_at(selected[0].pos)) if selected.size() == 1 else GameLocale.text("은신 중 · %d개 부대") % concealed_count
		else:
			concealment_label.modulate.a = 1.0
	if is_instance_valid(inspector_panel):
		inspector_panel.visible = inspector_enabled and not selected.is_empty()
		var group_ids : Array[String] = []
		var names : Array[String] = []
		for unit in selected:
			var id := str(unit.get("division_id", ""))
			if not id.is_empty() and not group_ids.has(id):
				group_ids.append(id)
				var formation : Dictionary = campaign.get_group(id)
				if not formation.is_empty():
					names.append(GameLocale.text(str(formation.name)))
		_selected_formation.visible = not names.is_empty()
		_selected_formation.text = GameLocale.text("소속") + "  " + ", ".join(names)
		_selected_formation.tooltip_text = _selected_formation.text
	if selected.is_empty():
		detail_title.text = GameLocale.text("부대를 선택하세요")
		detail_subtitle.text = GameLocale.text("좌클릭 · 드래그 선택")
		detail_subtitle.tooltip_text = ""
		if is_instance_valid(_veterancy_progress):
			_veterancy_progress.visible = false
		detail_health.value = 0
		fuel_bar.value = 0
		morale_bar.value = 0
		unit_status.text = GameLocale.text("체력 / 연료 / 사기")
		detail_body.text = GameLocale.text("정찰 → 화력 → 전투부대 진격\n\n전차와 보병이 전선을 밀어냅니다. 보급차와 FOB로 체력을 수리하고 탄약·연료를 보충하십시오. 초기 전투단의 손실은 다음 전투에 유지됩니다.")
		_sync_selected_weapons([])
	else :
		var first : Dictionary = selected[0]
		var definition : Dictionary = sim.get_unit_definition(first.type, int(first.team))
		detail_title.text = str(first.get("display_name", definition.get("name", GameLocale.text("부대")))) if selected.size() == 1 else GameLocale.text("%d개 부대 선택") % selected.size()
		var primary_ammo : String = "%d/%d" % [_display_ammo(first.weapons[0]), _display_ammo(first.weapons[0], true)] if not first.weapons.is_empty() else "—"
		var rank : Dictionary = UnitVeterancy.get_status(first)
		var progress_caption : String = GameLocale.text("최고 등급") if bool(rank.at_max) else "XP %d/%d" % [floori(float(rank.level_xp)), roundi(float(rank.progress_max))]
		detail_subtitle.text = "%s · %s %s · %s" % [definition.get("category", "VEH"), str(rank.chevrons), str(rank.label), progress_caption]
		detail_subtitle.add_theme_color_override("font_color", GOLD if bool(rank.at_max) else BLUE)
		var experience_text : String = GameLocale.text("최고 등급 · 누적 전투 경험 %d XP") % floori(float(rank.experience))
		if not bool(rank.at_max):
			experience_text = GameLocale.text("%d / %d XP · 다음 %s까지 %d XP") % [floori(float(rank.level_xp)), roundi(float(rank.progress_max)), str(rank.next_label), ceili(float(rank.xp_remaining))]
		var rank_tooltip : String = "%s %s / %s\n%s\n%s" % [str(rank.chevrons), str(rank.label), str(rank.english_label), experience_text, str(rank.effect_summary)]
		if selected.size() > 1:
			rank_tooltip = GameLocale.text("첫 선택 부대 기준\n") + rank_tooltip
		detail_subtitle.tooltip_text = rank_tooltip
		if is_instance_valid(_veterancy_progress):
			_veterancy_progress.visible = true
			_veterancy_progress.value = float(rank.progress) * 100.0
			_veterancy_progress.tooltip_text = rank_tooltip
		if is_instance_valid(_unit_context_button):
			_unit_context_button.text = GameLocale.text("귀환 E") if str(first.domain) == "plane" else GameLocale.text("하차 U") if not first.get("cargo", []).is_empty() else GameLocale.text("탑승 L") if UnitCatalog.SQUAD_SIZES.has(str(first.type)) or bool(first.get("towed", false)) else GameLocale.text("위치 F")
			var towing : String = _tow_action(selected)
			if not towing.is_empty():
				_unit_context_button.text = GameLocale.text("전개 U" if towing == "unload" else "견인 L")
		var hp : float = 0.0
		var max_hp : float = 0.0
		for unit in selected:
			hp += float(unit.hp)
			max_hp += float(unit.max_hp)
		detail_health.value = hp / maxf(max_hp, 1.0) * 100.0
		fuel_bar.value = float(first.get("fuel", 0)) / maxf(float(first.get("max_fuel", 1)), 1.0) * 100.0
		morale_bar.value = (1.0 - float(first.get("suppression", 0))) * 100.0
		unit_status.text = GameLocale.text("탄약 %s · %s") % [primary_ammo, GameLocale.text(str(first.get("morale", "안정")))]
		var armor : Dictionary = first.get("armor", definition.get("armor", {}))
		var evac_note : String = GameLocale.text("\n[윈체스터] 탄약 소진 · 기지 귀환 중") if str(first.get("domain", "")) == "plane" and str(first.get("order", "")) == "evacuate" and str(first.get("evac_reason", "")) == "winchester" else ""
		detail_body.text = GameLocale.text("명령 %s%s\n지형 %s · 시야 %dm\n이동 %d / 도로 %d km/h\n장갑 전 %s / 측 %s / 후 %s\n%s%s") % [_order_name(str(first.get("order", "hold"))), evac_note, _terrain_name(sim.terrain_at(first.pos)), int(float(first.get("optics", definition.get("optics", 0))) * 5), definition.get("real_speed", 0), definition.get("real_road_speed", 0), str(armor.get("front", 0)), str(armor.get("side", 0)), str(armor.get("rear", 0)), GameLocale.text("레이더 켜짐 ") if first.get("radar_enabled", false) else "", GameLocale.text("무장 자유 사격") if first.get("weapons_enabled", true) else GameLocale.text("사격 중지")]
		if bool(first.get("towed", false)):
			var gun_state : String = GameLocale.text("사격 준비")
			if str(first.get("setup_state", "")) == "moving":
				gun_state = GameLocale.text("포반 이동 중")
			elif float(first.get("setup_remaining", 0.0)) > 0.001:
				gun_state = GameLocale.text("방열 중 · %.1f초 남음") % float(first.setup_remaining)
			unit_status.text = gun_state + " · " + GameLocale.text("탄약 %s") % primary_ammo
			var crew_size : int = int(definition.get("crew_size", 0))
			var crew_alive : int = clampi(ceili(crew_size * float(first.hp) / maxf(0.1, float(first.max_hp))), 0, crew_size)
			detail_body.text = GameLocale.text("포반 %d / %d명 · %s\n이동 후 %.1f초 방열\n\n") % [crew_alive, crew_size, gun_state, float(first.get("setup_time", 2.0))] + detail_body.text
		var division : Dictionary = campaign.get_group(str(first.get("division_id", "")))
		if not division.is_empty():
			detail_body.text = GameLocale.text(str(division.name)) + "\n" + detail_body.text
		var squad_size : int = UnitCatalog.squad_size(str(first.type), int(first.team))
		if squad_size > 0:
			var survivors : int = clampi(ceili(squad_size * float(first.hp) / maxf(0.1, float(first.max_hp))), 0, squad_size)
			detail_body.text = GameLocale.text("분대 인원 %d / %d명\n") % [survivors, squad_size] + detail_body.text
		var urban_state : String = str(first.get("urban_state", ""))
		if not urban_state.is_empty():
			var block_id : int = int(first.get("urban_id", first.get("urban_target_id", -1)))
			if block_id < 0:
				block_id = int(first.get("urban_target_id", -1))
			var urban_status : Dictionary = sim.get_urban_status(block_id)
			var team_counts : Array = urban_status.get("teams", [0, 0])
			var blocks_list : Array = sim.get_urban_blocks()
			var b_count : int = int(blocks_list[block_id].get("building_count", 1)) if block_id >= 0 and block_id < blocks_list.size() else 1
			var zone_label : String = GameLocale.text("시가지 구획(%d동)") % b_count if b_count > 1 else GameLocale.text("시가지 구획")
			detail_body.text = GameLocale.text("%s %s · 아군 %d / %d개 분대\n") % [zone_label, {"entering" : GameLocale.text("진입 중"), "garrisoned" : GameLocale.text("주둔"), "assaulting" : GameLocale.text("강습 중")}.get(urban_state, urban_state), int(team_counts[int(first.team)]), int(urban_status.get("capacity", 4))] + detail_body.text
		var support_origin : String = str(first.get("support_origin", ""))
		if support_origin in ["china", "ussr"]:
			detail_body.text += GameLocale.text("\n장비 출처 · 중국 비밀 지원") if support_origin == "china" else GameLocale.text("\n장비 출처 · 소련 비밀 지원")
		if not first.get("cargo", []).is_empty():
			var cargo_names : Array[String] = []
			for passenger in first.cargo:
				cargo_names.append(GameLocale.text("미 육군 공병") if str(passenger.get("mission_role", passenger.get("role", ""))) == "engineer" else GameLocale.text(str(sim.get_unit_definition(str(passenger.get("type", "infantry")), int(first.team)).get("name", "탑승 병력"))))
			detail_body.text += GameLocale.text("\n탑승 · %s\nU 하차 / 전개") % " · ".join(cargo_names)
		var shared_type := selected.all(func(unit : Dictionary) -> bool: return unit.type == first.type)
		_sync_selected_weapons(selected if shared_type else [])
		if str(first.type) in ["supply", "fob"]:
			unit_status.text = GameLocale.text("보급 %d/%d") % [int(first.get("supply", 0.0)), int(first.get("supply_capacity", 0.0))]
			detail_body.text += GameLocale.text("\n\n범위 안에 정지한 아군의 체력·연료·탄약을 보충합니다.")
		if bool(first.get("resupplying", false)):
			unit_status.text += " · " + GameLocale.text("보급 중")
		elif first.domain == "ground" and float(first.get("fuel_burn", 0.0)) > 0.0 and float(first.fuel) <= 0.0:
			unit_status.text += " · " + GameLocale.text("연료 소진")
	var show_fuel := true
	if selected.size() > 1:
		var fuel := 0.0
		var fuel_capacity := 0.0
		var suppression := 0.0
		var type_counts := {}
		for unit in selected:
			if float(unit.fuel_burn) > 0.0:
				fuel += float(unit.fuel)
				fuel_capacity += float(unit.max_fuel)
			suppression += float(unit.suppression)
			type_counts[unit.type] = int(type_counts.get(unit.type, 0)) + 1
		fuel_bar.value = 100.0 * fuel / maxf(1.0, fuel_capacity)
		show_fuel = fuel_capacity > 0.0
		morale_bar.value = 100.0 * (1.0 - suppression / selected.size())
		unit_status.text = GameLocale.text("클릭 한 부대 선택 · Shift 제외 · Ctrl 같은 기종")
		var lines : Array[String] = []
		for kind in type_counts:
			lines.append("%s ×%d" % [GameLocale.text(str(sim.get_unit_definition(kind).name)), type_counts[kind]])
		detail_body.text = "\n".join(lines)
	if not selected.is_empty():
		for index in range(_unit_meter_values.size()):
			var bar : ProgressBar = [detail_health, fuel_bar, morale_bar][index]
			_unit_meter_values[index].text = "—" if index == 1 and not show_fuel else "%.0f%%" % bar.value
		detail_title.tooltip_text = GameLocale.text(detail_title.text)
		unit_status.tooltip_text = unit_status.text
	_sync_aircraft_panel()
	for index in range(deck_types.size()):
		var kind : String = deck_types[index]
		var definition : Dictionary = sim.get_unit_definition(kind)
		var card = deployment_buttons[kind]
		var deployment_cost : int = sim.get_deployment_cost(kind)
		var availability : Dictionary = sim.deployment_availability(kind)
		var available_stock : int = sim.get_stock(kind)
		var availability_note : String = _reinforcement_block_text(str(availability.reason), deployment_cost)
		var rank_changed : bool = card.set_veterancy_status(sim.get_deployment_veterancy_status(kind))
		if rank_changed or int(card.definition.get("cost", 0)) != deployment_cost:
			card.definition["cost"] = deployment_cost
			card.set_detail_tooltip(_unit_tooltip(card.definition))
		card.set_availability(available_stock, deployment_cost, int(availability.limit) > 0, availability_note)
		card.set_pending_count(map_view.get_placement_count() if map_view.get_placement_kind() == kind else 0)
		var final_status : String = GameLocale.text("광학 %s") % str(definition.get("optical_strength", "—"))
		if str(definition.get("category", "")) == "AIR":
			final_status = sim.get_air_status(kind)
		var description : String = GameLocale.text("%d %s %d pts\n재고 %d · 사거리 %dm · %s") % [index + 1, definition.get("name", kind), deployment_cost, available_stock, int(definition.get("real_range", float(definition.get("range", 0)) * 5)), final_status]
		card.text = description if availability_note.is_empty() else description + "\n" + availability_note
	support_button.disabled = not sim.can_call_artillery()
	support_button.text = GameLocale.text("지원 대기 %ds") % ceili(sim.artillery_cooldown) if sim.artillery_cooldown > 0.0 else GameLocale.text("포격 좌표 지정")
	if is_instance_valid(footer_label):
		footer_label.text = GameLocale.text("Q 공격 · G 도로 · V 후진 · T 지점 사격 · B 연막 · U 하차 · R 레이더 · Z 무장 · F1–F8 증원")


func _order_name(order : String) -> String:
	return {"move" : GameLocale.text("이동"), "board" : GameLocale.text("탑승 이동"), "attack" : GameLocale.text("공격 이동"), "attack_move" : GameLocale.text("공격 이동"), "fast" : GameLocale.text("도로 이동"), "reverse" : GameLocale.text("후진"), "fire" : GameLocale.text("지점 사격"), "fire_position" : GameLocale.text("지점 사격"), "rout" : GameLocale.text("패주"), "evac" : GameLocale.text("귀환"), "evacuate" : GameLocale.text("항공 귀환"), "land" : GameLocale.text("착륙"), "hold" : GameLocale.text("정지 / 방어")}.get(order, order)


func _terrain_name(surface : String) -> String:
	return {"open" : GameLocale.text("개활지"), "forest" : GameLocale.text("숲"), "urban" : GameLocale.text("시가지"), "road" : GameLocale.text("도로"), "bridge" : GameLocale.text("교량"), "water" : GameLocale.text("수면")}.get(surface, surface)


func _display_ammo(weapon : Dictionary, maximum : bool = false) -> int:
	var shots : float = float(weapon.get("max_ammo" if maximum else "ammo", 0))
	return roundi(shots * float(weapon.get("display_rounds_per_shot", 1.0)))


func _weapon_kind_label(weapon : Dictionary) -> String:
	var k : String = str(weapon.get("kind", ""))
	if bool(weapon.get("radar", false)) and k == "sam" : return GameLocale.text("레이더 SAM")
	return {"atgm" : GameLocale.text("대전차"), "aam" : GameLocale.text("공대공"), "sead" : "SEAD", "sam" : GameLocale.text("대공"), "ke" : GameLocale.text("철갑포"), "heat" : GameLocale.text("성형/로켓"), "autocannon" : GameLocale.text("기관포"), "artillery" : GameLocale.text("곡사포"), "bomb" : GameLocale.text("폭탄"), "small_arms" : GameLocale.text("소화기")}.get(k, k)


func _sync_selected_weapons(selected : Array) -> void:
	if not is_instance_valid(weapon_list_box):
		return
	var weapons : Array = selected[0].get("weapons", []) if not selected.is_empty() else []
	var visible_now : bool = not selected.is_empty() and not weapons.is_empty()
	weapon_panel_label.visible = visible_now
	weapon_list_box.visible = visible_now
	if not visible_now:
		_weapon_signature = ""
		return
	var parts : Array[String] = []
	for w in weapons:
		parts.append(str(w.get("name", "")))
	var sig : String = "%s|%s" % [str(selected[0].get("type", "")), ",".join(parts)]
	if sig != _weapon_signature:
		_weapon_signature = sig
		_weapon_buttons.clear()
		for child in weapon_list_box.get_children():
			weapon_list_box.remove_child(child)
			child.queue_free()
		for idx in range(weapons.size()):
			var w : Dictionary = weapons[idx]
			var btn = Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.clip_text = true
			btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.focus_mode = Control.FOCUS_NONE
			btn.custom_minimum_size.y = 40
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.add_theme_font_size_override("font_size", 11)
			var w_name : String = str(w.get("name", ""))
			btn.pressed.connect(func ():
				if sim.toggle_selected_weapon(idx, w_name):
					audio_controller.play_ui()
					_update_battle_ui()
			)
			weapon_list_box.add_child(btn)
			_weapon_buttons.append(btn)
	var first_unit : Dictionary = selected[0]
	var master_on : bool = bool(first_unit.get("weapons_enabled", true))
	var radar_on : bool = bool(first_unit.get("radar_enabled", false))
	for idx in range(mini(weapons.size(), _weapon_buttons.size())):
		var w : Dictionary = weapons[idx]
		var btn : Button = _weapon_buttons[idx]
		var performance : Dictionary = sim.get_weapon_performance(first_unit, w)
		var w_enabled : bool = bool(w.get("enabled", true))
		var ammo_cur : int = _display_ammo(w, false)
		var ammo_max : int = _display_ammo(w, true)
		var range_m : int = int(roundf(float(w.get("real_range", float(w.get("range", 0.0)) * 5.0))))
		var state_tag : String = "ON"
		var bg := Color("163237")
		var bd := BLUE
		var fg := INK
		if ammo_cur <= 0:
			state_tag = GameLocale.text("탄약 소진")
			bg = Color("181d21")
			bd = LINE
			fg = MUTED
		elif not w_enabled:
			state_tag = "OFF"
			bg = Color("2a1c19")
			bd = RED
			fg = Color("dfb0a4")
		elif bool(w.get("radar", false)) and not radar_on:
			state_tag = GameLocale.text("레이더 OFF")
			bg = Color("282418")
			bd = GOLD
			fg = GOLD
		elif not master_on:
			state_tag = GameLocale.text("사격 중지")
			bg = Color("23211a")
			bd = GOLD
			fg = GOLD
		var weapon_name := GameLocale.text(str(w.get("name", "무장")))
		btn.text = GameLocale.text("%s · %s (%d/%d)\n%dm · AP %s · HE %s · 명중 %d%%") % [weapon_name, state_tag, ammo_cur, ammo_max, range_m, str(w.get("ap", 0)), str(w.get("he", 0)), roundi(float(performance.accuracy) * 100.0)]
		btn.tooltip_text = weapon_name + " · " + _weapon_kind_label(w) + "\n" + GameLocale.text("현재 사수 명중 %d%%\n재장전 %.2f초 · 일제 사격 후 %.2f초\n조준 %.2f초\n\n숙련 효과 · 명중 ×%.2f / 재장전 ×%.2f / 조준 ×%.2f\n거리·목표 엄폐·기동·전자전에 따라 실제 명중률 변동") % [roundi(float(performance.accuracy) * 100.0), float(performance.reload_seconds), float(performance.salvo_reload_seconds), float(performance.aim_seconds), UnitVeterancy.accuracy_multiplier(first_unit), UnitVeterancy.reload_multiplier(first_unit), UnitVeterancy.aim_multiplier(first_unit)]
		if btn.get_meta("weapon_style", Color.TRANSPARENT) == bg:
			continue
		btn.set_meta("weapon_style", bg)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", INK)
		btn.add_theme_color_override("font_pressed_color", INK)
		var style := _box(bg, bd, 4)
		style.set_content_margin_all(6)
		btn.add_theme_stylebox_override("normal", style)
		var hover_style := _box(bg.lightened(0.08), bd.lightened(0.15), 4)
		hover_style.set_content_margin_all(6)
		btn.add_theme_stylebox_override("hover", hover_style)
		btn.add_theme_stylebox_override("pressed", hover_style)


func _recent_lines(lines : Array[String], count : int) -> String:
	var result : Array[String] = []
	for index in range(maxi(0, lines.size() - count), lines.size()):
		result.append("· " + GameLocale.text(lines[index]))
	return "\n\n".join(result)


func _notice(text : String, show_in_deployment : bool = false) -> void:
	if is_instance_valid(notice_label):
		notice_label.text = GameLocale.text(text)
		notice_label.tooltip_text = notice_label.text
		_notice_lifetime = 4.0
		_notice_in_deployment = show_in_deployment
		if tactical:
			_battle_notice_panel.visible = not sim.deployment_phase or show_in_deployment
		else:
			notice_label.visible = true


func _reinforcement_block_text(reason : String, cost : int) -> String:
	if reason.is_empty():
		return ""
	if reason == "points":
		return GameLocale.text("배치 포인트 %d 부족") % maxi(1, cost - floori(sim.requisition))
	var message : String = {
		"out_of_stock": "재고 소진", "airport_full": "공항 정원 초과", "finished": "전투 종료",
		"outside_map": "전장 밖", "outside_zone": "배치 구역 밖", "blocked": "배치 공간 부족",
		"no_entry": "진입로 없음", "setup_only": "배치 단계 전용"
	}.get(reason, "배치 불가")
	return GameLocale.text(message)


func _deploy(kind : String, full_platoon : bool = false) -> void:
	if not tactical:
		return
	var availability : Dictionary = sim.deployment_availability(kind)
	var limit : int = int(availability.limit)
	if limit <= 0:
		_notice(_reinforcement_block_text(str(availability.reason), sim.get_deployment_cost(kind)), true)
		return
	if str(sim.catalog[kind].domain) == "plane":
		map_view.cancel_targeting()
		if sim.deploy(kind):
			_aircraft_expanded = true
			var preparation := int(sim.AIRCRAFT_PREPARATION_TIME)
			_notice(GameLocale.text("전투 개시 후 출격 준비에 %d초가 걸립니다." if sim.deployment_phase else "항공기가 공항에 도착했습니다. 출격 준비 %d초.") % preparation, true)
		_update_ui()
		return
	var count : int = 1
	if full_platoon:
		count = limit
	elif map_view.get_placement_kind() == kind:
		count = mini(limit, map_view.get_placement_count() + 1)
	map_view.begin_unit_placement(kind, count)
	map_view.grab_focus()
	_update_ui()


func _place_units(kind : String, point : Vector2, facing : float, repeat : bool, count : int) -> void:
	var status : String = sim.deployment_status(kind, point, count, facing)
	if status != "ready" or not sim.deploy_group(kind, point, count, facing):
		var availability : Dictionary = sim.deployment_availability(kind)
		var reason : String = str(availability.reason) if status == "unavailable" and int(availability.limit) <= 0 else status
		_notice(_reinforcement_block_text(reason, sim.get_deployment_cost(kind)), true)
		if count <= int(availability.limit):
			map_view.begin_unit_placement(kind, count)
	else:
		_notice(GameLocale.text("%s ×%d 배치 완료") % [GameLocale.text(str(sim.catalog[kind].short_name)), count] if sim.deployment_phase else GameLocale.text("%s ×%d 증원이 지정 지점으로 이동합니다.") % [GameLocale.text(str(sim.catalog[kind].short_name)), count], true)
		if repeat and count <= sim.deployment_limit(kind):
			map_view.begin_unit_placement(kind, count)
	_update_ui()


func _dispatch_aircraft(unit_id : int, point : Vector2) -> void:
	if sim.dispatch_aircraft(unit_id, point):
		_notice(GameLocale.text("항공기가 지정 지점으로 출격합니다."))
	elif sim.can_dispatch_aircraft(unit_id):
		map_view.begin_aircraft_sortie(unit_id)
		_notice(GameLocale.text("전장 안의 출격 지점을 선택하세요."))
	_update_ui()


func _select_all() -> void:
	sim.select_all()
	_update_ui()


func _focus_selected() -> void:
	map_view.focus_selection()


func _platoon_action(action : String) -> void:
	var count : int
	var message : String
	match action:
		"form":
			count = sim.form_selected_platoon()
			message = "소대 편성 · %d개 부대"
		"split":
			count = sim.split_selected_platoon()
			message = "소대에서 %d개 부대 분리"
		"spread":
			count = sim.spread_selected()
			message = "%d개 부대 분산"
	if count > 0:
		map_view.cancel_targeting()
		_notice(GameLocale.text(message) % count, true)
	else:
		_notice(GameLocale.text("분산할 이동 공간이 없습니다." if action == "spread" else "선택한 부대에 이 소대 명령을 적용할 수 없습니다."), true)
	_update_ui()


func _stop_selected() -> void:
	sim.stop_selected()
	_notice(GameLocale.text("선택 부대가 현 위치에서 방어합니다."))


func _attack_mode() -> void:
	if not _combat_order_ready():
		return
	if sim.get_selected().is_empty():
		_notice(GameLocale.text("공격 이동할 부대를 먼저 선택하십시오."))
		return
	map_view.cancel_targeting()
	map_view.attack_targeting = true
	_notice(GameLocale.text("공격 이동 · 목표 좌클릭 · Esc 취소"))


func _support_mode() -> void:
	if not _combat_order_ready():
		return
	map_view.cancel_targeting()
	map_view.artillery_targeting = true
	_notice(GameLocale.text("화력 지원 · 좌표 좌클릭 · Esc 취소"))


func _combat_order_ready() -> bool:
	if sim.deployment_phase:
		_notice(GameLocale.text("초기 배치 중입니다. 공격과 사격 명령은 전투 시작 후 사용할 수 있습니다."), true)
		return false
	return not sim.finished


func _request_support(world_pos : Vector2) -> void:
	if sim.call_artillery(world_pos):
		_notice(GameLocale.text("포병 사격 임무 접수. 방열·조준 후 실제 탄약으로 사격합니다."))
	else :
		_notice(GameLocale.text("포격 불가 · 포병의 탄약·사거리와 재사용 시간을 확인하십시오."))
	map_view.artillery_targeting = false
	_update_ui()


func _begin_combat() -> void:
	if not tactical or not sim.deployment_phase or sim.finished:
		return
	map_view.cancel_targeting()
	sim.begin_combat()
	score.play_combat()
	_reinforcements_open = false
	map_view.grab_focus()
	_notice(GameLocale.text("작전 개시 · %s") % _battle_caption())
	_update_ui()


func _select_group(id : String) -> void:
	if campaign.select_group(id):
		campaign.selected_sector = str(campaign.get_selected_group().sector)
		if not tactical:
			_toggle_campaign_roster()
		if map_view.has_method("reveal_selected_group") : map_view.reveal_selected_group()
	_update_ui()


func _campaign_map_move(id : String) -> void:
	campaign.selected_sector = id
	_move_group()


func _move_group() -> void:
	var id : String = campaign.selected_group
	var destination : String = campaign.selected_sector
	var origin := str(campaign.get_selected_group().get("sector", ""))
	if campaign.move_group(id, destination):
		map_view.animate_group_move(id, origin, destination)
		_after_campaign_move(destination)
	else :
		_notice(_campaign_move_reason(campaign.get_selected_group(), campaign.get_sector(destination)))
		_update_ui()


func _after_campaign_move(destination : String) -> void:
	if not smoke_mode:
		_save_campaign(false)
	if campaign.is_sector_contested(destination):
		_show_engagement(destination)
		_notice(GameLocale.text("%s · 양측 전투단 접촉") % GameLocale.text(str(campaign.get_sector(destination).name)))
		return
	_notice(GameLocale.text("선택 전투단이 이동했습니다. 남은 행동력으로 추가 명령을 내리십시오."))
	_update_ui()


func _refit_group() -> void:
	if campaign.refit_group(campaign.selected_group):
		_save_campaign(false)
		_notice(GameLocale.text("잔존 병력을 재정비했습니다. 격파된 병력은 자동으로 복구되지 않습니다."))
	else :
		_notice(GameLocale.text("재정비 불가: 행동력, 정치 포인트와 보급로를 확인하십시오."))
	_update_ui()


func _show_recruitment() -> void:
	var column := _modal_panel("사단·비행단 배치", "편성을 고른 뒤 지도에서 배치 지역을 지정하세요. 각 편성은 한 번씩 배치할 수 있습니다.")
	column.get_parent().custom_minimum_size.x = 580
	_heading(GameLocale.text("보유 정치 포인트   %d PP") % campaign.political_points, 16, GOLD, column)
	var mission_sector := str(campaign.get_current_mission().sector)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 270.0, 160.0, 344.0)
	column.add_child(scroll)
	var choices := VBoxContainer.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 6)
	scroll.add_child(choices)
	for formation in campaign.get_recruitable_formations():
		var id := str(formation.id)
		var cost := int(formation.cost)
		var title := GameLocale.text(str(formation.name))
		var button := _button("", _choose_division.bind(id), choices)
		button.focus_mode = Control.FOCUS_ALL
		button.custom_minimum_size.y = 64
		button.disabled = not campaign.can_recruit_group(id, mission_sector)
		var row := HBoxContainer.new()
		button.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -14
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var picture := TextureRect.new()
		picture.texture = Divisions.map_texture(str(formation.marker), 0)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size.x = 62
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(picture)
		var caption := VBoxContainer.new()
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.alignment = BoxContainer.ALIGNMENT_CENTER
		caption.add_theme_constant_override("separation", 2)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(caption)
		_heading(title, 17, MUTED if button.disabled else INK, caption)
		var role := str({"mechanized" : "기계화 보병", "support" : "화력 지원", "armor" : "기갑 지원", "aviation" : "고정익 항공 지원"}.get(str(formation.kind), "보병"))
		var status := GameLocale.text(str(formation.get("description", role))) if not bool(formation.deployed) else GameLocale.text(role)
		if bool(formation.deployed):
			var group : Dictionary = campaign.get_group(id)
			if group.destroyed or group.get("withdrawn", false):
				status += " · " + GameLocale.text("전력 이탈")
			else:
				status += " · " + GameLocale.text("주둔") + "  " + GameLocale.text(str(campaign.get_sector(group.sector).name))
		elif button.disabled:
			status += " · " + GameLocale.text("PP 부족" if campaign.political_points < cost else "배치 불가")
		_label(status, 13, MUTED, caption)
		var price := _readout("%d PP" % cost, 19, MUTED if button.disabled else GOLD, row)
		price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		button.accessibility_name = "%s · %s · %s" % [title, status, price.text]
	_modal_dismiss = _close_modal
	_button(GameLocale.text("작전 지도 복귀"), _close_modal, column)


func _rest_group() -> void:
	if campaign.rest_group(campaign.selected_group):
		_save_campaign(false)
		_notice(GameLocale.text("휴식과 보급을 완료했습니다. 부대 사기와 결속이 회복됩니다."))
	else :
		_notice(GameLocale.text("휴식 불가: 행동력과 안전한 아군 지역을 확인하십시오."))
	_update_ui()


func _choose_division(kind : String) -> void:
	_close_modal()
	map_view.begin_division_deployment(kind)


func _cancel_division_placement() -> void:
	map_view.begin_division_deployment("")
	_notice(GameLocale.text("사단 배치를 취소했습니다."))


func _sync_division_placement(kind : String) -> void:
	var active := not kind.is_empty()
	_division_placement_bar.visible = active
	_campaign_command_bar.visible = not active
	if active:
		_division_placement_hint.text = GameLocale.text("지도에서 금색 표시가 있는 지역을 선택하세요.")
		_division_placement_hint.add_theme_color_override("font_color", INK)
		for formation in campaign.get_recruitable_formations():
			if str(formation.id) == kind:
				_division_placement_title.text = "%s  /  %d PP" % [GameLocale.text(str(formation.name)), int(formation.cost)]
				break


func _place_division(kind : String, sector_id : String) -> void:
	if not campaign.recruit_group(kind, sector_id):
		_division_placement_hint.text = GameLocale.text("배치 불가") + " · " + GameLocale.text("지도에서 금색 표시가 있는 지역을 선택하세요.")
		_division_placement_hint.add_theme_color_override("font_color", RED)
		return
	map_view.begin_division_deployment("")
	if not smoke_mode:
		_save_campaign(false)
	if campaign.is_sector_contested(sector_id):
		_toggle_campaign_info()
	_update_ui()
	var group : Dictionary = campaign.get_selected_group()
	_notice(GameLocale.text("%s · %s 배치 · %d PP") % [GameLocale.text(str(group.name)), GameLocale.text(str(campaign.get_sector(sector_id).name)), campaign.recruitment_costs[kind]])


func _formation_names(groups : Array) -> Array[String]:
	var divisions : Array[String] = []
	var other : Array[String] = []
	for group in groups:
		var title := GameLocale.text(str(group.name))
		if Divisions.RECRUITABLE.has(group.id):
			divisions.append(title)
		else:
			other.append(title)
	divisions.append_array(other)
	return divisions


func _show_sector_formations(sector_id : String) -> void:
	var sector : Dictionary = campaign.get_sector(sector_id)
	if sector.is_empty():
		return
	campaign.selected_sector = sector_id
	_update_ui()
	var engaged : bool = tactical or campaign.is_sector_contested(sector_id)
	var header : String = GameLocale.text("전투 참가 편성" if engaged else "지역 편성")
	var column = _modal_panel(GameLocale.text(str(sector.name)), header)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430, 270)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for team in [0, 1]:
		var groups : Array = campaign.battle_formations(team, sector_id) if engaged else campaign.groups_in_sector(sector_id, team)
		_label(GameLocale.text("%s · %d개 편성") % [GameLocale.text("아군" if team == 0 else "상대군"), groups.size()], 14, BLUE if team == 0 else RED, rows)
		for group in groups:
			var title : String = GameLocale.text(str(group.name))
			var button = _campaign_button(title, _inspect_division.bind(str(group.id), sector_id), rows)
			button.icon = Divisions.map_texture(Divisions.representative(group), team)
			button.add_theme_constant_override("icon_max_width", 56)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.tooltip_text = GameLocale.text("%s · %d개 부대") % [GameLocale.text(str(group.name)), campaign.group_strength(group)]
		if groups.is_empty():
			_label(GameLocale.text("주둔 전투단 없음"), 13, MUTED, rows)
	_modal_dismiss = _close_modal
	_button(GameLocale.text("전장으로 복귀" if tactical else "작전 지도 복귀"), _close_modal, column)


func _inspect_division(id : String, sector_id : String) -> void:
	var group : Dictionary = campaign.get_group(id)
	if group.team == 0 and not tactical:
		_close_modal()
		_select_group(id)
		return
	var subtitle := GameLocale.text(str(campaign.get_sector(sector_id if tactical else group.sector).name))
	if tactical:
		subtitle += "  ·  " + GameLocale.text("작전 개시 편제")
	var column = _modal_panel(GameLocale.text(str(group.name)), subtitle)
	var counts : Dictionary = {}
	for record in Divisions.Transport.flatten(group.roster):
		var kind : String = str(record.type)
		counts[kind] = int(counts.get(kind, 0)) + 1
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 245)
	column.add_child(scroll)
	var rows := VBoxContainer.new()
	scroll.add_child(rows)
	for kind in counts:
		var title : String = GameLocale.text(str(sim.get_unit_definition(kind, int(group.team)).name))
		_label("%s   ×%d" % [title, counts[kind]], 13, INK, rows)
	_modal_dismiss = _show_sector_formations.bind(sector_id)
	_button(GameLocale.text("지역 편성"), _modal_dismiss, column)


func _select_combat() -> void:
	sim.clear_selection()
	for unit in sim.units:
		if unit.alive and unit.team == 0 and not unit.type in ["command", "supply", "fob"] and int(unit.get("loaded_in", -1)) < 0:
			unit.selected = true
			sim.selected_ids.append(int(unit.id))
	_update_ui()


func _target_mode(kind : String) -> void:
	if kind in ["fire", "smoke"] and not _combat_order_ready():
		return
	if sim.get_selected().is_empty():
		_notice(GameLocale.text("명령을 내릴 부대를 먼저 선택하십시오."), true)
		return
	map_view.cancel_targeting()
	map_view.command_mode = kind
	_notice(GameLocale.text("%s: 지도에서 목표를 좌클릭하십시오.") % {"fast" : GameLocale.text("도로 이동"), "reverse" : GameLocale.text("후진"), "fire" : GameLocale.text("지점 사격"), "smoke" : GameLocale.text("연막")}.get(kind, kind), true)


func _tactical_order(kind : String, position : Vector2, append : bool = false) -> void:
	match kind:
		"fast" : sim.order_fast(position, append)
		"reverse" : sim.order_reverse(position, append)
		"fire" : sim.fire_position(position)
		"smoke":
			if not sim.smoke_at(position):
				_notice(GameLocale.text("연막탄을 발사할 수 있는 선택 부대가 없습니다."))
	_update_ui()


func _deployment_mode() -> void:
	map_view.cancel_targeting()
	var points : Array[Vector2] = []
	for air in [false, true]:
		for zone in sim.entry_zones(0, air):
			var point : Vector2 = zone.get("air_entry_pos", zone.entry_pos) if air else zone.entry_pos
			if not points.has(point):
				points.append(point)
	if points.is_empty():
		_notice(GameLocale.text("진입로 없음"), true)
		return
	map_view.focus_objective(points[_entry_view_index % points.size()])
	_entry_view_index = (_entry_view_index + 1) % points.size()
	_notice(GameLocale.text("증원은 지정한 집결지로 이어지는 아군 진입로에서 들어옵니다."), true)


func _unload() -> void:
	var count : int = sim.unload_selected()
	if count == 1:
		_notice(GameLocale.text("1개 부대가 하차·전개했습니다."), true)
	elif count > 0:
		_notice(GameLocale.text("%d개 부대가 하차·전개했습니다.") % count, true)
	else:
		_notice(GameLocale.text("하차할 병력이 없거나 주변에 공간이 없습니다."), true)
	_update_ui()


func _load_transport(carrier_id : int = -1) -> void:
	var result : Dictionary = sim.order_board_selected(carrier_id)
	var count : int = result.loaded
	var approaching : int = result.approaching
	if approaching > 0:
		var message := GameLocale.text("탑승 완료 %d · 수송차로 이동 중 %d") % [count, approaching] if count > 0 else GameLocale.text("수송차로 이동 중 · 도착하면 탑승합니다.")
		_notice(message, true)
	elif count == 1:
		_notice(GameLocale.text("1개 부대가 수송차에 탑승했습니다."), true)
	elif count > 0:
		_notice(GameLocale.text("%d개 부대가 수송차에 탑승했습니다.") % count, true)
	elif carrier_id >= 0:
		var message := "선택한 부대는 이 수송차에 탑승할 수 없습니다."
		if sim.can_board_selected(carrier_id):
			message = "탑승할 빈자리가 없거나 수송차가 너무 멉니다." if sim.deployment_phase else "수송차에 빈자리가 없거나 접근할 수 없습니다."
		_notice(GameLocale.text(message), true)
	else:
		var message := "탑승할 병력이나 견인포를 선택하세요."
		if sim.has_boarding_selection():
			message = "탑승할 빈자리가 없거나 수송차가 너무 멉니다." if sim.deployment_phase else "수송차에 빈자리가 없거나 접근할 수 없습니다."
		_notice(GameLocale.text(message), true)
	_update_ui()


func _leave_urban() -> void:
	var count : int = sim.order_leave_urban()
	_notice(GameLocale.text("%d개 보병 분대가 시가지에서 이탈합니다.") % count if count > 0 else GameLocale.text("시가지에 진입하거나 주둔한 보병을 선택하십시오."))
	_update_ui()


func _toggle_radar() -> void:
	sim.toggle_radar_selected()
	_update_ui()


func _toggle_weapons() -> void:
	if sim.deployment_phase and not bool(_mission_state().get("escalated", true)):
		_notice(GameLocale.text("초기 배치에서는 사격 중지를 유지합니다."), true)
		return
	sim.toggle_weapons_selected()
	_update_ui()


func _evacuate() -> void:
	if sim.deployment_phase:
		_notice(GameLocale.text("전투 개시 후 항공기에 귀환 명령을 내릴 수 있습니다."), true)
		return
	if sim.finished:
		return
	if sim.evacuate_selected() == 0:
		_notice(GameLocale.text("작전 중인 항공기를 선택하십시오."))
		return
	_notice(GameLocale.text("선택한 항공기에 귀환 명령을 내렸습니다."))
	_update_ui()


func _toggle_pause() -> void:
	if not tactical or sim.deployment_phase or sim.finished:
		return
	sim.paused = not sim.paused
	_update_ui()


func _cycle_speed() -> void:
	sim.speed = 2.0 if sim.speed == 1.0 else 4.0 if sim.speed == 2.0 else 1.0
	_update_ui()


func _advance_day() -> void:
	if not campaign.can_advance_day():
		return
	var previous_contacts : Array = campaign.contested_sectors()
	var red_origins := {}
	for group in campaign.battlegroups:
		if group.team == 1 and not group.destroyed and not group.get("withdrawn", false):
			red_origins[group.id] = group.sector
	campaign.advance_day()
	for group in campaign.battlegroups:
		if red_origins.has(group.id) and red_origins[group.id] != group.sector and not group.get("withdrawn", false):
			map_view.animate_group_move(str(group.id), str(red_origins[group.id]), str(group.sector))
	var contacts : Array = campaign.contested_sectors()
	if not contacts.is_empty():
		var new_contacts := contacts.filter(func(id): return not previous_contacts.has(id))
		var id : String = campaign.selected_sector if contacts.has(campaign.selected_sector) else str(contacts[0])
		if not new_contacts.is_empty():
			id = str(new_contacts[0])
		_focus_engagement(id)
		_notice(GameLocale.text("적 전투단이 진입했습니다. 방어전을 개시해 아군 지역을 지키십시오." if not new_contacts.is_empty() else "새 턴이 시작되었습니다. 교전 지역에서 전투를 재개할 수 있습니다."))
	else :
		_notice(GameLocale.text("적 행동과 일일 수입을 반영했습니다. 새로운 작전 명령을 내리십시오."))
	_save_campaign(false)
	_update_ui()


func _save_campaign(show_notice : bool = true) -> void:
	if tactical:
		_notice(GameLocale.text("전투 종료 후 작전 지도에서 저장할 수 있습니다."))
		return
	var saved := _write_campaign_save()
	_update_campaign_footer()
	if show_notice:
		_notice(GameLocale.text("작전을 저장했습니다. 다음 실행 시 이어서 진행합니다." if saved else "작전을 저장하지 못했습니다. 저장 폴더를 확인한 뒤 다시 시도하십시오."))


func _write_campaign_save() -> bool:
	var error : Error = campaign.save_game()
	_campaign_save_failed = error != OK
	if _campaign_save_failed:
		push_warning("Campaign save failed: %s" % error_string(error))
	else:
		_has_campaign_save = true
	return not _campaign_save_failed


func _confirm_reset(replacing : bool = true) -> void:
	var column := _modal_panel(GameLocale.text("작전 난이도"), GameLocale.text("난이도에 따라 아군과 상대군의 출전 병력과 증원 수량이 달라집니다."))
	column.get_parent().custom_minimum_size.x = minf(660.0, get_viewport_rect().size.x - 60.0)
	var levels := ButtonGroup.new()
	var counts : Array[Vector2i] = []
	var controls : Array[Button] = []
	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 12)
	table.add_theme_constant_override("v_separation", 12)
	column.add_child(table)
	_label(GameLocale.text("제1장 출전 병력"), 13, MUTED, table).custom_minimum_size.x = 140.0
	for code in Campaign.DIFFICULTY_LABELS:
		var option := Button.new()
		option.text = GameLocale.text(Campaign.DIFFICULTY_LABELS[code])
		option.set_meta("difficulty", code)
		option.toggle_mode = true
		option.button_group = levels
		option.button_pressed = code == "normal"
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.custom_minimum_size.y = 44
		option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var selected_style := _box(Color("32474e"), GOLD, 4)
		option.add_theme_stylebox_override("pressed", selected_style)
		option.add_theme_stylebox_override("hover_pressed", selected_style)
		option.add_theme_color_override("font_pressed_color", GOLD)
		option.add_theme_color_override("font_hover_pressed_color", GOLD)
		table.add_child(option)
		controls.append(option)
		counts.append(campaign.opening_force_counts(code))
	for team in [0, 1]:
		var tint := BLUE if team == 0 else RED
		_label(GameLocale.text("아군 부대" if team == 0 else "상대군 부대"), 15, tint, table)
		for pair in counts:
			var number := _label(str(pair[team]), 22, tint, table)
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paragraph(GameLocale.text("수송차와 탑승 분대는 각각 한 부대로 집계합니다."), column, 13, MUTED)
	if replacing and FileAccess.file_exists(Campaign.SAVE_PATH):
		var warning := "새 작전을 시작하면 현재 작전 저장을 교체합니다." if _has_campaign_save else "기존 저장 파일을 불러올 수 없습니다. 새 작전을 시작하면 이 파일을 교체합니다."
		_paragraph(GameLocale.text(warning), column, 13, GOLD)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)
	var back := _button(GameLocale.text("돌아가기"), _close_modal, actions)
	var start := _button(GameLocale.text("새 작전 시작"), func():
		_start_new_campaign(str(levels.get_pressed_button().get_meta("difficulty"))), actions, true)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.focus_mode = Control.FOCUS_ALL
	start.focus_mode = Control.FOCUS_ALL
	controls.append(back)
	controls.append(start)
	for i in range(controls.size()):
		controls[i].focus_next = controls[i].get_path_to(controls[(i + 1) % controls.size()])
		controls[i].focus_previous = controls[i].get_path_to(controls[posmod(i - 1, controls.size())])
	_modal_dismiss = _close_modal
	levels.get_pressed_button().grab_focus()


func _start_new_campaign(code : String) -> void:
	campaign.reset_with_difficulty(code)
	if not smoke_mode:
		_write_campaign_save()
	_close_modal()
	_play_intro(_enter_campaign)


func _retreat() -> void:
	var was_paused : bool = sim.paused
	sim.paused = true
	var column = _modal_panel(GameLocale.text("전투에서 철수하시겠습니까?"), GameLocale.text("생존 병력만 후퇴합니다. 손실·탄약·연료와 전투단 사기 하락이 작전에 반영됩니다."))
	var retreat := _button(GameLocale.text("철수 명령"), func ():
		sim._finish(false, GameLocale.text("철수 명령 · 전투단 후퇴"), "total")
		report_shown = true
		_finish_battle(), column)
	_modal_dismiss = func ():
		sim.paused = was_paused
		_close_modal()
		map_view.grab_focus()
		_update_ui()
	var keep_fighting := _button(GameLocale.text("전투 계속 (Esc)"), _modal_dismiss, column, true)
	for button in [retreat, keep_fighting]:
		button.focus_mode = Control.FOCUS_ALL
		var other := keep_fighting if button == retreat else retreat
		button.focus_next = button.get_path_to(other)
		button.focus_previous = button.focus_next
	keep_fighting.grab_focus()


func _show_battle_result() -> void:
	score.play_operations()
	var mission : Dictionary = _mission_state()
	if not mission.is_empty():
		_show_mission_result(mission)
		return
	var report : Dictionary = sim.battle_report()
	var alive : int = campaign.roster_strength(report.survivors)
	var title : String = GameLocale.text("무승부")
	if sim.result != "draw":
		title = {"total" : GameLocale.text("완전 승리") if sim.victory else GameLocale.text("완전 패배"), "major" : GameLocale.text("대승") if sim.victory else GameLocale.text("대패"), "minor" : GameLocale.text("근소한 승리") if sim.victory else GameLocale.text("근소한 패배")}.get(sim.victory_grade, GameLocale.text("전투 종료"))
	var subtitle : String = GameLocale.text("생존 부대의 위치와 통제 구역을 기록합니다. 양측이 남으면 다음 턴에 전투가 이어집니다.")
	if sim.victory_grade == "total":
		subtitle = GameLocale.text("적 전투단을 축출했습니다. 지역과 생존 병력을 작전에 반영합니다.") if sim.victory else GameLocale.text("전투단이 후퇴합니다. 생존 병력만 복귀합니다.")
	var column = _modal_panel(title, subtitle)
	_label(GameLocale.text("승리 진행  연합군 %.1f · 북한군 %.1f") % [sim.blue_score, sim.red_score], 23, BLUE if sim.victory else RED, column)
	_paragraph(GameLocale.text("최종 통제 영토  연합군 %.1f%% · 북한군 %.1f%%") % [sim.get_control_share(0) * 100.0, sim.get_control_share(1) * 100.0], column, 14, INK)
	var elimination : Dictionary = sim.get_enemy_elimination_progress()
	_paragraph(GameLocale.text("적 섬멸 %.0f%% · %d / %d개 부대 · 승리 목표 80%%") % [float(elimination.ratio) * 100.0, int(elimination.destroyed), int(elimination.total)], column, 14, GOLD)
	_paragraph(GameLocale.text("생존 부대 %d  ·  아군 손실 %d  ·  적 격파 %d\n전투 시간 %d분 %02d초") % [alive, sim.blue_casualties, sim.red_casualties, int(sim.elapsed) / 60, int(sim.elapsed) % 60], column, 14, INK)
	_add_battle_losses(column, report)
	_button(GameLocale.text("결과 반영 · 작전 지도 복귀  →"), _finish_battle, column, true)


func _show_last_battle_report() -> void:
	var report : Dictionary = campaign.last_mission_report
	if report.is_empty():
		return
	var mission_name : String = GameLocale.text("작전 기록")
	for mission in Campaign.Scenario.missions():
		if mission.id == report.get("mission_id"):
			mission_name = GameLocale.text(str(mission.title))
			break
	var outcome : String = GameLocale.text("완료" if bool(report.get("victory", false)) else "중단")
	if report.get("mission_id") == "" and report.has("sector_id"):
		var sector : Dictionary = campaign.get_sector(str(report.sector_id))
		mission_name = GameLocale.text("%s 지역 교전") % GameLocale.text(str(sector.get("name", "")))
		outcome = GameLocale.text("무승부" if report.get("result") == "draw" else "승리" if report.victory else "패배")
	var column := _modal_panel(GameLocale.text("최근 전투 결과"), mission_name + " · " + outcome)
	var duration : Variant = report.get("elapsed")
	if duration is int or duration is float:
		var elapsed : int = maxi(0, int(duration))
		_paragraph(GameLocale.text("작전 시간 %d분 %02d초") % [elapsed / 60, elapsed % 60], column, 14, INK)
	_add_battle_losses(column, report, 230)
	var trials : Variant = report.get("trial_vehicles")
	var trial_status : String = Campaign.Scenario.trial_receipt_text(trials if trials is Dictionary else {}, str(report.get("trial_disposition", "")))
	if not trial_status.is_empty():
		_paragraph(GameLocale.text("반납 기록") + " · " + trial_status, column, 14, BLUE)
	_modal_dismiss = _close_modal
	_button(GameLocale.text("작전 지도 복귀"), _modal_dismiss, column, true)


func _add_battle_losses(column : VBoxContainer, report : Dictionary, maximum_height : float = 112.0) -> void:
	_divider(column)
	_heading(GameLocale.text("손실 내역"), 14, GOLD, column)
	if not report.get("losses") is Dictionary and not report.get("enemy_losses") is Dictionary:
		_paragraph(GameLocale.text("손실 세부 기록이 없습니다."), column, 13, MUTED)
		return
	var headers := HBoxContainer.new()
	headers.add_theme_constant_override("separation", 18)
	column.add_child(headers)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var sides := HBoxContainer.new()
	sides.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sides.add_theme_constant_override("separation", 18)
	scroll.add_child(sides)
	var longest_side : int = 1
	for team in [0, 1]:
		var stored : Variant = report.get("losses" if team == 0 else "enemy_losses")
		var counts : Dictionary = stored if stored is Dictionary else {}
		var types : Array[String] = []
		var total : int = 0
		for kind in counts:
			var quantity : Variant = counts[kind]
			if kind is String and (quantity is int or quantity is float) and int(quantity) > 0:
				types.append(kind)
				total += int(quantity)
		types.sort_custom(func(left : String, right : String) -> bool:
			return left < right if counts[left] == counts[right] else counts[left] > counts[right])
		var heading : String = "아군 손실 · %d" if team == 0 else "상대군 손실 · %d"
		var total_label := _heading(GameLocale.text(heading) % total, 13, BLUE if team == 0 else RED, headers)
		total_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var entries := VBoxContainer.new()
		entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entries.add_theme_constant_override("separation", 2)
		sides.add_child(entries)
		longest_side = maxi(longest_side, types.size())
		if types.is_empty():
			_label(GameLocale.text("손실 없음"), 13, MUTED, entries)
		for kind in types:
			var row := HBoxContainer.new()
			entries.add_child(row)
			var unit_name : String = _loss_unit_name(kind, team)
			var title := _label(unit_name, 13, INK, row)
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title.clip_text = true
			title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			title.tooltip_text = unit_name
			_label("×%d" % int(counts[kind]), 13, MUTED, row)
	scroll.custom_minimum_size.y = minf(maximum_height, float(24 * longest_side + 4))


func _loss_unit_name(kind : String, team : int) -> String:
	var type_names : Dictionary = {"tank": "전차", "infantry": "보병", "transport": "장갑 수송차", "artillery": "포병", "plane": "공격기", "fighter": "전투기", "supply": "보급 차량"}
	return GameLocale.text(str(type_names.get(kind, sim.get_unit_definition(kind, team).get("name", "기타 부대"))))


func _finish_battle() -> void:
	campaign.apply_battle_report(sim.battle_report())
	if not smoke_mode:
		_write_campaign_save()
	_enter_campaign()


func _modal_panel(title : String, subtitle : String) -> VBoxContainer:
	var previous_focus := _modal_return_focus if is_instance_valid(modal) else get_viewport().gui_get_focus_owner()
	_close_modal(false)
	_modal_return_focus = previous_focus
	modal = Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.focus_mode = Control.FOCUS_ALL
	add_child(modal)
	modal.grab_focus()
	var shade = ColorRect.new()
	shade.color = Color(BG, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	var style := _box(PANEL, Color("71858d"))
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 8)
	column.add_child(identity)
	var heading := _heading(title, 25, INK, identity)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paragraph(subtitle, column, 14, MUTED)
	_divider(column)
	_configure_modal_focus.call_deferred(modal)
	return column


func _configure_modal_focus(dialog : Control) -> void:
	if not is_instance_valid(dialog) or dialog != modal:
		return
	var controls : Array[Control] = []
	for node in dialog.find_children("*", "Control", true, false):
		var control := node as Control
		if control is ScrollContainer:
			control.follow_focus = true
		if control.focus_mode == Control.FOCUS_NONE or not control.is_visible_in_tree() or (control is BaseButton and control.disabled):
			continue
		controls.append(control)
	for index in range(controls.size()):
		var control := controls[index]
		control.focus_next = control.get_path_to(controls[(index + 1) % controls.size()])
		control.focus_previous = control.get_path_to(controls[posmod(index - 1, controls.size())])
		control.focus_neighbor_top = control.focus_previous
		control.focus_neighbor_bottom = control.focus_next
		control.focus_neighbor_left = control.focus_previous
		control.focus_neighbor_right = control.focus_next
	var focused := get_viewport().gui_get_focus_owner()
	if not controls.is_empty() and (focused == null or focused == dialog):
		controls.front().grab_focus()


func _close_modal(restore_focus : bool = true) -> void:
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
	modal = null
	_modal_dismiss = Callable()
	if restore_focus and is_instance_valid(_modal_return_focus) and _modal_return_focus.is_visible_in_tree():
		_modal_return_focus.grab_focus()
	_modal_return_focus = null


func _show_help() -> void:
	var was_paused : bool = sim.paused
	if tactical:
		sim.paused = true
	var column = _modal_panel(GameLocale.text("연합작전 지침"), GameLocale.text("정찰 · 화력 · 기동 · 보급을 함께 운용하십시오."))


	column.get_parent().custom_minimum_size.x = 740.0
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 370.0, 300.0, 600.0)
	column.add_child(scroll)
	var body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	var mission := _current_mission()
	if tactical and not campaign.is_mission_battle(campaign.selected_sector):
		mission = {"title": _battle_caption(), "objective": "전선 우세를 확보하십시오."}
	_heading(GameLocale.text(str(mission.get("title", ""))), 17, GOLD, body)
	_paragraph(GameLocale.text(str(mission.get("objective", ""))), body, 15, INK)
	var mission_hint : String = ""
	match str(mission.get("id", "")):
		"border_breakthrough":
			mission_hint = "적을 몰아낸 뒤 검문소에 지상 전투 부대를 30초간 계속 주둔시키십시오. 자리를 비우거나 적이 들어오면 시간이 다시 시작됩니다."
		"covert_supply":
			mission_hint = "장부를 회수하려면 집적소를 온전한 상태로 확보해야 합니다. 집적소에 접근하기 전 필요하면 Z로 사격을 중지하십시오."
		"kaesong_capture":
			mission_hint = "세 지구에 지상 전투 부대를 나눠 주둔시키십시오. 어느 지구든 아군이 떠나거나 적이 들어오면 60초 유지 시간이 초기화됩니다."
	if not mission_hint.is_empty():
		_paragraph(GameLocale.text(mission_hint), body, 13, MUTED)
	if not tactical:
		_paragraph(GameLocale.text("전투단을 선택한 뒤 연결된 지역을 우클릭하거나 부대 표식을 끌어 이동합니다. 적 주둔 지역에 도착하면 파란색과 빨간색으로 표시됩니다. 교전 표식을 눌러 양측 편성과 진입 방향을 확인하고 전투 배치를 시작하십시오."), body, 13, BLUE)
		_paragraph(GameLocale.text("사단을 고른 뒤 지도에서 배치할 지역을 클릭하세요. 보급이 연결된 아군 지역과 현재 임무 지역에 배치할 수 있습니다."), body, 13, INK)
		_paragraph(GameLocale.text("전투단은 연결 지역으로 이동하며 손실·경험·보급 상태가 유지됩니다."), body, 13, INK)
	else:
		_paragraph(GameLocale.text("왼쪽의 배치 포인트 또는 F1–F8로 카드를 엽니다. 카드를 고르고 지도에서 위치를 클릭하세요. 우클릭 또는 Esc로 배치 선택을 취소합니다."), body, 13, BLUE)
		_paragraph(GameLocale.text("미니맵은 좌클릭으로 화면을 이동하고, 우클릭으로 선택한 부대에 이동을 지시합니다."), body, 13, INK)
		_paragraph(GameLocale.text("카드를 열었을 때만 숫자키로 증원합니다. 부대 그룹은 하단에서 선택하고, 다시 누르면 해당 위치를 봅니다."), body, 13, INK)
		_paragraph(GameLocale.text("보병·수색대·대전차반은 장갑차에 탑승해 전개됩니다. 차량 선택 후 U로 하차하고 보병으로 시가지를 우클릭해 주둔합니다. J는 이탈, O는 실제 가시선입니다."), body, 13, INK)
		_paragraph(GameLocale.text("U로 내린 부대가 바로 선택됩니다. L을 누르면 근처에 있는 원래 수송차에 다시 탑승합니다."), body, 13, INK)
		_paragraph(GameLocale.text("다른 수송차를 지정하려면 우클릭하세요. 전투 중 거리가 멀면 부대가 걸어가서 탑승합니다."), body, 13, INK)
		_paragraph(GameLocale.text("M101 견인포와 M40A1 무반동총은 견인 차량에 탑승해 전개됩니다. U로 하차해 방열하고, 포반과 수송 차량을 함께 선택해 L로 재탑승합니다. 무장 툴팁에 실제 조준·방열 시간이 표시됩니다."), body, 13, INK)
		_paragraph(GameLocale.text("보급 차량은 FOB에서 보급품을 채우고 주변 아군을 수리합니다. 숲과 시가지는 은신에 도움이 됩니다. 고정익 항공기는 준비를 마친 뒤 항공 통제 패널에서 출격시킵니다."), body, 13, INK)
		_paragraph(GameLocale.text("Shift+우클릭 경유지 추가 · X 정지 · F 위치\nQ 공격 이동 · G 도로 이동 · V 후진 · T 지점 사격 · B 연막\nU 하차 · L 탑승 · J 시가지 이탈 · R 레이더 · Z 사격 중지 · E 항공 귀환 · O 가시선\nF1–F8 증원 분류 · 1–9 열린 창의 카드 / 창을 닫으면 그룹 선택\nCtrl+1–9 그룹 저장 · Alt+1–9 그룹 선택\nWASD / 가운데 드래그 이동 · 휠 확대 · Space 일시정지"), body, 13, BLUE)
	_modal_dismiss = func ():
		if tactical:
			sim.paused = was_paused
		_close_modal()
	_button(GameLocale.text("작전 복귀 · Esc"), _modal_dismiss, column, true)


func _unhandled_key_input(event : InputEvent) -> void:
	if _battle_loading or is_instance_valid(tutorial_screen):
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if is_instance_valid(modal):
		if event.keycode == KEY_ESCAPE and _modal_dismiss.is_valid():
			_modal_dismiss.call()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(intro_player) or is_instance_valid(title_screen):
		return
	if event.keycode == KEY_F10:
		_show_settings()
		get_viewport().set_input_as_handled()
		return
	if tactical and event.keycode == KEY_I:
		_toggle_inspector()
		get_viewport().set_input_as_handled()
		return
	if tactical and event.keycode >= KEY_F1 and event.keycode <= KEY_F8:
		_request_category(CATEGORIES[event.keycode - KEY_F1])
		get_viewport().set_input_as_handled()
		return
	if tactical and event.keycode == KEY_QUOTELEFT:
		_toggle_reinforcements()
		get_viewport().set_input_as_handled()
		return
	if tactical and event.keycode >= KEY_1 and event.keycode <= KEY_9:
		var index : int = event.keycode - KEY_1
		if event.ctrl_pressed:
			_store_control_group(index)
		elif event.alt_pressed:
			_recall_control_group(index)
		elif _reinforcement_cards.visible and index < deck_types.size():
			_deploy(deck_types[index])
		elif not _reinforcement_cards.visible and control_groups.has(index):
			_recall_control_group(index)
		get_viewport().set_input_as_handled()
		return
	if tactical and event.keycode in [KEY_G, KEY_V, KEY_T, KEY_B, KEY_U, KEY_L, KEY_R, KEY_Z, KEY_E, KEY_O, KEY_J]:
		match event.keycode:
			KEY_G : _target_mode("fast")
			KEY_V : _target_mode("reverse")
			KEY_T : _target_mode("fire")
			KEY_B : _target_mode("smoke")
			KEY_U : _unload()
			KEY_L : _load_transport()
			KEY_R : _toggle_radar()
			KEY_Z : _toggle_weapons()
			KEY_E : _evacuate()
			KEY_O : map_view.show_optics = not map_view.show_optics
			KEY_J : _leave_urban()
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_H:
			_show_help()
		KEY_S:
			if event.ctrl_pressed:
				_save_campaign()
			else :
				return
		KEY_ENTER:
			if not tactical and map_view.division_placement.is_empty():
				_campaign_primary_action()
		KEY_SPACE:
			_toggle_pause()
		KEY_ESCAPE:
			if tactical:
				var had_targeting : bool = map_view.attack_targeting or map_view.artillery_targeting or not map_view.command_mode.is_empty() or not map_view.get_placement_kind().is_empty()
				map_view.cancel_targeting()
				if had_targeting:
					_notice(GameLocale.text("명령 지정이 취소되었습니다."), true)
				elif _close_hud_drawers():
					map_view.grab_focus()
				else :
					_toggle_pause()
			elif not str(map_view.division_placement).is_empty():
				_cancel_division_placement()
		KEY_Q:
			if tactical:
				_attack_mode()
		KEY_X:
			if tactical:
				_stop_selected()
		KEY_F:
			if tactical:
				_focus_selected()
		_:
			return
	get_viewport().set_input_as_handled()


func _capture(which : String) -> void:
	if tactical:
		_begin_combat()
	await get_tree().create_timer(2.0).timeout
	if which == "battle":
		_select_combat()
		sim.order_attack(Vector2(1210, 800))
		await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var picture = get_viewport().get_texture().get_image()
	picture.save_png("res://artifacts/%s.png" % which)
	_request_quit()


func _run_smoke_test() -> void:
	campaign.reset()
	if not _smoke_check(Campaign.SAVE_PATH == "user://panmunjom_1976_campaign.json", "Scenario save must remain separate from the legacy campaign"):
		return
	_update_ui()
	_campaign_primary_action()
	var first_sector := str(campaign.get_current_mission().sector)
	if not _smoke_check(not tactical and campaign.is_sector_contested(first_sector) and _contact_cycle.visible and not primary_button.disabled, "Moving the mission formation must display contact and leave deployment to the player"):
		return
	_show_engagement(first_sector)
	if not _smoke_check(_contact_sides[0].visible and _contact_sides[1].visible, "The selected contested sector must list the two local forces"):
		return
	await _start_battle()
	if not _smoke_check(tactical and sim.units.size() > 0, "Scenario must open with its deployed force"):
		return
	if not _smoke_check(sim.terrain_profile == "jsa" and sim.battle_mode == "paul_bunyan", "Scenario must use JSA terrain and Paul Bunyan objectives"):
		return
	if not _smoke_check(campaign.day == 4 and not _mission_state().is_empty(), "Operation must begin on 21 August with a mission state"):
		return
	if not _smoke_check(map_view.has_method("get_camera_3d") and bool(map_view.get("loading_complete")), "Staged loading must finish the 3D battlefield"):
		return
	_request_category("SUP")
	var opening_points : float = sim.requisition
	var opening_stock : int = sim.get_stock("aa")
	deployment_buttons.aa.pressed.emit()
	if not _smoke_check(map_view.get_placement_kind() == "aa" and sim.get_stock("aa") == opening_stock and sim.requisition == opening_points, "A ground card must arm map placement before charging"):
		return
	_place_units("aa", Vector2(-50, -50), NAN, false, 1)
	if not _smoke_check(map_view.get_placement_kind() == "aa" and sim.get_stock("aa") == opening_stock and sim.requisition == opening_points, "An invalid placement must retain the cursor and points"):
		return
	_begin_combat()
	if not _smoke_check(map_view.get_placement_kind().is_empty(), "Starting combat must clear staged input"):
		return
	_focus_engineers()
	if not _smoke_check(not sim.get_selected().is_empty(), "Find engineers must select the engineer transport or squad"):
		return
	var engineer_carrier : Dictionary = sim.get_selected()[0]
	if not engineer_carrier.get("cargo", []).is_empty():
		if not _smoke_check(sim.unload_selected() > 0, "Engineer transport must support the standard U unload command"):
			return
		if not _smoke_check(sim.order_board_selected().loaded == 1 and sim.get_mission_status().engineer_id == engineer_carrier.id, "L after U must reboard the selected engineers on their original truck"):
			return
		sim.unload_selected()
	_focus_engineers()
	_update_ui()
	if not _smoke_check(inspector_panel.visible, "Engineer selection must open the compact unit panel"):
		return
	_toggle_pause()
	if not _smoke_check(sim.paused, "Pause must stop the operation"):
		return
	_toggle_pause()
	_cycle_speed()
	if not _smoke_check(sim.speed == 2.0, "Speed control must change simulation rate"):
		return
	if not _smoke_check(not bool(_mission_state().get("escalated", false)), "Selecting, unloading and focusing must preserve the peaceful posture"):
		return
	map_view.attack_targeting = true
	map_view._mouse = map_view.size * 0.5
	var reticle_preview : Dictionary = map_view.get_targeting_reticle_state(true)
	if not _smoke_check(not reticle_preview.is_empty(), "Order reticle must remain available"):
		return
	map_view.cancel_targeting()
	map_view._sync_units()
	if not _smoke_check(not map_view._models.is_empty() and map_view._effect_sprites.has_effect("flash"), "Scenario must retain unit models and impact effects"):
		return
	if not _smoke_check(audio_controller.samples.has("cannon_far") and audio_controller.samples.has("ambience_water"), "Scenario must retain spatial combat and environment audio"):
		return
	for category in CATEGORIES:
		_set_category(category)
		for kind in deployment_buttons:
			if not _smoke_check(deployment_buttons[kind].portrait == UnitPortraits.texture(kind, 0), "Each reinforcement card must retain its unit portrait"):
				return
	_show_help()
	_close_modal()
	_show_tutorial()
	if not _smoke_check(is_instance_valid(tutorial_screen), "The tutorial must remain available during an operation"):
		return
	_close_tutorial()
	sim._mission_state["tree_removed"] = true
	sim._mission_state["phase"] = "complete"
	sim._finish(true, GameLocale.text("통합 검증용 작전 종료"), "total")
	_show_battle_result()
	if not _smoke_check(is_instance_valid(modal), "Mission result must be reviewable"):
		return
	_finish_battle()
	if not _smoke_check(not tactical and campaign.campaign_stage == 1 and not campaign.campaign_over and not is_instance_valid(intro_player) and not is_instance_valid(modal), "Historical victory must return directly to the map with the fictional continuation unlocked"):
		return
	for stage in range(1,4):
		var current : Dictionary = campaign.get_current_mission()
		if not _smoke_check(campaign.campaign_stage == stage and bool(current.fictional) and campaign.can_attack(str(current.sector)), "Each fictional mission must be unlocked in order"):
			return
		if not _smoke_check(campaign.begin_battle(str(current.sector)), "The next story mission must launch without an adjacency deadlock"):
			return
		var continuation_settings : Dictionary = campaign.get_battle_settings()
		if not _smoke_check(str(continuation_settings.mission) == str(current.id) and str(continuation_settings.terrain_profile) == str(current.terrain_profile), "Story mission settings must match its battlefield and objective"):
			return
		campaign.resolve_battle(true)
	if not _smoke_check(campaign.campaign_over and campaign.campaign_won and campaign.completed_missions.size() == 4, "Only the Kaesong mission must conclude the campaign"):
		return
	_show_main_menu(false)
	if not _smoke_check(title_screen._buttons.size() == 7, "Native title must retain tutorial and language controls"):
		return
	title_screen.intro_requested.emit()
	if not _smoke_check(is_instance_valid(intro_player) and intro_player.CHAPTER_TITLES.size() == 6 and intro_player._timed_captions.back().section == 5 and is_instance_valid(intro_player.video_player), "The prologue must include the historical account and the alternate-history premise"):
		return
	intro_player.skip()
	if not _smoke_check(not is_instance_valid(intro_player) and is_instance_valid(title_screen), "Skipping the opening video must return immediately to the title"):
		return
	_start_new_campaign("normal")
	if not _smoke_check(is_instance_valid(intro_player), "New campaigns begin with the prologue"):
		return
	intro_player.skip()
	_show_current_operation_briefing()
	if not _smoke_check(is_instance_valid(modal) and not is_instance_valid(intro_player) and shell.visible, "The strategic map must offer mission orders on demand"):
		return
	_close_modal()
	print("UI_SMOKE_TEST_PASS: historical mission, four-chapter progression, direct return to map, objective HUD, bilingual campaign prologue/skip, save, transport, audio/FX and native title")
	_request_quit()


func _smoke_check(condition : bool, message : String) -> bool:

	if not condition:
		push_error("STANDALONE_CHECK_FAILED: " + message)
		_request_quit(1)
	return condition


func _request_quit(code : int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	get_tree().paused = true
	if is_instance_valid(intro_player):
		await intro_player.stop_for_exit()
	await score.stop_for_exit()
	get_tree().quit(code)


func _build_tactical_layout() -> void:
	_reinforcements_open = sim.deployment_phase
	_inspector_expanded = false
	_aircraft_expanded = false
	shell = VBoxContainer.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shell)
	battle_canvas = Control.new()
	battle_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	battle_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	battle_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(battle_canvas)
	var renderer : Script = load("res://scripts/battlefield_3d.gd") if ResourceLoader.exists("res://scripts/battlefield_3d.gd") else null
	map_view = renderer.new() if renderer != null and renderer.can_instantiate() else OperationsMap.new()
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.sim = sim
	map_view.campaign = campaign
	map_view.tactical = true
	map_view.sector_selected.connect(_select_sector)
	map_view.order_issued.connect(_notice.bind(true))
	map_view.order_cancelled.connect(_notice.bind(true))
	map_view.selection_changed.connect(_selection_changed)
	map_view.support_requested.connect(_request_support)
	map_view.tactical_order_requested.connect(_tactical_order)
	map_view.unit_placement_requested.connect(_place_units)
	map_view.aircraft_sortie_requested.connect(_dispatch_aircraft)
	map_view.transport_boarding_requested.connect(_load_transport)
	map_view.group_selected.connect(_select_group)
	battle_canvas.add_child(map_view)
	if map_view.has_method("set_quality"):
		map_view.set_quality(preferences.quality)
	if map_view.has_method("set_impact_shake"):
		map_view.set_impact_shake(preferences.impact_shake)
	var header = _hud_panel(Rect2(12, 10, 416, 62))
	var header_column := VBoxContainer.new()
	header_column.add_theme_constant_override("separation", 3)
	header.add_child(header_column)
	var title_row := HBoxContainer.new()
	header_column.add_child(title_row)
	map_title = _heading("", 15, HUD_INK, title_row)
	map_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_title.clip_text = true
	map_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_battle_formations_button = _hud_button("", func(): _show_sector_formations(campaign.selected_sector), title_row)
	_battle_formations_button.custom_minimum_size = Vector2(222, 24)
	_battle_formations_button.clip_text = true
	_battle_formations_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_battle_formations_button.add_theme_font_size_override("font_size", 12)
	_battle_formations_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_battle_objective_cue = _label("", 16, HUD_INK, header_column)
	_battle_objective_cue.clip_text = true
	_battle_objective_cue.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_battle_objective_cue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_battle_objective_cue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_battle_territory_row = HBoxContainer.new()
	_battle_territory_row.add_theme_constant_override("separation", 14)
	header_column.add_child(_battle_territory_row)
	for side in range(2):
		var col = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 3)
		_battle_territory_row.add_child(col)
		var score_row = HBoxContainer.new()
		col.add_child(score_row)
		_label("연합군" if side == 0 else "북한군", 13, BLUE if side == 0 else RED, score_row)
		score_row.add_theme_constant_override("separation", 4)
		var score_label = _readout("50.0%", 17, INK, score_row)
		score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var score_bar = _progress(col, BLUE if side == 0 else RED)
		score_bar.custom_minimum_size.y = 4
		if side == 0:
			blue_score_label = score_label
			blue_progress = score_bar
		else:
			red_score_label = score_label
			red_progress = score_bar
	var mission_clock = _hud_panel(Rect2())
	mission_clock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	mission_clock.offset_left = -144
	mission_clock.offset_top = 10
	mission_clock.offset_right = 144
	mission_clock.offset_bottom = 72
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 10)
	mission_clock.add_child(status)
	var clock_face := PanelContainer.new()
	var clock_style := _box(Color("0b151f"), HUD_RULE)
	clock_style.set_content_margin_all(0)
	clock_face.add_theme_stylebox_override("panel", clock_style)
	clock_face.custom_minimum_size.x = 106
	status.add_child(clock_face)
	top_status = _readout("", 28, HUD_INK, clock_face)
	top_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var mission_status := VBoxContainer.new()
	mission_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission_status.alignment = BoxContainer.ALIGNMENT_CENTER
	mission_status.add_theme_constant_override("separation", 2)
	status.add_child(mission_status)
	_battle_phase_label = _label("", 12, HUD_MUTED, mission_status)
	_elimination_label = _heading("", 15, HUD_INK, mission_status)
	_elimination_label.clip_text = true
	_elimination_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var actions = _hud_panel(Rect2())
	actions.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	actions.offset_left = -350
	actions.offset_top = 10
	actions.offset_right = -12
	actions.offset_bottom = 72
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 5)
	action_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_child(action_row)
	top_resource = _heading("", 15, HUD_AMBER, action_row)
	top_resource.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_resource.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_button = _hud_button("일시정지", _toggle_pause, action_row)
	pause_button.custom_minimum_size.x = 82
	speed_button = _hud_button("×1", _cycle_speed, action_row)
	var menu := _hud_menu("메뉴 ▾", 62.0, action_row)
	var menu_actions : Array = [
		[GameLocale.text("전황과 승리 조건"), _toggle_mission], [GameLocale.text("전투 기록"), _toggle_battle_log],
		[GameLocale.text("시야 표시 O"), func () : map_view.show_optics = not map_view.show_optics],
		[GameLocale.text("증원 진입로"), _deployment_mode], [GameLocale.text("시점 초기화"), func () : map_view.reset_camera()],
		[GameLocale.text("설정 F10"), _show_settings], [GameLocale.text("조작 지침 H"), _show_help], [GameLocale.text("철수"), _retreat]
	]
	for index in range(menu_actions.size()):
		menu.get_popup().add_item(menu_actions[index][0], index)
	menu.get_popup().id_pressed.connect(func (index : int) -> void : menu_actions[index][1].call())
	var intel_buttons = HBoxContainer.new()
	intel_buttons.position = Vector2(12, 80)
	intel_buttons.add_theme_constant_override("separation", 4)
	battle_canvas.add_child(intel_buttons)
	_hud_button(GameLocale.text("전황"), _toggle_mission, intel_buttons)
	_hud_button(GameLocale.text("전투 기록"), _toggle_battle_log, intel_buttons)
	_objective_focus_button = _hud_button(GameLocale.text("공병 위치"), _focus_engineers, intel_buttons)
	_mission_location_button = _hud_button("작업 지점", _focus_mission_location, intel_buttons)
	_mission_location_button.hide()
	_mission_panel = _hud_panel(Rect2(12, 166, 350, 304))
	_mission_panel.visible = false
	left_stack = VBoxContainer.new()
	left_stack.add_theme_constant_override("separation", 7)
	var mission_scroll := ScrollContainer.new()
	mission_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_mission_panel.add_child(mission_scroll)
	left_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission_scroll.add_child(left_stack)
	map_subtitle = _heading("", 14, GOLD, left_stack)
	map_subtitle.clip_text = true
	left_status = _label("", 13, BLUE, left_stack)
	battle_rules = _paragraph("", left_stack, 14, INK)
	_divider(left_stack)
	objective_label = _paragraph("", left_stack, 13)
	_battle_log_panel = _hud_panel(Rect2(12, 166, 350, 218))
	_battle_log_panel.visible = false
	var log_column := VBoxContainer.new()
	_battle_log_panel.add_child(log_column)
	_heading("전투 기록", 14, GOLD, log_column)
	log_label = _paragraph("", log_column, 13, INK)
	log_label.max_lines_visible = 8
	begin_combat_button = _hud_button("배치 완료 · 전투 시작", _begin_combat, battle_canvas, 10.0, true)
	begin_combat_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	begin_combat_button.offset_left = -144
	begin_combat_button.offset_right = 144
	begin_combat_button.offset_top = 80
	begin_combat_button.offset_bottom = 118
	begin_combat_button.add_theme_font_size_override("font_size", 15)
	inspector_panel = _hud_panel(Rect2(1300, 720, 288, 214))
	inspector_panel.visible = false
	_build_compact_inspector()
	_build_aircraft_panel()
	_reinforcement_panel = _hud_panel(Rect2(12, 120, 244, 42))
	_build_control_group_bar()
	_build_deployment(_reinforcement_panel)
	_mission_panel.visibility_changed.connect(_layout_tactical_panels)
	_battle_log_panel.visibility_changed.connect(_layout_tactical_panels)
	footer_label = _label("", 10, INK, battle_canvas)
	footer_label.visible = false
	_battle_notice_panel = _hud_panel(Rect2())
	_battle_notice_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_battle_notice_panel.offset_left = -186
	_battle_notice_panel.offset_right = 186
	_battle_notice_panel.offset_top = 124
	_battle_notice_panel.offset_bottom = 164
	_battle_notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_notice_panel.hide()
	notice_label = _paragraph("", _battle_notice_panel, 14, HUD_AMBER)
	notice_label.add_theme_constant_override("line_spacing", 2)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_label = _label("", 11, INK, battle_canvas)
	fps_label.position = Vector2(148, 88)
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_canvas.resized.connect(_layout_tactical_panels)
	_update_ui()
	_layout_tactical_panels()
	audio_controller.reload_bank()
	audio_controller.bind_battle(sim, map_view)
	map_view.grab_focus()


func _hud_button(text : String, callback : Callable, parent : Node, horizontal_padding : float = 10.0, primary : bool = false) -> Button:
	var button := _button(text, callback, parent)
	button.custom_minimum_size.y = 32
	_style_hud_button(button, horizontal_padding, primary)
	return button


func _style_hud_button(button : Button, horizontal_padding : float, primary : bool = false) -> void:
	button.add_theme_font_size_override("font_size", 13)
	var fills : Dictionary = {
		"normal": HUD_AMBER if primary else HUD_RAISED,
		"hover": HUD_AMBER.lightened(0.12) if primary else Color("273e51"),
		"pressed": HUD_AMBER.darkened(0.14) if primary else Color("29485a"),
		"disabled": Color("182330")
	}
	var edges : Dictionary = {"normal": HUD_AMBER if primary else HUD_RULE, "hover": HUD_AMBER if primary else HUD_CYAN, "pressed": HUD_AMBER if primary else HUD_CYAN, "disabled": Color("354758")}
	for state in fills:
		var style := _box(fills[state], edges[state], 1)
		style.content_margin_left = horizontal_padding
		style.content_margin_right = horizontal_padding
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		if state == "pressed":
			style.border_width_bottom = 2
		button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, HUD_CYAN, 1))
	var ink := HUD_SURFACE if primary else HUD_INK
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", HUD_MUTED.darkened(0.18))
	if primary:
		button.add_theme_font_override("font", GameFonts.bold())


func _hud_menu(text : String, width : float, parent : Node) -> MenuButton:
	var menu := MenuButton.new()
	menu.text = GameLocale.text(text)
	menu.focus_mode = Control.FOCUS_NONE
	menu.flat = false
	menu.custom_minimum_size = Vector2(width, 32)
	parent.add_child(menu)
	_style_hud_button(menu, 8.0)
	var popup := menu.get_popup()
	popup.add_theme_stylebox_override("panel", _box(HUD_SURFACE, HUD_RULE, 1))
	popup.add_theme_stylebox_override("hover", _box(HUD_RAISED, HUD_RULE, 1))
	popup.add_theme_color_override("font_color", HUD_INK)
	popup.add_theme_color_override("font_hover_color", HUD_CYAN.lightened(0.25))
	return menu


func _build_control_group_bar() -> void:
	_control_group_buttons.clear()
	_control_group_panel = _hud_panel(Rect2())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_control_group_panel.add_child(row)
	var title := _heading("부대 그룹", 13, HUD_CYAN, row)
	title.custom_minimum_size.x = 62
	title.tooltip_text = GameLocale.text("빈 칸을 눌러 선택 부대를 저장합니다. Ctrl+1–9로 덮어쓸 수 있습니다.")
	for index in range(CONTROL_GROUP_SLOTS):
		var button := _hud_button(str(index + 1), _use_control_group_slot.bind(index), row, 5.0)
		button.custom_minimum_size = Vector2(48, 30)
		button.add_theme_font_size_override("font_size", 12)
		button.clip_text = true
		button.toggle_mode = true
		_control_group_buttons.append(button)


func _use_control_group_slot(index : int) -> void:
	if control_groups.has(index):
		_recall_control_group(index)
	else:
		_store_control_group(index)


func _store_control_group(index : int) -> void:
	if sim.finished:
		return
	var ids : Array = sim.selected_ids.duplicate()
	if ids.is_empty():
		if control_groups.erase(index):
			_notice(GameLocale.text("부대 그룹 %d 해제") % (index + 1), true)
	else:
		control_groups[index] = ids
		_notice(GameLocale.text("부대 그룹 %d 저장") % (index + 1), true)
	_update_ui()


func _control_group_units(index : int) -> Array[Dictionary]:
	var members : Array[Dictionary] = []
	for id in control_groups.get(index, []):
		var unit : Dictionary = sim._get_unit(int(id))
		if not unit.is_empty() and bool(unit.alive) and int(unit.team) == 0:
			members.append(unit)
	return members


func _recall_control_group(index : int) -> void:
	if sim.finished:
		return
	var members := _control_group_units(index)
	if members.is_empty():
		_notice(GameLocale.text("%d번 그룹에 선택할 수 있는 부대가 없습니다.") % (index + 1), true)
		return
	map_view.cancel_targeting()
	if members.size() == sim.selected_ids.size() and members.all(func (unit : Dictionary) -> bool: return bool(unit.selected)):
		map_view.focus_selection()
	else:
		sim.clear_selection()
		for unit in members:
			unit.selected = true
			sim.selected_ids.append(int(unit.id))
		_selection_changed()
		return
	_update_ui()


func _sync_control_groups(selected : Array[Dictionary]) -> void:
	for index in range(_control_group_buttons.size()):
		var button : Button = _control_group_buttons[index]
		var members := _control_group_units(index)
		var count : int = members.size()
		button.text = str(index + 1) if count == 0 else "%d · %d" % [index + 1, count]
		button.disabled = sim.finished or (count == 0 and (control_groups.has(index) or selected.is_empty()))
		button.set_pressed_no_signal(count > 0 and count == selected.size() and members.all(func (unit : Dictionary) -> bool: return bool(unit.selected)))
		if count > 0:
			button.tooltip_text = GameLocale.text("%d번 그룹 · %d개 부대\n증원 창을 닫고 %d로 선택 · 다시 누르면 위치 확인") % [index + 1, count, index + 1]
		elif control_groups.has(index):
			button.tooltip_text = GameLocale.text("%d번 그룹에 선택할 수 있는 부대가 없습니다.") % (index + 1)
		else:
			button.tooltip_text = GameLocale.text("선택 부대를 %d번 그룹에 저장 · Ctrl+%d") % [index + 1, index + 1]


func _build_compact_inspector() -> void:
	_unit_meter_values.clear()
	right_stack = VBoxContainer.new()
	right_stack.add_theme_constant_override("separation", 6)
	inspector_panel.add_child(right_stack)
	var title_row = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	right_stack.add_child(title_row)
	detail_title = _heading("", 18, HUD_INK, title_row)
	detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_title.clip_text = true
	detail_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_inspector_expand_button = _hud_button(GameLocale.text("상세 ▴"), _toggle_inspector_details, title_row)
	_inspector_expand_button.add_theme_font_size_override("font_size", 12)
	_selected_formation = _label("", 13, HUD_AMBER, right_stack)
	_selected_formation.clip_text = true
	_selected_formation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_build_selection_strip()
	var rank_column = VBoxContainer.new()
	_selection_rank = rank_column
	rank_column.add_theme_constant_override("separation", 2)
	right_stack.add_child(rank_column)
	detail_subtitle = _label("", 13, HUD_CYAN, rank_column)
	detail_subtitle.clip_text = true
	_veterancy_progress = _progress(rank_column, HUD_AMBER)
	_veterancy_progress.custom_minimum_size.y = 3
	_veterancy_progress.tooltip_text = GameLocale.text("전투 경험 · 다음 숙련 등급 진행")
	var stats = HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	right_stack.add_child(stats)
	for index in range(3):
		var column = VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 3)
		stats.add_child(column)
		var stat_row := HBoxContainer.new()
		stat_row.add_theme_constant_override("separation", 4)
		column.add_child(stat_row)
		_label(["체력", "연료", "사기"][index], 12, HUD_MUTED, stat_row)
		var value := _readout("", 13, HUD_INK, stat_row)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_unit_meter_values.append(value)
		var bar = _progress(column, [HUD_CYAN, HUD_AMBER, Color("a4bb8e")][index])
		if index == 0:
			detail_health = bar
		elif index == 1:
			fuel_bar = bar
		else:
			morale_bar = bar
	unit_status = _label("", 13, HUD_INK, right_stack)
	unit_status.clip_text = true
	unit_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	concealment_label = _label("", 13, Color("b5cd9f"), right_stack)
	concealment_label.visible = false
	var commands = HBoxContainer.new()
	commands.add_theme_constant_override("separation", 4)
	right_stack.add_child(commands)
	for item in [[GameLocale.text("공격 Q"), _attack_mode], [GameLocale.text("정지 X"), _stop_selected]]:
		_hud_button(item[0], item[1], commands).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unit_context_button = _hud_button(GameLocale.text("하차 U"), _context_unit_action, commands)
	_unit_context_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var orders := _hud_menu("명령 ▾", 78.0, commands)
	var actions : Array = [
		[GameLocale.text("도로 이동 G"), _target_mode.bind("fast")], [GameLocale.text("후진 V"), _target_mode.bind("reverse")],
		[GameLocale.text("지점 사격 T"), _target_mode.bind("fire")], [GameLocale.text("연막 B"), _target_mode.bind("smoke")],
		[GameLocale.text("하차 U"), _unload], [GameLocale.text("탑승 L"), _load_transport], [GameLocale.text("레이더 R"), _toggle_radar],
		[GameLocale.text("무장 통제 Z"), _toggle_weapons], [GameLocale.text("항공 귀환 E"), _evacuate],
		[GameLocale.text("부대 위치 F"), _focus_selected], [GameLocale.text("시가지 이탈 J"), _leave_urban],
		[GameLocale.text("전투부대 선택"), _select_combat], [GameLocale.text("포격 좌표 지정"), _support_mode],
		[GameLocale.text("소대 편성"), _platoon_action.bind("form")], [GameLocale.text("소대 분리"), _platoon_action.bind("split")],
		[GameLocale.text("분산"), _platoon_action.bind("spread")]
	]
	for index in range(actions.size()):
		orders.get_popup().add_item(actions[index][0], index)
	var descriptions := ["가까운 같은 기종의 지상 기동 부대 2~4개를 한 소대로 묶습니다.", "선택한 부대를 소대에서 분리합니다.", "이동 가능한 지상 부대 사이의 간격을 넓힙니다."]
	var first_platoon_action := actions.size() - descriptions.size()
	for index in descriptions.size():
		orders.get_popup().set_item_tooltip(first_platoon_action + index, GameLocale.text(descriptions[index]))
	orders.get_popup().about_to_popup.connect(func():
		var available : Array = sim.available_platoon_commands()
		for index in available.size():
			orders.get_popup().set_item_disabled(first_platoon_action + index, not available[index]))
	orders.get_popup().id_pressed.connect(func (index : int) -> void : actions[index][1].call())
	_inspector_details = ScrollContainer.new()
	_inspector_details.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_inspector_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_details.visible = false
	right_stack.add_child(_inspector_details)
	var details = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 7)
	_inspector_details.add_child(details)
	detail_body = _paragraph("", details, 13, INK)
	weapon_panel_label = _label("무장 · 클릭하여 ON/OFF", 12, GOLD, details)
	weapon_list_box = VBoxContainer.new()
	weapon_list_box.add_theme_constant_override("separation", 4)
	details.add_child(weapon_list_box)
	support_button = _hud_button(GameLocale.text("포격 좌표 지정"), _support_mode, details)


func _build_selection_strip() -> void:
	_selection_page = 0
	_selection_slots.clear()
	_selection_strip = HBoxContainer.new()
	_selection_strip.add_theme_constant_override("separation", 3)
	_selection_strip.hide()
	right_stack.add_child(_selection_strip)
	_selection_back = _hud_button("‹", _turn_selection_page.bind(-1), _selection_strip, 3)
	_selection_back.tooltip_text = GameLocale.text("이전 선택 부대")
	for slot in range(5):
		var button := _hud_button("", _choose_selection_slot.bind(slot), _selection_strip, 2)
		button.custom_minimum_size = Vector2(40, 51)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.expand_icon = true
		button.add_theme_font_size_override("font_size", 11)
		button.add_theme_constant_override("icon_max_width", 36)
		_selection_slots.append(button)
	_selection_next = _hud_button("›", _turn_selection_page.bind(1), _selection_strip, 3)
	_selection_next.tooltip_text = GameLocale.text("다음 선택 부대")


func _sync_selection_strip(selected : Array[Dictionary]) -> void:
	var multiple := selected.size() > 1
	if _selection_strip.visible != multiple:
		_selection_strip.visible = multiple
		_selection_rank.visible = not multiple
		_layout_tactical_panels.call_deferred()
	if not multiple:
		_selection_page = 0
		return
	var page_size := _selection_slots.size()
	var pages := ceili(float(selected.size()) / page_size)
	_selection_page = clampi(_selection_page, 0, pages - 1)
	_selection_back.visible = pages > 1
	_selection_next.visible = pages > 1
	_selection_back.disabled = _selection_page == 0
	_selection_next.disabled = _selection_page == pages - 1
	for slot in range(page_size):
		var button := _selection_slots[slot]
		var index := _selection_page * page_size + slot
		button.visible = index < selected.size()
		if not button.visible:
			continue
		var unit := selected[index]
		if int(button.get_meta("unit_id", -1)) != int(unit.id):
			button.set_meta("unit_id", int(unit.id))
			button.icon = UnitPortraits.texture(str(unit.type), int(unit.team))
			button.text = "#%d" % unit.id
		button.tooltip_text = "%s  #%d" % [GameLocale.text(str(unit.display_name)), unit.id]


func _turn_selection_page(step : int) -> void:
	_selection_page += step
	_sync_selection_strip(sim.get_selected())


func _choose_selection_slot(slot : int) -> void:
	var filter := "remove" if Input.is_key_pressed(KEY_SHIFT) else "type" if Input.is_key_pressed(KEY_CTRL) else "only"
	_filter_selected_unit(int(_selection_slots[slot].get_meta("unit_id", -1)), filter)


func _filter_selected_unit(id : int, filter : String) -> void:
	var member : Dictionary = sim._get_unit(id)
	if member.is_empty() or not member.alive or not member.selected:
		return
	for unit in sim.get_selected():
		var keep : bool = unit.id != id if filter == "remove" else unit.type == member.type if filter == "type" else unit.id == id
		if not keep:
			unit.selected = false
			sim.selected_ids.erase(int(unit.id))
	_update_ui()


func _toggle_reinforcements() -> void:
	var intel_open := _mission_panel.visible or _battle_log_panel.visible
	_reinforcements_open = intel_open or not _reinforcements_open
	_mission_panel.hide()
	_battle_log_panel.hide()
	_layout_tactical_panels()


func _toggle_mission() -> void:
	_mission_panel.visible = not _mission_panel.visible
	_battle_log_panel.visible = false


func _toggle_battle_log() -> void:
	_battle_log_panel.visible = not _battle_log_panel.visible
	_mission_panel.visible = false


func _toggle_inspector_details() -> void:
	_inspector_expanded = not _inspector_expanded
	_layout_tactical_panels()


func _tow_action(selected : Array) -> String:
	for unit in selected:
		if bool(unit.get("towed", false)):
			return "load"
		for passenger in unit.get("cargo", []):
			if bool(sim.catalog.get(str(passenger.type), {}).get("towed", false)):
				return "unload"
	return ""


func _context_unit_action() -> void:
	var selected : Array = sim.get_selected()
	if selected.is_empty():
		return
	var unit : Dictionary = selected[0]
	var towing : String = _tow_action(selected)
	if towing == "load":
		_load_transport()
	elif towing == "unload":
		_unload()
	elif str(unit.domain) == "plane":
		_evacuate()
	elif not unit.get("cargo", []).is_empty():
		_unload()
	elif UnitCatalog.SQUAD_SIZES.has(str(unit.type)) or bool(unit.get("towed", false)):
		_load_transport()
	else:
		_focus_selected()


func _update_reinforcement_caption() -> void:
	if not is_instance_valid(_reinforcement_toggle):
		return
	var caption := GameLocale.text("부대 배치" if sim.deployment_phase else "증원")
	_reinforcement_toggle.text = "%s   %d P  %s" % [caption, floori(sim.requisition), "▴" if _reinforcement_cards.visible else "▾"]


func _layout_tactical_panels() -> void:
	if not tactical or not is_instance_valid(_reinforcement_panel) or not is_instance_valid(battle_canvas):
		return
	var area : Vector2 = battle_canvas.size
	if is_instance_valid(fps_label) and is_instance_valid(_objective_focus_button):
		var last_button := _mission_location_button if _mission_location_button.visible else _objective_focus_button
		fps_label.position.x = last_button.get_global_rect().end.x - battle_canvas.global_position.x + 8.0
	var show_cards := _reinforcements_open and not (_mission_panel.visible or _battle_log_panel.visible)
	_reinforcement_tabs.visible = show_cards
	_reinforcement_hint.visible = show_cards
	_reinforcement_cards.visible = show_cards
	_update_reinforcement_caption()
	var drawer_y : float = 120.0
	var placement_kind : String = map_view.get_placement_kind()
	_reinforcement_hint.text = GameLocale.text("카드를 고른 뒤 지도에서 배치 위치를 선택하세요." if sim.deployment_phase else "카드를 고른 뒤 지도에서 증원 목적지를 선택하세요.")
	if deck_category == "AIR":
		_reinforcement_hint.text = GameLocale.text("공항 등록 후 교전 %d초가 지나면 출격 가능") % int(sim.AIRCRAFT_PREPARATION_TIME)
	_reinforcement_hint.add_theme_color_override("font_color", HUD_INK if placement_kind.is_empty() else HUD_AMBER)
	if not placement_kind.is_empty():
		var definition : Dictionary = sim.get_unit_definition(placement_kind)
		var count : int = map_view.get_placement_count()
		_reinforcement_hint.text = "%s ×%d   /   %d P\n%s" % [GameLocale.text(str(definition.get("short_name", placement_kind))), count, sim.get_deployment_cost(placement_kind) * count, GameLocale.text("지도 클릭으로 배치 · 우클릭 또는 Esc로 취소")]
	var minimap : Rect2 = map_view._minimap_rect()
	var group_bar_size : Vector2 = _control_group_panel.get_combined_minimum_size()
	var group_bar_left : float = minimap.end.x + 14.0
	var group_bar_right : float = maxf(group_bar_left, area.x - 358.0 - group_bar_size.x)
	_control_group_panel.position = Vector2(clampf((area.x - group_bar_size.x) * 0.5, group_bar_left, group_bar_right), area.y - group_bar_size.y - 12.0)
	_control_group_panel.size = group_bar_size
	var drawer_bottom : float = minimap.position.y - 28.0 if minimap.position.x < 428.0 else area.y - 12.0
	var drawer_size := Vector2(244.0, 44.0)
	if show_cards:
		var rows : int = maxi(1, ceili(deck_types.size() / 2.0))
		var cards_height : float = minf(rows * 122.0 - 6.0, 300.0)
		var controls_height : float = _reinforcement_toggle.get_combined_minimum_size().y + _reinforcement_tabs.get_combined_minimum_size().y + _reinforcement_hint.get_combined_minimum_size().y + 30.0
		drawer_size = Vector2(416.0, minf(drawer_bottom - drawer_y, controls_height + cards_height))
	_reinforcement_panel.position = Vector2(12.0, drawer_y)
	_reinforcement_panel.size = drawer_size
	var bottom : float = minimap.position.y - 8.0 if minimap.position.x > area.x * 0.5 else area.y - 12.0
	var top_limit : float = 80.0
	if is_instance_valid(aircraft_panel):
		var aircraft_height : float = 44.0
		if _aircraft_expanded:
			aircraft_height += minf(176.0, _aircraft_rows.size() * 46.0 + 4.0)
		aircraft_panel.position = Vector2(area.x - 350.0, 80.0)
		aircraft_panel.size = Vector2(338, aircraft_height)
		if aircraft_panel.visible:
			top_limit = 80.0 + aircraft_height + 12.0
	_inspector_details.visible = _inspector_expanded
	var height : float = maxf(164.0, inspector_panel.get_combined_minimum_size().y)
	if _inspector_expanded:
		height = minf(470.0, bottom - top_limit)
	inspector_panel.position = Vector2(area.x - 350.0, bottom - height)
	inspector_panel.size = Vector2(338, height)
	_inspector_expand_button.text = GameLocale.text("접기 ▾") if _inspector_expanded else GameLocale.text("상세 ▴")


func _close_hud_drawers() -> bool:
	var was_open : bool = _reinforcements_open or _inspector_expanded or _aircraft_expanded or _mission_panel.visible or _battle_log_panel.visible
	_reinforcements_open = false
	_inspector_expanded = false
	_aircraft_expanded = false
	_mission_panel.visible = false
	_battle_log_panel.visible = false
	if is_instance_valid(_aircraft_details):
		_aircraft_details.visible = false
	_layout_tactical_panels()
	return was_open

func _hud_panel(rect : Rect2) -> PanelContainer:
	var panel = PanelContainer.new()
	panel.position = rect.position
	panel.size = rect.size
	var style = _box(Color(HUD_SURFACE, 0.95), HUD_RULE, 1)
	style.border_width_top = 2
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	battle_canvas.add_child(panel)
	return panel


func _build_aircraft_panel() -> void:
	aircraft_panel = _hud_panel(Rect2(1276, 58, 312, 40))
	aircraft_panel.visible = false
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	aircraft_panel.add_child(column)
	_aircraft_toggle = _hud_button(GameLocale.text("항공 통제 ▾"), _toggle_aircraft_panel, column)
	_aircraft_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.visible = false
	_aircraft_details = scroll
	column.add_child(scroll)
	aircraft_list = VBoxContainer.new()
	aircraft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aircraft_list.add_theme_constant_override("separation", 4)
	scroll.add_child(aircraft_list)


func _sync_aircraft_panel() -> void:
	if not is_instance_valid(aircraft_panel):
		return
	var present : Dictionary = {}
	var active_count : int = 0
	var refit_count : int = 0
	var plane_count : int = 0
	var ready_planes : int = 0
	var preparing_planes : int = 0
	for unit in sim.units:
		if int(unit.team) != 0 or str(unit.domain) not in ["plane", "helicopter"] or bool(unit.destroyed):
			continue
		var unit_id : int = int(unit.id)
		present[unit_id] = true
		if unit.domain == "plane":
			plane_count += 1
			if bool(unit.evacuated):
				if float(unit.refit_remaining) <= 0.0:
					ready_planes += 1
				else:
					preparing_planes += 1
		if bool(unit.alive):
			active_count += 1
		else:
			refit_count += 1
		if not _aircraft_rows.has(unit_id):
			var row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			aircraft_list.add_child(row)
			var select_button = _hud_button("", _select_aircraft.bind(unit_id), row)
			select_button.clip_text = true
			select_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			select_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			select_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			select_button.custom_minimum_size = Vector2(198, 42)
			select_button.add_theme_font_size_override("font_size", 12)
			select_button.add_theme_color_override("font_disabled_color", MUTED)
			var action_button = _hud_button("", _aircraft_command.bind(unit_id), row)
			action_button.clip_text = true
			action_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			action_button.custom_minimum_size = Vector2(76, 42)
			action_button.add_theme_font_size_override("font_size", 12)
			for control in [select_button, action_button, row]:
				control.gui_input.connect(_aircraft_row_input.bind(unit_id))
			_aircraft_rows[unit_id] = {"row" : row, "select" : select_button, "action" : action_button}
		var controls : Dictionary = _aircraft_rows[unit_id]
		var status : String = GameLocale.text("작전 중")
		var helicopter : bool = str(unit.domain) == "helicopter"
		if helicopter and bool(unit.landed):
			status = GameLocale.text("지상 대기")
		elif helicopter and str(unit.order) == "land":
			status = GameLocale.text("착륙 중")
		elif bool(unit.alive) and str(unit.order) == "evacuate":
			status = GameLocale.text("탄약 소진 · 귀환") if str(unit.get("evac_reason", "")) == "winchester" else GameLocale.text("귀환 중")
		elif bool(unit.evacuated):
			status = GameLocale.text(sim.get_aircraft_ground_status(unit))
		var aircraft_name : String = str(unit.get("short_name", ""))
		if aircraft_name.is_empty():
			aircraft_name = str(unit.display_name)
		aircraft_name = GameLocale.text(aircraft_name)
		if str(unit.type) == "fighter":
			aircraft_name = GameLocale.text("%s (제공)") % aircraft_name
		elif str(unit.type) == "plane":
			aircraft_name = GameLocale.text("%s (지상지원)") % aircraft_name
		controls.select.text = GameLocale.text("%s · %s\n체력 %d%% · 연료 %d%% · 탄약 %d") % [aircraft_name, status, roundi(float(unit.hp) / maxf(1.0, float(unit.max_hp)) * 100.0), roundi(float(unit.fuel) / maxf(1.0, float(unit.max_fuel)) * 100.0), int(unit.ammo)]
		if unit.weapons.is_empty():
			controls.select.text = GameLocale.text("%s · %s\n체력 %d%% · 연료 %d%% · 비무장") % [aircraft_name, status, roundi(float(unit.hp) / maxf(1.0, float(unit.max_hp)) * 100.0), roundi(float(unit.fuel) / maxf(1.0, float(unit.max_fuel)) * 100.0)]
		controls.select.tooltip_text = GameLocale.text(str(unit.display_name)) + "\n" + status + GameLocale.text("\n클릭하여 항공기 선택 및 위치 확인")
		controls.select.disabled = false
		if helicopter:
			controls.action.text = GameLocale.text("이륙") if bool(unit.landed) else GameLocale.text("착륙")
			controls.action.disabled = sim.deployment_phase or sim.finished or (bool(unit.landed) and float(unit.fuel) <= 0.0) or (not bool(unit.landed) and str(unit.order) == "land")
			controls.action.tooltip_text = GameLocale.text("전투 개시 후 항공기에 귀환 명령을 내릴 수 있습니다." if sim.deployment_phase else "현재 위치에서 이륙" if bool(unit.landed) else "기지로 돌아가 착륙")
			continue
		if bool(unit.alive):
			controls.action.text = GameLocale.text("귀환")
			controls.action.disabled = sim.finished or str(unit.order) == "evacuate"
			controls.action.tooltip_text = GameLocale.text("기지에서 체력 수리·급유·재무장")
		else:
			controls.action.text = GameLocale.text("준비 중" if bool(unit.get("aircraft_preparing", false)) else "재정비" if float(unit.refit_remaining) > 0.0 else "출격")
			controls.action.disabled = not sim.can_dispatch_aircraft(unit_id)
			controls.action.tooltip_text = status if controls.action.disabled and float(unit.refit_remaining) > 0.0 else GameLocale.text("전투 개시 후 출격 가능" if sim.deployment_phase else "출격 후 이동할 지점을 지도에서 선택합니다.")
			controls.select.tooltip_text = GameLocale.text(str(unit.display_name)) + "\n" + status
			if sim.can_refund_deployment(unit_id):
				controls.select.tooltip_text += "\n" + GameLocale.text("우클릭하면 구매 포인트를 환불합니다.")
	for unit_id in _aircraft_rows.keys():
		if not present.has(unit_id):
			_aircraft_rows[unit_id].row.queue_free()
			_aircraft_rows.erase(unit_id)
	aircraft_panel.visible = not present.is_empty()
	_aircraft_toggle.text = GameLocale.text("항공 %d · 작전 %d · 대기 %d  %s") % [present.size(), active_count, refit_count, "▴" if _aircraft_expanded else "▾"]
	if plane_count > 0:
		_aircraft_toggle.text = GameLocale.text("공항 %d/9 · 준비 중 %d · 완료 %d  %s") % [plane_count, preparing_planes, ready_planes, "▴" if _aircraft_expanded else "▾"]
	_aircraft_details.visible = _aircraft_expanded
	_layout_tactical_panels()


func _toggle_aircraft_panel() -> void:
	_aircraft_expanded = not _aircraft_expanded
	_aircraft_details.visible = _aircraft_expanded
	_layout_tactical_panels()


func _select_aircraft(unit_id : int) -> void:
	if sim.can_dispatch_aircraft(unit_id):
		map_view.begin_aircraft_sortie(unit_id)
		map_view.grab_focus()
		return
	for unit in sim.units:
		if int(unit.id) == unit_id and int(unit.team) == 0 and bool(unit.alive):
			sim.clear_selection()
			unit.selected = true
			sim.selected_ids.append(unit_id)
			inspector_enabled = true
			map_view.focus_selection()
			_update_ui()
			return


func _aircraft_command(unit_id : int) -> void:
	if sim.deployment_phase or sim.finished:
		return
	for unit in sim.units:
		if int(unit.id) != unit_id or bool(unit.destroyed):
			continue
		if bool(unit.alive):
			_select_aircraft(unit_id)
			if str(unit.domain) == "helicopter":
				if bool(unit.landed):
					sim.order_move(unit.pos)
				else:
					sim.evacuate_selected()
			else:
				_evacuate()
		elif sim.can_dispatch_aircraft(unit_id):
			map_view.begin_aircraft_sortie(unit_id)
			map_view.grab_focus()
		_update_ui()
		return


func _aircraft_row_input(event : InputEvent, unit_id : int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and sim.refund_deployment(unit_id):
		get_viewport().set_input_as_handled()
		_notice(GameLocale.text("배치 취소 · 포인트 환불"), true)
		_update_ui()


func _selection_changed() -> void:
	inspector_enabled = true
	_selection_page = 0
	_update_ui()


func _toggle_inspector() -> void:
	inspector_enabled = not inspector_enabled
	_update_ui()


func _show_settings() -> void:
	var was_paused : bool = sim.paused
	if tactical:
		sim.paused = true
	var column = _modal_panel(GameLocale.text("화면 · 사운드 설정"), GameLocale.text("프레임 성능과 공간 사운드를 조절합니다."))
	var language_row := HBoxContainer.new()
	column.add_child(language_row)
	_label(GameLocale.text("언어 / Language"), 14, INK, language_row).custom_minimum_size.x = 145
	var language := OptionButton.new()
	language.set_meta("locale_manual", true)
	language.add_item("English")
	language.add_item("한국어")
	language.select(1 if preferences.language == "ko" else 0)
	language.item_selected.connect(func(index : int): _change_language("ko" if index == 1 else "en"))
	language_row.add_child(language)
	var quality_row = HBoxContainer.new()
	column.add_child(quality_row)
	_label(GameLocale.text("그래픽 품질"), 14, INK, quality_row).custom_minimum_size.x = 145
	var quality = OptionButton.new()
	var quality_labels : Array[String] = ["낮음 · 성능 우선", "균형 · 권장", "높음 · 그림자 강화"]
	if OS.has_feature("web"):
		quality_labels = ["낮음 · 웹 권장", "균형 · 3D 절반 해상도", "높음 · 3D 전체 해상도"]
	for title in quality_labels:
		quality.add_item(GameLocale.text(title))
	quality.select(["low", "balanced", "high"].find(preferences.quality))
	quality.item_selected.connect(func (index):
		preferences.quality = ["low", "balanced", "high"][index]
		if tactical and map_view.has_method("set_quality"):
			map_view.set_quality(preferences.quality))
	quality_row.add_child(quality)
	var fps_row = HBoxContainer.new()
	column.add_child(fps_row)
	_label(GameLocale.text("최대 프레임"), 14, INK, fps_row).custom_minimum_size.x = 145
	var fps = OptionButton.new()
	for limit in [30, 60, 90, 120]:
		fps.add_item("%d FPS" % limit)
	fps.select(maxi(0, [30, 60, 90, 120].find(preferences.fps_limit)))
	fps.item_selected.connect(func (index) : preferences.fps_limit = [30, 60, 90, 120][index])
	fps_row.add_child(fps)
	for item in [[GameLocale.text("전체 음량"), "master"], [GameLocale.text("작전 음악"), "music"], [GameLocale.text("포성 · 효과음"), "effects"], [GameLocale.text("엔진 · 환경음"), "ambience"]]:
		var row = HBoxContainer.new()
		column.add_child(row)
		_label(item[0], 14, INK, row).custom_minimum_size.x = 145
		var slider = HSlider.new()
		slider.min_value = 0
		slider.max_value = 1
		slider.step = 0.01
		slider.value = float(preferences.get(item[1]))
		slider.custom_minimum_size = Vector2(250, 25)
		slider.value_changed.connect(_set_audio_volume.bind(str(item[1])))
		row.add_child(slider)
		var percentage = _label("%d%%" % roundi(slider.value * 100), 13, INK, row)
		percentage.custom_minimum_size.x = 44
		percentage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slider.value_changed.connect(_show_volume_percentage.bind(percentage))
	var fullscreen_toggle = CheckButton.new()
	fullscreen_toggle.text = GameLocale.text("전체 화면")
	fullscreen_toggle.button_pressed = preferences.fullscreen
	fullscreen_toggle.toggled.connect(func (value) : preferences.fullscreen = value)
	column.add_child(fullscreen_toggle)
	var fps_toggle = CheckButton.new()
	fps_toggle.text = GameLocale.text("프레임 수 표시")
	fps_toggle.button_pressed = preferences.show_fps
	fps_toggle.toggled.connect(func (value) : preferences.show_fps = value)
	column.add_child(fps_toggle)
	var shake_toggle := CheckButton.new()
	shake_toggle.text = GameLocale.text("폭발 화면 흔들림")
	shake_toggle.button_pressed = preferences.impact_shake
	shake_toggle.toggled.connect(func(value : bool):
		preferences.impact_shake = value
		if tactical and is_instance_valid(map_view) and map_view.has_method("set_impact_shake"):
			map_view.set_impact_shake(value))
	column.add_child(shake_toggle)
	_modal_dismiss = func ():
		preferences.save_settings()
		if tactical:
			sim.paused = was_paused
		_close_modal()
	_button(GameLocale.text("적용 · 작전 복귀 · Esc"), _modal_dismiss, column, true)
	GameLocale.apply(modal)


func _change_language(code : String) -> void:
	preferences.language = GameLocale.normalize(code)
	GameLocale.set_locale(preferences.language)
	get_window().title = GameLocale.text(GameLocale.GAME_TITLE)
	if is_instance_valid(title_screen):
		title_screen.set_locale(preferences.language)
	if is_instance_valid(tutorial_screen):
		tutorial_screen.set_locale(preferences.language)
	if is_instance_valid(intro_player):
		intro_player.set_locale(preferences.language)
	_weapon_signature = ""
	_update_ui()
	GameLocale.apply(self, true)
	if not smoke_mode:
		preferences.save_settings()


func _show_tutorial() -> void:
	if is_instance_valid(tutorial_screen):
		return
	_tutorial_previous_pause = sim.paused
	if tactical:
		sim.paused = true
	tutorial_screen = TutorialScreen.new()
	tutorial_screen.locale = preferences.language
	tutorial_screen.closed.connect(_close_tutorial)
	add_child(tutorial_screen)
	if is_instance_valid(title_screen):
		score.play_operations()


func _close_tutorial() -> void:
	if not is_instance_valid(tutorial_screen):
		return
	remove_child(tutorial_screen)
	tutorial_screen.queue_free()
	tutorial_screen = null
	if tactical:
		sim.paused = _tutorial_previous_pause
	if is_instance_valid(title_screen):
		score.play_title()


func _set_audio_volume(value : float, field : String) -> void:
	preferences.set(field, value)
	preferences.apply_audio()
	score.sync_web_volume()


func _show_volume_percentage(value : float, label : Label) -> void:
	label.text = "%d%%" % roundi(value * 100)


func _show_main_menu(_play_first_intro : bool = true) -> void:
	if tactical:
		return
	score.play_title()
	_close_modal()
	_hide_presentation()
	if is_instance_valid(shell):
		shell.hide()
	if is_instance_valid(map_view):
		map_view.set_process(false)
	title_screen = TitleScreen.new()
	title_screen.locale = preferences.language
	title_screen.has_campaign = _has_campaign_save and FileAccess.file_exists(Campaign.SAVE_PATH)
	title_screen.continue_requested.connect(_enter_campaign)
	title_screen.new_campaign_requested.connect(_menu_new_campaign)
	title_screen.intro_requested.connect(_play_intro.bind(_return_to_menu))
	title_screen.settings_requested.connect(_show_settings)
	title_screen.help_requested.connect(_show_help)
	title_screen.tutorial_requested.connect(_show_tutorial)
	title_screen.language_changed.connect(_change_language)
	title_screen.exit_requested.connect(_request_quit)
	add_child(title_screen)
	for button in title_screen._buttons:
		button.pressed.connect(audio_controller.play_ui)


func _return_to_menu() -> void:
	_show_main_menu(false)


func _menu_new_campaign() -> void:
	_confirm_reset(FileAccess.file_exists(Campaign.SAVE_PATH))


func _play_intro(after : Callable) -> void:
	_close_modal()
	_hide_presentation()
	if is_instance_valid(shell):
		shell.hide()
	_suspend_briefing_background()
	_intro_return = after
	intro_player = IntroPlayer.new()
	intro_player.locale = preferences.language
	intro_player.playback_started.connect(score.play_operations.bind(true))
	intro_player.finished.connect(_intro_finished)
	add_child(intro_player)


func _suspend_briefing_background() -> void:
	_intro_background_suspended = true
	if is_instance_valid(map_view):
		_intro_map_state = {"node":weakref(map_view),"process_mode":map_view.process_mode}
		map_view.process_mode = Node.PROCESS_MODE_DISABLED
		for viewport in map_view.find_children("*","SubViewport",true,false):
			_intro_viewport_states.append({"node":weakref(viewport),"update_mode":viewport.render_target_update_mode})
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _restore_briefing_background() -> void:
	if not _intro_background_suspended: return
	_intro_background_suspended = false
	if not _intro_map_state.is_empty():
		var map : Node = _intro_map_state.node.get_ref()
		if is_instance_valid(map): map.process_mode = int(_intro_map_state.process_mode)
	_intro_map_state.clear()
	for state in _intro_viewport_states:
		var viewport : SubViewport = state.node.get_ref()
		if is_instance_valid(viewport): viewport.render_target_update_mode = int(state.update_mode)
	_intro_viewport_states.clear()


func _intro_finished() -> void:
	var after : Callable = _intro_return
	_intro_return = Callable()
	if is_instance_valid(intro_player):
		remove_child(intro_player)
		intro_player.queue_free()
	intro_player = null
	_restore_briefing_background()
	if after.is_valid():
		after.call()
	else :
		_return_to_menu()


func _hide_presentation() -> void:
	_close_tutorial()
	_restore_briefing_background()
	_intro_return = Callable()
	for layer in [intro_player, title_screen]:
		if is_instance_valid(layer):
			if layer.get_parent() == self:
				remove_child(layer)
			layer.queue_free()
	intro_player = null
	title_screen = null


func _current_mission() -> Dictionary:
	if campaign.has_method("get_current_mission"):
		return campaign.get_current_mission()
	return {"id":"paul_bunyan", "title":"폴 버니언 작전", "date":"1976-08-21", "sector":"jsa", "fictional":false, "terrain_profile":"jsa", "objective":campaign.campaign_objective}


func _briefing_body(column : VBoxContainer, mission : Dictionary) -> void:
	column.get_parent().custom_minimum_size.x = minf(780.0,get_viewport_rect().size.x - 80.0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 420.0,240.0,440.0)
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",14)
	scroll.add_child(body)
	_paragraph(GameLocale.text(str(mission.get("briefing",""))),body,16,INK)
	_label(GameLocale.text("작전 계획"),15,GOLD,body)
	_paragraph(GameLocale.text(str(mission.get("us_plan",""))),body,15,INK)
	_label(GameLocale.text("상황 · 지원 장비 첩보"),15,BLUE,body)
	_paragraph(GameLocale.text(str(mission.get("enemy_intel",mission.get("intelligence","")))),body,14,MUTED)
	_label(GameLocale.text("승리 조건"),15,GOLD,body)
	_paragraph(GameLocale.text(str(mission.get("objective",""))),body,16,INK)


func _show_current_operation_briefing() -> void:
	var mission : Dictionary = _current_mission()
	var setting := GameLocale.text("가상역사" if mission.fictional else "역사적 작전")
	var column := _modal_panel(GameLocale.text(str(mission.title)), str(mission.date) + "   /   " + setting + "   /   " + GameLocale.text("임무 지시"))
	_briefing_body(column, mission)
	_modal_dismiss = _close_modal
	_button(GameLocale.text("작전 지도로"), _close_modal, column, true).grab_focus()


func _show_reinforcement_dispatch() -> void:
	var stage : int = campaign.campaign_stage
	var dispatch : Dictionary = Campaign.Scenario.reinforcement_dispatch(stage)
	if dispatch.is_empty():
		return
	var column := _modal_panel(GameLocale.text(str(dispatch.title)), str(_current_mission().date) + "   /   " + GameLocale.text("증원 전문"))
	column.get_parent().custom_minimum_size.x = minf(640.0, get_viewport_rect().size.x - 64.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	var picture := TextureRect.new()
	var kind : String = "xk1_trial" if stage == 3 else "reserve_tank" if stage == 2 else "tank"
	picture.texture = UnitPortraits.texture(kind, 0)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(145, 100)
	row.add_child(picture)
	var narrative := _paragraph(GameLocale.text(str(dispatch.body)), row, 17, INK)
	narrative.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if stage == 3:
		var counts : Variant = campaign.last_mission_report.get("trial_vehicles", {})
		var legacy_status : String = str(campaign.last_mission_report.get("trial_disposition", ""))
		var receipt : String = Campaign.Scenario.trial_receipt_text(counts if counts is Dictionary else {}, legacy_status)
		if not receipt.is_empty():
			_paragraph(receipt, column, 15, GOLD)
		elif not campaign.campaign_over:
			var available : int = int(campaign.get_battle_stock().get("xk1_trial", 0))
			if available > 0:
				_paragraph(GameLocale.text("전차 카드에서 XK1을 %d대까지 요청할 수 있습니다.") % available, column, 15, GOLD)
	if dispatch.has("source_url"):
		_divider(column)
		var source := LinkButton.new()
		source.text = GameLocale.text(str(dispatch.source_title))
		source.uri = str(dispatch.source_url)
		source.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		source.add_theme_font_size_override("font_size", 12)
		source.add_theme_color_override("font_color", BLUE)
		column.add_child(source)
	_modal_dismiss = _close_modal
	_button(GameLocale.text("작전 지도로"), _close_modal, column, true)


func _capture_presentation(which : String) -> void:
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://artifacts/%s.png" % which)
	_request_quit()


func _mission_state() -> Dictionary:
	if sim.has_method("get_mission_status"):
		return sim.get_mission_status()
	return {}


func _update_mission_ui(state : Dictionary, participants : String = "") -> void:
	var mission_id : String = str(state.get("mission_id",state.get("kind","paul_bunyan")))
	var phase : String = str(state.get("phase","escort"))
	var historical : bool = mission_id == "paul_bunyan"
	var captions : Dictionary = {"escort":"공병 호송","cutting":"나무 제거","withdraw":"공병 철수","advance":"목표 접근","secure":"목표 확보","hold":"지역 유지","complete":"작전 완료","failed":"임무 실패"}
	var caption : String = GameLocale.text(str(captions.get(phase,"목표 접근")))
	var title : String = GameLocale.text(str(_current_mission().get("title",state.get("title",""))))
	var progress : float = clampf(float(state.get("progress",0.0)),0.0,1.0)
	var detail := GameLocale.text(str(state.get("detail", "")))
	if historical and detail.is_empty():
		detail = GameLocale.text("공병을 작업 지점으로 호송하십시오.")
	_battle_objective_cue.text = _mission_hud_cue(state, mission_id, phase, detail)
	_battle_objective_cue.tooltip_text = detail
	if is_instance_valid(_elimination_label):
		_elimination_label.text = "%s %.0f%%" % [caption,progress*100.0] if phase in ["cutting","hold","secure"] else caption
		_elimination_label.tooltip_text = detail
	if is_instance_valid(_objective_focus_button):
		_objective_focus_button.text = GameLocale.text("공병 위치" if historical else "목표 위치")
	_mission_location_button.visible = historical
	_mission_location_button.text = GameLocale.text("철수 지점" if bool(state.get("tree_removed", false)) else "작업 지점")
	battle_rules.text = title + " · " + caption + "\n" + detail + participants
	if historical:
		var posture := GameLocale.text("\n교전 발생" if bool(state.get("escalated",false)) else "\n사격 중지 유지 · Q/T/Z는 교전 허가")
		objective_label.text = GameLocale.text("공병 호송 → 나무 제거 → 안전 철수\nU 하차 · L 재탑승 · 공병 위치 버튼\n영토·적 섬멸은 이 임무의 승리 조건이 아닙니다.") + posture
	else:
		var lines : Array[String] = []
		for objective in state.get("objectives",[]):
			var label := GameLocale.text(str(objective.get("label", "")))
			var secured := bool(objective.get("secured", false))
			if bool(objective.get("contested", false)):
				lines.append("! " + label + " · " + GameLocale.text("경합 중"))
			elif mission_id == "kaesong_capture" and secured and int(objective.get("blue_presence", 0)) == 0:
				lines.append("○ " + label + " · " + GameLocale.text("아군 병력 없음"))
			else:
				lines.append(("✓ " if secured else "○ ") + label)
		lines.append(GameLocale.text("지상 병력으로 표시된 목표를 확보·유지하십시오."))
		objective_label.text = "\n".join(lines)


func _mission_hud_cue(state : Dictionary, mission_id : String, phase : String, detail : String) -> String:
	if phase in ["complete", "failed"]:
		return detail
	var objectives : Array = state.get("objectives", [])
	match mission_id:
		"border_breakthrough":
			if not objectives.is_empty():
				return GameLocale.text("검문소 유지 %d / %d초") % [floori(float(objectives[0].get("capture_time", 0.0))), int(state.get("capture_duration", 30.0))]
		"covert_supply":
			return GameLocale.text("집적소 %d / %d 확보") % [int(state.get("completed_objectives", 0)), objectives.size()]
		"kaesong_capture":
			return GameLocale.text("확보 %d/%d · 유지 %d/%d초") % [int(state.get("completed_objectives", 0)), objectives.size(), floori(float(state.get("hold_progress", 0.0))), int(state.get("hold_duration", 60.0))]
		"paul_bunyan":
			if phase == "withdraw":
				return GameLocale.text("공병을 철수 지점으로 이동시키십시오.")
	return detail


func _record_has_engineer(record : Dictionary) -> bool:
	if str(record.get("mission_role",record.get("role",""))) == "engineer":
		return true
	for cargo in record.get("cargo",[]):
		if cargo is Dictionary and _record_has_engineer(cargo):
			return true
	return false


func _focus_engineers() -> void:
	var state : Dictionary = _mission_state()
	if str(state.get("mission_id",state.get("kind","paul_bunyan"))) != "paul_bunyan":
		_focus_mission_location()
		return
	var engineer_id : int = int(state.get("engineer_id",-1))
	for unit in sim.units:
		if int(unit.get("team",-1))==0 and bool(unit.get("alive",false)) and (int(unit.id)==engineer_id or _record_has_engineer(unit)):
			sim.clear_selection()
			unit.selected=true
			sim.selected_ids.append(int(unit.id))
			map_view.focus_selection()
			_update_ui()
			return
	_notice(GameLocale.text("활동 중인 공병 또는 공병 수송대를 찾을 수 없습니다."))


func _focus_mission_location() -> void:
	var state := _mission_state()
	var key := "extraction" if bool(state.get("tree_removed", false)) else "target"
	map_view.focus_objective(Vector2(state.get(key, state.get("target", Vector2(1200, 800)))))


func _show_mission_result(state : Dictionary) -> void:
	var mission : Dictionary = _current_mission()
	var report : Dictionary = sim.battle_report()
	var title : String = GameLocale.text(str(mission.get("title",""))) + " · " + GameLocale.text("완료" if sim.victory else "중단")
	var column := _modal_panel(title,str(mission.get("date","")))
	_paragraph(GameLocale.text(str(state.get("detail",""))),column,18,GOLD)
	var alive : int = campaign.roster_strength(report.survivors)
	_paragraph(GameLocale.text("생존 부대 %d · 아군 손실 %d · 적 격파 %d\n작전 시간 %d분 %02d초") % [alive,sim.blue_casualties,sim.red_casualties,int(sim.elapsed)/60,int(sim.elapsed)%60],column,15,INK)
	if sim.victory and mission.has("aftermath"):
		_paragraph(GameLocale.text(str(mission.aftermath)),column,15,INK)
		if str(mission.id) == "covert_supply":
			var records : int = Campaign.Scenario.report_depot_records({"mission_status":state}, {})
			var evidence : String = Campaign.Scenario.depot_evidence_note(records)
			if not evidence.is_empty():
				_paragraph(GameLocale.text(evidence),column,14,BLUE)
	if str(mission.id) == "kaesong_capture":
		column.get_parent().custom_minimum_size.x = 620.0
		_label(_mission_hud_cue(state, str(mission.id), "hold", ""), 14, GOLD, column)
		var district_lines := VBoxContainer.new()
		district_lines.add_theme_constant_override("separation", 3)
		column.add_child(district_lines)
		for marker in MissionObjectiveOverlay.markers(state):
			_paragraph(str(marker.text), district_lines, 13, marker.color)
		var receipt : String = Campaign.Scenario.trial_receipt_text(campaign.trial_vehicle_counts(report))
		_paragraph(GameLocale.text("반납 기록") + "  ·  " + receipt, column, 14, BLUE)
	_add_battle_losses(column, report)
	if sim.victory and campaign.campaign_stage + 1 < int(mission.total_stages):
		var following : Dictionary = Campaign.Scenario.mission_at(campaign.campaign_stage + 1)
		_label(GameLocale.text("다음 임무 · %s") % GameLocale.text(str(following.title)),14,BLUE,column)
	_button(GameLocale.text("결과 반영 · 작전 지도 복귀  →"),_finish_battle,column,true)
