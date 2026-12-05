extends Node


const MAX_VOICES : int = 24
const MAX_SHOTS_PER_FRAME : int = 8
const GROUND_ENGINE_SLOTS : int = 6
const AIR_ENGINE_SLOTS : int = 2
const ENGINE_SLOTS : int = GROUND_ENGINE_SLOTS + AIR_ENGINE_SLOTS
const MAX_AMBIENT_LAYERS : int = 3
const MAX_BLAST_LAYERS : int = 4
const MAX_PENDING_BLAST_LAYERS : int = 8
var sim
var battlefield : Control
var bank : Dictionary = {}
var samples : Dictionary = {}
var fallback : Dictionary = {}
var _looped_samples : Dictionary[AudioStreamWAV, AudioStreamWAV] = {}
var voices : Array[AudioStreamPlayer3D] = []
var engine_voices : Array[AudioStreamPlayer3D] = []
var engine_tails : Array[AudioStreamPlayer3D] = []
var ambient_voices : Array[AudioStreamPlayer3D] = []
var ui_player : AudioStreamPlayer
var ambience_player : AudioStreamPlayer
var _sortie_player : AudioStreamPlayer
var last_event : int = 0
var engine_timer : float = 0.0
var voice_cursor : int = 0
var _rng = RandomNumberGenerator.new()
var _headless : bool = false
var _last_shot_time : Dictionary = {}
var _recent_blasts : Array[Dictionary] = []
var _pending_blast_layers : Array[Dictionary] = []
var _audio_clock : float = 0.0
var _engine_states : Array[Dictionary] = []
var _sortie_announced : Dictionary = {}
var _sortie_queue : Array[Dictionary] = []
var _sortie_state : Dictionary = {}
var _ambient_timer : float = 0.0
var _ambient_targets : Array[Dictionary] = []
var _battle_paused : bool = false


func _ready() -> void:
	_rng.seed = 198706
	_headless = DisplayServer.get_name() == "headless"
	ui_player = AudioStreamPlayer.new()
	ui_player.bus = "UI"
	ui_player.volume_db = -14
	add_child(ui_player)
	ambience_player = AudioStreamPlayer.new()
	ambience_player.bus = "Ambience"
	ambience_player.volume_db = -18
	add_child(ambience_player)
	_sortie_player = AudioStreamPlayer.new()
	_sortie_player.bus = "SFX"
	_sortie_player.volume_db = -60
	add_child(_sortie_player)
	reload_bank()


func _exit_tree() -> void:

	unbind_battle()


func reload_bank(force : bool = false) -> void:
	if not force and not samples.is_empty():
		return
	var parsed : Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/distribution/field_audio/bank.json"))
	bank = parsed if parsed is Dictionary else {}
	samples.clear()
	_looped_samples.clear()
	for category in bank.keys():
		if str(category).begins_with("radio_"):
			bank.erase(category)
			continue
		if not bank[category] is Array:
			continue
		var loaded : Array[AudioStream] = []
		for entry in bank[category]:
			var sample_path : String = str(entry.get("path", "")) if entry is Dictionary else str(entry)
			if not sample_path.begins_with("res://"):
				sample_path = "res://" + sample_path
			if ResourceLoader.exists(sample_path):
				var sample : AudioStream = load(sample_path)
				if sample != null:
					loaded.append(sample)
		if not loaded.is_empty():
			samples[category] = loaded
	for base in ["cannon", "rifle"]:
		for suffix in ["", "_far"]:
			for calibre in (["105", "120", "85"] if base == "cannon" else ["556", "762", "127"]):
				var variants : Array[AudioStream] = []
				for sample in samples.get(base + suffix, []):
					if sample.resource_path.contains("_" + str(calibre)):
						variants.append(sample)
				if not variants.is_empty():
					samples[base + "_" + str(calibre) + suffix] = variants


