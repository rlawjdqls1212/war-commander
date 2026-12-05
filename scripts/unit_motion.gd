extends RefCounted


static func configure(unit : Dictionary, definition : Dictionary) -> void:
	var kind : String = str(unit.type)
	var infantry : bool = int(unit.get("squad_size", 0)) > 0 or bool(unit.get("towed", false))
	var tracked : bool = definition.get("category") == "TNK" or kind in ["transport", "aa"] or (kind in ["command", "artillery"] and int(unit.team) == 0)
	unit["motion_infantry"] = infantry
	unit["motion_foot_soldier"] = int(unit.get("squad_size", 0)) > 0 and not bool(unit.get("towed", false))
	unit["motion_tracked"] = tracked
	unit["motion_speed"] = 0.0
	unit["velocity"] = Vector2.ZERO
	unit["turn_rate"] = 0.0
	unit["bank"] = 0.0
	unit["prev_bank"] = 0.0
	unit["prev_facing"] = unit.facing
	var original : Dictionary = definition.get("original_movement", {})
	var half_turn : float = float(original.get("TempsDemiTour", 3.0))
	unit["motion_turn_limit"] = clampf(PI / maxf(0.5, half_turn) * 1.6, 0.65, 2.4)
	unit["motion_acceleration_time"] = 0.3 if infantry else 2.8 if tracked else 2.0
	unit["motion_turn_radius"] = 8.0 if kind == "recon" else 12.0
	unit["motion_reverse"] = false
	unit["motion_blocked_time"] = 0.0
	unit["motion_maneuver_time"] = 0.0


static func approach_speed(unit : Dictionary, maximum : float, distance : float, delta : float, speed_limit : float = INF) -> float:
	var acceleration_time : float = float(unit.get("motion_acceleration_time", 2.0))
	if str(unit.domain) == "helicopter":
		acceleration_time = 3.2
	var acceleration : float = maxf(0.8, maximum / acceleration_time)
	var braking : float = acceleration * 1.8
	var yield_target : Vector2 = unit.get("navigation_yield_target", Vector2.INF)
	var stopping_margin : float = 2.0 if str(unit.domain) == "helicopter" or yield_target.is_finite() else 6.0
	var desired : float = minf(minf(maximum, speed_limit), sqrt(maxf(0.0, 2.0 * braking * maxf(0.0, distance - stopping_margin))))
	var current : float = float(unit.get("motion_speed", 0.0))
	unit["motion_speed"] = move_toward(current, desired, (acceleration if desired > current else braking) * delta)
	return float(unit.motion_speed)


static func ground_step(unit : Dictionary, destination : Vector2, maximum : float, delta : float) -> float:
	var yield_target : Vector2 = unit.get("navigation_yield_target", Vector2.INF)
	var yielding : bool = yield_target.is_finite() and Vector2(unit.pos).distance_squared_to(yield_target) > 16.0
	if yielding:
		destination = yield_target
		var yield_waypoint : Vector2 = unit.get("navigation_yield_waypoint", Vector2.INF)
		if yield_waypoint.is_finite():
			if Vector2(unit.pos).distance_squared_to(yield_waypoint) <= 16.0:
				unit.erase("navigation_yield_waypoint")
			else:
				destination = yield_waypoint
	var heading : float = Vector2(unit.pos).direction_to(destination).angle()
	if bool(unit.get("navigation_steering_active", false)):
		heading = float(unit.get("navigation_steering_heading", heading))
	var reverse : bool = str(unit.order) == "reverse"
	var wheeled : bool = not bool(unit.get("motion_tracked", false)) and not bool(unit.get("motion_infantry", false))
	var current : float = float(unit.get("motion_speed", 0.0))
	if yielding and absf(angle_difference(float(unit.facing), heading)) > PI * 0.5:
		reverse = true
	if wheeled and not reverse:
		unit["motion_maneuver_time"] = maxf(0.0, float(unit.get("motion_maneuver_time", 0.0)) - delta)
		if float(unit.get("motion_blocked_time", 0.0)) > 0.45:
			unit["motion_maneuver_time"] = maxf(1.5, float(unit.motion_turn_radius) * 2.0 / maxf(2.0, maximum * 0.42)) + 0.6
			unit["motion_maneuver_reverse"] = not bool(unit.get("motion_reverse", false))
			unit["motion_blocked_time"] = 0.0
		if float(unit.motion_maneuver_time) > 0.0:
			reverse = bool(unit.get("motion_maneuver_reverse", false))
		else:
			var close_behind : bool = absf(angle_difference(float(unit.facing), heading)) > 2.2
			reverse = close_behind and Vector2(unit.pos).distance_to(destination) < float(unit.motion_turn_radius) * 4.0
	var shifting : bool = reverse != bool(unit.get("motion_reverse", false)) and current > 0.25
	if shifting:
		reverse = bool(unit.get("motion_reverse", false))
	unit["motion_reverse"] = reverse
	var forward : float = float(unit.facing) + (PI if reverse else 0.0)
	var error : float = angle_difference(forward, heading)
	var turn_limit : float = float(unit.get("motion_turn_limit", 1.0))
	var speed_limit : float = maximum
	if wheeled:
		speed_limit *= clampf(cos(error), 0.2, 1.0)
	elif not bool(unit.get("motion_infantry", false)):
		speed_limit *= clampf(cos(error), 0.0, 1.0)
		if absf(error) > 1.1:
			speed_limit = 0.0
	if shifting:
		speed_limit = 0.0
	var stopping_distance : float = Vector2(unit.pos).distance_to(destination if yielding else Vector2(unit.target))
	var speed : float = approach_speed(unit, maximum, stopping_distance, delta, speed_limit)
	if reverse and wheeled and str(unit.order) != "reverse":
		speed = minf(speed, maximum * 0.42)
		unit["motion_speed"] = speed
	if wheeled:
		# Wheel steering requires displacement and imposes a finite turning radius.
		turn_limit = minf(turn_limit, speed / float(unit.motion_turn_radius))
	unit["navigation_max_turn"] = minf(PI, 8.0 * delta) if bool(unit.get("motion_foot_soldier", false)) else PI if bool(unit.get("motion_infantry", false)) else turn_limit * delta
	unit["navigation_motion_heading"] = forward
	unit["navigation_desired_heading"] = heading
	return speed * delta


