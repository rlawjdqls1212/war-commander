extends Control

signal finished
signal playback_started

const GameFonts = preload("res://scripts/game_fonts.gd")
const GameLocale = preload("res://scripts/game_locale.gd")
const INK = Color("f0eee2")
const GOLD = Color("d6b778")
const BLUE = Color("a7cbd2")
const MUTED = Color("b7c1c3")
const DARK = Color("0e161b")
const CAPTION_PLATE = Color("202d33")
const FILM_GRADE := preload("res://shaders/archive_film_grade.gdshader")
const ArchivePhotos = preload("res://scripts/archive_photos.gd")
const CINEMATIC_ROOT := "res://assets/cinematics/"
const NARRATION_TIMELINE := "res://assets/cinematics/narration/timeline.json"
const OPENING_AMBIENCE := "res://assets/distribution/briefing_opening_ambience.ogg"
const OPENING_FILM := CINEMATIC_ROOT + "briefing_intro.ogv"
const HISTORY_SOURCE := "https://www.army.mil/article/63742/jsa_battalion_honors_fallen_officers_on_35th_anniversary"
const CHAPTER_TITLES : Array = [
	["1953–1976 · 돌아오지 않는 다리", "1953–1976 · The Bridge of No Return"],
	["8월 18일 · 중단된 가지치기", "18 August · The work party"],
	["8월 19일 · 청와대 회담", "19 August · The meeting in Seoul"],
	["8월 19일 · 백악관의 결정", "19 August · The White House decision"],
	["8월 21일 · 폴 버니언 작전", "21 August · Operation Paul Bunyan"],
	["캠페인 · 8월 21일 저녁의 분기", "Campaign · An alternate evening"],
]
var locale : String = GameLocale.DEFAULT_LANGUAGE:
	set(value):
		locale = GameLocale.normalize(value)
		if is_node_ready():
			_start_narration()
			_refresh()
var video_player : VideoStreamPlayer
var _done : bool = false
var _elapsed : float = 0.0
var _duration : float = 30.0
var _cue_index : int = -1
var _caption_index : int = -1
var _timed_captions : Array = []
var _header_rule : ColorRect
var _caption_date : Label
var _chapter_number : Label
var _photo_credit : Label
var _photo_block : VBoxContainer
var _timer : Label
var _time_displayed := -1
var _details_title : Label
var _details_scroll : ScrollContainer
var _reader_shade : ColorRect
var _top : HBoxContainer
var _chapter : Label
var _status : Label
var _skip : Button
var _pause : Button
var _replay : Button
var _details_button : Button
var _caption_panel : PanelContainer
var _caption_title : Label
var _caption : Label
var _progress : ProgressBar
var _controls : HBoxContainer
var _details : PanelContainer
var _details_text : Label
var _details_was_paused : bool = false
var _poster : TextureRect
var _fallback : bool = false
var _archive : ArchivePhotos
var _photo_at : float = 0.0
var _photo_caption : Label
var _source_links : RichTextLabel
var _narrator : AudioStreamPlayer
var _opening_ambience : AudioStreamPlayer
var _voice_button : Button
var _sync_at : float = 0.0
static var _narration_enabled := true
static var _narration_edits : Dictionary = {}