func bind_battle(new_sim, new_map : Control) -> void:
	unbind_battle()
	sim = new_sim
	battlefield = new_map
	last_event = int(sim.get("event_seq")) if sim.get("event_seq") != null else 0
	if _headless:
		return
	var audio_root : Node3D = battlefield.get_audio_root() if battlefield.has_method("get_audio_root") else null
	if audio_root == null:
		return
	_prepare_impact_buses()
	for index in range(MAX_VOICES):
		var player = AudioStreamPlayer3D.new()
		player.bus = "SFX"
		player.unit_size = 22
		player.max_distance = 260
		player.max_db = -4
		player.attenuation_filter_db = -12
		audio_root.add_child(player)
		voices.append(player)
	for index in range(ENGINE_SLOTS):
		var engine = AudioStreamPlayer3D.new()
		engine.bus = "SFX"
		engine.unit_size = 28
		engine.max_distance = 190
		engine.volume_db = -60
		engine.max_db = -8
		engine.attenuation_filter_db = -14
		audio_root.add_child(engine)
		engine_voices.append(engine)
		var tail = AudioStreamPlayer3D.new()
		tail.bus = "SFX"
		tail.unit_size = 28
		tail.max_distance = 190
		tail.max_db = -8
		tail.attenuation_filter_db = -14
		tail.volume_db = -60
		audio_root.add_child(tail)
		engine_tails.append(tail)
		_engine_states.append({"unit_id" : -1, "category" : "", "gain" : 0.0, "target_gain" : 0.0, "pitch" : 1.0, "rpm" : 0.0, "speed_ratio" : 0.0, "changed_at" : -1.0, "tail_gain" : 0.0, "unit" : {}, "tail_unit" : {}})
	for category in ["ambience_leaves", "ambience_water"]:
		var layer = AudioStreamPlayer3D.new()
		layer.bus = "Ambience"
		layer.unit_size = 20 if category == "ambience_water" else 15
		layer.max_distance = 90
		layer.max_db = -14
		layer.attenuation_filter_db = -18
		layer.volume_db = -60
		layer.stream = _looped(_sample(category))
		audio_root.add_child(layer)
		ambient_voices.append(layer)
		_ambient_targets.append({"gain" : 0.0, "position" : Vector2.ZERO, "found" : false})
		layer.play()
	var ambient = _sample("ambience_wind")
	if ambient != null:
		ambience_player.stream = _looped(ambient)
		ambience_player.play()
	_update_ambience()
	_update_engines()
	_set_battle_paused(bool(sim.paused) or bool(sim.deployment_phase))


func unbind_battle() -> void:
	for player in voices + engine_voices + engine_tails + ambient_voices:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
			player.queue_free()
	voices.clear()
	engine_voices.clear()
	engine_tails.clear()
	ambient_voices.clear()
	_engine_states.clear()
	_sortie_announced.clear()
	_sortie_queue.clear()
	_sortie_state.clear()
	if is_instance_valid(_sortie_player):
		_sortie_player.stop()
		_sortie_player.stream = null
		_sortie_player.stream_paused = false
	_ambient_targets.clear()
	if is_instance_valid(ambience_player):
		ambience_player.stop()
		ambience_player.stream = null
		ambience_player.stream_paused = false
	sim = null
	battlefield = null
	_last_shot_time.clear()
	_recent_blasts.clear()
	_pending_blast_layers.clear()
	_audio_clock = 0.0
	voice_cursor = 0
	engine_timer = 0.0
	_ambient_timer = 0.0
	_battle_paused = false


func _process(delta : float) -> void:
	if sim == null or not is_instance_valid(battlefield):
		return
	var paused : bool = bool(sim.paused) or bool(sim.deployment_phase)
	_set_battle_paused(paused)
	if paused:
		return
	_audio_clock += delta
	var events : Array = sim.visual_events if sim.get("visual_events") != null else []
	var pending_events : Array[Dictionary] = []
	for event in events:
		if int(event.get("id", 0)) > last_event:
			pending_events.append(event)
	for event in pending_events:
		last_event = maxi(last_event, int(event.get("id", 0)))
	# Reserve the frame's limited starts for impacts before automatic fire.
	pending_events.sort_custom(func (a, b) : return _event_priority(a) > _event_priority(b))
	var played : int = 0
	var light_impacts : int = 0
	for event in pending_events:
		var kind : String = str(event.get("kind", ""))
		if kind == "aircraft_sortie":
			if not _headless:
				_queue_sortie(event)
			continue
		if _headless or played >= MAX_SHOTS_PER_FRAME:
			continue
		var position : Vector2 = event.get("to", event.get("pos", Vector2.ZERO)) if kind in ["impact", "explosion"] else event.get("pos", Vector2.ZERO)
		if int(event.get("team", 0)) == 1 and not sim.is_position_visible(position):
			continue
		var category : String = ""
		var loudness : float = -8.0
		match kind:
			"shot":
				var weapon : String = str(event.get("weapon_kind", "ke"))
				category = {"ke" : "cannon", "heat" : "missile", "atgm" : "missile", "sam" : "missile", "aam" : "missile", "sead" : "missile", "small_arms" : "rifle", "autocannon" : "autocannon", "artillery" : "artillery", "bomb" : "missile"}.get(weapon, "rifle")
				if not str(event.get("sound_category", "")).is_empty():
					category = str(event.sound_category)
				var weapon_name : String = str(event.get("weapon_name", ""))
				var variant : String = ""
				if category == "cannon":
					variant = "105" if "105" in weapon_name else "120" if "120" in weapon_name or "115" in weapon_name else "85" if "85" in weapon_name else ""
				elif category == "rifle":
					variant = "127" if "12.7" in weapon_name else "762" if "7.62" in weapon_name or "M60" in weapon_name else "556" if "K2" in weapon_name else ""
				if not variant.is_empty() and samples.has(category + "_" + variant):
					category += "_" + variant
				var source_id : int = int(event.get("unit_id", -1))
				var now : float = Time.get_ticks_msec() * 0.001
				var light_weapon : bool = weapon in ["small_arms", "autocannon"]
				if now - float(_last_shot_time.get(source_id, -100)) < (0.12 if light_weapon else 0.3):
					continue
				_last_shot_time[source_id] = now
				loudness = -14 if light_weapon else -7
			"impact", "explosion":
				category = "explosion"
				position = event.get("to", position)

				if int(event.get("team", 0)) == 1 and not sim.is_position_visible(position):
					continue
				loudness = -8.5 if kind == "impact" else -9.0
				if kind == "impact":
					var weapon : String = str(event.get("weapon_kind", ""))
					if weapon in ["small_arms", "autocannon"]:
						category = "impact_small" if weapon == "small_arms" else "impact_autocannon"
						if light_impacts >= 2 or not samples.has(category):
							continue
						light_impacts += 1
						loudness = -26 if weapon == "small_arms" else -22
					elif bool(event.get("smoke", false)):
						category = "smoke"
						loudness = -19
					elif str(event.get("target_domain", "ground")) == "ground" and sim.terrain_at(position) == "water" and samples.has("impact_water"):
						category = "impact_water"
						loudness = -12.0
					elif bool(event.get("hit", false)):
						var target : Dictionary = sim._get_unit(int(event.get("target_id", -1)))
						if not target.is_empty() and int(target.get("squad_size", 0)) == 0:
							category = "impact_vehicle" if target.alive else "destruction"
					if _armor_stopped(event):
						category = "impact_vehicle"
						loudness = -12.0
			"destroyed":
				if str(event.get("weapon_kind", "")) == "infantry":
					continue
				category = "destruction" if samples.has("destruction") else "explosion"
				loudness = -5.5
			"smoke":
				category = "smoke"
				loudness = -19
		if not category.is_empty():
			if category in ["explosion", "destruction", "impact_vehicle", "impact_water", "smoke"] and _coalesce_blast(position, event):
				continue
			var height_offset : float = maxf(0.0, float(event.get("impact_height", 0.0)) - 1.0) if kind == "destroyed" else 0.0
			_start_voice(category, position, loudness, {"height_offset" : height_offset})
			if category in ["explosion", "destruction", "impact_vehicle"]:
				_queue_blast_layers(category, position, loudness, event)
			played += 1
	_mix_transients(delta)
	_mix_sorties(delta)
	engine_timer += delta
	if engine_timer >= 0.15:
		engine_timer = 0
		_update_engines()
	_ambient_timer += delta
	if _ambient_timer >= 1.0:
		_ambient_timer = 0
		_update_ambience()
	_mix_continuous(delta)