static func finish_ground_step(unit : Dictionary, before : Vector2, delta : float) -> void:
	var previous : float = float(unit.facing)
	var reverse_offset : float = PI if bool(unit.get("motion_reverse", false)) else 0.0
	var desired : float = float(unit.get("navigation_desired_heading", previous + reverse_offset)) - reverse_offset
	var limit : float = float(unit.get("navigation_max_turn", PI))
	var displacement : float = before.distance_to(unit.pos)
	if not bool(unit.get("motion_tracked", false)) and not bool(unit.get("motion_infantry", false)):
		limit = minf(limit, displacement / float(unit.motion_turn_radius))
	unit["motion_blocked_time"] = float(unit.get("motion_blocked_time", 0.0)) + delta if displacement < 0.001 else 0.0
	unit["facing"] = wrapf(previous + clampf(angle_difference(previous, desired), -limit, limit), -PI, PI)
	unit["turn_rate"] = angle_difference(previous, float(unit.facing)) / delta
	unit["velocity"] = (Vector2(unit.pos) - before) / delta
	if Vector2(unit.velocity).length() < float(unit.get("motion_speed", 0.0)) * 0.3:
		unit["motion_speed"] = Vector2(unit.velocity).length()


static func fly_plane(unit : Dictionary, maximum : float, delta : float) -> Vector2:
	var position : Vector2 = unit.pos
	var destination : Vector2 = unit.target
	var speed : float = move_toward(float(unit.get("motion_speed", maximum)), maximum, maximum * 0.35 * delta)
	speed = maxf(maximum * 0.65, speed)
	var radius : float = maxf(90.0, speed / 0.85)
	var desired : float = position.direction_to(destination).angle()
	if str(unit.order) != "evacuate":
		var station : Vector2 = unit.get("station", destination)
		var offset : Vector2 = position - station
		if offset.length() < radius * 1.8:
			# A tangential intercept holds a continuous orbit around the ordered station.
			desired = offset.angle() + PI * 0.5 + clampf((offset.length() - radius) / radius, -0.7, 0.7)
		var margin : float = radius * 0.8
		var safe : Vector2 = position.clamp(Vector2(margin, margin), Vector2(2400.0 - margin, 1600.0 - margin))
		if position.distance_to(safe) > 1.0:
			desired = position.direction_to(safe).angle()
	var previous : float = float(unit.facing)
	var maximum_turn : float = speed / radius
	var angular_velocity : float = clampf(angle_difference(previous, desired) * 1.6, -maximum_turn, maximum_turn)
	unit["turn_rate"] = move_toward(float(unit.get("turn_rate", 0.0)), angular_velocity, 1.8 * delta)
	unit["facing"] = wrapf(previous + float(unit.turn_rate) * delta, -PI, PI)
	unit["motion_speed"] = speed
	unit["velocity"] = Vector2.from_angle(lerp_angle(previous, float(unit.facing), 0.5)) * speed
	unit["bank"] = lerpf(float(unit.get("bank", 0.0)), clampf(-float(unit.turn_rate) / maximum_turn * 0.65, -0.65, 0.65), 1.0 - exp(-delta * 4.0))
	return position + Vector2(unit.velocity) * delta


static func fly_helicopter(unit : Dictionary, destination : Vector2, maximum : float, delta : float) -> Vector2:
	var position : Vector2 = unit.pos
	var offset : Vector2 = destination - position
	var speed : float = approach_speed(unit, maximum, offset.length(), delta)
	var acceleration : float = maxf(1.0, maximum / 2.5)
	var desired_velocity : Vector2 = offset.normalized() * speed
	var velocity : Vector2 = Vector2(unit.get("velocity", Vector2.ZERO)).move_toward(desired_velocity, acceleration * delta)
	var next_position : Vector2 = position + velocity * delta
	if offset.length() < 2.5 and velocity.length() < 2.0:
		next_position = destination
		velocity = Vector2.ZERO
	unit["velocity"] = velocity
	unit["motion_speed"] = velocity.length()
	return next_position.clamp(Vector2(25, 25), Vector2(2375, 1575))


static func turn_helicopter(unit : Dictionary, aim_point : Vector2, delta : float) -> void:
	var previous : float = float(unit.facing)
	var direction : Vector2 = unit.velocity
	if aim_point.is_finite():
		direction = aim_point - Vector2(unit.pos)
	var desired : float = previous if direction.is_zero_approx() else direction.angle()
	unit["facing"] = rotate_toward(previous, desired, 1.2 * delta)
	unit["turn_rate"] = angle_difference(previous, float(unit.facing)) / delta
	unit["bank"] = lerpf(float(unit.bank), clampf(-float(unit.turn_rate) * 0.12, -0.18, 0.18), 1.0 - exp(-delta * 4.0))
