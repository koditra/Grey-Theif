extends CharacterBody2D

@export var max_speed: float = 250.0
@export var acceleration: float = 600.0
@export var friction: float = 800.0

@export var max_light: float = 100.0
@export var light_transfer_amount: float = 20.0
@export var light_transition_speed: float = 5.0

@export var bounce_speed: float = 220.0
@export var bounce_duration: float = 0.18

@export var sucker_distance: float = 65.0
@export var sucker_mouse_speed: float = 6.0
@export var sucker_mouse_acceleration: float = 20.0

@export var sucker_width: float = 32.0
@export var sucker_length: float = 60.0

@export var wall_rotation_steps: int = 32
@export var wall_prediction_angle: float = 0.5

var light: float = 0.0
var displayed_light: float = 0.0

var bouncing: bool = false
var bounce_timer: float = 0.0
var bounce_direction: Vector2 = Vector2.ZERO

var sucker_angle: float = 0.0
var sucker_angular_velocity: float = 0.0

var last_rotation_direction: float = 1.0
var last_safe_sucker_angle: float = 0.0

var sucker_shape: RectangleShape2D

@onready var sucker_area: Area2D = $Sucker/Area2D
@onready var sucker_sprite: Sprite2D = $Sucker
@onready var player_visual: Panel = $ColorRect


func _ready() -> void:
	displayed_light = light

	sucker_area.collision_layer = 0
	sucker_area.collision_mask = 1

	sucker_shape = RectangleShape2D.new()
	sucker_shape.size = Vector2(
		sucker_width,
		sucker_length
	)
	sucker_area.get_node("CollisionShape2D").shape = sucker_shape
	sucker_area.set_collision_mask_value(2, true)

	var mouse_offset: Vector2 = (
		get_global_mouse_position() -
		global_position
	)

	if mouse_offset.length() > 0.01:
		sucker_angle = mouse_offset.angle()

	last_safe_sucker_angle = sucker_angle

	update_sucker(0.0)


func _physics_process(delta: float) -> void:
	handle_movement(delta)
	handle_wall_collisions()
	update_sucker(delta)
	update_light(delta)
	update_visuals()


func handle_movement(delta: float) -> void:
	var input_direction: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	if bouncing:
		bounce_timer -= delta

		velocity = bounce_direction * bounce_speed

		if bounce_timer <= 0.0:
			bouncing = false
	else:
		if input_direction != Vector2.ZERO:
			velocity = velocity.move_toward(
				input_direction * max_speed,
				acceleration * delta
			)
		else:
			velocity = velocity.move_toward(
				Vector2.ZERO,
				friction * delta
			)

	move_and_slide()


func handle_wall_collisions() -> void:
	var collision_count: int = get_slide_collision_count()

	if collision_count <= 0:
		return

	for i in range(collision_count):
		var collision: KinematicCollision2D = get_slide_collision(i)

		if collision == null:
			continue

		var object: Object = collision.get_collider()

		if object == null:
			continue

		if object.is_in_group("walls"):
			var hit_position: Vector2 = collision.get_position()
			var hit_normal: Vector2 = collision.get_normal()

			var player_brightness: float = clamp(
				displayed_light / max_light,
				0.0,
				1.0
			)

			object.hit(
				hit_position,
				hit_normal,
				player_brightness
			)

			if light >= light_transfer_amount:
				object.add_light(light_transfer_amount)
				light -= light_transfer_amount

			start_bounce(collision)


func start_bounce(collision: KinematicCollision2D) -> void:
	var normal: Vector2 = collision.get_normal().normalized()

	bounce_direction = normal
	bouncing = true
	bounce_timer = bounce_duration


func sucker_transform_for_angle(angle: float) -> Transform2D:
	var direction: Vector2 = Vector2.RIGHT.rotated(angle)

	var center: Vector2 = (
		global_position +
		direction * sucker_distance
	)

	return Transform2D(
		angle + PI / 2.0,
		center
	)


func sucker_hits_wall(angle: float) -> bool:
	var query: PhysicsShapeQueryParameters2D = (
		PhysicsShapeQueryParameters2D.new()
	)

	query.shape = sucker_shape
	query.transform = sucker_transform_for_angle(angle)
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid()]

	var results: Array[Dictionary] = (
		get_world_2d()
		.direct_space_state
		.intersect_shape(query, 1)
	)

	return not results.is_empty()


func get_safe_angle(
	from_angle: float,
	to_angle: float
) -> float:
	var difference: float = wrapf(
		to_angle - from_angle,
		-PI,
		PI
	)

	if abs(difference) <= 0.00001:
		return from_angle

	if not sucker_hits_wall(to_angle):
		return to_angle

	var low: float = 0.0
	var high: float = 1.0

	for i in range(24):
		var middle: float = (
			low +
			high
		) * 0.5

		var test_angle: float = wrapf(
			from_angle +
			difference * middle,
			-PI,
			PI
		)

		if sucker_hits_wall(test_angle):
			high = middle
		else:
			low = middle

	return wrapf(
		from_angle +
		difference * low,
		-PI,
		PI
	)


