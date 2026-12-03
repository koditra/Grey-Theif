extends StaticBody2D

@export var max_light: float = 100.0
@export var light_fade_speed: float = 5.0

@onready var wall_visual: ColorRect = $ColorRect
@onready var particles: GPUParticles2D = $GPUParticles2D

var light: float = 100.0
var displayed_light: float = 100.0


func _ready() -> void:
	add_to_group("walls")
	update_visuals()


func _process(delta: float) -> void:
	displayed_light = lerp(
		displayed_light,
		light,
		1.0 - exp(-light_fade_speed * delta)
	)

	update_visuals()


func add_light(amount: float) -> void:
	light = clamp(
		light + amount,
		0.0,
		max_light
	)


func hit(
	hit_position: Vector2,
	hit_normal: Vector2,
	player_brightness: float
) -> void:
	particles.global_position = (
		hit_position +
		hit_normal * 4.0
	)

	var particle_material: ParticleProcessMaterial = (
		particles.process_material as ParticleProcessMaterial
	)

	if particle_material != null:
		particle_material.color = Color(
			player_brightness,
			player_brightness,
			player_brightness,
			1.0
		)

	particles.emitting = false
	particles.restart()
	particles.emitting = true


func update_visuals() -> void:
	var brightness: float = clamp(
		displayed_light / max_light,
		0.0,
		1.0
	)

	wall_visual.modulate = Color(
		brightness,
		brightness,
		brightness,
		1.0
	)