func _ready() -> void:
	set_meta("locale_manual",true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var presentation_theme := Theme.new()
	presentation_theme.default_font = GameFonts.regular()
	theme = presentation_theme
	var background := ColorRect.new()
	background.color = DARK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var film_grade := ShaderMaterial.new()
	film_grade.shader = FILM_GRADE
	_poster = TextureRect.new()
	_poster.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_poster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poster.material = film_grade
	_poster.texture = load(CINEMATIC_ROOT + "menu_battle_poster.png")
	add_child(_poster)
	video_player = VideoStreamPlayer.new()
	video_player.name = "BriefingVideo"
	video_player.expand = true
	video_player.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	video_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video_player.material = film_grade
	video_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	video_player.finished.connect(_finish)
	add_child(video_player)
	_narrator = AudioStreamPlayer.new()
	_narrator.bus = "Narration" if AudioServer.get_bus_index("Narration") >= 0 else "Master"
	add_child(_narrator)
	_opening_ambience = AudioStreamPlayer.new()
	_opening_ambience.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "Master"
	_opening_ambience.volume_db = -1.0
	if ResourceLoader.exists(OPENING_AMBIENCE):
		_opening_ambience.stream = load(OPENING_AMBIENCE) as AudioStream
	add_child(_opening_ambience)
	_header_rule = ColorRect.new()
	_header_rule.color = Color("4b5c63")
	_header_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_header_rule)
	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation",18)
	add_child(_top)
	_chapter = _label(20,INK)
	_chapter.add_theme_font_override("font",GameFonts.bold())
	_chapter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapter.clip_text = true
	_chapter.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_top.add_child(_chapter)
	_status = _label(14,MUTED)
	_top.add_child(_status)
	_skip = _button("",skip,_top)
	_caption_panel = PanelContainer.new()
	add_child(_caption_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",16)
	_caption_panel.add_child(column)
	var folio := HBoxContainer.new()
	folio.add_theme_constant_override("separation",8)
	column.add_child(folio)
	_caption_date = _label(15,BLUE)
	_caption_date.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caption_date.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	folio.add_child(_caption_date)
	_chapter_number = _label(15,GOLD)
	folio.add_child(_chapter_number)
	var divider := ColorRect.new()
	divider.color = Color("556870")
	divider.custom_minimum_size.y = 1
	column.add_child(divider)
	var top_space := Control.new()
	top_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_space.size_flags_stretch_ratio = 0.75
	column.add_child(top_space)
	_caption_title = _label(38,INK)
	_caption_title.add_theme_font_override("font",GameFonts.bold())
	_caption_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_caption_title)
	_caption = _label(22,INK)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_constant_override("line_spacing",6)
	column.add_child(_caption)
	var bottom_space := Control.new()
	bottom_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(bottom_space)
	_photo_block = VBoxContainer.new()
	_photo_block.add_theme_constant_override("separation",2)
	add_child(_photo_block)
	_photo_caption = _label(15,INK)
	_photo_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_photo_block.add_child(_photo_caption)
	_photo_credit = _label(13,MUTED)
	_photo_credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_photo_block.add_child(_photo_credit)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("background",_style(Color("38494f")))
	_progress.add_theme_stylebox_override("fill",_style(GOLD))
	add_child(_progress)
	_controls = HBoxContainer.new()
	_controls.add_theme_constant_override("separation",8)
	add_child(_controls)
	_pause = _button("",toggle_pause,_controls)
	_replay = _button("",replay,_controls)
	_details_button = _button("",toggle_details,_controls)
	_voice_button = _button("",_toggle_narration,_controls)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls.add_child(spacer)
	_timer = _label(16,INK)
	_controls.add_child(_timer)
	_reader_shade = ColorRect.new()
	_reader_shade.color = Color(0.035,0.05,0.062,0.85)
	_reader_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reader_shade.hide()
	add_child(_reader_shade)
	_details = PanelContainer.new()
	_details.add_theme_stylebox_override("panel",_style(Color("17232a"),Color("64777f"),28))
	_details.visible = false
	add_child(_details)
	var reader := VBoxContainer.new()
	reader.add_theme_constant_override("separation",16)
	_details.add_child(reader)
	var reader_head := HBoxContainer.new()
	reader.add_child(reader_head)
	_details_title = _label(24,INK)
	_details_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_title.add_theme_font_override("font",GameFonts.bold())
	reader_head.add_child(_details_title)
	var close_reader := _button("×",toggle_details,reader_head)
	close_reader.name = "CloseTranscript"
	close_reader.add_theme_font_size_override("font_size",22)
	_details_scroll = ScrollContainer.new()
	_details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_details_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details_scroll.focus_mode = Control.FOCUS_ALL
	reader.add_child(_details_scroll)
	var article := VBoxContainer.new()
	article.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	article.add_theme_constant_override("separation", 24)
	_details_scroll.add_child(article)
	_details_text = _label(17,INK)
	_details_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_text.add_theme_constant_override("line_spacing",5)
	article.add_child(_details_text)
	_source_links = RichTextLabel.new()
	_source_links.fit_content = true
	_source_links.scroll_active = false
	_source_links.selection_enabled = true
	_source_links.add_theme_font_override("normal_font", GameFonts.regular())
	_source_links.add_theme_font_size_override("normal_font_size", 15)
	_source_links.add_theme_color_override("default_color", MUTED)
	_source_links.meta_clicked.connect(_open_source)
	article.add_child(_source_links)
	close_reader.focus_previous = close_reader.get_path_to(_source_links)
	_source_links.focus_next = _source_links.get_path_to(close_reader)
	close_reader.focus_neighbor_left = close_reader.get_path_to(_details_scroll)
	close_reader.focus_neighbor_right = NodePath(".")
	for control: Control in [_details_scroll, _source_links]:
		control.focus_neighbor_left = NodePath(".")
		control.focus_neighbor_right = control.get_path_to(close_reader)
	_caption_panel.minimum_size_changed.connect(_layout,CONNECT_DEFERRED)
	resized.connect(_layout)
	_load_video()
	_refresh()
	_layout()
	_skip.grab_focus()