func find_free_angle(
	start_angle: float,
	direction: float
) -> float:
	var steps: int = max(
		wall_rotation_steps,
		1
	)

	var step: float = (
		wall_prediction_angle /
		float(steps)
	)

	for i in range(1, steps + 1):
		var offset: float = (
			step *
			float(i)
		)

		var test_angle: float = wrapf(
			start_angle +
			direction * offset,
			-PI,
			PI
		)

		if not sucker_hits_wall(test_angle):
			return test_angle

	return start_angle


func find_best_escape_angle(
	start_angle: float,
	preferred_direction: float
) -> float:
	var steps: int = max(
		wall_rotation_steps,
		1
	)

	var step: float = (
		wall_prediction_angle /
		float(steps)
	)

	for i in range(1, steps + 1):
		var offset: float = (
			step *
			float(i)
		)

		var preferred_angle: float = wrapf(
			start_angle +
			preferred_direction * offset,
			-PI,
			PI
		)

		if not sucker_hits_wall(preferred_angle):
			return preferred_angle

		var opposite_angle: float = wrapf(
			start_angle -
			preferred_direction * offset,
			-PI,
			PI
		)

		if not sucker_hits_wall(opposite_angle):
			return opposite_angle

	return start_angle


func update_sucker(delta: float) -> void:
	var mouse_offset: Vector2 = (
		get_global_mouse_position() -
		global_position
	)

	if mouse_offset.length() <= 0.01:
		return

	var mouse_angle: float = mouse_offset.angle()

	var angle_difference: float = wrapf(
		mouse_angle -
		sucker_angle,
		-PI,
		PI
	)

	var desired_velocity: float = clamp(
		angle_difference *
		sucker_mouse_speed,
		-sucker_mouse_speed,
		sucker_mouse_speed
	)

	if abs(desired_velocity) > 0.001:
		last_rotation_direction = (
			1.0
			if desired_velocity > 0.0
			else -1.0
		)

	sucker_angular_velocity = move_toward(
		sucker_angular_velocity,
		desired_velocity,
		sucker_mouse_acceleration * delta
	)

	if abs(sucker_angular_velocity) > 0.001:
		last_rotation_direction = (
			1.0
			if sucker_angular_velocity > 0.0
			else -1.0
		)

	var current_blocked: bool = sucker_hits_wall(
		sucker_angle
	)

	if not current_blocked:
		last_safe_sucker_angle = sucker_angle

	var predicted_angle: float = wrapf(
		sucker_angle +
		sucker_angular_velocity * delta,
		-PI,
		PI
	)

	var predicted_blocked: bool = sucker_hits_wall(
		predicted_angle
	)

	if not current_blocked and not predicted_blocked:
		sucker_angle = predicted_angle
		last_safe_sucker_angle = sucker_angle
	else:
		if not current_blocked and predicted_blocked:
			var safe_angle: float = get_safe_angle(
				sucker_angle,
				predicted_angle
			)

			if not sucker_hits_wall(safe_angle):
				sucker_angle = safe_angle
				last_safe_sucker_angle = safe_angle

				var safe_difference: float = wrapf(
					safe_angle -
					sucker_angle,
					-PI,
					PI
				)

				sucker_angular_velocity = move_toward(
					sucker_angular_velocity,
					safe_difference /
					max(delta, 0.0001),
					sucker_mouse_acceleration * delta
				)
		else:
			sucker_angle = last_safe_sucker_angle

			var escape_angle: float = find_best_escape_angle(
				last_safe_sucker_angle,
				last_rotation_direction
			)

			if not sucker_hits_wall(escape_angle):
				var escape_difference: float = wrapf(
					escape_angle -
					last_safe_sucker_angle,
					-PI,
					PI
				)

				if abs(escape_difference) <= (
					wall_prediction_angle + 0.01
				):
					sucker_angle = escape_angle
					last_safe_sucker_angle = escape_angle
			else:
				sucker_angular_velocity = 0.0

		sucker_angular_velocity *= 0.35

	if sucker_hits_wall(sucker_angle):
		sucker_angle = last_safe_sucker_angle
		sucker_angular_velocity = 0.0

	sucker_angle = wrapf(
		sucker_angle,
		-PI,
		PI
	)

	var circular_position: Vector2 = (
		Vector2.RIGHT.rotated(
			sucker_angle
		) *
		sucker_distance
	)

	sucker_sprite.position = circular_position

	sucker_sprite.rotation = (
		sucker_angle +
		PI / 2.0
	)


func update_light(delta: float) -> void:
	displayed_light = lerp(
		displayed_light,
		light,
		1.0 - exp(
			-light_transition_speed *
			delta
		)
	)


func update_visuals() -> void:
	var brightness: float = clamp(
		displayed_light /
		max_light,
		0.0,
		1.0
	)

	var visual_color: Color = Color(
		brightness,
		brightness,
		brightness,
		1.0
	)

	player_visual.modulate = visual_color
	sucker_sprite.modulate = visual_color 