func _set_battle_paused(paused : bool) -> void:

	# A 3D play request becomes active after this frame. Reapply pause so a
	# just-started engine or crossfade tail cannot outlive the pause transition.
	if _battle_paused != paused or paused:
		_battle_paused = paused
		for player in voices + engine_voices + engine_tails + ambient_voices:
			player.stream_paused = paused
		if is_instance_valid(ambience_player):
			ambience_player.stream_paused = paused
		if is_instance_valid(_sortie_player):
			_sortie_player.stream_paused = paused


func play_ui() -> void:
	if _headless:
		return
	ui_player.stream = _sample("ui_click")
	ui_player.play()


func _event_priority(event : Dictionary) -> int:
	var kind : String = str(event.get("kind", ""))
	if kind == "aircraft_sortie":
		return 5
	if kind == "destroyed":
		return 4 if str(event.get("weapon_kind", "")) != "infantry" else 0
	if kind in ["impact", "explosion"]:
		return 1 if str(event.get("weapon_kind", "")) in ["small_arms", "autocannon"] or bool(event.get("smoke", false)) else 3
	return 2 if kind == "shot" and str(event.get("weapon_kind", "")) not in ["small_arms", "autocannon"] else 1


func _armor_stopped(event : Dictionary) -> bool:
	var armor : Dictionary = event.get("armor_result", {})
	return str(event.get("weapon_kind", "")) == "ke" and not armor.is_empty() and not bool(armor.get("effective", true))


func _coalesce_blast(position : Vector2, event : Dictionary = {}) -> bool:
	for index in range(_recent_blasts.size() - 1, -1, -1):
		if _audio_clock - float(_recent_blasts[index].time) > 0.24:
			_recent_blasts.remove_at(index)
	var kind : String = str(event.get("kind", ""))
	var target_id : int = int(event.get("unit_id", -1)) if kind == "destroyed" else int(event.get("target_id", -1))
	var projectile_id : int = int(event.get("projectile_id", -1))
	var event_time : float = float(event.get("sim_time", _audio_clock))
	var smoke : bool = kind == "smoke" or bool(event.get("smoke", false))
	for blast in _recent_blasts:
		if smoke != bool(blast.smoke):
			continue
		if projectile_id >= 0 and projectile_id == int(blast.projectile_id):
			return true
		var related_kind : bool = kind != str(blast.kind) and (kind in ["destroyed", "explosion", "smoke"] or str(blast.kind) in ["destroyed", "explosion", "smoke"])
		if not related_kind or absf(event_time - float(blast.sim_time)) > 0.08:
			continue
		if target_id >= 0 and int(blast.target_id) >= 0:
			if target_id == int(blast.target_id):
				return true
		elif position.distance_squared_to(blast.pos) <= 3.0 * 3.0:
			return true
	_recent_blasts.append({"pos" : position, "time" : _audio_clock, "sim_time" : event_time, "kind" : kind, "target_id" : target_id, "projectile_id" : projectile_id, "smoke" : smoke})
	return false


