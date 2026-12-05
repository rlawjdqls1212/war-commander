extends Control



const Terrain3D = preload("res://scripts/battlefield_terrain_3d.gd")
const NativeTerrain3D = preload("res://scripts/battlefield_native_terrain_3d.gd")
const UnitModels = preload("res://scripts/unit_models_3d.gd")
const UnitCatalog = preload("res://scripts/unit_catalog.gd")
const RuralBuildings = preload("res://scripts/environment_buildings_3d.gd")
const EffectSprites = preload("res://scripts/battlefield_effect_sprites.gd")
const BattlePresentation = preload("res://scripts/battlefield_presentation.gd")
const DUST_SHADER = preload("res://shaders/battlefield_dust.gdshader")
const BLAST_CORE_SHADER = preload("res://shaders/battlefield_blast_core.gdshader")
const BLAST_WAVE_SHADER = preload("res://shaders/battlefield_blast_wave.gdshader")
const Rules = preload("res://scripts/terrain_rules.gd")
const FrontlineOverlay = preload("res://scripts/frontline_overlay.gd")
const TargetingReticle = preload("res://scripts/targeting_reticle.gd")
const DeploymentOverlay = preload("res://scripts/deployment_overlay.gd")
const SupplyAlerts = preload("res://scripts/unit_supply_alerts.gd")
const TacticalMapCommands = preload("res://scripts/tactical_map_commands.gd")
const MissionObjectiveOverlay = preload("res://scripts/mission_objective_overlay.gd")
const GameLocale = preload("res://scripts/game_locale.gd")
const GameFonts = preload("res://scripts/game_fonts.gd")
const MAP_SCALE : float = 0.1
const WORLD_SIZE = Vector2(2400, 1600)
const BLUE = Color("7de0f2")
const RED = Color("f17d60")
const GOLD = Color("edc682")
const WHITE = Color("f2f2e6")
const OVERLAY_PANEL := Color("101b27")
const OVERLAY_HEADER := Color("1c2d3e")
const OVERLAY_SELECTED := Color("293944")
const OVERLAY_LINE := Color("526c7b")
const OVERLAY_INK := Color("e7edf2")
const OVERLAY_AMBER := Color("e8bf73")
const OVERLAY_FRIENDLY := Color("9ccbd4")
const OVERLAY_ENEMY := Color("da9d8d")
const UNIT_LABEL_FONT_SIZE := 12
const GROUPED_LABEL_MAX_ZOOM := 4.0
const GROUND_VIEW_MIST := 0.58
const OVERHEAD_VIEW_MIST := 0.13
const MODEL_BUILD_BUDGET_USEC := 2000
const MODEL_BUILDS_PER_FRAME := 2

signal sector_selected(id : String)
signal order_issued(text : String)
signal order_cancelled(text : String)
signal selection_changed
signal support_requested(world_pos : Vector2)
signal tactical_order_requested(kind : String, world_pos : Vector2, append : bool)
signal unit_placement_requested(kind : String, world_pos : Vector2, facing : float, repeat : bool, count : int)
signal aircraft_sortie_requested(unit_id : int, world_pos : Vector2)
signal transport_boarding_requested(carrier_id : int)
signal group_selected(id : String)
signal loading_progress(value : float, message : String)
signal battlefield_loaded

var sim
var campaign
var tactical : bool = true
var artillery_targeting : bool = false
var attack_targeting : bool = false
var command_mode : String = ""
var _repeat_movement_target : bool = false
var show_optics : bool = false
var _web_graphics : bool = OS.has_feature("web")
var quality_mode : String = "low" if _web_graphics else "high"
var impact_shake_enabled : bool = true
var _camera : Vector2 = WORLD_SIZE * 0.5
var _zoom : float = 1.0
var _satellite_amount : float = -1.0
var _yaw : float = 0.0
var _pitch : float = 0.92
var _camera_target : Vector2 = WORLD_SIZE * 0.5
var _container : SubViewportContainer
var _viewport : SubViewport
var _world : Node3D
var _terrain : Node3D
var _terrain_profile_data : Dictionary = {}
var _camera_3d : Camera3D
var _listener : AudioListener3D
var _sun : DirectionalLight3D
var _view_environment : Environment
var _overlay : Control
var _factory = UnitModels.new()
var _effect_sprites = EffectSprites.new()
var _models : Dictionary = {}
var _known_units : Dictionary = {}
var _pending_models : Array[Dictionary] = []
var _font : Font
var _font_bold : Font
var _clock : float = 0.0
var _update_timer : float = 0.0
var _contacts : Dictionary = {}
var _last_event_id : int = 0
var _legacy_seen : Dictionary = {}
var _last_size = Vector2.ZERO
var _mouse = Vector2(-1, -1)
var _drag_start = Vector2.ZERO
var _drag_current = Vector2.ZERO
var _dragging : bool = false
var _panning : bool = false
var _orbiting : bool = false
var _minimap_texture : Texture2D
var _minimap_order_point := Vector2.ZERO
var _minimap_order_until : float = -1.0
var _fx_root : Node3D
var _presentation : Node3D
var _fx_pool : Dictionary = {}
var _fx_materials : Dictionary = {}
var _fx_meshes : Dictionary = {}
var _projectiles : Array[Dictionary] = []
var _bursts : Array[Dictionary] = []
var _wrecks : Array[Node3D] = []
var _recent_blasts : Array[Dictionary] = []
var _recent_muzzles : Dictionary = {}
var _blast_serial : int = 0
var _active_blast_id : int = 0
var _smoke_clouds : Dictionary = {}
var _rng = RandomNumberGenerator.new()
var _last_elapsed : float = 0.0
var _frame_ms : float = 0.0
var _render_fps : int = 0
var _cpu_phases : Dictionary = {}
var _text_width_cache : Dictionary = {}
var _text_run_cache : Dictionary = {}
var _label_hit_groups : Array[Dictionary] = []
var _label_family_ids : Dictionary = {}
var _frontline_overlay = FrontlineOverlay.new()
var _frontline_surface : MeshInstance3D
var _targeting_reticle = TargetingReticle.new()
var _deployment = DeploymentOverlay.new()
var _ghost_kind : String = ""
var _ghosts : Array[Node3D] = []
var _ghost_material := StandardMaterial3D.new()
var _ring_directions = PackedVector2Array()
var _minimap_outline = PackedVector2Array()
var _minimap_outline_transform = Transform3D.IDENTITY
var _minimap_outline_size = Vector2.ZERO
var _minimap_outline_time : float = -1.0
var _sight_outline_cache : Dictionary = {}
var _urban_overlay_cache : Array[Dictionary] = []
var _urban_overlay_updated : float = -1.0
var _hovered_urban_id : int = -1
var loading_complete : bool = false
var _animation_elapsed : Dictionary = {}
var _animation_clock : float = 0.0
var _overlay_timer : float = 0.0
var _overlay_camera_transform = Transform3D.IDENTITY
var _impact_trauma : float = 0.0
var _impact_shake_clock : float = 0.0
var _impact_kick_direction : Vector2 = Vector2.ZERO

class Overlay extends Control:
	var owner_map
	func _draw() -> void:
		if is_instance_valid(owner_map):
			var started : int = Time.get_ticks_usec()
			owner_map._draw_overlay(self)
			owner_map._record_cpu_phase("overlay", (Time.get_ticks_usec() - started) / 1000.0)


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_exited.connect(func():
		_deployment.pointer_on_map = false
		_mouse = Vector2(-1, -1)
		_hovered_urban_id = -1)
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.emission_enabled = true
	_ghost_material.emission_energy_multiplier = 0.24
	_ghost_material.disable_fog = true
	_font = GameFonts.regular()
	_font_bold = GameFonts.bold()
	_rng.seed = 19870601
	for index in range(33) : _ring_directions.append(Vector2.from_angle(float(index) / 32.0 * TAU))
	await _create_world()
	loading_progress.emit(0.92, GameLocale.text("미니맵과 부대 모델 준비 중"))
	await get_tree().process_frame
	_build_minimap()
	set_quality(quality_mode)
	reset_camera()
	_sync_units()
	resized.connect(_resize_viewport)
	_resize_viewport()
	loading_complete = true
	battlefield_loaded.emit()


func _create_world() -> void:
	_container = SubViewportContainer.new()
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.stretch_shrink = _render_divisor()
	if _web_graphics:
		_container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.audio_listener_enable_3d = true
	_viewport.msaa_3d = Viewport.MSAA_DISABLED if _web_graphics else Viewport.MSAA_4X
	_viewport.positional_shadow_atlas_size = 0 if _web_graphics else 4096
	_container.add_child(_viewport)
	_world = Node3D.new()
	_world.name = "BattlefieldWorld"
	_viewport.add_child(_world)
	if sim != null and sim.terrain != null and sim.terrain.has_method("get_profile_data"):
		_terrain_profile_data = sim.terrain.get_profile_data()
	if bool(_terrain_profile_data.get("native_profile", false)) and bool(_terrain_profile_data.get("ready", false)):
		_terrain = NativeTerrain3D.new()
		_terrain.terrain_profile = sim.terrain
	else :
		_terrain = Terrain3D.new()
	_terrain.staged_loading = true
	_terrain.build_progress.connect(func (value : float, message : String) -> void:
		loading_progress.emit(0.35 + value * 0.6, message))
	_world.add_child(_terrain)
	if not _terrain.build_finished:
		await _terrain.build_complete
	_terrain.enable_runtime_cache()
	if _terrain.has_method("update_mission_landmarks") and sim.has_method("get_mission_status"):
		_terrain.update_mission_landmarks(sim.get_mission_status(),10.0)
	var environment = WorldEnvironment.new()
	var settings = Environment.new()
	settings.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("252f3b")
	sky_material.sky_horizon_color = Color("536670")
	sky_material.sky_curve = 0.18
	sky_material.ground_bottom_color = Color("202a27")
	sky_material.ground_horizon_color = Color("465650")
	sky_material.ground_curve = 0.16
	sky_material.sun_angle_max = 4.0
	sky_material.sun_curve = 0.16
	sky.sky_material = sky_material
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	settings.ambient_light_color = Color("82939c")
	settings.ambient_light_sky_contribution = 0.4
	settings.ambient_light_energy = 0.44
	settings.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	settings.tonemap_exposure = 0.98
	settings.tonemap_white = 1.15
	settings.glow_enabled = not _web_graphics
	settings.glow_intensity = 0.32
	settings.glow_strength = 0.82
	settings.glow_bloom = 0.06
	settings.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	settings.adjustment_enabled = true
	settings.adjustment_brightness = 0.98
	settings.adjustment_contrast = 1.06
	settings.adjustment_saturation = 0.90
	settings.fog_enabled = true
	settings.fog_mode = Environment.FOG_MODE_DEPTH
	settings.fog_depth_begin = 52.0
	settings.fog_depth_end = 210.0
	settings.fog_depth_curve = 1.15
	settings.fog_density = GROUND_VIEW_MIST
	settings.fog_light_color = Color("536570")
	settings.fog_light_energy = 0.82
	settings.fog_sun_scatter = 0.06
	settings.fog_aerial_perspective = 0.24
	_view_environment = settings
	environment.environment = settings
	_world.add_child(environment)
	_sun = DirectionalLight3D.new()
	_sun.name = "AfternoonSun"
	_sun.rotation_degrees = Vector3(-41, -36, 0)
	_sun.light_color = Color("dbe3ed")
	_sun.light_energy = 0.91
	_sun.shadow_enabled = not _web_graphics
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_blend_splits = true
	_sun.directional_shadow_split_1 = 0.08
	_sun.directional_shadow_split_2 = 0.22
	_sun.directional_shadow_split_3 = 0.50
	_sun.directional_shadow_max_distance = 420.0
	_sun.shadow_bias = 0.012
	_sun.shadow_normal_bias = 1.05
	_sun.shadow_blur = 0.85
	_world.add_child(_sun)
	var sky_fill = DirectionalLight3D.new()
	sky_fill.name = "SkyBounceLight"
	sky_fill.rotation_degrees = Vector3(-50, 144, 0)
	sky_fill.light_color = Color("aebfce")
	sky_fill.light_energy = 0.33
	sky_fill.shadow_enabled = false
	_world.add_child(sky_fill)
	_camera_3d = Camera3D.new()
	_camera_3d.name = "TacticalCamera"
	_camera_3d.fov = 52.0
	_camera_3d.near = 0.2
	_camera_3d.far = 900.0
	_world.add_child(_camera_3d)
	_camera_3d.current = true
	_listener = AudioListener3D.new()
	_world.add_child(_listener)
	_listener.make_current()
	_fx_root = Node3D.new()
	_fx_root.name = "CombatEffects"
	_world.add_child(_fx_root)
	_presentation = BattlePresentation.new()
	_presentation.name = "BattlefieldPresentation"
	_world.add_child(_presentation)
	_presentation.setup(_terrain, _effect_visible)
	_overlay = Overlay.new()
	_overlay.owner_map = self
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	for type in ["tracer", "missile", "shell", "flash", "core", "blast_wave", "fire", "smoke", "muzzle", "spark", "debris", "screen_smoke", "dust", "splash"]:
		_fx_pool[type] = []
		for index in range(8 if type in ["missile", "shell"] else 16):
			var effect = _make_fx(type)
			effect.visible = false
			_fx_pool[type].append(effect)


func _render_divisor() -> int:
	if _web_graphics:
		return 3 if quality_mode == "low" else 2 if quality_mode == "balanced" else 1
	return 2 if quality_mode == "low" else 1


func _resize_viewport() -> void:
	if _viewport == null or size.x < 2 or size.y < 2:
		return
	var divisor := _render_divisor()
	if _container.stretch_shrink != divisor:
		_container.stretch_shrink = divisor
		_minimap_outline.clear()
	_last_size = size


func set_quality(mode : String) -> void:
	quality_mode = mode if mode in ["low", "balanced", "high"] else "low" if _web_graphics else "high"
	if _viewport == null or _sun == null : return
	_viewport.msaa_3d = Viewport.MSAA_DISABLED if _web_graphics or quality_mode == "low" else Viewport.MSAA_2X if quality_mode == "balanced" else Viewport.MSAA_4X
	_sun.shadow_enabled = not _web_graphics and quality_mode != "low"
	_sun.directional_shadow_max_distance = 420.0 if quality_mode == "high" else 260.0
	_terrain.set_quality(quality_mode)
	_presentation.set_quality(quality_mode)
	if _bursts.size() > _effect_budget():
		_bursts.sort_custom(func(a : Dictionary, b : Dictionary) -> bool:
			return int(a.get("priority", 0)) > int(b.get("priority", 0)) if int(a.get("priority", 0)) != int(b.get("priority", 0)) else float(a.life) > float(b.life))
		while _bursts.size() > _effect_budget():
			var burst : Dictionary = _bursts.pop_back()
			_return_fx(str(burst.type), burst.node)
	_resize_viewport()


func get_audio_root() -> Node3D:
	return _world


func world_position(point : Vector2) -> Vector3:
	return _terrain.sample_world(point, 0.8)


func get_camera_3d() -> Camera3D:
	return _camera_3d