func _label(font_size : int, color : Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	return label


func _button(value : String, callback : Callable, parent : Node) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(42,42)
	button.add_theme_font_size_override("font_size",15)
	button.add_theme_color_override("font_color",INK)
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_stylebox_override("normal",_style(Color("202d34"),Color("465a64"),11,5))
	button.add_theme_stylebox_override("pressed",_style(Color("36484e"),GOLD,11,5))
	button.add_theme_stylebox_override("hover",_style(Color("30444b"),BLUE,11,5))
	button.add_theme_stylebox_override("focus",_style(Color.TRANSPARENT,GOLD,11,5))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _style(color : Color, border := Color.TRANSPARENT, padding := 0, vertical_padding := -1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0 else 0)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding if vertical_padding < 0 else vertical_padding
	style.content_margin_bottom = style.content_margin_top
	return style


func _load_video() -> void:
	_elapsed = 0.0
	_time_displayed = -1
	_cue_index = -1
	_caption_index = -1
	if _narration_edits.is_empty() and FileAccess.file_exists(NARRATION_TIMELINE):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(NARRATION_TIMELINE))
		if parsed is Dictionary:
			_narration_edits = parsed
	var edit : Dictionary = _narration_edits.get("briefing_intro", {})
	_timed_captions = edit.get("captions", [])
	_duration = float(edit.get("duration", 0))
	_progress.value = 0
	_update_timer()
	_archive = ArchivePhotos.new("briefing_intro")
	_fallback = not ResourceLoader.exists(OPENING_FILM)
	video_player.stop()
	_opening_ambience.stop()
	_opening_ambience.stream_paused = false
	video_player.paused = false
	video_player.volume_db = -80.0
	if not _fallback:
		video_player.stream = load(OPENING_FILM) as VideoStream
		_fallback = video_player.stream == null
	_start_playback()
	_refresh_photo()
	set_process(true)


func _start_playback() -> void:
	video_player.visible = not _fallback
	_poster.visible = _fallback
	if not _fallback:
		video_player.play()
		var length := video_player.get_stream_length()
		if length > 0.5:
			_duration = length
	if _opening_ambience.stream != null:
		_opening_ambience.play()
	_start_narration()
	playback_started.emit()


func _start_narration() -> void:
	_narrator.stop()
	_narrator.stream_paused = false
	var path := "res://assets/distribution/narration/briefing_intro_%s.ogg" % locale
	_narrator.stream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	_voice_button.visible = _narrator.stream != null
	_narrator.volume_db = 1.5
	var web_samples := OS.has_feature("web")
	if _narrator.stream == null or not _narration_enabled or _done or (web_samples and video_player.paused):
		return
	_narrator.play(_elapsed)
	if not web_samples:
		_narrator.stream_paused = video_player.paused
	_sync_at = _elapsed + 1.0


func _toggle_narration() -> void:
	_narration_enabled = not _narration_enabled
	_start_narration()
	_refresh()