func _prepare_impact_buses() -> void:
	# Both impact layers follow the user's SFX volume.
	for bus_name in ["Impact Body", "Impact Debris"]:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		var index : int = AudioServer.bus_count
		AudioServer.bus_count = index + 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "SFX")
		if OS.has_feature("web"):
			continue
		if bus_name == "Impact Body":
			var low_pass = AudioEffectLowPassFilter.new()
			low_pass.cutoff_hz = 240.0
			low_pass.resonance = 0.5
			AudioServer.add_bus_effect(index, low_pass)
		else:
			var high_pass = AudioEffectHighPassFilter.new()
			high_pass.cutoff_hz = 950.0
			high_pass.resonance = 0.5
			AudioServer.add_bus_effect(index, high_pass)
			var low_pass = AudioEffectLowPassFilter.new()
			low_pass.cutoff_hz = 5200.0
			low_pass.resonance = 0.5
			AudioServer.add_bus_effect(index, low_pass)


func _queue_blast_layers(category : String, position : Vector2, loudness : float, event : Dictionary) -> void:
	if voices.is_empty() or _pending_blast_layers.size() >= MAX_PENDING_BLAST_LAYERS:
		return
	var context : Dictionary = battlefield.get_audio_context() if battlefield.has_method("get_audio_context") else {}
	var distance : float = Vector2(context.get("center", Vector2(1200, 800))).distance_to(position)
	if distance > 700.0:
		return
	var distance_gain : float = lerpf(0.0, -8.0, clampf(distance / 700.0, 0.0, 1.0))
	var stopped : bool = _armor_stopped(event)
	var destruction : bool = category == "destruction"
	var height_offset : float = maxf(0.0, float(event.get("impact_height", 0.0)) - 1.0) if destruction else 0.0
	var team : int = int(event.get("team", 0))
	if not stopped:
		var body_sample : String = "destruction_far" if destruction and samples.has("destruction_far") else "explosion_far"
		_pending_blast_layers.append({
			"category" : body_sample, "position" : position, "team" : team, "height_offset" : height_offset, "blast_layer" : true,
			"loudness" : loudness - (8.0 if destruction else 11.0) + distance_gain, "delay" : 0.034 if destruction else 0.022,
			"bus" : "Impact Body", "pitch" : 0.83 if destruction else 0.78, "start_offset" : 0.025,
			"duration" : 0.72 if destruction else 0.48, "fade_at" : 0.18 if destruction else 0.12,
		})
	if _pending_blast_layers.size() < MAX_PENDING_BLAST_LAYERS:
		_pending_blast_layers.append({
			"category" : "impact_vehicle", "position" : position, "team" : team, "height_offset" : height_offset, "blast_layer" : true,
			"loudness" : loudness - (13.0 if destruction else 12.0 if stopped else 17.0) + distance_gain,
			"delay" : 0.17 if destruction else 0.075 if stopped else 0.12, "bus" : "Impact Debris",
			"pitch" : 0.88 if destruction else 1.06, "start_offset" : 0.14, "duration" : 0.52, "fade_at" : 0.16,
		})
	if destruction and height_offset == 0.0 and distance < 320.0 and samples.has("fire") and _pending_blast_layers.size() < MAX_PENDING_BLAST_LAYERS:
		_pending_blast_layers.append({
			"category" : "fire", "position" : position, "team" : team, "blast_layer" : true, "loudness" : loudness - 20.0 + distance_gain,
			"delay" : 0.29, "unit_size" : 12.0, "max_distance" : 52.0, "duration" : 1.55, "fade_at" : 0.28,
		})


func _mix_transients(delta : float) -> void:
	for player in voices:
		if not player.playing or not player.has_meta("duration"):
			continue
		var visibility_unit : Dictionary = player.get_meta("visibility_unit", {})
		if not visibility_unit.is_empty() and not _engine_audible(visibility_unit):
			player.stop()
			continue
		var age : float = float(player.get_meta("age", 0.0)) + delta
		var duration : float = float(player.get_meta("duration"))
		player.set_meta("age", age)
		if age >= duration:
			player.stop()
			continue
		var fade : float = 1.0 - smoothstep(float(player.get_meta("fade_at")), duration, age)
		player.volume_db = float(player.get_meta("gain_db")) + linear_to_db(maxf(0.0001, fade))
	for index in range(_pending_blast_layers.size() - 1, -1, -1):
		var layer : Dictionary = _pending_blast_layers[index]
		layer.delay = float(layer.delay) - delta
		if float(layer.delay) > 0.0:
			continue
		_pending_blast_layers.remove_at(index)
		if int(layer.team) == 1 and not sim.is_position_visible(layer.position):
			continue
		var active_layers : int = 0
		for player in voices:
			if player.playing and bool(player.get_meta("blast_layer", false)):
				active_layers += 1
		if active_layers < MAX_BLAST_LAYERS:
			_start_voice(str(layer.category), layer.position, float(layer.loudness), layer)