func get_audio_context() -> Dictionary:
	return {"center" : _camera, "view_radius" : 1500.0 / _zoom, "map_scale" : MAP_SCALE}


func get_render_metrics() -> Dictionary:
	return {"fps" : _render_fps, "frame_ms" : _frame_ms, "unit_models" : _models.size(), "projectiles" : _projectiles.size(), "particles" : _bursts.size(), "effect_budget" : _effect_budget(), "model_cache" : _factory.cache_size(), "quality" : quality_mode, "phases_ms" : _cpu_phases, "presentation" : _presentation.metrics()}


func _effect_budget() -> int:
	return 48 if quality_mode == "low" else 96 if quality_mode == "balanced" else 230


func set_impact_shake(enabled : bool) -> void:
	impact_shake_enabled = enabled
	if not enabled:
		_impact_trauma = 0.0
		_update_camera(0.0)


func _kick_impact(point : Vector2, strength : float, team : int) -> void:
	if not impact_shake_enabled or not _effect_visible(team, point) or not is_instance_valid(_camera_3d) or not is_instance_valid(_viewport):
		return
	var screen := _world_to_screen(point)
	if not Rect2(Vector2.ZERO, size).grow(48.0).has_point(screen):
		return
	var reach : float = 1050.0 / maxf(0.7, _zoom)
	var proximity : float = pow(clampf(1.0 - point.distance_to(_camera_target) / reach, 0.0, 1.0), 0.8)
	if proximity <= 0.01:
		return
	var impulse : float = clampf(strength * 0.26 + 0.16, 0.0, 0.75) * proximity
	_impact_trauma = minf(0.85, maxf(_impact_trauma, impulse) + impulse * 0.16)
	_impact_shake_clock = 0.0
	_impact_kick_direction = (screen - size * 0.5).normalized()


func _record_cpu_phase(phase : String, milliseconds : float) -> void:
	_cpu_phases[phase] = lerpf(float(_cpu_phases.get(phase, milliseconds)), milliseconds, 0.08)


func reset_camera() -> void:
	_impact_trauma = 0.0
	_camera = Vector2(_terrain_profile_data.get("blue_entry", Vector2(1530, 1320))) + Vector2(0, -320)
	if _terrain_profile_data.has("camera_focus") : _camera = Vector2(_terrain_profile_data.camera_focus)
	var campaign_focus : Vector2 = sim.get_campaign_deployment_focus() if sim != null else Vector2.INF
	if campaign_focus.is_finite():
		_camera = campaign_focus
	_camera_target = _camera
	_zoom = float(_terrain_profile_data.get("camera_zoom", 1.75))
	_yaw = PI if bool(_terrain_profile_data.get("native_profile", false)) and Vector2(_terrain_profile_data.get("blue_entry", WORLD_SIZE)).y < WORLD_SIZE.y * 0.5 else 0.0
	if campaign_focus.is_finite():
		_yaw = PI if campaign_focus.y < WORLD_SIZE.y * 0.5 else 0.0
	_pitch = float(_terrain_profile_data.get("camera_pitch", 0.75))
	_update_camera(1.0)


func set_mode(is_tactical : bool) -> void:
	tactical = is_tactical
	cancel_targeting()
	reset_camera()


func focus_selection() -> void:
	if sim == null : return
	var selected = sim.get_selected()
	if selected.is_empty() : return
	var center = Vector2.ZERO
	for unit in selected : center += Vector2(unit.pos)
	_camera = center / float(selected.size())
	_camera_target = _camera
	_zoom = maxf(_zoom, 3.0)
	_update_camera(1.0)


func focus_objective(point : Vector2) -> void:
	_camera = point.clamp(Vector2(40,40),WORLD_SIZE-Vector2(40,40))
	_camera_target = _camera
	_zoom = maxf(_zoom,2.6)
	_update_camera(1.0)