func _process(delta : float) -> void:
	if _done: return
	if _fallback:
		if not video_player.paused: _elapsed += delta
	else:
		_elapsed = maxf(0.0,video_player.stream_position)
	# Browser sample positions can lag, and seeking during a line cuts the voice.
	if not OS.has_feature("web") and _narrator.playing and not _narrator.stream_paused and _elapsed >= _sync_at:
		_sync_at = _elapsed + 1.0
		if absf(_narrator.get_playback_position() - _elapsed) > 0.3:
			_narrator.seek(_elapsed)
	if _elapsed >= _photo_at:
		_refresh_photo()
	var progress : float = clampf(_elapsed/maxf(0.5,_duration),0.0,1.0)
	_progress.value = progress*100.0
	_update_timer()
	_update_subtitle(_elapsed)
	if _fallback and _elapsed >= _duration: _finish()


func _update_subtitle(seconds : float) -> void:
	var next_caption := -1
	for i in range(_timed_captions.size() - 1, -1, -1):
		if seconds >= float(_timed_captions[i].at):
			next_caption = i
			break
	var section := int(_timed_captions[next_caption].section) if next_caption >= 0 else 0
	if next_caption != _caption_index or section != _cue_index:
		_caption_index = next_caption
		_cue_index = section
		_refresh_caption()


func _update_timer() -> void:
	var second := floori(_elapsed)
	if _time_displayed == second:
		return
	_time_displayed = second
	var total := roundi(_duration)
	_timer.text = "%02d:%02d  /  %02d:%02d" % [floori(second / 60.0), second % 60, floori(total / 60.0), total % 60]


func set_locale(code : String) -> void:
	locale = code


func _refresh() -> void:
	var en : bool = locale == "en"
	_chapter.text = "WAR COMMANDER: " + ("PANMUNJOM 1976  /  CAMPAIGN PROLOGUE" if en else "판문점 1976  /  작전 서문")
	_status.text = "1976"
	_skip.text = "Skip   Esc" if en else "건너뛰기   Esc"
	_pause.text = ("Resume   Space" if en else "계속 재생   Space") if video_player.paused else ("Pause   Space" if en else "일시정지   Space")
	_replay.text = "Replay   R" if en else "다시 재생   R"
	_details_title.text = "Transcript and sources" if en else "작전 서문과 출처"
	_details_button.text = "Transcript   I" if en else "전문 및 출처   I"
	_voice_button.text = ("Mute narration   M" if en else "해설 끄기   M") if _narration_enabled else ("Enable narration   M" if en else "해설 켜기   M")
	var close_button := _details.find_child("CloseTranscript",true,false) as Button
	close_button.tooltip_text = "Close transcript   Esc / I" if en else "전문 닫기   Esc / I"
	close_button.accessibility_name = close_button.tooltip_text
	_refresh_caption()
	_refresh_details()


func _refresh_caption() -> void:
	var language : int = 1 if locale == "en" else 0
	var section := clampi(_cue_index,0,CHAPTER_TITLES.size()-1)
	_chapter_number.text = "%02d  /  %02d" % [section+1,CHAPTER_TITLES.size()]
	var heading := str(CHAPTER_TITLES[section][language]).split(" · ", true, 1)
	_caption_date.text = heading[0]
	_caption_title.text = heading[-1]
	_caption.text = str(_timed_captions[maxi(0, _caption_index)].text[language]) if not _timed_captions.is_empty() else ""
	_refresh_photo()


func _refresh_photo() -> void:
	_photo_at = _archive.next_cut(_elapsed)
	var photo : Dictionary = {} if _fallback else _archive.at_time(_elapsed)
	_photo_block.visible = not photo.is_empty()
	_photo_caption.visible = _photo_block.visible
	if photo.is_empty():
		return
	_photo_caption.text = ArchivePhotos.kind_label(photo, locale) + "   /   " + ArchivePhotos.caption(photo, locale)
	_photo_credit.text = ArchivePhotos.source_line(photo, locale)
	_photo_caption.tooltip_text = _photo_caption.text + "\n" + _photo_credit.text