func _start_voice(category : String, position : Vector2, loudness : float, settings : Dictionary = {}) -> void:
	if voices.is_empty():
		return
	var layer : bool = bool(settings.get("blast_layer", false))
	var heavy : bool = category in ["destruction", "explosion", "impact_vehicle"] and not layer
	var base_priority : int = 2 if category.begins_with("cannon") or category in ["artillery", "missile"] else 1
	if heavy:
		base_priority = 4 if category == "destruction" else 3
	var priority : int = int(settings.get("priority", 0 if layer else base_priority))
	var player : AudioStreamPlayer3D
	for index in range(voices.size()):
		var candidate = voices[(voice_cursor + index) % voices.size()]
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		var oldest : float = -1.0
		var lowest_priority : int = priority
		for candidate in voices:
			var elapsed : float = candidate.get_playback_position()
			var candidate_priority : int = int(candidate.get_meta("priority", 0))
			if (elapsed < 0.045 and candidate_priority >= priority) or candidate_priority > lowest_priority:
				continue
			if player == null or candidate_priority < lowest_priority or elapsed > oldest:
				player = candidate
				oldest = elapsed
				lowest_priority = candidate_priority
	if player == null:
		return
	voice_cursor = (voices.find(player) + 1) % voices.size()
	var chosen_category : String = category
	if samples.has(category + "_far"):
		var context : Dictionary = battlefield.get_audio_context() if battlefield.has_method("get_audio_context") else {}
		var center : Vector2 = context.get("center", Vector2(1200, 800))
		if center.distance_squared_to(position) > 450.0 * 450.0:
			chosen_category = category + "_far"
	player.stream = _sample(chosen_category)
	if player.stream == null:
		return
	player.bus = str(settings.get("bus", "SFX"))
	player.position = _audio_position(position) + Vector3.UP * float(settings.get("height_offset", 0.0))
	player.volume_db = loudness - (1.5 if priority >= 2 else 0.0)
	player.pitch_scale = float(settings.get("pitch", _rng.randf_range(0.94, 1.015) if heavy else _rng.randf_range(0.97, 1.035)))
	player.unit_size = float(settings.get("unit_size", 24.0 if heavy else 22.0))
	player.max_distance = float(settings.get("max_distance", 300.0 if heavy else 260.0))
	player.set_meta("priority", priority)
	player.set_meta("blast_layer", layer)
	player.set_meta("category", chosen_category)
	player.set_meta("visibility_unit", settings.get("visibility_unit", {}))
	player.set_meta("age", 0.0)
	player.set_meta("gain_db", player.volume_db)
	if heavy or settings.has("duration"):
		var duration : float = 1.75 if category == "destruction" else 1.0
		var fade_at : float = 0.67 if category == "destruction" else 0.42
		if chosen_category == "destruction_far":
			duration = 2.15
			fade_at = 0.84
		player.set_meta("duration", float(settings.get("duration", duration)))
		player.set_meta("fade_at", float(settings.get("fade_at", fade_at)))
	elif player.has_meta("duration"):
		player.remove_meta("duration")
	player.stream_paused = false
	player.play(float(settings.get("start_offset", 0.0)))


func _audio_position(position : Vector2) -> Vector3:
	if is_instance_valid(battlefield) and battlefield.has_method("world_position"):
		return battlefield.world_position(position) + Vector3.UP
	return Vector3(position.x * 0.1, 1, position.y * 0.1)


func _sortie_unit(event : Dictionary) -> Dictionary:
	var unit : Dictionary = sim._get_unit(int(event.get("unit_id", -1)))
	if unit.is_empty() or not bool(unit.alive) or bool(unit.get("destroyed", false)) or bool(unit.get("evacuated", false)) or bool(unit.get("embarked", false)) or bool(unit.get("landed", false)) or str(unit.domain) != "plane":
		return {}
	if int(unit.team) == 1 and not sim.is_unit_visible(unit):
		return {}
	return unit


func _queue_sortie(event : Dictionary) -> void:
	var unit : Dictionary = _sortie_unit(event)
	if unit.is_empty():
		return
	var unit_id : int = int(unit.id)
	var sortie_id : int = int(event.get("sortie_id", -1))
	if sortie_id < 0 or sortie_id <= int(_sortie_announced.get(unit_id, -1)):
		return
	_sortie_announced[unit_id] = sortie_id
	if int(unit.team) == 1:
		_start_voice("jet_sortie", unit.pos, -15.0, {"priority" : 2, "duration" : 2.0, "fade_at" : 1.35, "unit_size" : 42.0, "pitch" : 1.0, "visibility_unit" : unit})
		return
	if _sortie_queue.size() >= 3:
		_sortie_queue.pop_front()
	var queued : Dictionary = event.duplicate()
	queued["queued_at"] = _audio_clock
	_sortie_queue.append(queued)