func _process(delta : float) -> void:
	if not loading_complete:
		return
	var begin : int = Time.get_ticks_usec()
	_clock += delta
	var effects_delta : float = delta * (float(sim.speed) if sim != null and not sim.paused else 0.0)
	_animation_clock += effects_delta
	if _terrain.has_method("update_mission_landmarks") and sim.has_method("get_mission_status"):
		_terrain.update_mission_landmarks(sim.get_mission_status(), effects_delta)
	if size != _last_size : _resize_viewport()
	_update_camera_input(delta)
	_update_camera(delta)
	_record_cpu_phase("camera", (Time.get_ticks_usec() - begin) / 1000.0)
	var phase_begin : int = Time.get_ticks_usec()
	_update_timer += delta
	var sync_due : bool = _update_timer >= 0.1
	if sync_due:
		_update_timer = 0.0
		_sync_units(false)
		_update_contacts()
		_sync_smoke_clouds()
	_build_pending_models()
	_record_cpu_phase("sync", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	phase_begin = Time.get_ticks_usec()
	for id in _models:
		var root : Node3D = _models[id]
		var unit : Dictionary = _known_units.get(id, {})
		if unit.is_empty() or not root.visible : continue
		var target : Vector3 = _unit_world_position(unit)
		root.position = target
		var fraction : float = float(sim.interpolation_fraction)
		root.rotation.y = -lerp_angle(float(unit.get("prev_facing", unit.facing)), float(unit.facing), fraction)
		root.rotation.x = lerpf(float(unit.get("prev_bank", unit.get("bank", 0.0))), float(unit.get("bank", 0.0)), fraction)
		var animation_delta : float = minf(0.25, float(_animation_elapsed.get(id, 0.0)) + effects_delta)
		_animation_elapsed[id] = animation_delta
		if _camera_3d.is_position_in_frustum(root.position):
			var detail_interval : float = 0.0 if bool(unit.selected) or _zoom >= 4.0 else 0.1 if quality_mode == "low" else 0.05
			if animation_delta >= detail_interval:
				_factory.animate(root, unit, _animation_clock, animation_delta, float(sim.interpolation_fraction))
				_animation_elapsed[id] = 0.0
		if root.has_meta("infantry_batch") and root.get_child_count() > 0:
			root.get_child(0).visible = int(unit.get("urban_id", -1)) < 0
	_record_cpu_phase("models", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	phase_begin = Time.get_ticks_usec()
	_consume_events()
	if sync_due:
		for id in _models.keys():
			var unit : Dictionary = sim._get_unit(int(id))
			if not bool(unit.get("alive", false)):
				_models[id].queue_free()
				_models.erase(id)
				_animation_elapsed.erase(id)
				if unit.is_empty():
					_known_units.erase(id)
	_record_cpu_phase("events", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	phase_begin = Time.get_ticks_usec()
	_update_projectiles(effects_delta)
	_record_cpu_phase("projectiles", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	phase_begin = Time.get_ticks_usec()
	_update_bursts(effects_delta)
	_presentation.advance(effects_delta)
	_record_cpu_phase("bursts", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	_overlay_timer += delta
	var camera_changed : bool = not _camera_3d.global_transform.is_equal_approx(_overlay_camera_transform)
	if _overlay_timer >= 1.0 / 30.0 or camera_changed or _dragging or artillery_targeting or attack_targeting or not command_mode.is_empty():
		_update_deployment_ghosts()
		_overlay.queue_redraw()
		_overlay_timer = 0.0
		_overlay_camera_transform = _camera_3d.global_transform
	_frame_ms = lerpf(_frame_ms, (Time.get_ticks_usec() - begin) / 1000.0, 0.08)
	_render_fps = Engine.get_frames_per_second()


func _sync_units(immediate : bool = true) -> void:
	if sim == null : return
	_pending_models.clear()
	for unit in sim.units:
		var id : int = int(unit.id)
		_known_units[id] = unit
		var visible := _should_show_model(unit)
		var model : Node3D = _models.get(id)
		if model == null:
			if not visible:
				continue
			if not immediate:
				_pending_models.append(unit)
				continue
			model = _build_unit_model(unit)
		_sync_unit_model(unit, model, visible)


func _build_pending_models() -> void:
	if _pending_models.is_empty():
		return
	var deadline : int = Time.get_ticks_usec() + MODEL_BUILD_BUDGET_USEC
	for index in range(mini(MODEL_BUILDS_PER_FRAME, _pending_models.size())):
		var pending : Dictionary = _pending_models.pop_front()
		var unit : Dictionary = sim._get_unit(int(pending.id))
		if not unit.is_empty() and _should_show_model(unit):
			_sync_unit_model(unit, _build_unit_model(unit), true)
		if Time.get_ticks_usec() >= deadline:
			break


func _should_show_model(unit : Dictionary) -> bool:
	return bool(unit.alive) and not bool(unit.get("embarked", false)) and sim.is_unit_visible(unit)


func _build_unit_model(unit : Dictionary) -> Node3D:
	var id : int = int(unit.id)
	var model : Node3D = _factory.build(str(unit.type), int(unit.team))
	model.set_meta("equipment_variant", str(unit.get("equipment_variant", "")))
	model.set_meta("support_origin", str(unit.get("support_origin", "")))
	if not str(unit.get("model_id", "")).is_empty():
		model.set_meta("model_id", str(unit.model_id))
	model.name = "Unit_%d" % id
	_world.add_child(model)
	model.position = _unit_world_position(unit)
	model.rotation.y = -float(unit.facing)
	_models[id] = model
	return model


func _sync_unit_model(unit : Dictionary, model : Node3D, visible : bool) -> void:
	model.visible = visible
	if not visible:
		return
	if unit.type == "truck":
		var cargo : Array = unit.cargo
		_factory.set_missile_trailer(model, not cargo.is_empty() and cargo[0].type == "radar_aa")
	if model.has_meta("infantry_batch"):
		_factory.ground_infantry(model, _infantry_ground_height)


func _infantry_ground_height(world_point : Vector2) -> float:
	return _terrain.height_at(world_point / MAP_SCALE)


func _unit_world_position(unit : Dictionary) -> Vector3:
	var height : float = 0.0
	var domain : String = str(unit.get("domain", "ground"))
	if domain == "helicopter" and not bool(unit.get("landed", false)):
		height = 5.5 + sin(_clock * 2.0 + float(unit.id)) * 0.08
	elif domain == "plane" and not bool(unit.get("landed", false)):
		height = 13.0
	var point : Vector2 = unit.pos
	if unit.has("prev_pos"):
		point = Vector2(unit.prev_pos).lerp(unit.pos, float(sim.get("interpolation_fraction")))
	return _terrain.sample_world(point, height)


func _update_contacts() -> void:
	if sim == null : return
	for unit in sim.units:
		if unit.team == 1 and unit.alive and sim.is_unit_visible(unit):
			_contacts[int(unit.id)] = {"pos" : unit.pos, "time" : _clock}
	for id in _contacts.keys():
		if _clock - float(_contacts[id].time) > 12.0:
			_contacts.erase(id)


func _update_camera_input(delta : float) -> void:
	if get_viewport().gui_get_focus_owner() != self : return
	var direction = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) : direction.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) : direction.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) : direction.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) : direction.x += 1
	if direction != Vector2.ZERO:
		direction = direction.normalized().rotated(_yaw)
		_camera += direction * delta * 600.0 / maxf(0.7, _zoom)
		_clamp_camera()


func _clamp_camera() -> void:
	_camera = _camera.clamp(Vector2(80, 80), WORLD_SIZE - Vector2(80, 80))


func _update_camera(delta : float) -> void:
	if not is_instance_valid(_camera_3d) : return
	_camera_target = _camera_target.lerp(_camera, minf(1.0, delta * 12.0))
	var focus : Vector3 = _terrain.sample_world(_camera_target)
	var satellite : float = 1.0-smoothstep(1.05,1.82,_zoom)
	if not is_equal_approx(satellite,_satellite_amount):
		_satellite_amount = satellite
		# The overhead map keeps terrain and orders legible across the entire front.
		_view_environment.fog_density = lerpf(GROUND_VIEW_MIST, OVERHEAD_VIEW_MIST, satellite)
		if _terrain.has_method("set_satellite_amount"):
			_terrain.set_satellite_amount(satellite)
	var distance : float = 188.0 / _zoom
	var view_pitch : float = lerpf(_pitch,1.48,satellite)
	var horizontal : float = cos(view_pitch) * distance
	var offset = Vector3(sin(_yaw) * horizontal, sin(view_pitch) * distance, cos(_yaw) * horizontal)
	_camera_3d.position = focus + offset
	_camera_3d.look_at(focus, Vector3.UP)
	var step : float = delta * (float(sim.speed) if sim != null and not sim.paused else 0.0)
	_impact_shake_clock += step
	_impact_trauma = maxf(0.0, _impact_trauma - step * 2.2)
	if impact_shake_enabled and _impact_trauma > 0.001:
		var clock_value : float = _impact_shake_clock
		var shake := Vector2(sin(clock_value * 102.0) + sin(clock_value * 173.0) * 0.35, cos(clock_value * 119.0) * 0.8)
		shake -= _impact_kick_direction * exp(-clock_value * 22.0) * 0.65
		var pixel_world : float = distance * tan(deg_to_rad(_camera_3d.fov * 0.5)) * 2.0 / maxf(1.0, size.y)
		var amplitude : float = _impact_trauma * _impact_trauma
		_camera_3d.position += (_camera_3d.basis.x * shake.x + _camera_3d.basis.y * shake.y) * pixel_world * amplitude * 8.0
		_camera_3d.rotate_object_local(Vector3.BACK, sin(clock_value * 83.0) * amplitude * 0.0018)
	if _listener != null:
		_listener.global_transform = Transform3D(_camera_3d.global_transform.basis, focus + Vector3(0, 8.0, 0))


func _world_to_screen(point : Vector2) -> Vector2:
	if not is_instance_valid(_camera_3d) : return size * 0.5
	return _project_world_position(_terrain.sample_world(point))


func _project_deployment_polygon(polygon : PackedVector2Array) -> PackedVector2Array:
	var outline := PackedVector2Array()
	if polygon.size() < 3:
		return outline
	var camera_space := _camera_3d.global_transform.affine_inverse()
	var near_depth : float = -_camera_3d.near * 1.01
	var previous : Vector3 = _terrain.sample_world(polygon[-1])
	var previous_depth : float = (camera_space * previous).z
	for point in polygon:
		var vertex : Vector3 = _terrain.sample_world(point)
		var depth : float = (camera_space * vertex).z
		var inside : bool = depth <= near_depth
		if inside != (previous_depth <= near_depth):
			var fraction : float = (near_depth - previous_depth) / (depth - previous_depth)
			outline.append(_project_world_position(previous.lerp(vertex, fraction)))
		if inside:
			outline.append(_project_world_position(vertex))
		previous = vertex
		previous_depth = depth
	return outline


func _screen_to_world(point : Vector2) -> Vector2:
	if not is_instance_valid(_camera_3d) or size.x < 2.0 or size.y < 2.0 or _viewport.size.x < 2 or _viewport.size.y < 2 : return _camera
	var viewport_point : Vector2 = point * Vector2(_viewport.size) / size
	var origin : Vector3 = _camera_3d.project_ray_origin(viewport_point)
	var direction : Vector3 = _camera_3d.project_ray_normal(viewport_point)
	if direction.y >= -0.001 : return _camera
	var distance : float = (0.0 - origin.y) / direction.y
	var intersection : Vector3 = origin + direction * distance
	var residual : float = 0.0
	for iteration in range(24):
		var map_point = Vector2(intersection.x, intersection.z) / MAP_SCALE
		var height : float = _terrain.height_at(map_point)
		var next_distance : float = (height - origin.y) / direction.y
		residual = absf(next_distance - distance)
		if residual < 1e-05 : break
		distance = next_distance
		intersection = origin + direction * distance


	if residual > 0.0001:
		var near_distance : float = 0.0
		var far_distance : float = (-2.0 - origin.y) / direction.y
		for iteration in range(28):
			distance = (near_distance + far_distance) * 0.5
			intersection = origin + direction * distance
			var map_point = Vector2(intersection.x, intersection.z) / MAP_SCALE
			if intersection.y > _terrain.height_at(map_point) : near_distance = distance
			else : far_distance = distance
	return (Vector2(intersection.x, intersection.z) / MAP_SCALE).clamp(Vector2.ZERO, WORLD_SIZE)


func _gui_input(event : InputEvent) -> void:
	if not loading_complete:
		return
	if event is InputEventMouseMotion:
		_hovered_urban_id = -1
		_mouse = event.position
		_deployment.pointer_on_map = true
		if _panning:
			var before : Vector2 = _screen_to_world(event.position - event.relative)
			var after : Vector2 = _screen_to_world(event.position)
			_camera += before - after
			_clamp_camera()
		if _orbiting:
			_yaw -= event.relative.x * 0.006
			_pitch = clampf(_pitch + event.relative.y * 0.004, 0.35, 1.4)
		if _dragging : _drag_current = event.position
		var over_minimap := _minimap_frame_rect().has_point(event.position)
		mouse_default_cursor_shape = Control.CURSOR_CROSS if artillery_targeting or attack_targeting or not command_mode.is_empty() else Control.CURSOR_ARROW
		if over_minimap:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _minimap_rect().has_point(event.position) else Control.CURSOR_ARROW
		elif sim != null and mouse_default_cursor_shape == Control.CURSOR_ARROW:
			var block_id : int = sim.get_urban_block_at(_screen_to_world(event.position))
			if block_id >= 0:
				for unit in sim.get_selected():
					if int(unit.get("squad_size", 0)) > 0:
						mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
						_hovered_urban_id = block_id
						break
		return
	if not event is InputEventMouseButton : return
	grab_focus()
	var click : InputEventMouseButton = event
	_mouse = click.position
	_deployment.pointer_on_map = true
	if click.button_index == MOUSE_BUTTON_MIDDLE:
		_orbiting = click.pressed and click.alt_pressed
		_panning = click.pressed and not click.alt_pressed
		accept_event()
		return
	if click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var anchor : Vector2 = _screen_to_world(click.position)
		_zoom = clampf(_zoom * (1.16 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.16), 0.75, 15.0)
		_update_camera(1.0)
		_camera += anchor - _screen_to_world(click.position)
		_clamp_camera()
		_update_camera(1.0)
		accept_event()
		return
	if sim == null : return
	var right_press := click.button_index == MOUSE_BUTTON_RIGHT and click.pressed
	if right_press and (artillery_targeting or attack_targeting or not command_mode.is_empty()):
		var repeating := _repeat_movement_target
		cancel_targeting()
		if not repeating:
			order_cancelled.emit(GameLocale.text("목표 지정 취소"))
			accept_event()
			return
	var minimap_target := Vector2.INF
	if click.pressed and _minimap_frame_rect().has_point(click.position):
		var minimap := _minimap_rect()
		if minimap.has_point(click.position):
			var normalized : Vector2 = (click.position - minimap.position) / minimap.size
			if click.button_index == MOUSE_BUTTON_LEFT and (attack_targeting or command_mode in ["fast", "reverse"]):
				minimap_target = normalized * WORLD_SIZE
			elif click.button_index == MOUSE_BUTTON_LEFT:
				_camera = normalized * WORLD_SIZE
				_clamp_camera()
				_update_camera(1.0)
			elif right_press:
				_minimap_order_until = -1.0
				if _move_to(normalized * WORLD_SIZE, click.shift_pressed):
					_minimap_order_point = normalized
					_minimap_order_until = _clock + TacticalMapCommands.MINIMAP_FEEDBACK_TIME
		if not minimap_target.is_finite():
			accept_event()
			return
	var point : Vector2 = minimap_target if minimap_target.is_finite() else _screen_to_world(click.position)
	var aim_state : Dictionary = get_targeting_reticle_state(true) if click.pressed and not minimap_target.is_finite() else {}
	var aimed_point : Vector2 = point
	var enemy_under_reticle : bool = not aim_state.is_empty() and int(aim_state.get("target_id", -1)) >= 0 and not bool(aim_state.get("confirmed", false)) and not bool(aim_state.get("engaged", false))
	if enemy_under_reticle : aimed_point = aim_state.world_pos
	if right_press:
		var enemy_distance : float = click.position.distance_squared_to(aim_state.screen_pos) if enemy_under_reticle else INF
		var carrier : int = _deployment.boarding_target_at(sim, click.position, _project_targeting_point, enemy_distance)
		if carrier >= 0:
			transport_boarding_requested.emit(carrier)
			accept_event()
			return
		if sim.deployment_phase and _refund_at(click.position):
			order_cancelled.emit(GameLocale.text("배치 취소 · 포인트 환불"))
			selection_changed.emit()
		else :
			var enemy_id : int = int(aim_state.target_id) if enemy_under_reticle else int(_targeting_reticle._hovered_enemy(sim, click.position, _project_targeting_point).get("id", -1))
			if enemy_id >= 0 and sim.order_attack_unit(enemy_id, click.shift_pressed) > 0:
				_targeting_reticle.confirm(aim_state, _clock)
				order_issued.emit(GameLocale.text("탐지된 적에게 공격 이동"))
			else :
				_move_to(point, click.shift_pressed)
		accept_event()
	elif click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			if artillery_targeting:
				_targeting_reticle.confirm(aim_state, _clock)
				support_requested.emit(aimed_point)
				artillery_targeting = false
				accept_event()
				return
			if command_mode == "place_unit" or command_mode == "sortie":
				var kind : String = _deployment.kind
				var count : int = _deployment.count
				var aircraft_id : int = _deployment.aircraft_id
				cancel_targeting()
				if aircraft_id >= 0:
					aircraft_sortie_requested.emit(aircraft_id, point)
				else:
					unit_placement_requested.emit(kind, point, NAN, click.shift_pressed, count)
				accept_event()
				return
			if not command_mode.is_empty():
				var requested_mode : String = command_mode
				_repeat_movement_target = click.shift_pressed and requested_mode in ["fast", "reverse"]
				if not _repeat_movement_target:
					command_mode = ""
				if requested_mode == "fire" : _targeting_reticle.confirm(aim_state, _clock)
				else : _targeting_reticle.clear()
				tactical_order_requested.emit(requested_mode, aimed_point, click.shift_pressed)
				accept_event()
				return
			if attack_targeting:
				sim.order_attack(aimed_point, click.shift_pressed)
				_targeting_reticle.confirm(aim_state, _clock)
				attack_targeting = click.shift_pressed
				_repeat_movement_target = attack_targeting
				order_issued.emit(GameLocale.text("공격 이동 · 접촉 시 교전"))
				accept_event()
				return
			_drag_start = click.position
			_drag_current = click.position
			_dragging = true
		elif _dragging:
			_dragging = false
			if not click.shift_pressed : sim.clear_selection()
			var selection_rect = Rect2(_drag_start, click.position - _drag_start).abs()
			if _drag_start.distance_to(click.position) > 7:
				for unit in sim.units:
					if unit.alive and unit.team == 0 and selection_rect.has_point(_project_targeting_point(unit.pos, unit)):
						unit.selected = true
						if not int(unit.id) in sim.selected_ids : sim.selected_ids.append(int(unit.id))
			else :
				var nearest : Dictionary = {}
				var distance_squared : float = 25.0 * 25.0
				for unit in sim.units:
					if not unit.alive or unit.team != 0 : continue
					var current : float = _project_targeting_point(unit.pos, unit).distance_squared_to(click.position)
					if current < distance_squared:
						distance_squared = current
						nearest = unit
				var label_hit := distance_squared >= 12.0 * 12.0 and _select_label_group(click.position, click.shift_pressed)
				if not label_hit and not nearest.is_empty():
					sim.select_unit(int(nearest.id), click.shift_pressed)
			selection_changed.emit()
		accept_event()


func _move_to(point : Vector2, append : bool = false) -> bool:
	_targeting_reticle.clear()
	var feedback : Dictionary = TacticalMapCommands.move(sim, point, append)
	if feedback.accepted:
		order_issued.emit(feedback.text)
	else:
		order_cancelled.emit(feedback.text)
	return feedback.accepted


func _get_tooltip(at_position : Vector2) -> String:
	if loading_complete and _minimap_rect().has_point(at_position) and not (artillery_targeting or attack_targeting or not command_mode.is_empty()):
		return GameLocale.text("좌클릭으로 화면 이동 · 우클릭으로 선택 부대 이동")
	for index in range(_label_hit_groups.size() - 1, -1, -1):
		var label : Dictionary = _label_hit_groups[index]
		if Rect2(label.rect).has_point(at_position):
			return SupplyAlerts.description(label.alerts)
	return ""


func _consume_events() -> void:
	if sim == null : return
	var stream = sim.get("visual_events")
	if stream is Array:
		for event in stream:
			var id : int = int(event.get("id", 0))
			if id <= _last_event_id : continue
			_last_event_id = id
			_event(event)
	else :
		for effect in sim.effects:
			var key : String = "%s_%s_%s" % [effect.get("kind", ""), str(effect.get("pos", Vector2.ZERO)), str(effect.get("life", 0.0))]
			if _legacy_seen.has(key) : continue
			_legacy_seen[key] = true
			var kind : String = str(effect.get("kind", ""))
			if kind in ["tracer", "artillery"]:
				_event({"kind" : "shot", "pos" : effect.pos, "to" : effect.to, "team" : effect.get("team", 0), "weapon_kind" : "artillery" if kind == "artillery" else "small_arms", "travel_time" : 0.35})
			elif kind == "explosion" : _impact(effect.pos, 1.0, int(effect.get("team", 0)))
		if _legacy_seen.size() > 1024 : _legacy_seen.clear()


func _event(event : Dictionary) -> void:
	var kind : String = str(event.get("kind", ""))
	var pos : Vector2 = event.get("pos", Vector2.ZERO)
	var team : int = int(event.get("team", 0))
	if kind == "shot":
		_spawn_projectile(event)
	elif kind in ["impact", "explosion"]:
		var projectile_id : int = int(event.get("projectile_id", -1))
		if projectile_id >= 0:
			for index in range(_projectiles.size() - 1, -1, -1):
				if int(_projectiles[index].get("event_id", -2)) == projectile_id:
					_return_fx(str(_projectiles[index].type), _projectiles[index].node)
					_projectiles.remove_at(index)
					break
		if (team == 0 or sim.is_position_visible(pos)) and not bool(event.get("smoke", false)):
			var weapon : String = str(event.get("weapon_kind", "ke"))
			_blast_once(event, 1.8 if weapon in ["artillery", "bomb"] else 1.0 if weapon in ["ke", "heat", "atgm", "sam", "aam", "sead"] else 0.35)
	elif kind == "destroyed":
		if team == 0 or sim.is_position_visible(pos):
			var id : int = int(event.get("unit_id", -1))
			var lost_unit : Dictionary = _known_units.get(id, {})
			var unit_type : String = str(event.get("unit_type", lost_unit.get("type", "tank")))
			var airborne_type : bool = str(event.get("domain", lost_unit.get("domain", "ground"))) in ["plane", "helicopter"]
			var infantry : bool = UnitCatalog.squad_size(unit_type, team) > 0 or (not airborne_type and str(event.get("weapon_kind", "vehicle")) == "infantry")
			_blast_once(event, 0.3 if infantry else 2.0)
			if not infantry and not airborne_type and _models.has(id):
				var wreck : Node3D = _factory.build(unit_type, team)
				_world.add_child(wreck)
				wreck.position = _terrain.sample_world(pos)
				wreck.rotation = _models[id].rotation + Vector3(_rng.randf_range(-0.06, 0.09), 0, _rng.randf_range(-0.09, 0.09))
				_char_wreck(wreck)
				_wrecks.append(wreck)
				while _wrecks.size() > 35:
					var old : Node3D = _wrecks.pop_front()
					old.queue_free()


func _blast_once(event : Dictionary, strength : float) -> void:
	var point : Vector2 = event.get("pos", Vector2.ZERO)
	var kind : String = str(event.get("kind", "impact"))
	var target_id : int = int(event.get("unit_id" if kind == "destroyed" else "target_id", -1))
	var target : Dictionary = _known_units.get(target_id, {})
	var unit_type : String = str(target.get("type", event.get("unit_type", "")))
	var infantry_target : bool = UnitCatalog.squad_size(unit_type) > 0 or (kind == "destroyed" and str(event.get("weapon_kind", "")) == "infantry")
	var domain : String = str(event.get("target_domain", event.get("domain", target.get("domain", "ground"))))
	var landed : bool = bool(event.get("target_landed", event.get("landed", target.get("landed", false))))
	var offset : float = float(event.get("impact_height", 13.0 if domain == "plane" else 5.5 if domain == "helicopter" and not landed else 0.35))
	var event_time : float = float(event.get("sim_time", _clock))
	for index in range(_recent_blasts.size() - 1, -1, -1):
		if _clock - float(_recent_blasts[index].time) > 0.3 : _recent_blasts.remove_at(index)
	if kind != "impact":
		for recent_index in range(_recent_blasts.size() - 1, -1, -1):
			var recent : Dictionary = _recent_blasts[recent_index]
			if absf(event_time - float(recent.event_time)) > 0.15 : continue
			var matching_target : bool = target_id >= 0 and target_id == int(recent.get("target_id", -2))
			var same_point : bool = point.distance_squared_to(recent.pos) < 4.0 and (kind == "explosion" or target_id < 0 or int(recent.get("target_id", -1)) < 0)
			if not matching_target and not same_point : continue
			# Old generic explosion events carry no altitude. A specific impact or
			# destruction at the same point already provides the complete effect.
			if kind != "explosion" and absf(float(recent.offset) - offset) > 2.0 : continue
			if kind == "destroyed" and not bool(recent.get("destroyed", false)):
				recent["destroyed"] = true
				_active_blast_id = int(recent.id)
				var aftermath : Dictionary = event.duplicate()
				aftermath["aftermath"] = true
				aftermath["minor_impact"] = float(recent.strength) < 0.5
				_impact(point, strength, int(event.get("team", 0)), offset, sim.terrain_at(point) if infantry_target else "metal", aftermath)
				_active_blast_id = 0
			return
	_blast_serial += 1
	_recent_blasts.append({"id" : _blast_serial, "pos" : point, "time" : _clock, "event_time" : event_time, "strength" : strength, "offset" : offset, "target_id" : target_id, "destroyed" : kind == "destroyed"})
	while _recent_blasts.size() > 64 : _recent_blasts.pop_front()
	_active_blast_id = _blast_serial
	var surface : String = sim.terrain_at(point)
	if not infantry_target and (kind == "destroyed" or (bool(event.get("hit", false)) and not target.is_empty())):
		surface = "metal"
	_impact(point, strength, int(event.get("team", 0)), offset, surface, event)
	_active_blast_id = 0


func _spawn_projectile(event : Dictionary) -> void:
	if _projectiles.size() > 180 : return
	var weapon : String = str(event.get("weapon_kind", "small_arms"))
	var style : String = str(event.get("projectile_style", ""))
	var ballistic_shell : bool = style == "shell"
	var is_missile : bool = weapon in ["atgm", "sam", "aam", "sead", "heat"] and not ballistic_shell
	var type : String = "missile" if is_missile else "shell" if ballistic_shell or weapon in ["artillery", "bomb"] else "tracer"
	var from : Vector2 = event.get("pos", Vector2.ZERO)
	var to : Vector2 = event.get("to", from)
	var a : Vector3 = _terrain.sample_world(from, 0.7)
	var b : Vector3 = _terrain.sample_world(to, 0.4)
	var unit_id : int = int(event.get("unit_id", -1))
	# A rocket keeps its launch endpoint as the target moves.
	var target_id : int = -1 if style == "rocket" else int(event.get("target_id", -1))
	var muzzle_direction : Vector3 = (b - a).normalized()
	if _models.has(unit_id) and _models[unit_id].visible:
		if weapon == "artillery" and event.has("elevation"):
			_factory.set_artillery_firing_pose(_models[unit_id], float(event.elevation), float(event.get("turret_facing", from.angle_to_point(to))), _animation_clock)
		a = _factory.get_muzzle_position(_models[unit_id])
		muzzle_direction = _factory.get_muzzle_direction(_models[unit_id])
		_factory.trigger_recoil(_models[unit_id], 0.18 if weapon in ["ke", "artillery"] else 0.04)
	if int(_known_units.get(unit_id, {}).get("urban_id", -1)) >= 0:
		a = _garrison_firing_position(_known_units[unit_id], b)
	if _known_units.has(target_id):
		b = _unit_world_position(_known_units[target_id]) + Vector3(0, 0.5, 0)
		if int(_known_units[target_id].get("urban_id", -1)) >= 0:
			b = _garrison_firing_position(_known_units[target_id], a)
	var node : MeshInstance3D = _take_fx(type)
	node.position = a
	node.visible = _effect_visible(int(event.get("team", 0)), from)
	if a.distance_squared_to(b) > 1e-05 : node.look_at(b, Vector3.UP)
	var travel : float = maxf(0.12, float(event.get("travel_time", 0.35)))
	var arc_world : float = maxf(5.0, a.distance_to(b) * 0.22) if weapon == "artillery" else 0.0
	if weapon == "artillery" and event.has("elevation"):
		var horizontal : float = Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		arc_world = maxf(0.5, (horizontal * tan(clampf(float(event.elevation), 0.0, deg_to_rad(75.0))) - (b.y - a.y)) / PI)
	_projectiles.append({"node" : node, "type" : type, "weapon" : weapon, "a" : a, "b" : b, "start_offset" : Vector2(a.x, a.z) - from * MAP_SCALE, "end_offset" : Vector2(b.x, b.z) - to * MAP_SCALE, "elapsed" : 0.0, "travel" : travel, "team" : int(event.get("team", 0)), "target_id" : target_id, "trail" : 0.0, "event_id" : int(event.get("id", -1)), "arc_height" : float(event.get("arc_height", 0.0)), "arc_world" : arc_world, "had_live" : false, "live_age" : -1.0, "live_prev_point" : from, "live_point" : from})
	if int(event.get("team", 0)) == 0 or sim.is_position_visible(from):
		if _clock - float(_recent_muzzles.get(unit_id, -1.0)) > 0.06:
			var screen_direction := _project_world_position(a + muzzle_direction) - _project_world_position(a)
			_add_burst("muzzle" if _effect_sprites.has_effect("muzzle") else "flash", a, 0.09, 0.6 if is_missile else 0.45, Vector3.ZERO, int(event.get("team", 0)), 0, {"muzzle_rotation" : -screen_direction.angle()})
			_recent_muzzles[unit_id] = _clock
		if weapon in ["ke", "artillery"] or ballistic_shell:
			_add_burst("smoke", a, 0.8, 0.6, Vector3(0.07, 0.4, 0), int(event.get("team", 0)))
			_presentation.flash(a, 0.8, int(event.get("team", 0)), true)


func _update_projectiles(delta : float) -> void:
	var live_by_id : Dictionary = {}
	if sim != null and sim.get("projectiles") is Array:
		for live in sim.projectiles : live_by_id[int(live.id)] = live
	for index in range(_projectiles.size() - 1, -1, -1):
		var projectile : Dictionary = _projectiles[index]
		projectile.elapsed += delta
		var fraction : float = clampf(float(projectile.elapsed) / float(projectile.travel), 0.0, 1.0)
		var live : Dictionary = live_by_id.get(int(projectile.event_id), {})
		var lost_guidance : bool = bool(live.get("guidance_lost", false))
		if projectile.type == "missile" and not lost_guidance and _known_units.has(projectile.target_id):
			var target : Dictionary = _known_units[projectile.target_id]
			if target.alive:
				var visual_target : Vector3 = _garrison_firing_position(target, projectile.a) if int(target.get("urban_id", -1)) >= 0 else _unit_world_position(target) + Vector3(0, 0.5, 0)
				projectile.b = visual_target
				projectile.end_offset = Vector2(visual_target.x, visual_target.z) - Vector2(target.pos) * MAP_SCALE
		if not live.is_empty():
			projectile.had_live = true
			var endpoint : Vector2 = live.get("to", Vector2(projectile.b.x, projectile.b.z) / MAP_SCALE)
			projectile.b.x = endpoint.x * MAP_SCALE
			projectile.b.z = endpoint.y * MAP_SCALE
		var position : Vector3 = Vector3(projectile.a).lerp(projectile.b, fraction)
		if projectile.weapon == "artillery" : position.y += sin(fraction * PI) * float(projectile.arc_world)
		elif projectile.type == "missile" : position.y += sin(fraction * PI) * 1.2
		if not live.is_empty():
			if not is_equal_approx(float(live.get("age", 0)), float(projectile.live_age)):
				projectile.live_prev_point = projectile.live_point
				projectile.live_point = live.get("pos", projectile.live_point)
				projectile.live_age = float(live.get("age", 0))
			var live_point : Vector2 = Vector2(projectile.live_prev_point).lerp(projectile.live_point, float(sim.interpolation_fraction))
			position.x = live_point.x * MAP_SCALE
			position.z = live_point.y * MAP_SCALE
			var visual_offset : Vector2 = Vector2(projectile.get("start_offset", Vector2.ZERO)) * (1.0 - fraction) + Vector2(projectile.get("end_offset", Vector2.ZERO)) * fraction
			position.x += visual_offset.x
			position.z += visual_offset.y
		var node : MeshInstance3D = projectile.node
		node.position = position
		node.visible = projectile.team == 0 or sim.is_position_visible(Vector2(position.x, position.z) / MAP_SCALE)
		var direction : Vector3 = Vector3(projectile.b) - position
		if projectile.weapon == "artillery":
			direction = Vector3(projectile.b) - Vector3(projectile.a) + Vector3.UP * cos(fraction * PI) * PI * float(projectile.arc_world)
		if direction.length_squared() > 1e-05:
			node.look_at(position + direction.normalized(), Vector3.UP)
		projectile.trail += delta
		if projectile.type == "missile" and float(projectile.trail) > 0.09 and node.visible:
			projectile.trail = 0.0
			_add_burst("smoke", position, 1.6, 0.24, Vector3(0.05, 0.18, 0.015), int(projectile.team))
		if (live.is_empty() and fraction >= 1.0) or (not live.is_empty() and float(projectile.elapsed) > float(live.get("max_age", 40.0)) + 0.2):
			_return_fx(str(projectile.type), node)
			_projectiles.remove_at(index)


func _garrison_firing_position(unit : Dictionary, towards : Vector3) -> Vector3:
	var layouts : Dictionary = _terrain.get_meta("building_layouts", {})
	var block_id : int = int(unit.get("urban_id", -1))
	var slot : int = int(unit.get("urban_slot", 0))
	var blocks : Array = sim.get_urban_blocks() if sim != null else []
	if block_id >= 0 and block_id < blocks.size():
		var members : Array = blocks[block_id].get("member_buildings", [])
		var aliases : Dictionary = _terrain.get_meta("building_aliases", {})
		var best_anchor : Vector3 = Vector3.ZERO
		var best_dist : float = INF
		var found : bool = false
		for bid in members:
			var lid : int = int(aliases.get(int(bid), int(bid)))
			var candidate : Dictionary = layouts.get(lid, {})
			if candidate.is_empty() : continue
			var anchor : Vector3 = RuralBuildings.occupancy_anchor(candidate, towards, slot)
			var d : float = anchor.distance_squared_to(towards)
			if d < best_dist:
				best_dist = d
				best_anchor = anchor
				found = true
		if found : return best_anchor
	var layout : Dictionary = layouts.get(block_id, {})
	if layout.is_empty() : return _unit_world_position(unit) + Vector3(0, 0.5, 0)
	return RuralBuildings.occupancy_anchor(layout, towards, slot)


func _effect_visible(team : int, point : Vector2) -> bool:
	return team == 0 or sim == null or sim.is_position_visible(point)


func _impact(point : Vector2, strength : float, team : int, height_offset : float = 0.35, surface : String = "", event : Dictionary = {}) -> void:
	var position : Vector3 = _terrain.sample_world(point, height_offset)
	if surface.is_empty() : surface = sim.terrain_at(point) if sim != null else "open"
	strength = clampf(strength, 0.1, 2.6)
	var weapon : String = str(event.get("weapon_kind", ""))
	var infantry : bool = weapon == "infantry"
	var minor : bool = infantry or weapon in ["small_arms", "autocannon"] or strength < 0.5
	var airborne : bool = height_offset >= 1.0
	var wreck : bool = str(event.get("kind", "")) == "destroyed" and not infantry
	var metal : bool = surface == "metal"
	var artillery : bool = weapon in ["artillery", "bomb"]
	var detail : int = 0 if quality_mode == "low" else 2 if quality_mode == "high" and _zoom >= 1.8 else 1
	var dust_kind : int = 1 if surface in ["road", "urban", "metal", "bridge"] else 0
	if surface == "water" and height_offset < 1.0:
		position.y = maxf(position.y, float(_terrain_profile_data.get("water_y", Terrain3D.WATER_HEIGHT)) + 0.18)
		if not minor : _kick_impact(point, strength * 0.7, team)
		for index in range(1 if minor else 2 + detail):
			var direction : Vector3 = Vector3(cos(index * 2.4), 0, sin(index * 2.4))
			_add_burst("splash", position + Vector3.UP * 0.1, 0.7 if minor else 1.6, (0.35 if minor else 0.9) * strength, direction * 0.4 + Vector3.UP * (0.7 + strength * 0.8), team, 2, {"delay" : index * 0.025, "stretch" : Vector3(0.85, 1.7, 1), "gravity" : 1.1, "priority" : 2})
		return
	if minor:
		if not airborne:
			_add_burst("dust", position, 0.55, 0.55 * strength, Vector3(0.05, 0.17, 0), team, dust_kind, {"stretch" : Vector3(1.3, 0.8, 1)})
		if not infantry and (metal or weapon == "autocannon"):
			_add_burst("core", position, 0.065, 0.28 * strength, Vector3.ZERO, team)
			for index in range(1 + detail):
				_add_burst("spark", position, 0.18 + _rng.randf() * 0.12, 0.025, Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(0.6, 1.7), _rng.randf_range(-1.6, 1.6)), team, 0, {"gravity" : 7.0})
		return
	var armor_result : Dictionary = event.get("armor_result", {})
	var stopped : bool = metal and weapon == "ke" and not armor_result.is_empty() and not bool(armor_result.get("effective", true))
	if stopped:
		_presentation.flash(position, strength * 0.35, team)
		_add_burst("core", position, 0.075, 0.6 * strength, Vector3.ZERO, team)
		_add_burst("smoke", position, 1.0, 0.35 * strength, Vector3(0.1, 0.3, 0.03), team, 0, {"delay" : 0.04, "tint" : Color("c1c3be"), "priority" : 2})
		for index in range(2 + detail * 2):
			_add_burst("spark", position, 0.22 + _rng.randf() * 0.22, 0.03, Vector3(_rng.randf_range(-4, 4), _rng.randf_range(1, 3), _rng.randf_range(-4, 4)), team, 0, {"gravity" : 8.0})
		return
	var magnitude : float = strength * clampf(0.85 + float(event.get("he", 3.0)) * 0.035, 0.9, 1.3)
	if wreck:
		var fresh_flash : bool = not bool(event.get("aftermath", false)) or bool(event.get("minor_impact", false))
		_destruction_burst(point, position, magnitude, team, detail, airborne, fresh_flash)
		return
	_kick_impact(point, magnitude, team)
	if not bool(event.get("aftermath", false)):
		_presentation.flash(position, magnitude, team)
		_add_burst("core", position + Vector3.UP * 0.1, 0.16, 1.85 * magnitude, Vector3.ZERO, team)
		_add_burst("flash", position + Vector3.UP * 0.3, 0.82 if artillery else 0.72, (1.9 if artillery else 1.2) * magnitude, Vector3(0, 0.5, 0), team, 0, {"heat" : 2.0, "roll" : _rng.randf_range(-0.2, 0.2), "stretch" : Vector3(1.15, 1.12, 1), "priority" : 3})
		for index in range(detail):
			var lobe_offset := Vector3(_rng.randf_range(-0.45, 0.45), 0.2 + index * 0.18, _rng.randf_range(-0.45, 0.45)) * magnitude
			_add_burst("flash", position + lobe_offset, 0.5 + index * 0.08, magnitude * 0.78, Vector3(lobe_offset.x * 0.8, 0.8, lobe_offset.z * 0.8), team, 0, {"delay" : 0.025 + index * 0.035, "heat" : 1.6, "roll" : _rng.randf_range(-0.6, 0.6), "priority" : 2})
		if not airborne:
			_presentation.scorch(point, magnitude, team)
			var ground_position : Vector3 = _terrain.sample_world(point, 0.045)
			var ground_right : Vector3 = _terrain.sample_world(point + Vector2(3, 0)) - _terrain.sample_world(point - Vector2(3, 0))
			var ground_forward : Vector3 = _terrain.sample_world(point + Vector2(0, 3)) - _terrain.sample_world(point - Vector2(0, 3))
			var ground_normal : Vector3 = ground_forward.cross(ground_right).normalized()
			if ground_normal.length_squared() < 0.5 : ground_normal = Vector3.UP
			var ground_rotation : Vector3 = Basis(Quaternion(Vector3.UP, ground_normal)).get_euler()
			_add_burst("blast_wave", ground_position, 0.34, magnitude * (2.7 if artillery else 2.0), Vector3.ZERO, team, dust_kind, {"rotation" : ground_rotation, "priority" : 2})
			var spread : float = _rng.randf() * TAU
			for index in range(2 + detail):
				var angle : float = spread + index * TAU / float(2 + detail)
				var outward := Vector3(cos(angle), 0, sin(angle))
				_add_burst("dust", position + outward * 0.25, 1.6 + _rng.randf() * 0.6, (0.85 if artillery else 0.6) * magnitude, outward * magnitude * _rng.randf_range(0.65, 1.2) + Vector3.UP * 0.18, team, dust_kind, {"delay" : index * 0.025, "stretch" : Vector3(1.6, 0.6, 1), "priority" : 1})
			if artillery and detail > 0:
				for index in range(detail + 1):
					var angle : float = spread + index * 2.4
					_add_burst("dust", position, 0.7 + _rng.randf() * 0.3, magnitude * 0.45, Vector3(cos(angle) * 0.75, 2.4 + _rng.randf(), sin(angle) * 0.75) * magnitude, team, dust_kind, {"stretch" : Vector3(0.65, 1.65, 1), "gravity" : 3.0, "drag" : 0.4})
		for index in range(3 + detail * 3):
			var angle : float = _rng.randf() * TAU
			var velocity := Vector3(cos(angle) * _rng.randf_range(1.2, 3.2), _rng.randf_range(1.8, 3.8), sin(angle) * _rng.randf_range(1.2, 3.2)) * magnitude
			_add_burst("spark" if metal or airborne else "debris", position, _rng.randf_range(0.45, 1.0), _rng.randf_range(0.028, 0.055) * sqrt(magnitude), velocity * 1.2, team, 0, {"gravity" : 7.5, "drag" : 0.5, "floor" : position.y - height_offset + 0.08})
	if not artillery:
		_add_burst("fire", position + Vector3.UP * 0.15, 0.45, 0.35 * magnitude, Vector3(0.02, 0.35, 0), team, 0, {"delay" : 0.03, "heat" : 1.2, "stretch" : Vector3(0.8, 1.35, 1), "priority" : 2})
	for index in range(1 + detail):
		var drift := Vector3(0.13 + _rng.randf_range(-0.06, 0.06), 0.38 + index * 0.18, 0.055)
		var smoke_tint := Color("a59c87") if artillery and dust_kind == 0 else Color("b5b3ab")
		_add_burst("smoke", position + Vector3(_rng.randf_range(-0.35, 0.35), 0.3 + index * 0.2, _rng.randf_range(-0.35, 0.35)) * magnitude, 3.8 + index * 0.35, 0.6 * magnitude, drift, team, 0, {"delay" : 0.15 + index * 0.16, "tint" : smoke_tint, "roll" : _rng.randf_range(-0.5, 0.5), "priority" : 2})