func _refresh_details() -> void:
	var sections : Array[String] = []
	var language : int = 1 if locale == "en" else 0
	for index in CHAPTER_TITLES.size():
		var lines : Array[String] = []
		for caption in _timed_captions:
			if int(caption.section) == index:
				lines.append(str(caption.text[language]))
		sections.append(str(CHAPTER_TITLES[index][language])+"\n"+" ".join(lines))
	_details_text.text = "\n\n".join(sections)
	_source_links.clear()
	_add_source_link("1953 · Korean Armistice Agreement" if locale == "en" else "1953년 · 한국 정전협정 원문", "https://www.archives.gov/milestone-documents/armistice-agreement-restoration-south-korean-state")
	_add_source_link("U.S. Eighth Army · The incident and Operation Paul Bunyan" if locale == "en" else "미 제8군 · 판문점 사건과 폴 버니언 작전", HISTORY_SOURCE)
	_add_source_link("19 August · Stilwell’s cable on his meeting with Park" if locale == "en" else "8월 19일 · 박정희 대통령 면담에 관한 스틸웰의 전문", "https://history.state.gov/historicaldocuments/frus1969-76ve12/d284")
	_add_source_link("19 August · Washington Special Actions Group decisions" if locale == "en" else "8월 19일 · 미국 특별대책그룹 회의 결정", "https://history.state.gov/historicaldocuments/frus1969-76ve12/d285")
	_add_source_link("6 September · Agreement on the Joint Security Area, annex" if locale == "en" else "9월 6일 · 공동경비구역 경비에 관한 합의문, 부속서", "https://digitallibrary.un.org/record/555528/files/S_12263-EN.pdf#page=9")
	var credits : Array[Dictionary] = _archive.credits()
	for menu_photo in ArchivePhotos.new("menu_battle_loop").credits():
		if not credits.has(menu_photo):
			credits.append(menu_photo)
	_source_links.add_text("\n" + ("Archival sources" if locale == "en" else "기록자료 출처") + "\n")
	for photo in credits:
		_source_links.add_text("\n" + ArchivePhotos.caption(photo, locale) + "\n")
		if photo.has("source_title"):
			_source_links.add_text(str(photo.get("source_title_" + locale, photo.source_title)) + "\n")
		_source_links.add_text(ArchivePhotos.source_line(photo, locale) + "\n")
		var license_text := str(photo.get("license_" + locale, photo.get("license", "")))
		if photo.has("license_url"):
			_add_source_link(license_text, str(photo.license_url))
		else:
			_source_links.add_text(license_text + "\n")
		_add_source_link("View original" if locale == "en" else "원본 보기", str(photo.get("source_url", "")))


func _add_source_link(label : String, url : String) -> void:
	if not url.begins_with("https://"):
		return
	_source_links.push_color(BLUE)
	_source_links.push_meta(url)
	_source_links.add_text(label)
	_source_links.pop()
	_source_links.pop()
	_source_links.add_text("\n")


func _open_source(value : Variant) -> void:
	var url := str(value)
	if url.begins_with("https://"):
		OS.shell_open(url)


func _place(control : Control, x : float, y : float, width : float, height : float) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	control.position = Vector2(roundf(x),roundf(y))
	control.size = Vector2(roundf(width),roundf(height))


func _layout() -> void:
	if _details == null or size.x < 1 or size.y < 1: return
	var margin := clampf(roundf(size.x*0.041),20,70)
	var width := size.x - margin*2
	var header_h := clampf(roundf(size.y*0.105),64,100)
	var controls_y := size.y - clampf(roundf(size.y*0.09),57,84)
	var compact := width < 690
	_place(_top,margin,(header_h-42)/2,width,42)
	_place(_header_rule,margin,header_h,width,1)
	_place(_controls,margin,controls_y,width,42)
	_place(_progress,margin,controls_y-14,width,3)
	_status.visible = width > 630
	var media_padding := clampf(roundf(width*0.026),18,38)
	var gap := 14.0
	var photo_width := width if compact else floorf((width-gap)*0.65)
	var panel_width := width if compact else width-photo_width-gap
	var available := controls_y-26-header_h-20
	var film_h := minf(photo_width/1.6,available*(0.55 if compact else 1.0)-56)
	var film_w := film_h*1.6
	var credit_height := 52.0
	var row_height := film_h+credit_height
	var film_y := header_h + 12 if compact else header_h+(available-row_height)*0.5+12
	var panel_y := film_y+row_height+5 if compact else film_y
	var panel_h := maxf(100.0,controls_y-28-panel_y) if compact else film_h
	var media_x := margin + (photo_width-film_w)*0.5
	_place(_poster,media_x,film_y,film_w,film_h)
	_place(video_player,media_x,film_y,film_w,film_h)
	_place(_photo_block,margin if compact else media_x,film_y+film_h+9,width if compact else film_w,credit_height-5)
	var panel_x := margin if compact else margin+photo_width+gap
	var pad := roundi(media_padding*0.65) if compact else roundi(media_padding)
	if int(_caption_panel.get_meta("page_padding",-1)) != pad:
		_caption_panel.set_meta("page_padding",pad)
		_caption_panel.add_theme_stylebox_override("panel",_style(CAPTION_PLATE,Color("465960"),pad))
	var title_size := 24 if compact else clampi(roundi(panel_width*0.087),29,44)
	_caption_title.add_theme_font_size_override("font_size",title_size)
	_caption.add_theme_font_size_override("font_size",17 if compact else clampi(roundi(panel_width*0.052),18,25))
	_place(_caption_panel,panel_x,panel_y,panel_width,panel_h)
	var reader_width := minf(850,width)
	var reader_height := minf(size.y-2*margin,800)
	_place(_details,(size.x-reader_width)/2,(size.y-reader_height)/2,reader_width,reader_height)


