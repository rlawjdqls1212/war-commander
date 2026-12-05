extends Control

const GameFonts = preload("res://scripts/game_fonts.gd")
const GameLocale = preload("res://scripts/game_locale.gd")

signal closed

const PANEL = Color("1b272d")
const INK = Color("f0ece0")
const MUTED = Color("b5c5c9")
const TEAL = Color("a4c8d0")
const RULE = Color("52676f")
const PAGES : Array[Dictionary] = [
	{
		"topic" : ["시점과 선택", "Camera & selection"],
		"title" : ["전장을 살피고 부대를 선택하세요", "Survey the battlefield and select your units"],
		"lead" : ["전략 지도에서 판문점을 고르고 ‘임무 전투단 진입’을 누르세요. 지도에 양측이 표시되면 ‘전투 배치’로 들어가 공병 위치를 확인할 수 있습니다.", "Select Panmunjom and choose Move mission group. When both sides appear on the map, choose Deploy for battle to locate the engineers."],
		"cards" : [
			[["WASD · 휠", "WASD · Wheel"], ["전장을 클릭한 뒤 WASD로 이동하고 휠로 확대합니다. 가운데 버튼을 끌어도 시점이 이동합니다.", "Click the battlefield, then use WASD to pan and the wheel to zoom. Drag the middle mouse button to pan."]],
			[["여러 부대 선택", "Multiple selection"], ["드래그로 여러 부대를 고르세요. 오른쪽 초상화를 클릭하면 한 부대만 선택합니다. Shift+클릭은 그 부대를 빼고, Ctrl+클릭은 같은 기종만 남깁니다.", "Drag to select several units. Click a portrait on the right to select that unit, Shift-click to remove it, or Ctrl-click to keep the same type."]],
			[["부대 그룹", "Control groups"], ["Ctrl+숫자로 현재 선택을 저장하세요. 증원 창을 닫고 같은 숫자를 누르면 그룹이 선택됩니다. 한 번 더 누르면 그 위치로 이동합니다.", "Press Ctrl and a number to store the selection. Close the reinforcement deck and press the number to recall the group. Press it again to center the camera."]]
		]
	},
	{
		"topic" : ["이동과 교전", "Movement & fire"],
		"title" : ["이동 경로와 사격 명령을 구분하세요", "Choose a movement or fire order"],
		"lead" : ["선택 부대의 점선은 실제 계획된 이동 경로입니다. 전차와 차량은 장애물을 돌아가며, 포병은 정지한 뒤 포신을 올려 사격합니다.", "The selected unit's dashed line shows its planned route. Vehicles steer around obstacles. Artillery stops, raises its gun and then fires."],
		"cards" : [
			[["Shift + 우클릭", "Shift + Right click"], ["지면이나 미니맵을 우클릭해 이동합니다. Shift를 누르고 다음 지점을 찍으면 앞선 명령 뒤에 추가됩니다. 일반 우클릭으로 경로를 바꾸고 X로 정지합니다.", "Right-click the ground or minimap to move. Hold Shift and right-click further destinations to queue them. A normal right-click replaces the route. X stops the units."]],
			[["공격 이동 · 지정 공격", "Attack move · Target unit"], ["Q를 누르고 지점을 클릭하면 공격 이동합니다. 보이는 적을 우클릭하면 그 부대를 추적하고, 시야에서 놓치면 마지막 관측 지점으로 갑니다. G는 도로 이동, V는 후진입니다.", "Press Q and click a point to attack move. Right-click a visible enemy to follow it. If contact is lost, the unit advances to its last observed position. G selects road movement and V selects reverse."]],
			[["T + 좌클릭", "T + Left click"], ["T로 지점 사격을 지정합니다. M101 견인포는 방열하고 M109 자주포는 정지·조준한 뒤 발사합니다. 폴 버니언 임무에서는 사격 중지를 유지하세요.", "Press T and click to fire at a position. M101 towed guns set up, and M109 howitzers stop and aim before firing. Maintain weapons hold during Paul Bunyan."]]
		]
	},
	{
		"topic" : ["증원과 수송", "Reinforcements"],
		"title" : ["카드를 고르고 지도에서 위치를 지정하세요", "Select a card, then choose a position on the map"],
		"lead" : ["왼쪽 배치 포인트를 클릭하거나 F1–F8로 분류를 엽니다. 카드에는 재고와 비용, 부를 수 없는 이유가 표시됩니다. 카드를 고른 뒤 배치 위치나 증원이 도착할 목적지를 클릭하세요.", "Click the deployment points on the left or press F1–F8 to open a category. Cards show stock, cost and any reason they are unavailable. Choose a card, then click the deployment position or the reinforcement destination."],
		"cards" : [
			[["Ctrl · Shift · 우클릭", "Ctrl · Shift · Right click"], ["Ctrl+카드 클릭은 소대를 선택하고, Shift+지도 클릭은 같은 편성을 반복 배치합니다. 전투 시작 전 구매한 부대를 우클릭하면 환불됩니다.", "Ctrl-click a card to select a platoon. Shift-click the map to repeat the placement. Before battle, right-click a purchased unit to refund it."]],
			[["U · 하차", "U · Unload"], ["수송 차량을 선택하고 U를 눌러 보병이나 포반을 내립니다. 견인포는 멈춰 방열해야 사격합니다.", "Select the transport and press U to unload infantry or a gun crew. A towed gun must stop and set up before firing."]],
			[["L · 탑승", "L · Load"], ["하차한 부대가 자동 선택됩니다. L로 근처의 원래 차량에 다시 타거나, 원하는 수송차를 우클릭하세요. 전투 중에는 먼 차량까지 걸어갑니다.", "Dismounted troops stay selected. Press L to reboard their original vehicle nearby, or right-click another transport. During combat, troops walk to a distant vehicle."]]
		]
	},
	{
		"topic" : ["보급", "Supply"],
		"title" : ["체력, 연료, 탄약을 함께 관리하세요", "Keep health, fuel and ammunition supplied"],
		"lead" : ["아군 이름표의 주유기는 연료, 탄두는 탄약, 상자는 보급 재고입니다. 25% 이하이면 주황색, 소진되면 붉은색 밑줄로 나타납니다. 보급차나 전방 보급기지 가까이 부대를 정지시키세요.", "On friendly units, a fuel pump means fuel, a cartridge means ammunition and a crate means supply stock. Amber indicates 25% or less. Red with an underline means empty. Stop units near a supply truck or FOB to replenish them."],
		"cards" : [
			[["체력 수리", "Repair"], ["손상된 부대의 체력이 회복됩니다. 보급 차량도 FOB에서 수리받을 수 있습니다.", "Damaged units regain health. A supply truck can also receive repairs from a FOB."]],
			[["연료 · 항공기", "Fuel · Aircraft"], ["연료와 각 무장의 탄약을 보충합니다. 새 고정익기는 공항에서 출격 준비를 마쳐야 하며, 귀환한 기체는 재정비가 필요합니다.", "Replenish fuel and ammunition for all weapons. New fixed-wing aircraft need time to prepare for sortie. Returning aircraft need refit."]],
			[["FOB → 보급 차량", "FOB → Supply truck"], ["보급품은 유한합니다. 빈 보급 차량을 FOB로 보내 보급품을 다시 적재하세요.", "Supply stock is finite. Send an empty supply truck back to a FOB to reload its supplies."]]
		]
	},
	{
		"topic" : ["은신과 정찰", "Concealment"],
		"title" : ["숲과 시가지에서 적의 탐지를 피하세요", "Use forests and towns to avoid detection"],
		"lead" : ["숲이나 시가지에 있는 지상 병력은 적에게 미탐지 상태일 때 은신합니다. 정찰과 가시선을 함께 활용해 엄폐한 적도 찾아내세요.", "A ground unit in forest or urban cover is concealed while undetected by the enemy. Use reconnaissance and line of sight to locate enemy units in cover."],
		"cards" : [
			[["숲 · 시가지", "Forest · Urban"], ["지형이 은폐와 시야에 영향을 줍니다. 보병은 시가지를 우클릭해 주둔할 수 있습니다.", "Terrain affects concealment and vision. Right-click an urban block with infantry to garrison it."]],
			[["은신 중 · 패널 점멸", "Concealed · Pulsing panel"], ["실제 미탐지 상태일 때 부대 패널이 깜빡입니다. 적에게 탐지되면 이 표시가 사라집니다.", "The unit panel pulses while the unit is actually undetected. The indicator clears when the enemy spots it."]],
			[["O · 가시선 / J · 이탈", "O · Sight / J · Leave"], ["O로 선택 부대의 가시선을 확인합니다. 시가지에 들어간 보병은 J로 이탈합니다.", "Press O to inspect the selected unit's line of sight. Press J to leave an urban garrison."]]
		]
	},
	{
		"topic" : ["숙련도", "Veterancy"],
		"title" : ["살아남은 병력은 경험을 쌓습니다", "Surviving units gain combat experience"],
		"lead" : ["신병부터 정예까지 다섯 단계의 숙련도가 있습니다. 실제 교전과 피해·격파, 보급 지원으로 경험치를 얻고 승급합니다.", "Units progress through five ranks from Rookie to Elite. Combat, damage, kills and supply support earn experience and promotions."],
		"cards" : [
			[["신병 → 정예", "Rookie → Elite"], ["훈련병·숙련병·베테랑을 거쳐 정예에 도달합니다. 생존 부대의 숙련도는 다음 전투에도 유지됩니다.", "Advance through Trained, Hardened and Veteran to Elite. A surviving unit keeps its veterancy in later battles."]],
			[["XP · 선택 패널", "XP · Selected unit"], ["부대 이름 아래에서 현재 계급과 다음 계급까지의 경험치를 확인합니다. 정예는 최고 등급입니다.", "The selected-unit panel shows rank and progress toward the next promotion. Elite is the highest rank."]],
			[["상세 · 무장 툴팁", "Details · Weapon tooltip"], ["숙련도는 명중·조준·재장전·탐지·사기 회복에 영향을 줍니다. 툴팁에서 실제 보정을 확인하세요.", "Veterancy affects accuracy, aim, reload, detection and morale recovery. Hover for the current performance modifiers."]]
		]
	},
	{
		"topic" : ["작전 임무", "Mission"],
		"title" : ["공병을 지키고 작업 후 철수하세요", "Protect the engineers, then withdraw"],
		"lead" : ["1976년 8월 21일, 공병을 호송해 나무를 제거하고 안전하게 철수하십시오. 작업 구역에서는 사격을 자제하세요.", "On 21 August 1976, escort the engineers to the tree and bring them safely back after the work is done. Hold fire at the work site."],
		"cards" : [
			[["1 · 공병 호송", "1 · Escort"], ["공병 위치 버튼으로 수송대를 찾으세요. 작업 지점까지 호송한 뒤 U로 공병을 내립니다.", "Use Find engineers to locate their transport. Escort it to the work site and press U to unload the engineers."]],
			[["2 · 나무 제거", "2 · Remove tree"], ["공병을 작업 지점에 두고 경호 병력을 가까이 배치합니다. 작업 진행도를 전황 패널에서 확인하세요.", "Keep the engineers at the tree with security troops nearby. Check work progress in the mission panel."]],
			[["3 · 안전 철수", "3 · Withdraw"], ["작업 후 공병을 남쪽 철수 지점으로 이동합니다. 영토나 적 80% 섬멸은 이 임무의 승리 조건이 아닙니다. Q·T·Z는 교전 허가 명령입니다.", "Return the engineers to the southern extraction point after the work. Territory or 80% enemy elimination does not win this mission. Q, T and Z authorize engagement."]]
		]
	},
	{
		"topic" : ["후속 작전", "Follow-on operations"],
		"title" : ["보급 지원을 끊고 개성의 주요 지구를 확보하세요", "Cut the supplies and secure Kaesong"],
		"lead" : ["폴 버니언 작전 이후에는 가상역사로 이어집니다. 북측 검문소와 개성 외곽을 거쳐 시가지로 진입합니다. 자세한 승리 조건은 전략 지도의 임무 지시에서 확인하세요.", "The campaign branches into alternate history after Paul Bunyan. Operations move from the northern checkpoint to the depots outside Kaesong and then into the city. Open Mission orders on the strategic map for the victory conditions."],
		"cards" : [
			[["1 · 경계 거점", "1 · Checkpoint"], ["목표 위치 버튼으로 경계 거점을 찾고 지상 병력을 진입시켜 유지합니다. 공중 병력만으로는 점령할 수 없습니다.", "Use Find objective to locate the checkpoint. Move ground troops into it and hold; aircraft cannot capture it."]],
			[["2 · 비밀 보급 거점", "2 · Covert supply"], ["표시된 지원 장비 보급 거점을 장악합니다. 소련제·중국제 장비와 보급 차량은 부대 상세에서 출처를 확인할 수 있습니다.", "Seize the marked equipment supply sites. Unit details identify Soviet and Chinese equipment and supply vehicles."]],
			[["3 · 개성 확보", "3 · Secure Kaesong"], ["시가지의 여러 목표를 동시에 확보하고 반격을 막습니다. 목표 유지 진행도를 확인하세요. 적 80% 섬멸만으로는 이 임무가 완료되지 않습니다.", "Secure the city objectives together and repel counterattacks. Watch the hold progress; 80% enemy elimination alone does not complete this mission."]]
		]
	}
]