func _destruction_burst(point : Vector2, position : Vector3, magnitude : float, team : int, detail : int, airborne : bool, fresh_flash : bool) -> void:
	if fresh_flash:
		_kick_impact(point, magnitude, team)
		_presentation.flash(position, magnitude, team)
		_add_burst("core", position, 0.12, 1.35 * magnitude, Vector3.ZERO, team)
	_add_burst("flash", position + Vector3.UP * 0.22, 0.54, 1.12 * magnitude, Vector3(0.08, 0.65, 0.02), team, 0, {
		"delay" : 0.0 if fresh_flash else 0.07, "heat" : 1.1, "tint" : Color("ffcf9b"),
		"stretch" : Vector3(0.95, 1.22, 1.0), "roll" : _rng.randf_range(-0.28, 0.28), "priority" : 3,
	})
	if not airborne:
		if fresh_flash:
			_presentation.scorch(point, magnitude, team)
		_add_burst("fire", position + Vector3.UP * 0.16, 5.6, 0.54 * magnitude, Vector3.ZERO, team, 0, {
			"delay" : 0.14, "heat" : 0.9, "tint" : Color("ffd6a8"), "stretch" : Vector3(0.8, 1.22, 1.0), "priority" : 3,
		})
	var drift := Vector3(_rng.randf_range(0.14, 0.32), 0.0, _rng.randf_range(0.05, 0.17))
	for index in range(2 + detail):
		var plume_offset := Vector3(_rng.randf_range(-0.3, 0.3), 0.2 + index * 0.12, _rng.randf_range(-0.3, 0.3))
		var plume_velocity := drift * (1.0 + float(index) * 0.28) + Vector3.UP * (0.56 + index * 0.14)
		var plume_tint := Color("57524b") if index == 0 else Color("716a61")
		_add_burst("smoke", position + plume_offset * magnitude, (4.0 if airborne else 6.6) + index * 0.5, (0.65 + index * 0.1) * magnitude, plume_velocity, team, 0, {
			"delay" : 0.1 + index * 0.23, "tint" : plume_tint, "roll" : _rng.randf_range(-0.7, 0.7), "stretch" : Vector3(1.0, 1.33, 1.0), "priority" : 3 if index == 0 else 2,
		})
	var ground_height : float = _terrain.sample_world(point, 0.08).y
	for index in range(detail * 4):
		var direction : float = _rng.randf() * TAU
		var outward := Vector3(cos(direction), 0, sin(direction))
		var velocity : Vector3 = outward * _rng.randf_range(1.3, 3.7) + Vector3.UP * _rng.randf_range(1.7, 4.3)
		var fragment : String = "spark" if index % 3 == 0 else "debris"
		_add_burst(fragment, position + outward * 0.24, _rng.randf_range(0.38, 0.95), _rng.randf_range(0.055, 0.085), velocity, team, 0, {
			"delay" : _rng.randf_range(0.04, 0.12), "gravity" : 8.7, "drag" : 0.32, "floor" : ground_height,
		})


