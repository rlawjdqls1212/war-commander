extends RefCounted

const GameLocale = preload("res://scripts/game_locale.gd")
const PATH = "user://settings.cfg"
const WEB_MIX_HEADROOM_DB := -3.0
const NARRATION_GAIN := 0.72
var quality : String = "low" if OS.has_feature("web") else "high"
var master : float = 0.7
var effects : float = 0.85
var ambience : float = 0.35
var music : float = 0.65
var fps_limit : int = 60
var show_fps : bool = true
var fullscreen : bool = false
var language : String = GameLocale.DEFAULT_LANGUAGE
var impact_shake : bool = true


func load_settings() -> void:
	var config = ConfigFile.new()
	var result := config.load(PATH)
	quality = _read_video_quality(config, OS.has_feature("web"))
	if result == OK:
		language = GameLocale.normalize(str(config.get_value("interface", "language", GameLocale.DEFAULT_LANGUAGE)))
		impact_shake = bool(config.get_value("video", "impact_shake", true))
		fps_limit = clampi(int(config.get_value("video", "fps_limit", 60)), 30, 144)
		show_fps = bool(config.get_value("video", "show_fps", true))
		fullscreen = bool(config.get_value("video", "fullscreen", false))
		master = clampf(float(config.get_value("audio", "master", master)), 0, 1)
		effects = clampf(float(config.get_value("audio", "effects", effects)), 0, 1)
		ambience = clampf(float(config.get_value("audio", "ambience", ambience)), 0, 1)
		music = clampf(float(config.get_value("audio", "music", music)), 0, 1)
	if OS.has_feature("web"):
		var browser_language : Variant = JavaScriptBridge.eval("window.panmunjomGetLanguagePreference?.()")
		if browser_language == "ko" or browser_language == "en":
			language = str(browser_language)
	GameLocale.set_locale(language)
	_sync_web_language(false)
	apply_audio()
	Engine.max_fps = fps_limit
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


static func _read_video_quality(config : ConfigFile, web : bool) -> String:
	var fallback := "low" if web else "high"
	var key := "quality_web" if web else "quality_hq"
	var stored := str(config.get_value("video", key, fallback))
	return stored if stored in ["low", "balanced", "high"] else fallback


func apply_audio() -> void:
	for bus_name in ["SFX", "Narration", "Ambience", "UI", "Music"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var index : int = AudioServer.bus_count
			# Growing the bus list keeps the browser's sample bus indices aligned.
			AudioServer.bus_count = index + 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")
	var web_samples := OS.has_feature("web")
	for setting in [["Master", master], ["SFX", effects], ["Narration", NARRATION_GAIN], ["Ambience", ambience], ["UI", effects * 0.55], ["Music", music]]:
		var index : int = AudioServer.get_bus_index(setting[0])
		var bus_gain := linear_to_db(maxf(0.0001, float(setting[1])))
		if web_samples and index == 0:
			bus_gain += WEB_MIX_HEADROOM_DB
		AudioServer.set_bus_volume_db(index, bus_gain)
		AudioServer.set_bus_mute(index, float(setting[1]) <= 0.001)
	# Web Audio samples are mixed by the browser and do not use Godot bus effects.
	if web_samples:
		return

	for bus_name in ["SFX", "Ambience", "Music"]:
		var duck = AudioEffectCompressor.new()
		duck.threshold = -35.0
		duck.ratio = 4.0 if bus_name == "SFX" else 3.0
		duck.attack_us = 10000.0
		duck.release_ms = 280.0
		duck.sidechain = "Narration"
		_add_audio_effect(bus_name, "Briefing narration duck", duck)
	var speech = AudioEffectCompressor.new()
	speech.threshold = -19.0
	speech.ratio = 2.0
	speech.attack_us = 3000.0
	speech.release_ms = 130.0
	_add_audio_effect("Narration", "Speech level control", speech)
	var compressor = AudioEffectCompressor.new()
	compressor.threshold = -10.0
	compressor.ratio = 2.4
	compressor.attack_us = 2000.0
	compressor.release_ms = 160.0
	_add_audio_effect("Master", "Combat headroom", compressor)
	var limiter = AudioEffectLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.threshold_db = -1.0
	_add_audio_effect("Master", "Final peak ceiling", limiter)


func _add_audio_effect(bus_name : String, label : String, effect : AudioEffect) -> void:
	var index : int = AudioServer.get_bus_index(bus_name)
	for slot in range(AudioServer.get_bus_effect_count(index)):
		if AudioServer.get_bus_effect(index, slot).resource_name == label:
			return
	effect.resource_name = label
	AudioServer.add_bus_effect(index, effect)


func save_settings() -> void:
	var config = ConfigFile.new()
	config.set_value("interface", "language", language)
	config.set_value("video", "impact_shake", impact_shake)
	if OS.has_feature("web"):
		config.set_value("video", "quality_web", quality)
	else:
		config.set_value("video", "quality", quality)
		config.set_value("video", "quality_hq", quality)
	config.set_value("video", "fps_limit", fps_limit)
	config.set_value("video", "show_fps", show_fps)
	config.set_value("video", "fullscreen", fullscreen)
	config.set_value("audio", "master", master)
	config.set_value("audio", "effects", effects)
	config.set_value("audio", "ambience", ambience)
	config.set_value("audio", "music", music)
	config.save(PATH)
	_sync_web_language(true)
	apply_audio()
	Engine.max_fps = fps_limit
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func _sync_web_language(remember : bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.panmunjomSetGameLanguage?.(%s, %s)" % [JSON.stringify(language), "true" if remember else "false"])