func _mix_sorties(delta : float) -> void:
	if not is_instance_valid(_sortie_player):
		return
	if not _sortie_state.is_empty():
		_sortie_state.age += delta
		var age : float = float(_sortie_state.age)
		if age >= 2.0 or _sortie_unit(_sortie_state).is_empty():
			_sortie_player.stop()
			_sortie_state.clear()
		else:
			var fade : float = smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(1.35, 2.0, age))
			_sortie_player.volume_db = float(_sortie_state.gain_db) + linear_to_db(maxf(0.0001, fade))
	if not _sortie_state.is_empty():
		return
	while not _sortie_queue.is_empty():
		var event : Dictionary = _sortie_queue.pop_front()
		var unit : Dictionary = _sortie_unit(event)
		if unit.is_empty() or _audio_clock - float(event.queued_at) > 4.5:
			continue
		var context : Dictionary = battlefield.get_audio_context() if battlefield.has_method("get_audio_context") else {}
		var distance : float = Vector2(context.get("center", Vector2(1200, 800))).distance_to(unit.pos)
		_sortie_state = event
		_sortie_state["age"] = 0.0
		_sortie_state["gain_db"] = -14.0 - 3.0 * clampf(distance / 1600.0, 0.0, 1.0)
		_sortie_player.stream = _sample("jet_sortie")
		_sortie_player.volume_db = -60
		_sortie_player.pitch_scale = 1.0
		_sortie_player.play()
		break


func _engine_audible(unit : Dictionary) -> bool:
	if int(unit.get("squad_size", 0)) > 0 or unit.get("type", "") in ["fob", "radar_aa"]:
		return false
	return bool(unit.alive) and not bool(unit.get("embarked", false)) and not bool(unit.get("evacuated", false)) and not bool(unit.get("towed", false)) and (int(unit.team) == 0 or sim.is_unit_visible(unit))


func _engine_speed(unit : Dictionary) -> float:
	var velocity : Vector2 = unit.get("velocity", Vector2.ZERO)
	var speed : float = maxf(absf(float(unit.get("motion_speed", 0.0))), velocity.length())
	return speed if is_finite(speed) else 0.0


func _update_engines() -> void:
	if engine_voices.is_empty():
		return
	var context : Dictionary = battlefield.get_audio_context() if battlefield.has_method("get_audio_context") else {}
	var center : Vector2 = context.get("center", Vector2(1200, 800))
	var groups : Array[Array] = [[], []]
	var retained : Dictionary = {}
	for state in _engine_states:
		retained[int(state.unit_id)] = true
	for unit in sim.units:
		if not _engine_audible(unit):
			continue
		var air : bool = str(unit.domain) != "ground"
		var distance : float = Vector2(unit.pos).distance_to(center)
		var radius : float = 1600.0 if air else 950.0
		if distance > radius or (not air and float(unit.get("max_fuel", 0.0)) > 0.0 and float(unit.get("fuel", 0.0)) <= 0.0):
			continue
		var priority : float = (8.0 if bool(unit.get("selected", false)) else 0.0) + (4.0 if _engine_speed(unit) > 0.5 or bool(unit.moving) else 0.0) + (5.0 if str(unit.domain) == "plane" else 0.0)
		var score : float = priority * 4.0 - distance / radius + (0.1 if retained.has(int(unit.id)) else 0.0)
		groups[1 if air else 0].append({"unit" : unit, "score" : score})
	for group_index in range(groups.size()):
		var candidates : Array = groups[group_index]
		candidates.sort_custom(func (a, b) : return float(a.score) > float(b.score))
		var first : int = GROUND_ENGINE_SLOTS if group_index == 1 else 0
		var count : int = AIR_ENGINE_SLOTS if group_index == 1 else GROUND_ENGINE_SLOTS
		candidates.resize(mini(candidates.size(), count))
		var assigned : Array[int] = []
		for index in range(first, first + count):
			var state : Dictionary = _engine_states[index]
			var match_unit : Dictionary = {}
			for candidate in candidates:
				if int(candidate.unit.id) == int(state.unit_id):
					match_unit = candidate.unit
					break
			if not match_unit.is_empty():
				assigned.append(int(match_unit.id))
				_configure_engine(index, match_unit)
			else:
				state.unit_id = -1
				state.target_gain = 0.0
		for index in range(first, first + count):
			if int(_engine_states[index].unit_id) >= 0:
				continue
			for candidate in candidates:
				if not int(candidate.unit.id) in assigned:
					assigned.append(int(candidate.unit.id))
					_configure_engine(index, candidate.unit)
					break


func _engine_category(unit : Dictionary) -> String:
	if unit.domain == "helicopter":
		return "helicopter"
	if unit.domain == "plane":
		return "jet"
	var tracked : bool = bool(unit.get("motion_tracked", false))
	var moving : bool = _engine_speed(unit) > 0.5 or bool(unit.moving) or absf(float(unit.get("turn_rate", 0.0))) > 0.15
	return ("engine_tracked" if tracked else "engine_wheeled") + ("_move" if moving else "_idle")