func _sync_smoke_clouds() -> void:
	if sim == null : return
	var active : Dictionary = {}
	for smoke in sim.smokes:
		var point : Vector2 = smoke.pos
		var key : String = "%d_%d_%d" % [roundi(point.x), roundi(point.y), int(smoke.team)]
		active[key] = true
		var visible : bool = int(smoke.team) == 0 or sim.is_position_visible(point)
		if not _smoke_clouds.has(key):
			if not visible or _smoke_clouds.size() >= 12 : continue
			var rng = RandomNumberGenerator.new()
			rng.seed = key.hash()
			var nodes : Array[MeshInstance3D] = []
			var material : ShaderMaterial = _fx_materials.screen_smoke.duplicate()
			var radius : float = float(smoke.radius) * MAP_SCALE
			for index in range(9):
				var offset = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * radius * 0.65
				var node : MeshInstance3D = _take_fx("screen_smoke")
				node.position = _terrain.sample_world(point) + Vector3(offset.x, rng.randf_range(1.8, 4.5), offset.y)
				node.scale = Vector3.ONE * radius * rng.randf_range(0.65, 0.9)
				node.rotation.z = rng.randf() * TAU
				node.material_override = material
				nodes.append(node)
			_smoke_clouds[key] = {"nodes" : nodes, "material" : material}
		if _smoke_clouds.has(key):
			var cloud : Dictionary = _smoke_clouds[key]
			cloud.material.set_shader_parameter("cloud_opacity", minf(1.0, float(smoke.life) / 3.0) * 0.65)
			for node in cloud.nodes : node.visible = visible
	for key in _smoke_clouds.keys():
		if active.has(key) : continue
		for node in _smoke_clouds[key].nodes : _return_fx("screen_smoke", node)
		_smoke_clouds.erase(key)


func _add_burst(type : String, position : Vector3, life : float, scale_value : float, velocity : Vector3, team : int = 0, surface_kind : int = 0, settings : Dictionary = {}) -> void:
	if type in ["spark", "debris"] and quality_mode == "low" : return
	var priority : int = int(settings.get("priority", 4 if type == "core" else 3 if type == "flash" else 2 if type in ["smoke", "fire"] else 1 if type in ["dust", "splash"] else 0))
	var budget : int = _effect_budget()
	if _bursts.size() >= budget:
		var reusable : int = -1
		for index in range(_bursts.size()):
			if int(_bursts[index].get("priority", 0)) < priority and (reusable < 0 or int(_bursts[index].get("priority", 0)) < int(_bursts[reusable].get("priority", 0))):
				reusable = index
		if reusable < 0 : return
		_return_fx(str(_bursts[reusable].type), _bursts[reusable].node)
		_bursts.remove_at(reusable)
	var node : MeshInstance3D = _take_fx(type)
	node.position = position
	var stretch : Vector3 = settings.get("stretch", Vector3.ONE)
	var delay : float = maxf(0.0, float(settings.get("delay", 0.0)))
	node.scale = stretch * scale_value
	node.rotation = settings.get("rotation", Vector3.ZERO)
	node.visible = delay <= 0.0 and _effect_visible(team, Vector2(position.x, position.z) / MAP_SCALE)
	if _effect_sprites.has_effect(type):
		if type == "muzzle":
			node.material_override.set_shader_parameter("sprite_rotation", float(settings.get("muzzle_rotation", 0.0)))
		else:
			node.material_override.set_shader_parameter("tint", settings.get("tint", Color.WHITE))
			node.material_override.set_shader_parameter("sprite_roll", float(settings.get("roll", 0.0)))
			node.material_override.set_shader_parameter("heat", float(settings.get("heat", 0.0)))
		_effect_sprites.update(node, type, 0.0, life)
	elif type in ["dust", "splash", "core", "blast_wave"]:
		node.material_override.set_shader_parameter("progress", 0.0)
		node.material_override.set_shader_parameter("variation", _rng.randf() * 19.0)
		if type != "core" : node.material_override.set_shader_parameter("surface_kind", surface_kind)
	if type == "debris":
		node.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
	var visibility_point := Vector2(position.x, position.z) / MAP_SCALE
	if _active_blast_id > 0 and not _recent_blasts.is_empty() and int(_recent_blasts.back().id) == _active_blast_id:
		visibility_point = _recent_blasts.back().pos
	_bursts.append({"node" : node, "type" : type, "life" : life, "max_life" : life, "scale" : scale_value, "stretch" : stretch, "velocity" : velocity, "blast_id" : _active_blast_id, "team" : team, "visibility_point" : visibility_point, "delay" : delay, "gravity" : float(settings.get("gravity", 6.0 if type == "spark" else 0.0)), "drag" : float(settings.get("drag", 1.2 if type == "dust" else 0.0)), "floor" : float(settings.get("floor", -INF)), "priority" : priority})


func _update_bursts(delta : float) -> void:
	var observed_origins : Dictionary = {}
	for index in range(_bursts.size() - 1, -1, -1):
		var burst : Dictionary = _bursts[index]
		var node : MeshInstance3D = burst.node
		var step : float = delta
		if float(burst.delay) > 0.0:
			var waiting : float = minf(step, float(burst.delay))
			burst.delay -= waiting
			step -= waiting
			if float(burst.delay) > 0.0:
				node.visible = false
				continue
		burst.life -= step
		node.position += Vector3(burst.velocity) * step
		burst.velocity += Vector3.DOWN * float(burst.gravity) * step
		if float(burst.drag) > 0.0:
			var drag_target := Vector3(0.1, 0.08, 0.025) if burst.type == "dust" else Vector3.ZERO
			burst.velocity = Vector3(burst.velocity).lerp(drag_target, minf(1.0, step * float(burst.drag)))
		if int(burst.get("team", 0)) == 0:
			node.visible = true
		else :
			var origin : Vector2 = burst.get("visibility_point", Vector2(node.position.x, node.position.z) / MAP_SCALE)
			if not observed_origins.has(origin) : observed_origins[origin] = _effect_visible(1, origin)
			node.visible = observed_origins[origin]
		var ratio : float = clampf(float(burst.life) / float(burst.max_life), 0, 1)
		var age : float = 1.0 - ratio
		var stretch : Vector3 = burst.get("stretch", Vector3.ONE)
		if _effect_sprites.has_effect(str(burst.type)):
			_effect_sprites.update(node, str(burst.type), float(burst.max_life) - float(burst.life), float(burst.max_life))
		if burst.type in ["dust", "splash"]:
			node.material_override.set_shader_parameter("progress", age)
			node.scale = stretch * float(burst.scale) * (0.55 + (1.0 - pow(ratio, 2.0)) * 1.7)
		elif burst.type == "blast_wave":
			node.material_override.set_shader_parameter("progress", age)
		elif burst.type == "core":
			node.material_override.set_shader_parameter("progress", age)
			node.scale = stretch * float(burst.scale) * (0.5 + age * 0.65)
		elif burst.type == "flash":
			node.scale = stretch * float(burst.scale) * (0.72 + (1.0 - exp(-age * 8.0)) * 0.48)
		elif burst.type == "smoke":
			node.scale = stretch * float(burst.scale) * (0.65 + sqrt(age) * 1.35)
			if not _effect_sprites.has_effect("smoke") : node.transparency = 1.0 - ratio * 0.65
		elif burst.type == "fire":
			node.scale = stretch * float(burst.scale) * (0.7 + sin(age * 11.0) * 0.05) * minf(1.0, ratio * 3.0)
		elif burst.type == "spark":
			var direction : Vector3 = burst.velocity
			if direction.length_squared() > 0.01:
				node.look_at(node.position + direction, Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP)
			node.transparency = age
		elif burst.type == "debris":
			node.rotate_x(step * 5.0)
			node.rotate_z(step * 3.0)
			node.scale = stretch * float(burst.scale) * minf(1.0, ratio * 4.0)
		if float(burst.life) <= 0 or node.position.y < float(burst.floor):
			_return_fx(str(burst.type), node)
			_bursts.remove_at(index)


func _make_fx(type : String) -> MeshInstance3D:
	if not _fx_meshes.has(type):
		var mesh : Mesh
		if _effect_sprites.has_effect(type):
			mesh = _effect_sprites.make_mesh(type)
		elif type in ["screen_smoke", "dust", "splash", "core"]:
			mesh = QuadMesh.new()
		elif type == "blast_wave":
			var ground := PlaneMesh.new()
			ground.size = Vector2(2.0, 2.0)
			mesh = ground
		elif type in ["debris", "spark"]:
			var chip := BoxMesh.new()
			chip.size = Vector3(1.4, 0.65, 1.0) if type == "debris" else Vector3(0.45, 0.45, 3.5)
			mesh = chip
		elif type in ["tracer", "missile", "shell"]:
			mesh = BattlePresentation.projectile_mesh(type)
		else :
			var sphere = SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			sphere.radial_segments = 8
			sphere.rings = 4
			mesh = sphere
		_fx_meshes[type] = mesh
	if not _fx_materials.has(type):
		if _effect_sprites.has_effect(type):
			_fx_materials[type] = _effect_sprites.make_material(type)
		elif type in ["tracer", "missile", "shell"]:
			_fx_materials[type] = _fx_meshes[type].surface_get_material(0)
		elif type in ["dust", "splash", "core", "blast_wave"]:
			var material := ShaderMaterial.new()
			material.shader = BLAST_CORE_SHADER if type == "core" else BLAST_WAVE_SHADER if type == "blast_wave" else DUST_SHADER
			if type == "splash" : material.render_priority = 1
			_fx_materials[type] = material
		elif type == "screen_smoke":
			var material = ShaderMaterial.new()
			material.shader = load("res://shaders/battlefield_smoke.gdshader")
			_fx_materials[type] = material
		else :
			var material = StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = {"tracer" : Color("ffe49a"), "missile" : Color("ffe2a0"), "shell" : Color("f9c87a"), "flash" : Color("fff5c1"), "fire" : Color("f2912f"), "smoke" : Color("4c4a42"), "spark" : Color("ffdb88"), "debris" : Color("51493b")} [type]
			if type not in ["smoke", "debris"]:
				material.emission_enabled = true
				material.emission = material.albedo_color
				material.emission_energy_multiplier = 2.0
			elif type == "smoke":
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.albedo_color.a = 0.55
			_fx_materials[type] = material
	var node = MeshInstance3D.new()
	node.mesh = _fx_meshes[type]
	node.material_override = _fx_materials[type].duplicate() if _effect_sprites.has_effect(type) or type in ["dust", "splash", "core", "blast_wave"] else _fx_materials[type]
	if _effect_sprites.has_effect(type) : node.set_meta("original_effect", type)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_root.add_child(node)
	return node


func _take_fx(type : String) -> MeshInstance3D:
	var node : MeshInstance3D
	if not _fx_pool[type].is_empty() : node = _fx_pool[type].pop_back()
	else : node = _make_fx(type)
	node.visible = true
	node.rotation = Vector3.ZERO
	node.scale = Vector3.ONE
	node.transparency = 0.0
	return node


func _return_fx(type : String, node : MeshInstance3D) -> void:
	node.visible = false
	if type == "screen_smoke" : node.material_override = _fx_materials.screen_smoke
	_fx_pool[type].append(node)


func _char_wreck(node : Node) -> void:
	if node.has_meta("crew_batch"):
		var crew : MultiMeshInstance3D = node.get_meta("crew_batch")
		crew.multimesh.visible_instance_count = 0
		crew.visible = false
	if node is MeshInstance3D:
		if not _fx_materials.has("wreck"):
			var material = StandardMaterial3D.new()
			material.albedo_color = Color("302c27")
			material.metallic = 0.2
			material.roughness = 0.88
			_fx_materials["wreck"] = material
		node.material_override = _fx_materials.wreck
	for child in node.get_children() : _char_wreck(child)


func _build_minimap() -> void:
	var atlas : Texture2D = preload("res://scripts/tactical_terrain_atlas.gd").texture(str(_terrain_profile_data.get("id","")))
	if atlas != null:
		_minimap_texture = atlas
		return
	if bool(_terrain_profile_data.get("native_profile", false)):
		var shore = _terrain.get("shoreline")
		if shore != null and shore.cover_texture != null:
			var cover : Image = shore.cover_texture.get_image()
			if cover.is_compressed() : cover.decompress()
			cover.resize(300, 200, Image.INTERPOLATE_BILINEAR)
			var image = Image.create(300, 200, false, Image.FORMAT_RGB8)
			for y in range(200):
				for x in range(300):
					var point = Vector2((x + 0.5) / 300.0 * WORLD_SIZE.x, (y + 0.5) / 200.0 * WORLD_SIZE.y)
					var features : Color = cover.get_pixel(x, y)
					var color : Color = Color("71856c").lerp(Color("344b3d"), features.r * 0.8)
					color = color.lerp(Color("a8a595"), features.b * 0.68)
					color = color.lerp(Color("b1a48d"), features.g * 0.86)
					if shore.distance_at(point) < 0.0 : color = Color("587d87")
					image.set_pixel(x, y, color)
			_minimap_texture = ImageTexture.create_from_image(image)
			return
		var texture = load(str(_terrain_profile_data.terrain_path)) as Texture2D
		if texture != null:
			var native_image : Image = texture.get_image()
			if native_image.is_compressed() : native_image.decompress()
			native_image.resize(300, 200, Image.INTERPOLATE_LANCZOS)
			_minimap_texture = ImageTexture.create_from_image(native_image)
			return
	var image = Image.create(150, 100, false, Image.FORMAT_RGB8)
	for y in range(100):
		for x in range(150):
			var point = Vector2((x + 0.5) / 150.0 * WORLD_SIZE.x, (y + 0.5) / 100.0 * WORLD_SIZE.y)
			var terrain : String = Rules.terrain_at(point)
			var color : Color = {"water" : Color("477076"), "forest" : Color("344a2d"), "urban" : Color("99977d"), "road" : Color("9b9374"), "bridge" : Color("b8b18f")}.get(terrain, Color("697858"))
			image.set_pixel(x, y, color)
	_minimap_texture = ImageTexture.create_from_image(image)


func _minimap_rect() -> Rect2:
	var width : float = clampf(size.x * 0.11, 156.0, 180.0)
	return Rect2(Vector2(12, size.y - width * 2.0 / 3.0 - 12), Vector2(width, width * 2.0 / 3.0))


func _minimap_frame_rect() -> Rect2:
	var rect := _minimap_rect()
	return Rect2(rect.position - Vector2(5, 23), rect.size + Vector2(10, 28))