var locale : String = GameLocale.DEFAULT_LANGUAGE:
	set(value):
		locale = GameLocale.normalize(value)
		if is_node_ready():
			_render_page()
var page_index : int = 0
var _panel : PanelContainer
var _column : VBoxContainer
var _title : Label
var _page_title : Label
var _lead : Label
var _diagram : TutorialDiagram
var _topics : VBoxContainer
var _topic_buttons : Array[Button] = []
var _cards : HBoxContainer
var _content_scroll : ScrollContainer
var _card_titles : Array[Label] = []
var _card_bodies : Array[Label] = []
var _counter : Label
var _back : Button
var _next : Button
var _close : Button
var _closing : bool = false
var _previous_focus : WeakRef


func _ready() -> void:
	var previous_focus := get_viewport().gui_get_focus_owner()
	if is_instance_valid(previous_focus):
		_previous_focus = weakref(previous_focus)
	set_meta("locale_manual", true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade = ColorRect.new()
	shade.color = Color(0.025, 0.055, 0.065, 0.85)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_panel = PanelContainer.new()
	var sheet = _box(PANEL, RULE, 32)
	sheet.shadow_color = Color(0.01, 0.035, 0.04, 0.38)
	sheet.shadow_size = 14
	_panel.add_theme_stylebox_override("panel", sheet)
	add_child(_panel)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 18)
	_panel.add_child(_column)
	var header = HBoxContainer.new()
	_column.add_child(header)
	_title = _label("", 28, INK, header)
	_title.add_theme_font_override("font", GameFonts.bold())
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close = _button("", _request_close, header)
	_add_rule(_column)
	var body = HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(body)
	_topics = VBoxContainer.new()
	_topics.custom_minimum_size.x = 198
	_topics.add_theme_constant_override("separation", 2)
	body.add_child(_topics)
	for index in range(PAGES.size()):
		var button = _button("", show_page.bind(index), _topics)
		button.custom_minimum_size.y = 44
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_topic_buttons.append(button)
	_content_scroll = ScrollContainer.new()
	_content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_content_scroll)
	var content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 13)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_scroll.add_child(content)
	_page_title = _label("", 30, INK, content)
	_page_title.add_theme_font_override("font", GameFonts.bold())
	_page_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lead = _label("", 16, MUTED, content)
	_lead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_diagram = TutorialDiagram.new()
	_diagram.custom_minimum_size.y = 230
	_diagram.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_diagram)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 20)
	content.add_child(_cards)
	for index in range(3):
		var card = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_style = _box(Color.TRANSPARENT, RULE, 0)
		card_style.set_border_width_all(0)
		card_style.border_width_top = 1
		card_style.content_margin_top = 11
		card.add_theme_stylebox_override("panel", card_style)
		_cards.add_child(card)
		var card_column = VBoxContainer.new()
		card_column.add_theme_constant_override("separation", 8)
		card.add_child(card_column)
		var card_title = _label("", 16, TEAL, card_column)
		card_title.add_theme_font_override("font", GameFonts.bold())
		card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_card_titles.append(card_title)
		var card_body = _label("", 15, INK, card_column)
		card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_card_bodies.append(card_body)
	_add_rule(_column)
	var footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	_column.add_child(footer)
	_counter = _label("", 14, MUTED, footer)
	_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_back = _button("", previous_page, footer)
	_back.custom_minimum_size.x = 114
	_next = _button("", next_page, footer)
	_next.custom_minimum_size.x = 170
	_next.add_theme_stylebox_override("normal", _box(Color("31505a"), TEAL, 10))
	_next.add_theme_stylebox_override("hover", _box(Color("41636e"), TEAL, 10))
	_next.add_theme_color_override("font_color", Color.WHITE)
	_next.add_theme_color_override("font_hover_color", Color.WHITE)
	_next.add_theme_color_override("font_focus_color", Color.WHITE)
	_close.focus_previous = _close.get_path_to(_next)
	_next.focus_next = _next.get_path_to(_close)
	resized.connect(_layout)
	_render_page()
	_layout()
	_next.grab_focus()


func set_locale(code : String) -> void:
	locale = code


func show_page(index : int) -> void:
	page_index = clampi(index, 0, PAGES.size() - 1)
	if is_node_ready():
		_render_page()


func next_page() -> void:
	if page_index == PAGES.size() - 1:
		_request_close()
	else:
		show_page(page_index + 1)


func previous_page() -> void:
	show_page(page_index - 1)


func _render_page() -> void:
	var language : int = 1 if locale == "en" else 0
	var page : Dictionary = PAGES[page_index]
	_title.text = "Tutorial" if language == 1 else "튜토리얼"
	_close.text = "Close · Esc" if language == 1 else "닫기 · Esc"
	_page_title.text = page.title[language]
	_lead.text = page.lead[language]
	for index in range(_topic_buttons.size()):
		var tab = _topic_buttons[index]
		tab.text = PAGES[index].topic[language]
		var active : bool = index == page_index
		var marker = _box(Color("2e454e") if active else Color.TRANSPARENT, TEAL, 12)
		marker.set_border_width_all(0)
		marker.border_width_left = 3 if active else 0
		tab.add_theme_stylebox_override("normal", marker)
		tab.add_theme_font_override("font", GameFonts.bold() if active else GameFonts.regular())
	for index in range(3):
		_card_titles[index].text = page.cards[index][0][language]
		_card_bodies[index].text = page.cards[index][1][language]
	_diagram.page_index = page_index
	_diagram.locale = locale
	_diagram.set_process(page_index == 4)
	_diagram.queue_redraw()
	_back.text = "← Back" if language == 1 else "← 이전"
	_back.disabled = page_index == 0
	_next.text = ("Back to menu" if language == 1 else "메뉴로 돌아가기") if page_index == PAGES.size() - 1 else ("Next →" if language == 1 else "다음 →")
	_counter.text = ("%02d / %02d     %s" % [page_index + 1, PAGES.size(), page.topic[language]])
	_content_scroll.scroll_vertical = 0


func _layout() -> void:
	if _panel == null:
		return
	var extent : Vector2 = Vector2(minf(1360, size.x - 48), minf(830, size.y - 48))
	_panel.size = extent
	_panel.position = (size - extent) * 0.5
	_topics.custom_minimum_size.x = 174 if size.x < 1400 else 208


func _request_close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	if _previous_focus != null:
		var previous := _previous_focus.get_ref() as Control
		if is_instance_valid(previous) and previous.is_visible_in_tree():
			previous.grab_focus()


func _input(event : InputEvent) -> void:
	if _closing or not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var viewport := get_viewport()
	match event.keycode:
		KEY_ESCAPE:
			_request_close()
		KEY_RIGHT, KEY_PAGEDOWN:
			next_page()
		KEY_LEFT, KEY_PAGEUP:
			previous_page()
		_:
			return
	viewport.set_input_as_handled()


func _unhandled_key_input(event : InputEvent) -> void:
	if not _closing and is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		next_page()


func _button(value : String, action : Callable, parent : Node) -> Button:
	var button = Button.new()
	button.text = value
	button.custom_minimum_size.y = 40
	button.add_theme_font_override("font", GameFonts.regular())
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", _box(Color.TRANSPARENT, RULE, 10))
	button.add_theme_stylebox_override("hover", _box(Color("2e454e"), TEAL, 10))
	button.add_theme_stylebox_override("pressed", _box(Color("365661"), TEAL, 10))
	button.add_theme_stylebox_override("disabled", _box(Color.TRANSPARENT, RULE, 10))
	var focus = _box(Color.TRANSPARENT, Color("e4c18b"), 10)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_focus_color", INK)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("829399"))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(value : String, font_size : int, color : Color, parent : Node) -> Label:
	var label = Label.new()
	label.text = value
	label.add_theme_font_override("font", GameFonts.regular())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_rule(parent : Control) -> void:
	var rule = ColorRect.new()
	rule.color = RULE
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)