func toggle_pause() -> void:
	if _details.visible: return
	video_player.paused = not video_player.paused
	_sync_audio_pause()
	_refresh()


func replay() -> void:
	_details.visible = false
	_reader_shade.hide()
	_load_video()
	_refresh()


func toggle_details() -> void:
	_details.visible = not _details.visible
	_reader_shade.visible = _details.visible
	if _details.visible:
		_details_scroll.scroll_vertical = 0
		_details_scroll.grab_focus()
		_details_was_paused = video_player.paused
		video_player.paused = true
	else:
		video_player.paused = _details_was_paused
		_details_button.grab_focus()
	_sync_audio_pause()
	_refresh()


func _sync_audio_pause() -> void:
	if not OS.has_feature("web"):
		_narrator.stream_paused = video_player.paused
		_opening_ambience.stream_paused = video_player.paused
		return
	# The browser sample pause offset can drift. Resume both tracks at the film position.
	if video_player.paused:
		_narrator.stop()
		_opening_ambience.stop()
	else:
		if _opening_ambience.stream != null:
			_opening_ambience.play(_elapsed)
		_start_narration()


func skip() -> void:
	_finish()


func _input(event : InputEvent) -> void:
	if _done or not event is InputEventKey or not event.pressed or event.echo: return
	if _details.visible and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN,KEY_HOME,KEY_END,KEY_UP,KEY_DOWN]:
		var page := roundi(_details_scroll.size.y * 0.86)
		match event.keycode:
			KEY_PAGEUP: _details_scroll.scroll_vertical -= page
			KEY_PAGEDOWN: _details_scroll.scroll_vertical += page
			KEY_UP: _details_scroll.scroll_vertical -= 32
			KEY_DOWN: _details_scroll.scroll_vertical += 32
			KEY_HOME: _details_scroll.scroll_vertical = 0
			KEY_END: _details_scroll.scroll_vertical = roundi(_details_scroll.get_v_scroll_bar().max_value)
		get_viewport().set_input_as_handled()
		return
	if event.keycode not in [KEY_ESCAPE,KEY_SPACE,KEY_R,KEY_I,KEY_M]: return
	get_viewport().set_input_as_handled()
	match event.keycode:
		KEY_ESCAPE:
			if _details.visible:
				toggle_details()
			else:
				skip()
		KEY_SPACE: toggle_pause()
		KEY_R: replay()
		KEY_I: toggle_details()
		KEY_M:
			if _voice_button.visible: _toggle_narration()


func _finish() -> void:
	if _done: return
	_done = true
	set_process(false)
	_stop_playback()
	finished.emit()


func stop_for_exit() -> void:
	var narration : WeakRef
	if is_instance_valid(_narrator) and _narrator.has_stream_playback():
		narration = weakref(_narrator.get_stream_playback())
	_done = true
	set_process(false)
	_stop_playback()
	var deadline := Time.get_ticks_msec() + 200
	while narration != null and narration.get_ref() != null and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame


func _stop_playback() -> void:
	if is_instance_valid(video_player): video_player.stop()
	if is_instance_valid(_narrator): _narrator.stop()
	if is_instance_valid(_opening_ambience): _opening_ambience.stop()


