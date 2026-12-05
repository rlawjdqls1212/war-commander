extends CanvasLayer

const GameLocale = preload("res://scripts/game_locale.gd")
const GameFonts = preload("res://scripts/game_fonts.gd")
const FILM_GRADE := preload("res://shaders/archive_film_grade.gdshader")
const INK := Color("f0eee2")
const GOLD := Color("dfc188")

var stage_label : Label
var progress : ProgressBar
var location : String = "전투 구역"
var terrain_profile : String = "jsa"
var _screen : Control
var _content : VBoxContainer
var _title : Label
var _percentage : Label


func _ready() -> void:
	layer = 100
	_screen = Control.new()
	_screen.set_meta("locale_manual",true)
	var interface_theme := Theme.new()
	interface_theme.default_font = GameFonts.regular()
	_screen.theme = interface_theme
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_screen)
	var background := TextureRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.texture = _terrain_still()
	var film_grade := ShaderMaterial.new()
	film_grade.shader = FILM_GRADE
	film_grade.set_shader_parameter("grade_strength", 0.93)
	background.material = film_grade
	_screen.add_child(background)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0,0.40,0.68,1.0])
	fade.colors = PackedColorArray([Color(0.04,0.065,0.09,0.06),Color(0.04,0.065,0.09,0.08),Color(0.04,0.065,0.09,0.56),Color(0.033,0.052,0.071,0.99)])
	var gradient := GradientTexture2D.new()
	gradient.gradient = fade
	gradient.width = 4
	gradient.height = 256
	gradient.fill_to = Vector2(0,1)
	var scrim := TextureRect.new()
	scrim.texture = gradient
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(scrim)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation",12)
	_screen.add_child(_content)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation",12)
	_content.add_child(heading)
	var dash := ColorRect.new()
	dash.color = GOLD
	dash.custom_minimum_size = Vector2(36,2)
	dash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(dash)
	var field_label := _label(17,GOLD)
	field_label.text = "Battle preparation" if GameLocale.get_locale() == "en" else "전투 준비"
	heading.add_child(field_label)
	_title = _label(50,INK)
	_title.add_theme_font_override("font",GameFonts.bold())
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.text = GameLocale.text(location)
	_content.add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	_content.add_child(row)
	stage_label = _label(17,INK)
	stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(stage_label)
	_percentage = _label(18,GOLD)
	row.add_child(_percentage)
	progress = ProgressBar.new()
	progress.custom_minimum_size.y = 4
	progress.show_percentage = false
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color("4c6069")
	progress.add_theme_stylebox_override("background",track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	progress.add_theme_stylebox_override("fill",fill)
	_content.add_child(progress)
	_content.minimum_size_changed.connect(_layout,CONNECT_DEFERRED)
	_screen.resized.connect(_layout)
	set_stage("작전 자료를 불러오는 중",5.0)


func _terrain_still() -> Texture2D:
	var profile := terrain_profile if terrain_profile in ["jsa", "kaesong_outskirts", "kaesong_city"] else "jsa"
	return load("res://assets/environment/%s_aerial.jpg" % profile)


func _label(font_size : int,color : Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	return label


func _layout() -> void:
	var margin := roundf(clampf(_screen.size.x*0.055,24,96))
	_title.add_theme_font_size_override("font_size",clampi(roundi(_screen.size.x*0.043),34,68))
	_content.size = Vector2(_screen.size.x-margin*2,0)
	var height := _content.get_combined_minimum_size().y
	_content.position = Vector2(margin,_screen.size.y-maxf(26,margin*0.82)-height)
	_content.size.y = height


func set_stage(message : String, percentage : float) -> void:
	stage_label.text = GameLocale.text(message)
	progress.value = percentage
	_percentage.text = "%d%%" % roundi(progress.value)
	_layout()