func _configure_engine(index : int, unit : Dictionary) -> void:
	var player : AudioStreamPlayer3D = engine_voices[index]
	var tail : AudioStreamPlayer3D = engine_tails[index]
	var state : Dictionary = _engine_states[index]
	var category : String = _engine_category(unit)
	if int(state.unit_id) == int(unit.id) and state.category != category and _audio_clock - float(state.changed_at) < 0.22:
		category = str(state.category)
	if state.category != category or int(state.unit_id) != int(unit.id) or not player.playing:
		if player.playing:
			tail.stream = player.stream
			tail.position = player.position
			tail.pitch_scale = player.pitch_scale
			tail.volume_db = player.volume_db
			tail.unit_size = player.unit_size
			tail.max_distance = player.max_distance
			tail.play(fposmod(player.get_playback_position(), maxf(0.01, player.stream.get_length())))
			state.tail_gain = float(state.gain)
			state.tail_unit = state.unit
		player.stream = _looped(_sample(category))
		player.volume_db = -60
		state.gain = 0.0
		state.category = category
		state.changed_at = _audio_clock
		if int(state.unit_id) != int(unit.id):
			state.rpm = 0.0
			state.speed_ratio = 0.0
			player.pitch_scale = 0.78 if unit.domain == "ground" else 0.92
		player.unit_size = 42.0 if unit.domain == "plane" else 28.0
		player.max_distance = 260.0 if unit.domain == "plane" else 200.0 if unit.domain == "helicopter" else 190.0
		player.play(_rng.randf() * maxf(0.0, player.stream.get_length() - 0.05))
	state.unit_id = int(unit.id)
	state.unit = unit


func _update_ambience() -> void:
	if sim == null or ambient_voices.is_empty():
		return
	var context : Dictionary = battlefield.get_audio_context() if battlefield.has_method("get_audio_context") else {}
	var center : Vector2 = context.get("center", Vector2(1200, 800))
	var radius : float = float(context.get("view_radius", 900.0))


	var nearest_points : Array[Vector2] = [center, center]
	var distances : Array[float] = [INF, INF]
	for y in range(-5, 6):
		for x in range(-5, 6):
			var point : Vector2 = center + Vector2(x, y) * 75.0
			if point.x < 0 or point.y < 0 or point.x > 2400 or point.y > 1600:
				continue
			var surface : String = sim.terrain_at(point)
			var layer_index : int = 0 if surface == "forest" else 1 if surface == "water" else -1
			if layer_index >= 0 and point.distance_squared_to(center) < distances[layer_index]:
				nearest_points[layer_index] = point
				distances[layer_index] = point.distance_squared_to(center)
	for index in range(ambient_voices.size()):
		var nearest : Vector2 = nearest_points[index]
		var distance : float = distances[index]
		var target : Dictionary = _ambient_targets[index]
		if distance < INF and not bool(target.found):
			ambient_voices[index].position = _audio_position(nearest)
		target.found = distance < INF
		target.position = nearest

		target.gain = db_to_linear(-21.0 if index == 0 else -18.5) * clampf(1150.0 / maxf(700.0, radius), 0.4, 1.0) if target.found else 0.0
	ambience_player.volume_db = lerpf(-20.0, -16.0, clampf(radius / 2500.0, 0.0, 1.0))