func _box(background : Color, border : Color, margin : float) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(1)
	style.set_content_margin_all(margin)
	return style


class TutorialDiagram extends Control:
	var page_index : int = 0
	var locale : String = GameLocale.DEFAULT_LANGUAGE
	var _clock : float = 0.0
	var _font : Font
	var _key_style : StyleBoxFlat
	var _diagram_scale : float
	var _diagram_origin : Vector2
	const CYAN = Color("81d4df")
	const TEXT = Color("e4ebe5")
	const FADED = Color("9db2b4")
	const AMBER = Color("dfc18a")

	func _ready() -> void:
		_font = GameFonts.regular()
		_key_style = StyleBoxFlat.new()
		_key_style.bg_color = Color("1d353e")
		_key_style.border_color = Color("54737b")
		_key_style.set_border_width_all(1)
		_key_style.set_corner_radius_all(5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)
		resized.connect(queue_redraw)

	func _process(delta : float) -> void:
		_clock += delta
		queue_redraw()

	func _word(korean : String, english : String) -> String:
		return english if locale == "en" else korean

	func _text(value : String, position : Vector2, font_size : int = 16, color : Color = TEXT) -> void:
		draw_set_transform(Vector2.ZERO)
		draw_string(_font, _diagram_origin + position * _diagram_scale, value, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, roundi(font_size * _diagram_scale)), color)
		draw_set_transform(_diagram_origin, 0.0, Vector2.ONE * _diagram_scale)

	func _key(value : String, position : Vector2, width : float = 54) -> void:
		var rect = Rect2(position, Vector2(width, 34))
		draw_style_box(_key_style, rect)
		var measured : float = _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(value, position + Vector2((width - measured) * 0.5, 23), 14)

	func _unit(position : Vector2, color : Color = CYAN) -> void:
		draw_rect(Rect2(position - Vector2(17, 11), Vector2(34, 22)), Color("18343b"))
		draw_rect(Rect2(position - Vector2(17, 11), Vector2(34, 22)), color, false, 2)
		draw_line(position + Vector2(-8, -5), position + Vector2(8, 5), color, 2)
		draw_line(position + Vector2(8, -5), position + Vector2(-8, 5), color, 2)

	func _route(points : PackedVector2Array, color : Color = CYAN) -> void:
		draw_polyline(points, color, 2, true)
		var direction : Vector2 = (points[points.size() - 1] - points[points.size() - 2]).normalized()
		var tip : Vector2 = points[points.size() - 1]
		draw_colored_polygon(PackedVector2Array([tip, tip - direction * 12 + direction.orthogonal() * 6, tip - direction * 12 - direction.orthogonal() * 6]), color)

	func _bar(position : Vector2, width : float, progress : float, color : Color = CYAN) -> void:
		draw_rect(Rect2(position, Vector2(width, 10)), Color("2d454b"))
		draw_rect(Rect2(position, Vector2(width * progress, 10)), color)

	func _draw() -> void:
		if _font == null or _key_style == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("172d34"))
		for x in range(24, ceili(size.x), 42):
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.55, 0.72, 0.7, 0.09))
		for y in range(24, ceili(size.y), 42):
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.55, 0.72, 0.7, 0.09))
		_diagram_scale = minf(size.x / 780.0, size.y / 280.0)
		_diagram_origin = (size - Vector2(780, 280) * _diagram_scale) * 0.5
		draw_set_transform(_diagram_origin, 0.0, Vector2.ONE * _diagram_scale)
		match page_index:
			0:
				_draw_camera()
			1:
				_draw_orders()
			2:
				_draw_transports()
			3:
				_draw_supply()
			4:
				_draw_concealment()
			5:
				_draw_veterancy()
			6:
				_draw_victory()
			7:
				_draw_escalation()

	func _draw_escalation() -> void:
		_text(_word("후속 작전 · 가상역사", "FOLLOW-ON OPERATIONS · ALTERNATE HISTORY"),Vector2(35,35),16,AMBER)
		for index in range(3):
			var point := Vector2(150+index*230,140)
			draw_arc(point,48,0,TAU,32,CYAN,2,true)
			_unit(point+Vector2(-12,5))
			if index<2: _route(PackedVector2Array([point+Vector2(60,0),point+Vector2(170,0)]))
			_text([_word("경계 돌파","CHECKPOINT"),_word("지원 차단","CUT SUPPLIES"),_word("개성 확보","KAESONG")][index],point+Vector2(-50,78),15,TEXT)
		_text(_word("지상 병력으로 확보 · 반격 동안 유지", "Capture with ground troops · Hold against counterattacks"),Vector2(140,265),16,AMBER)

	func _draw_camera() -> void:
		_key("W", Vector2(84, 47))
		_key("A", Vector2(26, 87))
		_key("S", Vector2(84, 87))
		_key("D", Vector2(142, 87))
		_text(_word("전장 이동", "Pan camera"), Vector2(60, 160), 18, AMBER)
		draw_rect(Rect2(280, 44, 220, 136), Color("1f4244"))
		draw_rect(Rect2(280, 44, 220, 136), CYAN, false, 2)
		_unit(Vector2(330, 90))
		_unit(Vector2(440, 130))
		_route(PackedVector2Array([Vector2(264, 33), Vector2(513, 190)]), Color("dfc18a"))
		_text(_word("드래그로 여러 부대 선택", "Drag to select several units"), Vector2(285, 221))
		_key("F", Vector2(592, 48))
		_text(_word("선택 부대 보기", "Focus selection"), Vector2(576, 107))
		_key(_word("휠", "Wheel"), Vector2(574, 139), 104)
		_text(_word("확대 / 축소", "Zoom in / out"), Vector2(584, 199))

	func _draw_orders() -> void:
		for point in [Vector2(300, 65), Vector2(350, 65), Vector2(400, 115)]:
			draw_rect(Rect2(point, Vector2(36, 52)), Color("56636a"))
		_unit(Vector2(126, 152))
		var route = PackedVector2Array([Vector2(150, 152), Vector2(243, 152), Vector2(243, 49), Vector2(482, 49), Vector2(595, 115)])
		_route(route)
		draw_arc(Vector2(595, 115), 17, 0, TAU, 24, CYAN, 2, true)
		_text(_word("건물과 장애물 우회", "Route around obstacles"), Vector2(280, 190), 17, AMBER)
		_key(_word("우클릭", "RMB"), Vector2(78, 220), 104)
		_key("Q", Vector2(320, 220))
		_key("T", Vector2(575, 220))
		_text(_word("이동", "Move"), Vector2(191, 244))
		_text(_word("공격 이동", "Attack-move"), Vector2(383, 244))
		_text(_word("지점 사격", "Fire position"), Vector2(638, 244))

	func _draw_transports() -> void:
		for index in range(4):
			_key("F%d" % (index + 1), Vector2(44 + index * 65, 24))
		_text(_word("… F8 항공", "… F8 Aircraft"), Vector2(319, 48), 15, FADED)
		draw_rect(Rect2(90, 101, 146, 52), Color("42614f"))
		draw_rect(Rect2(236, 115, 50, 38), Color("607b62"))
		for x in [116, 213, 258]:
			draw_circle(Vector2(x, 157), 11, Color("080f12"))
		_route(PackedVector2Array([Vector2(318, 126), Vector2(457, 126)]))
		_key("U", Vector2(363, 76))
		for point in [Vector2(518, 108), Vector2(565, 143), Vector2(617, 108)]:
			_unit(point)
		_text(_word("차량에서 하차해 전개", "Unload from the transport"), Vector2(439, 199), 18, AMBER)
		_key("L", Vector2(280, 219))
		_text(_word("포반과 차량을 함께 선택해 재탑승", "Select gun crew + vehicle to load again"), Vector2(346, 244))

	func _draw_supply() -> void:
		draw_arc(Vector2(196, 127), 100, 0, TAU, 48, Color("679f86"), 2, true)
		draw_rect(Rect2(139, 105, 115, 43), Color("52765e"))
		_text("FOB", Vector2(174, 133), 22)
		_unit(Vector2(291, 127))
		_route(PackedVector2Array([Vector2(334, 127), Vector2(412, 127)]), Color("9bd4a6"))
		for index in range(3):
			_text([_word("체력", "Health"), _word("연료", "Fuel"), _word("탄약", "Ammo")][index], Vector2(444, 69 + index * 64))
			_bar(Vector2(444, 81 + index * 64), 225, 0.88, [CYAN, AMBER, Color("9bd4a6")][index])
		_text(_word("정지한 아군 자동 회복", "Automatically service stationary allies"), Vector2(69, 252), 17, AMBER)

	func _draw_concealment() -> void:
		for point in [Vector2(130, 99), Vector2(174, 70), Vector2(218, 110), Vector2(163, 135)]:
			draw_circle(point, 43, Color("284f3d"))
		_unit(Vector2(175, 112))
		for point in [Vector2(467, 66), Vector2(528, 86), Vector2(588, 62)]:
			draw_rect(Rect2(point, Vector2(45, 64)), Color("56636a"))
		_unit(Vector2(555, 146))
		var pulse : float = 0.5 + 0.5 * sin(_clock * TAU * 1.2)
		var indicator := Color("a5dcb0")
		indicator.a = 0.45 + pulse * 0.55
		draw_rect(Rect2(78, 182, 234, 37), Color("18382f"))
		draw_rect(Rect2(78, 182, 234, 37), indicator, false, 2)
		_text(_word("은신 중 · 숲", "Concealed · Forest"), Vector2(96, 207), 18, indicator)
		draw_rect(Rect2(455, 182, 234, 37), Color("18382f"))
		draw_rect(Rect2(455, 182, 234, 37), indicator, false, 2)
		_text(_word("은신 중 · 시가지", "Concealed · Urban"), Vector2(473, 207), 18, indicator)
		_text(_word("적에게 탐지되면 표시 해제", "The indicator clears when the enemy spots the unit"), Vector2(184, 259), 16, AMBER)

	func _draw_veterancy() -> void:
		var names : Array = ["Rookie", "Trained", "Hardened", "Veteran", "Elite"] if locale == "en" else ["신병", "훈련병", "숙련병", "베테랑", "정예"]
		for index in range(5):
			var x : float = 34 + index * 150
			draw_rect(Rect2(x, 39, 120, 94), Color("1b353c"))
			_text(["·", "›", "»", "»›", "»»"][index], Vector2(x + 41, 79), 27, AMBER)
			_text(names[index], Vector2(x + 18, 116), 16)
		_text(_word("베테랑 · XP 40 / 80", "Veteran · XP 40 / 80"), Vector2(199, 184), 19, CYAN)
		_bar(Vector2(199, 198), 384, 0.5, AMBER)
		_text(_word("경험과 승급은 다음 전투에도 유지", "Experience and promotions carry into later battles"), Vector2(169, 255), 16, FADED)

	func _draw_victory() -> void:
		var steps : Array = [["01", "호송", "Escort"], ["02", "나무 제거", "Remove tree"], ["03", "철수", "Withdraw"]]
		for index in range(3):
			var x : float = 42 + index * 250
			draw_rect(Rect2(x, 46, 210, 139), Color("1b353c"))
			draw_rect(Rect2(x, 46, 210, 139), AMBER if index == 1 else CYAN, false, 1.5)
			_text(steps[index][0], Vector2(x + 18, 77), 22, AMBER)
			_text(_word(steps[index][1], steps[index][2]), Vector2(x + 18, 123), 23)
			if index < 2:
				draw_line(Vector2(x + 215, 118), Vector2(x + 242, 118), CYAN, 2)
				draw_line(Vector2(x + 235, 111), Vector2(x + 242, 118), CYAN, 2)
				draw_line(Vector2(x + 235, 125), Vector2(x + 242, 118), CYAN, 2)
		_text(_word("공병 생존 + 작업 완료 + 철수 지점 도달", "Engineers alive + work complete + extraction reached"), Vector2(144, 240), 18, AMBER)
