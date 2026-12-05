extends Node

const SCORE_ROOT := "res://assets/audio/score/"
const TITLE := "Main menu"
const OPERATIONS := "Operations"
const DEPLOYMENT := "Deployment"
const COMBAT := "Combat"
const SCENE_FADE_SECONDS := 1.15
const TRACK_CROSSFADE_SECONDS := 3.4
const BRIEFING_DB := -17.0
const OPERATIONS_DB := -1.0

var _tracks := {TITLE: [], OPERATIONS: [], DEPLOYMENT: [], COMBAT: []}
var _combat_queue : Array[String] = []
var _last_combat_path := ""
var _resume_positions := {}
var _section := ""
var _path := ""
var _level_db := 0.0
var _players : Array[AudioStreamPlayer] = []
var _active : AudioStreamPlayer
var _native_tracks := {}
var _fade : Tween
var _web : JavaScriptObject
var _web_failure_callback : JavaScriptObject
var _position_check := 0.0


func _ready() -> void:
	var credits : Variant = JSON.parse_string(FileAccess.get_file_as_string(SCORE_ROOT + "credits.json"))
	if credits is Dictionary:
		for track in credits.get("tracks", []):
			var section := str(track.get("use", ""))
			var path := SCORE_ROOT + str(track.get("file", ""))
			if _tracks.has(section) and ResourceLoader.exists(path) and not _tracks[section].has(path):
				_tracks[section].append(path)
	for section in _tracks:
		if _tracks[section].is_empty():
			push_warning("Campaign score has no tracks for %s." % section)
	for _i in range(2):
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		player.volume_linear = 0.0
		player.finished.connect(_on_track_finished.bind(player))
		add_child(player)
		_players.append(player)
	if OS.has_feature("web"):
		_web = JavaScriptBridge.get_interface("panmunjomScore")
		if _web != null:
			_web_failure_callback = JavaScriptBridge.create_callback(_on_web_failure)
			_web.onFailure(_web_failure_callback)
			sync_web_volume()
	else:
		# Only compressed resources are held. Playback decodes the two active voices.
		for paths in _tracks.values():
			for path in paths:
				_native_tracks[path] = load(path)
	set_process(false)


func play_title() -> void:
	_play_section(TITLE, 0.0)


func play_operations(briefing : bool = false) -> void:
	_play_section(OPERATIONS, BRIEFING_DB if briefing else OPERATIONS_DB)


func play_deployment() -> void:
	_play_section(DEPLOYMENT, OPERATIONS_DB)


func play_combat() -> void:
	_play_section(COMBAT, OPERATIONS_DB)


func _play_section(section : String, level_db : float) -> void:
	if _tracks[section].is_empty():
		return
	if _section == section:
		if _level_db != level_db:
			_level_db = level_db
			if _web != null:
				_web.setLevel(db_to_linear(level_db), SCENE_FADE_SECONDS)
			else:
				_fade_native(SCENE_FADE_SECONDS)
		return
	if not _path.is_empty() and _section != COMBAT:
		if _web != null:
			_resume_positions[_path] = _web.position()
		elif is_instance_valid(_active):
			_resume_positions[_path] = _active.get_playback_position()
	_section = section
	_level_db = level_db
	if section == COMBAT:
		_advance_combat(SCENE_FADE_SECONDS)
	else:
		var path : String = _tracks[section][0]
		_play_track(path, true, float(_resume_positions.get(path, 0.0)), SCENE_FADE_SECONDS)
	set_process(section == COMBAT and _tracks[COMBAT].size() > 1)


func _fill_combat_queue() -> void:
	if _combat_queue.is_empty():
		var tracks : Array = _tracks[COMBAT]
		_combat_queue.assign(tracks)
		_combat_queue.shuffle()
		if _last_combat_path.is_empty():
			_combat_queue.erase(tracks[0])
			_combat_queue.append(tracks[0])
		elif _combat_queue.size() > 1 and _combat_queue.back() == _last_combat_path:
			_combat_queue.push_front(_combat_queue.pop_back())


func _advance_combat(fade_seconds : float) -> void:
	_fill_combat_queue()
	_last_combat_path = _combat_queue.pop_back()
	_play_track(_last_combat_path, _tracks[COMBAT].size() == 1, 0.0, fade_seconds)
	if _web != null and _tracks[COMBAT].size() > 1:
		_fill_combat_queue()
		_web.prefetch(_combat_queue.back().get_file())


func _play_track(path : String, looping : bool, position : float, fade_seconds : float) -> void:
	_path = path
	_position_check = 0.0
	if _web != null:
		_web.play(path.get_file(), looping, position, db_to_linear(_level_db), fade_seconds)
	else:
		_play_native(path, looping, position, fade_seconds)


func _process(delta : float) -> void:
	_position_check += delta
	if _position_check < 0.2:
		return
	_position_check = 0.0
	var remaining := -1.0
	if _web != null:
		remaining = float(_web.remaining())
	elif is_instance_valid(_active) and _active.playing:
		remaining = _active.stream.get_length() - _active.get_playback_position()
		# The fallback Web sample position counter starts one second late.
		if OS.has_feature("web"):
			remaining -= 1.0
	if remaining >= 0.0 and remaining <= TRACK_CROSSFADE_SECONDS:
		_advance_combat(TRACK_CROSSFADE_SECONDS)


func _play_native(path : String, looping : bool, position : float, fade_seconds : float) -> void:
	var stream : AudioStreamOggVorbis = _native_tracks.get(path)
	if stream == null:
		stream = load(path) as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = looping
	_active = _players[1] if _active == _players[0] else _players[0]
	_active.stream = stream
	_active.volume_linear = 0.0
	_active.play(fposmod(maxf(0.0, position), stream.get_length()))
	_fade_native(fade_seconds)


func _fade_native(seconds : float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel(true)
	for player in _players:
		if player.has_stream_playback():
			var gain := db_to_linear(_level_db) if player == _active else 0.0
			var fade := _fade.tween_property(player, "volume_linear", gain, seconds)
			fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if player == _active else Tween.EASE_IN)
	_fade.chain().tween_callback(_release_outgoing)


func _release_outgoing() -> void:
	for player in _players:
		if player != _active:
			player.stop()
			player.stream = null


func _on_track_finished(player : AudioStreamPlayer) -> void:
	if _web == null and _section == COMBAT and player == _active:
		_advance_combat(SCENE_FADE_SECONDS)


func sync_web_volume() -> void:
	if _web == null:
		return
	var gain := 1.0
	for bus in ["Master", "Music"]:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			gain *= 0.0 if AudioServer.is_bus_mute(index) else AudioServer.get_bus_volume_linear(index)
	_web.setOutput(gain)


func _on_web_failure(_args : Array) -> void:
	if _web == null:
		return
	var position := float(_web.position())
	_web.stop()
	_web = null
	if not _path.is_empty():
		_play_native(_path, _section != COMBAT or _tracks[COMBAT].size() == 1, position, SCENE_FADE_SECONDS)


func stop_for_exit() -> void:
	set_process(false)
	_section = ""
	if _web != null:
		_web.stop()
	if _fade:
		_fade.kill()
	var pending : Array[WeakRef] = []
	for player in _players:
		if player.has_stream_playback():
			pending.append(weakref(player.get_stream_playback()))
		player.stop()
	# The mixer releases stopped Vorbis decoders on its next audio callback.
	var deadline := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < deadline and pending.any(func(ref : WeakRef): return ref.get_ref() != null):
		await get_tree().process_frame