func _draw_overlay(canvas : Control) -> void:
	if not loading_complete or sim == null or _camera_3d == null : return
	var phase_begin : int = Time.get_ticks_usec()
	var mission_markers := MissionObjectiveOverlay.markers(sim.get_mission_status())
	_draw_frontline_overlay(canvas)
	var overlay_view : Array = [_camera_3d.global_transform,_camera_3d.get_camera_projection(),size]
	if _satellite_amount > 0.48:
		_deployment.draw_sector_map(canvas, sim, _world_to_screen, overlay_view, _font_bold, false, _label_hit_groups)
	else:
		_deployment.draw_zones(canvas, sim, _world_to_screen, overlay_view, _font_bold, false, _project_deployment_polygon)
	_draw_urban_overlays(canvas)
	_record_cpu_phase("overlay_frontline", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	phase_begin = Time.get_ticks_usec()
	var selected_count : int = sim.get_selected().size()
	var labels : Array[Dictionary] = []
	var label_buckets : Dictionary = {}
	var selection_lines = PackedVector2Array()
	var move_lines = PackedVector2Array()
	var attack_lines = PackedVector2Array()
	for unit in sim.units:
		if not unit.alive or not sim.is_unit_visible(unit) : continue
		if unit.selected and unit.has("queued_orders"):
			TacticalMapCommands.draw_queued_route(canvas, unit, _project_targeting_point, OVERLAY_FRIENDLY, 1.0, selected_count == 1)
		var model : Node3D = _models.get(int(unit.id))
		var world_pos : Vector3 = model.position if is_instance_valid(model) else _unit_world_position(unit)
		if _camera_3d.is_position_behind(world_pos) : continue
		var point := _project_world_position(world_pos + Vector3(0, 1.0, 0))
		if not Rect2(Vector2(-60, -40), size + Vector2(120, 80)).has_point(point) : continue
		var color : Color = OVERLAY_FRIENDLY if unit.team == 0 else OVERLAY_ENEMY
		var selected : bool = bool(unit.selected)
		var concealed : bool = int(unit.team) == 0 and sim.is_unit_concealed(unit)
		if selected:
			var ground : Vector2 = _project_world_position(world_pos) if str(unit.get("domain", "ground")) == "ground" else _world_to_screen(unit.pos)
			var marker_radius : float = clampf(_zoom * 8.0, 10, 30)
			_append_ring(selection_lines, ground, marker_radius)
			if selected_count <= 2 and show_optics:
				_draw_sight_outline(canvas, unit)
			if unit.pos.distance_to(unit.target) > 20:
				var target : Vector2 = _world_to_screen(unit.target)
				var route_lines : PackedVector2Array = attack_lines if unit.order == "attack" else move_lines
				var route : PackedVector2Array = unit.get("path", PackedVector2Array())
				if str(unit.get("domain", "ground")) == "ground" and not route.is_empty():
					var previous : Vector2 = ground
					for waypoint in route:
						var projected : Vector2 = _world_to_screen(waypoint)
						_append_dashes(route_lines, previous, projected)
						previous = projected
				else:
					_append_dashes(route_lines, ground, target)
				_append_ring(selection_lines, target, 5.0, 2)

		var alerts := SupplyAlerts.levels(unit)
		if _zoom < 7.0 or selected or alerts != Vector3i.ZERO:
			var full_name : String = str(unit.get("display_name", unit.type))
			var cargo_title : String = _friendly_cargo_title(unit)
			if not cargo_title.is_empty() : full_name += " · " + cargo_title
			if str(unit.get("urban_state", "")) == "garrisoned" : full_name += " · 주둔"
			if concealed : full_name += " · 은신 중"
			full_name = GameLocale.text(full_name)
			var title : String = _unit_short_title(unit) if _zoom < 2.0 else full_name
			if _zoom < 2.0 and not cargo_title.is_empty() : title += " · " + cargo_title
			if _zoom < 2.0 and concealed : title += " · 은신 중"
			title = GameLocale.text(title)
			var hp : float = clampf(float(unit.hp) / maxf(0.1, float(unit.max_hp)), 0, 1)
			var group_index : int = -1
			var key = Vector3i.ZERO
			var grouped : bool = false
			if _zoom <= GROUPED_LABEL_MAX_ZOOM:
				var cell : Vector2i = Vector2i(floori(point.x / 72.0), floori(point.y / 42.0))
				if not _label_family_ids.has(full_name) : _label_family_ids[full_name] = _label_family_ids.size() * 4
				var family : int = int(_label_family_ids[full_name]) + int(unit.team) * 2 + (1 if selected else 0)
				key = Vector3i(cell.x, cell.y, family)
				grouped = true
				for offset in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var neighbour : Vector2i = cell + offset
					for candidate in label_buckets.get(Vector3i(neighbour.x, neighbour.y, family), []):
						if labels[candidate].ids.size() < 4 and Vector2(labels[candidate].point).distance_squared_to(point) <= 64.0 * 64.0:
							group_index = int(candidate)
							break
					if group_index >= 0 : break
			if group_index >= 0:
				labels[group_index].ids.append(int(unit.id))
				labels[group_index].hp += hp
				labels[group_index].stress = bool(labels[group_index].stress) or float(unit.suppression) > 0.3
				labels[group_index].alerts = Vector3i(labels[group_index].alerts).max(alerts)
			else :
				var record = {"point" : point, "title" : title, "color" : color, "selected" : selected, "hp" : hp, "stress" : float(unit.suppression) > 0.3, "kind" : str(unit.type), "ids" : [int(unit.id)], "team" : int(unit.team), "alerts": alerts}
				labels.append(record)
				if grouped:
					if not label_buckets.has(key) : label_buckets[key] = []
					label_buckets[key].append(labels.size() - 1)
	for label in labels:
		var count : int = label.ids.size()
		label.hp /= float(count)
		if count > 1 : label.title += " ×%d" % count
		var title : String = label.title
		if not _text_width_cache.has(title):
			_text_width_cache[title] = _font_bold.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, UNIT_LABEL_FONT_SIZE).x
		label.width = float(_text_width_cache[title]) + SupplyAlerts.width(label.alerts)
		label.rect = Rect2(Vector2(label.point) + Vector2(-float(label.width) * 0.5 - 20, -28), Vector2(float(label.width) + 40, 20))
	if _zoom <= GROUPED_LABEL_MAX_ZOOM:
		_space_unit_labels(canvas, labels)
	_label_hit_groups = labels
	_record_cpu_phase("overlay_collect", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	var detail_begin : int = Time.get_ticks_usec()
	if not attack_lines.is_empty() : canvas.draw_multiline(attack_lines, Color(GOLD, 0.45), -1.0, false)
	if not move_lines.is_empty() : canvas.draw_multiline(move_lines, Color(BLUE, 0.45), -1.0, false)
	if not selection_lines.is_empty() : canvas.draw_multiline(selection_lines, Color(BLUE, 0.8), -1.0, false)
	if not mission_markers.is_empty():
		var occupied : Array[Rect2] = [_minimap_frame_rect().grow(3.0)]
		for label in labels:
			var rect : Rect2 = label.rect
			occupied.append(Rect2(rect.position, rect.size + Vector2(0, 4)).grow(3.0))
		MissionObjectiveOverlay.draw_terrain(canvas, mission_markers, _project_objective_point, _font, occupied)
	_record_cpu_phase("overlay_marks", (Time.get_ticks_usec() - detail_begin) / 1000.0)
	detail_begin = Time.get_ticks_usec()


	var health_background = PackedVector2Array()
	var health_blue = PackedVector2Array()
	var health_red = PackedVector2Array()
	var health_low = PackedVector2Array()
	var low_supplies := PackedVector2Array()
	var empty_supplies := PackedVector2Array()
	var badge_background = PackedVector2Array()
	var selected_background = PackedVector2Array()
	var badge_edges = PackedVector2Array()
	var selected_edges = PackedVector2Array()
	var friendly_accents = PackedVector2Array()
	var enemy_accents = PackedVector2Array()
	for label in labels:
		var rect : Rect2 = label.rect
		var background_lines : PackedVector2Array = selected_background if bool(label.selected) else badge_background
		background_lines.append(rect.position + Vector2(0, 10))
		background_lines.append(rect.position + Vector2(rect.size.x, 10))
		var edges : PackedVector2Array = selected_edges if bool(label.selected) else badge_edges
		var top_right := Vector2(rect.end.x, rect.position.y)
		var bottom_left := Vector2(rect.position.x, rect.end.y)
		for corner in [rect.position, top_right, top_right, rect.end, rect.end, bottom_left, bottom_left, rect.position]:
			edges.append(corner)
		var accents : PackedVector2Array = friendly_accents if int(label.team) == 0 else enemy_accents
		accents.append(rect.position + Vector2(2, 2))
		accents.append(rect.position + Vector2(2, 18))
	if not badge_background.is_empty():
		canvas.draw_multiline(badge_background, Color(OVERLAY_PANEL, 0.94), 20.0, false)
		canvas.draw_multiline(badge_edges, OVERLAY_LINE, 1.0, false)
	if not selected_background.is_empty():
		canvas.draw_multiline(selected_background, OVERLAY_SELECTED, 20.0, false)
		canvas.draw_multiline(selected_edges, OVERLAY_AMBER, 1.0, false)
	if not friendly_accents.is_empty():
		canvas.draw_multiline(friendly_accents, OVERLAY_FRIENDLY, 2.0, false)
	if not enemy_accents.is_empty():
		canvas.draw_multiline(enemy_accents, OVERLAY_ENEMY, 2.0, false)
	for label in labels:
		var rect : Rect2 = label.rect
		var color : Color = label.color
		_draw_glyph(canvas, rect.position + Vector2(11, 10), label.kind, color)
		if label.alerts != Vector3i.ZERO:
			var first_icon := Vector2(rect.end.x - SupplyAlerts.width(label.alerts) + 4, rect.position.y + 9)
			SupplyAlerts.append_glyphs(label.alerts, first_icon, low_supplies, empty_supplies)
		var first : Vector2 = rect.position + Vector2(0, 21.5)
		health_background.append(first)
		health_background.append(first + Vector2(rect.size.x, 0))
		var health : PackedVector2Array = health_low if float(label.hp) <= 0.35 else health_red if int(label.team) == 1 else health_blue
		health.append(first)
		health.append(first + Vector2(rect.size.x * float(label.hp), 0))
		if label.stress : canvas.draw_circle(rect.end + Vector2(5, -8), 3.0, OVERLAY_AMBER)
	if not health_background.is_empty() : canvas.draw_multiline(health_background, Color(OVERLAY_PANEL, 0.85), 3.0, false)
	if not health_blue.is_empty() : canvas.draw_multiline(health_blue, OVERLAY_FRIENDLY, 3.0, false)
	if not health_red.is_empty() : canvas.draw_multiline(health_red, OVERLAY_ENEMY, 3.0, false)
	if not health_low.is_empty() : canvas.draw_multiline(health_low, OVERLAY_AMBER, 3.0, false)
	SupplyAlerts.draw_glyphs(canvas, low_supplies, empty_supplies)
	_record_cpu_phase("overlay_label_shapes", (Time.get_ticks_usec() - detail_begin) / 1000.0)
	detail_begin = Time.get_ticks_usec()
	for label in labels:
		var rect : Rect2 = label.rect
		_draw_cached_text(canvas, label.title, rect.position + Vector2(23, 14), _font_bold, UNIT_LABEL_FONT_SIZE, OVERLAY_INK)
	_record_cpu_phase("overlay_label_text", (Time.get_ticks_usec() - detail_begin) / 1000.0)
	_record_cpu_phase("overlay_units", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	phase_begin = Time.get_ticks_usec()
	for id in _contacts:
		var contact : Dictionary = _contacts[id]
		var current : Dictionary = _known_units.get(id, {})
		if not current.is_empty() and current.alive and sim.is_unit_visible(current) : continue
		if _clock - float(contact.time) < 0.4 : continue
		var point : Vector2 = _world_to_screen(contact.pos)
		canvas.draw_arc(point, 10, 0, TAU, 24, Color(RED, 0.2), 1, true)
		canvas.draw_string(_font, point + Vector2(-4, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(RED, 0.6))
	_record_cpu_phase("overlay_contacts", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	phase_begin = Time.get_ticks_usec()
	_draw_minimap(canvas, mission_markers)
	_record_cpu_phase("overlay_minimap", (Time.get_ticks_usec() - phase_begin) / 1000.0)
	if _dragging and _drag_start.distance_to(_drag_current) > 5:
		var rect = Rect2(_drag_start, _drag_current - _drag_start).abs()
		canvas.draw_rect(rect, Color(BLUE, 0.12))
		canvas.draw_rect(rect, Color(BLUE, 0.9), false, 1)
	var reticle : Dictionary = get_targeting_reticle_state()
	if command_mode in ["place_unit","sortie"]:
		if _pointer_has_preview():
			var point : Vector2 = _screen_to_world(_mouse)
			var preview : Dictionary = _deployment.preview(sim, point, _clock, command_mode == "sortie")
			_deployment.draw_preview(canvas, preview, _mouse, _world_to_screen, _font_bold, Callable())
	elif not reticle.is_empty():
		_targeting_reticle.draw(canvas, reticle, _font, Rect2(Vector2.ZERO, size))
	elif _pointer_has_preview() and (artillery_targeting or attack_targeting or not command_mode.is_empty()):
		var color : Color = GOLD if artillery_targeting or command_mode in ["fire", "smoke"] else BLUE
		canvas.draw_arc(_mouse, 26 if artillery_targeting else 15, 0, TAU, 36, color, 1.2, true)
		canvas.draw_line(_mouse - Vector2(35, 0), _mouse + Vector2(35, 0), Color(color, 0.6), 1)
		canvas.draw_line(_mouse - Vector2(0, 35), _mouse + Vector2(0, 35), Color(color, 0.6), 1)
		if command_mode == "place_sam":
			var caption : String = GameLocale.text("미사일 진지 배치")
			var label_size := Vector2(_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14, 22)
			var label_pos : Vector2 = (_mouse + Vector2(15, 15)).clamp(Vector2.ZERO, (size - label_size).max(Vector2.ZERO))
			canvas.draw_rect(Rect2(label_pos, label_size), Color("182622eb"))
			canvas.draw_string(_font, label_pos + Vector2(7, 15), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, BLUE)


func get_targeting_reticle_state(force : bool = false) -> Dictionary:
	if sim == null or _dragging or _panning or _orbiting or _minimap_frame_rect().has_point(_mouse) : return {}
	if not command_mode.is_empty() and command_mode != "fire" : return {}
	if not Rect2(Vector2.ZERO, size).has_point(_mouse) : return {}
	if force : _targeting_reticle.invalidate_status()
	var mode : String = _targeting_reticle.aiming_mode(artillery_targeting, attack_targeting, command_mode)
	return _targeting_reticle.state(sim, _mouse, _screen_to_world(_mouse), _project_targeting_point, mode, _clock)


func cancel_targeting() -> void:
	_repeat_movement_target = false
	artillery_targeting = false
	attack_targeting = false
	command_mode = ""
	_targeting_reticle.clear()
	_deployment.clear()
	for ghost in _ghosts:
		ghost.visible = false


func begin_unit_placement(kind : String, count : int = 1) -> void:
	cancel_targeting()
	command_mode = "place_unit"
	_deployment.kind = kind
	_deployment.count = count
	_dragging = false


func get_placement_kind() -> String:
	return _deployment.kind if command_mode == "place_unit" else ""


func get_placement_count() -> int:
	return _deployment.count if command_mode == "place_unit" else 0


func begin_aircraft_sortie(unit_id : int) -> void:
	cancel_targeting()
	command_mode = "sortie"
	_deployment.aircraft_id = unit_id
	_dragging = false


func _pointer_has_preview() -> bool:
	return _deployment.pointer_on_map and not _panning and not _orbiting and Rect2(Vector2.ZERO, size).has_point(_mouse) and not _minimap_frame_rect().has_point(_mouse)


func _refund_at(point : Vector2) -> bool:
	for label in _label_hit_groups:
		if int(label.team) == 0 and Rect2(label.rect).has_point(point):
			for id in label.ids:
				if sim.refund_deployment(int(id)):
					return true
			return false
	return _deployment.refund_nearest(sim, point, _world_to_screen)


func _update_deployment_ghosts() -> void:
	if command_mode != "place_unit" or not _pointer_has_preview():
		for ghost in _ghosts:
			ghost.visible = false
		return
	var kind : String = _deployment.kind
	var carrier : String = sim.get_transport_type(kind)
	var visual_kind : String = kind if carrier.is_empty() else carrier
	var ghost_kind : String = kind if kind == "radar_aa" else visual_kind
	if _ghost_kind != ghost_kind:
		for ghost in _ghosts:
			ghost.visible = false
			ghost.queue_free()
		_ghosts.clear()
		_ghost_kind = ghost_kind
	var point : Vector2 = _screen_to_world(_mouse)
	var preview : Dictionary = _deployment.preview(sim, point, _clock, false)
	var points : PackedVector2Array = preview.points
	var tint : Color = DeploymentOverlay.VALID if preview.ready else DeploymentOverlay.INVALID
	_ghost_material.albedo_color = Color(tint, 0.68)
	_ghost_material.emission = tint
	while _ghosts.size() < points.size():
		var ghost : Node3D = _factory.build(visual_kind, 0)
		if kind == "radar_aa":
			_factory.set_missile_trailer(ghost, true)
		_world.add_child(ghost)
		for part in ghost.find_children("*", "GeometryInstance3D", true, false):
			part.material_override = _ghost_material
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghosts.append(ghost)
	for i in range(_ghosts.size()):
		var ghost : Node3D = _ghosts[i]
		ghost.visible = i < points.size()
		if ghost.visible:
			var height : float = 0.05 if str(sim.catalog[kind].domain) != "helicopter" else 5.5
			ghost.position = _terrain.sample_world(points[i], height)
			ghost.rotation.y = -sim.deployment_facing(point)


func _project_targeting_point(point : Vector2, unit : Dictionary = {}) -> Vector2:
	var world : Vector3 = _terrain.sample_world(point, 0.2) if unit.is_empty() else _unit_world_position(unit) + Vector3(0, 0.35, 0)
	if _camera_3d.is_position_behind(world) : return Vector2(INF, INF)
	return _project_world_position(world)


func _project_world_position(point : Vector3) -> Vector2:
	return _camera_3d.unproject_position(point) * size / Vector2(_viewport.size)


func _append_ring(lines : PackedVector2Array, center : Vector2, radius : float, stride : int = 1) -> void:
	if center.x + radius < 0 or center.y + radius < 0 or center.x - radius > size.x or center.y - radius > size.y : return
	for index in range(0, 32, stride):
		lines.append(center + _ring_directions[index] * radius)
		lines.append(center + _ring_directions[index + stride] * radius)


func _append_dashes(lines : PackedVector2Array, from : Vector2, to : Vector2) -> void:
	var difference : Vector2 = to - from
	var first_t : float = 0.0
	var last_t : float = 1.0
	if absf(difference.x) > 1e-05:
		var first : float = (-10.0 - from.x) / difference.x
		var last : float = (size.x + 10.0 - from.x) / difference.x
		first_t = maxf(first_t, minf(first, last))
		last_t = minf(last_t, maxf(first, last))
	elif from.x < -10 or from.x > size.x + 10 : return
	if absf(difference.y) > 1e-05:
		var first : float = (-10.0 - from.y) / difference.y
		var last : float = (size.y + 10.0 - from.y) / difference.y
		first_t = maxf(first_t, minf(first, last))
		last_t = minf(last_t, maxf(first, last))
	elif from.y < -10 or from.y > size.y + 10 : return
	if first_t > last_t : return
	to = from + difference * last_t
	from += difference * first_t
	var distance : float = from.distance_to(to)
	if distance < 0.1 : return
	var direction : Vector2 = (to - from) / distance
	for index in range(ceili(distance / 14.0)):
		var first : float = float(index) * 14.0
		lines.append(from + direction * first)
		lines.append(from + direction * minf(distance, first + 7.0))


func _draw_cached_text(canvas : Control, title : String, baseline : Vector2, font : Font, font_size : int, color : Color) -> void:
	title = GameLocale.text(title)
	var key : String = str(font_size) + ":" + str(font.get_instance_id()) + ":" + title
	if not _text_run_cache.has(key):
		var line = TextLine.new()
		line.add_string(title, font, font_size)
		_text_run_cache[key] = line
	var line : TextLine = _text_run_cache[key]
	line.draw(canvas.get_canvas_item(), baseline - Vector2(0, line.get_line_ascent()), color)


func _space_unit_labels(canvas : Control, labels : Array[Dictionary]) -> void:
	var occupied : Dictionary = {}
	const CELL := Vector2(96, 32)
	const HEALTH_BAR_HEIGHT := 3.0
	for label in labels:
		var origin : Rect2 = label.rect
		var rect : Rect2 = origin
		var footprint := Rect2(origin.position, origin.size + Vector2(0, HEALTH_BAR_HEIGHT))
		var row_height : float = footprint.size.y + 2.0
		var max_y : float = maxf(2.0, size.y - footprint.size.y - 2.0)
		var first : Vector2i
		var last : Vector2i
		for step in [0, -1, 1, -2, 2, -3, 3, -4, 4]:
			rect.position.y = clampf(origin.position.y + step * row_height, 2.0, max_y)
			footprint.position = rect.position
			var padded : Rect2 = footprint.grow(1.0)
			first = Vector2i((padded.position / CELL).floor())
			last = Vector2i((padded.end / CELL).floor())
			var collides := false
			for y in range(first.y, last.y + 1):
				for x in range(first.x, last.x + 1):
					for other : Rect2 in occupied.get(Vector2i(x, y), []):
						if padded.intersects(other):
							collides = true
							break
					if collides:
						break
				if collides:
					break
			if not collides:
				break
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var cell := Vector2i(x, y)
				if not occupied.has(cell):
					occupied[cell] = []
				occupied[cell].append(footprint)
		if rect.position != origin.position:
			var anchor : Vector2 = label.point
			var edge : Vector2 = anchor.clamp(rect.position, rect.end)
			canvas.draw_line(anchor, edge, Color(label.color, 0.65), 1.2, true)
			canvas.draw_circle(anchor, 2.1, label.color)
			label.rect = rect


func _select_label_group(point : Vector2, additive : bool = false) -> bool:
	for index in range(_label_hit_groups.size() - 1, -1, -1):
		var label : Dictionary = _label_hit_groups[index]
		if int(label.team) != 0 or not Rect2(label.rect).has_point(point) : continue
		var deselect : bool = additive
		for id in label.ids:
			var unit : Dictionary = _known_units.get(int(id), {})
			if not bool(unit.get("selected", false)) : deselect = false
		for id in label.ids:
			var unit : Dictionary = _known_units.get(int(id), {})
			if unit.is_empty() or not unit.alive or unit.team != 0 : continue
			if bool(unit.selected) == deselect:
				sim.select_unit(int(id), true)
		return true
	return false


func _friendly_cargo_title(unit : Dictionary) -> String:
	if int(unit.team) != 0 or not bool(unit.transport) or unit.cargo.is_empty() : return ""
	var passenger : Dictionary = unit.cargo[0]
	if unit.cargo.size() > 1:
		return (GameLocale.text(" · %d개 부대 탑승") % unit.cargo.size()).trim_prefix(" · ")
	if str(passenger.get("mission_role", "")) == "engineer":
		return GameLocale.text("공병 작업반")
	var definition : Dictionary = sim.get_unit_definition(str(passenger.get("type", "infantry")))
	return GameLocale.text(str(definition.get("short_name", "보병")) + " 탑승")


func _unit_short_title(unit : Dictionary) -> String:
	var explicit : String = str(unit.get("short_name", ""))
	if not explicit.is_empty() : return GameLocale.text(explicit)
	var title : String = str(unit.get("display_name", ""))
	if not title.is_empty() : return GameLocale.text(title).get_slice(" ", 0)
	return GameLocale.text(_short_name(str(unit.type), int(unit.team)))


func _short_name(kind : String, team : int = 0) -> String:
	if sim == null:
		return kind
	var definition : Dictionary = sim.get_unit_definition(kind)
	if team == 1:
		var red : Dictionary = definition.get("red_variant", {})
		return str(red.get("short_name", definition.get("red_name", kind)))
	return str(definition.get("short_name", definition.get("name", kind)))


func _draw_glyph(canvas : Control, pos : Vector2, kind : String, color : Color) -> void:
	if kind in ["tank", "k1", "reserve_tank", "xk1_trial"] : canvas.draw_arc(pos, 5.5, 0, TAU, 14, color, -1.0, false)
	elif kind == "field_engineers":
		canvas.draw_polyline(PackedVector2Array([pos + Vector2(-5, 3), pos + Vector2(-5, -2), pos + Vector2(5, -2), pos + Vector2(5, 3)]), color, 1.4, true)
		canvas.draw_line(pos + Vector2(0, -2), pos + Vector2(0, 3), color, 1.4)
	elif kind == "support_tank":
		canvas.draw_arc(pos, 5.5, 0, TAU, 14, color, 1.0, true)
		canvas.draw_circle(pos, 1.8, color)
	elif kind == "heavy_transport":
		canvas.draw_rect(Rect2(pos - Vector2(6, 4), Vector2(12, 6)), color, false, 1.2)
		for x in [-3, 3]: canvas.draw_circle(pos + Vector2(x, 3), 1.5, color)
	elif kind == "scout_helicopter":
		canvas.draw_line(pos + Vector2(-6, -4), pos + Vector2(6, -4), color, 1.5)
		canvas.draw_line(pos + Vector2(0, -4), pos, color, 1.2)
		canvas.draw_arc(pos + Vector2(0, 2), 3, 0, TAU, 12, color, 1.2, true)
	elif kind == "light_infantry":
		canvas.draw_polyline(PackedVector2Array([pos + Vector2(-5, 2), pos + Vector2(0, -3), pos + Vector2(5, 2)]), color, 1.6, true)
	elif kind == "mg_team":
		canvas.draw_line(pos + Vector2(-6, -1), pos + Vector2(6, -1), color, 1.7)
		canvas.draw_polyline(PackedVector2Array([pos + Vector2(-2, 4), pos + Vector2(1, -1), pos + Vector2(4, 4)]), color, 1.3, true)
	elif kind == "command":
		canvas.draw_line(pos - Vector2(5, 0), pos + Vector2(5, 0), color, 1.5)
		canvas.draw_line(pos - Vector2(0, 5), pos + Vector2(0, 5), color, 1.5)
		canvas.draw_arc(pos, 6, 0, TAU, 14, color, -1.0, false)
	elif kind in ["supply", "fob"]:
		canvas.draw_line(pos - Vector2(5, 0), pos + Vector2(5, 0), color, 2)
		canvas.draw_line(pos - Vector2(0, 5), pos + Vector2(0, 5), color, 2)
	elif kind in ["artillery", "towed_artillery"] : canvas.draw_circle(pos, 3.0, color)
	elif kind in ["atgm", "towed_at"]:
		canvas.draw_polyline(PackedVector2Array([pos + Vector2(-5, 4), pos + Vector2(0, -5), pos + Vector2(5, 4)]), color, 1.2, true)
	elif kind in ["plane", "fighter", "sead"]:
		canvas.draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -6), pos + Vector2(6, 4), pos, pos + Vector2(-6, 4)]), color)
	elif kind == "aa":
		canvas.draw_arc(pos + Vector2(0, 4), 6, PI, TAU, 12, color, 1.3, true)
		canvas.draw_line(pos + Vector2(-2, 2), pos + Vector2(1, -4), color, 1.4)
		canvas.draw_line(pos + Vector2(1, 2), pos + Vector2(4, -4), color, 1.4)
	elif kind == "radar_aa":
		canvas.draw_line(pos + Vector2(-5, 4), pos + Vector2(4, -5), color, 1.6)
		canvas.draw_polyline(PackedVector2Array([pos + Vector2(-1, -4), pos + Vector2(4, -5), pos + Vector2(3, 0)]), color, 1.6, true)
		canvas.draw_line(pos + Vector2(-6, 5), pos + Vector2(1, 5), color, 1.4)
	else :
		canvas.draw_line(pos - Vector2(5, 4), pos + Vector2(5, 4), color, 1)
		canvas.draw_line(pos + Vector2(5, -4), pos + Vector2(-5, 4), color, 1)


func _draw_frontline_overlay(canvas : Control) -> void:
	_frontline_overlay.sync(sim.get_frontline_state())
	if _frontline_overlay.texture == null : return
	if not is_instance_valid(_frontline_surface):
		_frontline_surface = _frontline_overlay.make_ground_surface(_terrain.sample_world)
		_world.add_child(_frontline_surface)
	var territory_material : StandardMaterial3D = _frontline_surface.material_override
	territory_material.albedo_color = Color(1,1,1,lerpf(0.68,0.20,clampf(_satellite_amount,0.0,1.0)))
	var projection_key : Array = ["battlefield", _camera_3d.global_transform, _camera_3d.get_camera_projection(), size, _viewport.size]
	_frontline_overlay.draw_frontline(canvas, _project_frontline_point, 1.55, projection_key)
	_deployment.draw_entries(canvas, sim, _world_to_screen, _font, Rect2(Vector2.ZERO, size))


func _project_frontline_point(point : Vector2) -> Vector2:
	var ground : Vector3 = _frontline_overlay.ground_at(point)
	if _camera_3d.is_position_behind(ground) : return Vector2(INF, INF)
	return _project_world_position(ground)


func _project_objective_point(point : Vector2) -> Vector2:
	var ground : Vector3 = _terrain.sample_world(point)
	if _camera_3d.is_position_behind(ground): return Vector2.INF
	return _project_world_position(ground)


func _draw_sight_outline(canvas : Control, unit : Dictionary) -> void:
	var points : PackedVector2Array = _get_sight_outline(unit)
	var border = PackedVector2Array()
	for point in points : border.append(_world_to_screen(point))
	canvas.draw_polyline(border, Color(BLUE, 0.55), 1.4, true)


func _get_sight_outline(unit : Dictionary) -> PackedVector2Array:
	var id : int = int(unit.id)
	var cached : Dictionary = _sight_outline_cache.get(id, {})
	if cached.is_empty() or _clock - float(cached.time) > 0.4:
		var points = PackedVector2Array()
		var radius : float = float(unit.get("optics", 200.0))
		var center : Vector2 = unit.pos
		for index in range(73):
			var direction = Vector2.from_angle(float(index % 72) / 72.0 * TAU)
			var endpoint : Vector2 = (center + direction * radius).clamp(Vector2.ZERO, WORLD_SIZE)
			if not sim.has_unit_los(unit, endpoint):
				var near_fraction : float = 0.0
				var far_fraction : float = 1.0
				for step in range(6):
					var fraction : float = (near_fraction + far_fraction) * 0.5
					if sim.has_unit_los(unit, center.lerp(endpoint, fraction)):
						near_fraction = fraction
					else :
						far_fraction = fraction
				endpoint = center.lerp(endpoint, near_fraction)
			points.append(endpoint)
		cached = {"time" : _clock, "points" : points}
		_sight_outline_cache[id] = cached
	return cached.points


func _draw_urban_overlays(canvas : Control) -> void:
	if _clock - _urban_overlay_updated > 0.2:
		_urban_overlay_updated = _clock
		_urban_overlay_cache.clear()
		var visible_blocks : Dictionary = {}
		for unit in sim.units:
			if not unit.alive or not sim.is_unit_visible(unit) : continue
			var occupied : bool = int(unit.get("urban_id", -1)) >= 0
			var block_id : int = int(unit.get("urban_id", -1))
			if block_id < 0 : block_id = int(unit.get("urban_target_id", -1))
			if block_id >= 0:
				if not visible_blocks.has(block_id) : visible_blocks[block_id] = {"team" : int(unit.team), "count" : 0, "pending" : 0, "blue" : 0, "red" : 0, "selected" : false}
				if occupied:
					visible_blocks[block_id].team = int(unit.team)
					visible_blocks[block_id].count += 1
					visible_blocks[block_id]["blue" if int(unit.team) == 0 else "red"] += 1
				else :
					visible_blocks[block_id].pending += 1
				visible_blocks[block_id].selected = bool(visible_blocks[block_id].selected) or bool(unit.selected)
		var blocks : Array = sim.get_urban_blocks()
		if _hovered_urban_id >= 0 and not visible_blocks.has(_hovered_urban_id):
			visible_blocks[_hovered_urban_id] = {"team" : 0, "count" : 0, "pending" : 0, "blue" : 0, "red" : 0, "selected" : true}
		for block_id in visible_blocks:
			if int(block_id) >= blocks.size() : continue
			var block : Dictionary = blocks[int(block_id)]
			var record : Dictionary = visible_blocks[block_id]
			record["polygon"] = block.polygon
			record["member_polygons"] = block.get("member_polygons", [])
			record["building_count"] = int(block.get("building_count", 1))
			record["position"] = block.pos
			record["capacity"] = int(block.get("capacity", 4))
			_urban_overlay_cache.append(record)
	for record in _urban_overlay_cache:
		var anchor : Vector2 = _world_to_screen(record.position)
		if not Rect2(Vector2(-40, -40), size + Vector2(80, 80)).has_point(anchor) : continue
		var contested : bool = int(record.blue) > 0 and int(record.red) > 0
		var color : Color = GOLD if contested else BLUE if int(record.team) == 0 else RED
		var border = PackedVector2Array()
		for point in record.polygon : border.append(_world_to_screen(point))
		if border.size() < 3 : continue
		var is_focused : bool = bool(record.selected)
		if is_focused:
			canvas.draw_colored_polygon(border, Color(color, 0.11))
			for mpoly in record.get("member_polygons", []):
				var mb = PackedVector2Array()
				for pt in mpoly : mb.append(_world_to_screen(pt))
				if mb.size() >= 3:
					mb.append(mb[0])
					canvas.draw_polyline(mb, Color(color, 0.55), 1.0, true)
		border.append(border[0])
		canvas.draw_polyline(border, Color(color, 0.9 if is_focused else 0.5), 2.0 if is_focused else 1.5, true)
		var b_count : int = int(record.get("building_count", 1))
		var prefix : String = "구획(%d동) " % b_count if b_count > 1 else "구획 "
		var text : String = (prefix + "주둔 %d/%d" if int(record.count) > 0 else prefix + "진입 %d/%d") % [int(record.count), int(record.capacity)]
		if int(record.count) == 0 : text = (prefix + "진입 %d/%d") % [int(record.pending), int(record.capacity)]
		if contested : text = prefix + "시가 교전"
		text = GameLocale.text(text)
		var pill_w : float = clampf(float(text.length()) * 7.2 + 16.0, 68.0, 148.0)
		canvas.draw_rect(Rect2(anchor + Vector2(-pill_w * 0.5, -9), Vector2(pill_w, 18)), Color(0.025, 0.055, 0.045, 0.9))
		_draw_cached_text(canvas, text, anchor + Vector2(-pill_w * 0.5 + 6.0, 4), _font, 10, color)


func _draw_minimap(canvas : Control, mission_markers : Array[Dictionary]) -> void:
	var rect : Rect2 = _minimap_rect()
	var frame := _minimap_frame_rect()
	canvas.draw_rect(frame, OVERLAY_PANEL)
	var header := Rect2(frame.position + Vector2.ONE, Vector2(frame.size.x - 2.0, rect.position.y - frame.position.y - 4.0))
	canvas.draw_rect(header, OVERLAY_HEADER)
	canvas.draw_texture_rect(_minimap_texture, rect, false, Color("cedadb"))
	_frontline_overlay.draw_territory(canvas, rect, 0.9)
	_deployment.draw_sector_map(canvas, sim, func(p : Vector2) -> Vector2: return rect.position + p / WORLD_SIZE * rect.size, [rect], _font, true)
	_frontline_overlay.draw_frontline(canvas, func (point : Vector2) -> Vector2 : return rect.position + point / WORLD_SIZE * rect.size, 0.85, ["minimap", rect])
	_deployment.draw_entries(canvas, sim, func(p : Vector2) -> Vector2: return rect.position + p / WORLD_SIZE * rect.size, _font, rect, true)
	var selected := PackedVector2Array()
	for unit in sim.units:
		if not unit.alive or not sim.is_unit_visible(unit):
			continue
		var marker : Vector2 = rect.position + Vector2(unit.pos) / WORLD_SIZE * rect.size
		if unit.team == 0:
			if unit.selected and unit.has("queued_orders"):
				TacticalMapCommands.draw_queued_route(canvas, unit, func(p : Vector2) -> Vector2: return rect.position + p / WORLD_SIZE * rect.size, OVERLAY_FRIENDLY, 1.0, false, true)
			canvas.draw_rect(Rect2(marker - Vector2(2, 2), Vector2(4, 4)), OVERLAY_FRIENDLY)
			if unit.selected:
				selected.append(marker)
		else:
			canvas.draw_circle(marker, 2.2, OVERLAY_ENEMY, true, -1.0, true)
	MissionObjectiveOverlay.draw_minimap(canvas, mission_markers, rect, WORLD_SIZE)
	if _minimap_outline.is_empty() or ((_camera_3d.global_transform != _minimap_outline_transform or size != _minimap_outline_size) and _clock - _minimap_outline_time >= 0.1):
		_minimap_outline.clear()
		for point in [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y), Vector2.ZERO] : _minimap_outline.append(_screen_to_world(point))
		_minimap_outline_transform = _camera_3d.global_transform
		_minimap_outline_size = size
		_minimap_outline_time = _clock
	var visible = PackedVector2Array()
	for point in _minimap_outline : visible.append(rect.position + point / WORLD_SIZE * rect.size)
	canvas.draw_polyline(visible, Color(OVERLAY_PANEL, 0.9), 3.0, true)
	canvas.draw_polyline(visible, OVERLAY_INK, 1.0, true)
	for marker in selected:
		canvas.draw_rect(Rect2(marker - Vector2(3.5, 3.5), Vector2(7, 7)), OVERLAY_AMBER, false, 1.0)
	TacticalMapCommands.draw_minimap_destination(canvas, rect, _minimap_order_point, _minimap_order_until - _clock, OVERLAY_AMBER)
	canvas.draw_rect(rect, OVERLAY_LINE, false, 1.0)
	canvas.draw_rect(frame, OVERLAY_LINE, false, 1.0)
	var native_id : String = str(_terrain_profile_data.get("id", ""))
	var map_title : String = {"jsa":"JSA / PANMUNJOM","kaesong_outskirts":"KAESONG APPROACH","kaesong_city":"KAESONG CITY","bp1":"BP1 · CHONGJU","bp2":"BP2 · ESASHI","bp3":"BP3 · BOSEONG","bp4":"BP4 · MARINE 3","bp5":"BP5 · ANBYON","bp6":"BP6 · TAEAN","bp7":"BP7 · MARINE 1"}.get(native_id,"PANMUNJOM 1976")
	canvas.draw_line(rect.position + Vector2(0, -3), rect.position + Vector2(14, -3), OVERLAY_FRIENDLY, 1.0)
	canvas.draw_string(_font_bold, rect.position + Vector2(1, -7), map_title, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 22.0, 11, OVERLAY_INK)
	var north := Vector2(rect.end.x - 8.0, rect.position.y - 7.0)
	canvas.draw_line(north + Vector2(-8, -11), north + Vector2(-8, 2), OVERLAY_LINE, 1.0)
	canvas.draw_string(_font_bold, north - Vector2(4, 0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, OVERLAY_AMBER)