func _mix_continuous(delta : float) -> void:
	var step : float = delta * float(sim.speed)
	var ramp : float = 1.0 - exp(-step * 7.5)
	for index in range(engine_voices.size()):
		var player : AudioStreamPlayer3D = engine_voices[index]
		var tail : AudioStreamPlayer3D = engine_tails[index]
		var state : Dictionary = _engine_states[index]
		var unit : Dictionary = state.unit
		var tail_unit : Dictionary = state.tail_unit
		if not tail_unit.is_empty() and not _engine_audible(tail_unit):
			tail.stop()
			state.tail_gain = 0.0

		if not unit.is_empty() and not _engine_audible(unit):
			player.stop()
			tail.stop()
			state.gain = 0.0
			state.tail_gain = 0.0
			state.target_gain = 0.0
			state.unit_id = -1
			state.unit = {}
			state.tail_unit = {}
			continue
		if not unit.is_empty():
			player.position = _audio_position(unit.pos)
			player.position.y += 5.5 if unit.domain == "helicopter" and not bool(unit.get("landed", false)) else 13.0 if unit.domain == "plane" else 0.0
			if int(state.unit_id) >= 0:
				var maximum : float = maxf(float(unit.move_speed), float(unit.get("road_speed", unit.move_speed))) * float(sim.GROUND_MOVEMENT_SCALE)
				if unit.domain == "plane":
					maximum = float(unit.move_speed) * float(sim.PLANE_MOVEMENT_SCALE)
				elif unit.domain == "helicopter":
					maximum = float(unit.move_speed) * float(sim.HELICOPTER_MOVEMENT_SCALE)
				var ratio : float = clampf(_engine_speed(unit) / maxf(1.0, maximum), 0.0, 1.0)
				var acceleration : float = clampf((ratio - float(state.speed_ratio)) / maxf(0.001, step), 0.0, 1.0)
				var load : float = clampf(ratio * 0.85 + acceleration * 0.15 + (0.16 if bool(unit.moving) or absf(float(unit.get("turn_rate", 0.0))) > 0.15 else 0.0), 0.0, 1.0)
				if unit.domain == "plane":
					load = maxf(0.7, load)
				elif unit.domain == "helicopter" and not bool(unit.get("landed", false)):
					load = maxf(0.55, load)
				state.rpm = lerpf(float(state.rpm), load, 1.0 - exp(-step * (6.0 if load > float(state.rpm) else 3.4)))
				state.speed_ratio = ratio
				state.pitch = lerpf(0.78, 1.18, float(state.rpm)) if unit.domain == "ground" else lerpf(0.92, 1.07, float(state.rpm))
				var gain_db : float = lerpf(-17.5, -13.8, float(state.rpm)) if str(state.category).ends_with("_move") else -28.5
				if unit.domain != "ground":
					gain_db = lerpf(-18.0, -15.0, float(state.rpm))
				if bool(unit.get("selected", false)):
					gain_db += 1.8
				state.target_gain = db_to_linear(gain_db)
		state.gain = lerpf(float(state.gain), float(state.target_gain), ramp)
		player.volume_db = linear_to_db(maxf(1e-05, float(state.gain)))
		player.pitch_scale = lerpf(player.pitch_scale, float(state.pitch), ramp)
		state.tail_gain = float(state.tail_gain) * exp(-step * 7.5)
		tail.volume_db = linear_to_db(maxf(1e-05, float(state.tail_gain)))
		if float(state.tail_gain) <= 0.0001:
			tail.stop()
		if float(state.target_gain) == 0.0 and float(state.gain) <= 0.0001:
			player.stop()
	for index in range(ambient_voices.size()):
		var player : AudioStreamPlayer3D = ambient_voices[index]
		var target : Dictionary = _ambient_targets[index]
		var gain : float = lerpf(db_to_linear(player.volume_db), float(target.gain), 1.0 - exp(-delta * 1.6))
		player.volume_db = linear_to_db(maxf(1e-05, gain))
		if bool(target.found):
			player.position = player.position.lerp(_audio_position(target.position), 1.0 - exp(-delta * 1.5))


func _looped(stream : AudioStream) -> AudioStream:
	var wav := stream as AudioStreamWAV
	if wav == null:
		return stream
	if _looped_samples.has(wav):
		return _looped_samples[wav]
	var loop : AudioStreamWAV = wav.duplicate()
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_begin = 0
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	_looped_samples[wav] = loop
	return loop


func _sample(category : String) -> AudioStream:
	if category in ["engine_tracked", "engine_wheeled"]:
		var pattern : String = "track" if category == "engine_tracked" else "wheeled"
		var candidates : Array[AudioStream] = []
		for sample in samples.get("engine", []):
			if sample.resource_path.contains(pattern):
				candidates.append(sample)
		if not candidates.is_empty():
			return candidates[_rng.randi_range(0, candidates.size() - 1)]
		category = "engine"
	if samples.has(category) and not samples[category].is_empty():
		if category == "jet":
			for sample in samples[category]:
				if sample.resource_path.contains("run"):
					return sample
		return samples[category][_rng.randi_range(0, samples[category].size() - 1)]
	if not fallback.has(category):
		fallback[category] = _synthesize(category)
	return fallback[category]


func _synthesize(category : String) -> AudioStreamWAV:
	if category.begins_with("engine_"):
		category = "engine"
	elif category.begins_with("ambience_"):
		category = "ambience"
	var rate : int = 22050
	var duration : float = 1.5 if category in ["cannon", "artillery", "explosion"] else 2.0 if category in ["engine", "helicopter", "jet", "ambience"] else 0.45
	if category == "ui_click":
		duration = 0.045
	var data = PackedByteArray()
	var frames : int = int(duration * rate)
	data.resize(frames * 2)
	var low : float = 0.0
	for index in range(frames):
		var t : float = float(index) / rate
		var noise : float = _rng.randf_range(-1, 1)
		low = low * 0.92 + noise * 0.08
		var value : float
		if category in ["engine", "helicopter", "jet", "ambience"]:
			var frequency : float = 34.0 if category == "engine" else 19.0 if category == "helicopter" else 130.0 if category == "jet" else 0.3
			value = (sin(TAU * frequency * t) * 0.18 + low * 0.55) * (0.6 + 0.4 * sin(TAU * 2 * t))
		elif category == "ui_click":
			value = sin(TAU * 850 * t) * exp(-t * 130) * 0.2
		elif category in ["cannon", "artillery", "explosion"]:
			value = (noise * exp(-t * 28) * 0.35 + low * exp(-t * 3) * 2.1 + sin(TAU * (47.0 - t * 16) * t) * exp(-t * 5) * 0.35)
		elif category == "missile":
			value = noise * exp(-t * 4) * 0.3 + low * exp(-t * 5)
		else :
			value = noise * exp(-t * 35) * 0.55 + sin(TAU * 140 * t) * exp(-t * 28) * 0.2
		data.encode_s16(index * 2, int(clampf(value, -0.95, 0.95) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream
