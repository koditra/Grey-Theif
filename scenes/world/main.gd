
extends Node2D

class Enemy extends CharacterBody2D:
	signal hit_player

	var target: Node2D
	var speed: float = 100.0
	var knockback: Vector2 = Vector2.ZERO
	var hit_cooldown: float = 0.0

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(target):
			return

		if hit_cooldown > 0:
			hit_cooldown -= delta

		var direction = global_position.direction_to(target.global_position)
		velocity = direction * speed + knockback
		move_and_slide()

		knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)

		for i in get_slide_collision_count():
			if get_slide_collision(i).get_collider() == target and hit_cooldown <= 0:
				hit_player.emit()
				hit_cooldown = 0.8
				break


@onready var player = $Player
@onready var enemies = $Enemies
@onready var spawn_timer = $EnemySpawnTimer
@onready var sucker_area = $Player/Sucker/Area2D
@onready var health_label = $UI/HealthLabel
@onready var score_label = $UI/ScoreLabel
@onready var game_over_label = $UI/GameOverLabel

var health = 100
var score = 0
var game_over = false


func _ready() -> void:
	randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS

	game_over_label.visible = false

	setup_ui()

	player.set_collision_mask_value(2, true)
	sucker_area.set_collision_mask_value(2, true)

	spawn_timer.wait_time = 1.5
	spawn_timer.timeout.connect(spawn_enemy)
	spawn_timer.start()

	sucker_area.body_entered.connect(_on_sucker_body_entered)

	update_ui()


func setup_ui() -> void:
	var screen = get_viewport_rect().size

	health_label.position = Vector2(30, 25)
	health_label.add_theme_font_size_override("font_size", 24)
	health_label.add_theme_color_override("font_color", Color("#ff5555"))
	health_label.add_theme_color_override("font_outline_color", Color.BLACK)
	health_label.add_theme_constant_override("outline_size", 5)

	score_label.position = Vector2(screen.x - 200, 25)
	score_label.size = Vector2(170, 40)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.add_theme_font_size_override("font_size", 24)
	score_label.add_theme_color_override("font_color", Color.WHITE)
	score_label.add_theme_color_override("font_outline_color", Color.BLACK)
	score_label.add_theme_constant_override("outline_size", 5)

	game_over_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_over_label.position = Vector2.ZERO
	game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	game_over_label.add_theme_font_size_override("font_size", 42)
	game_over_label.add_theme_color_override("font_color", Color("#ff5555"))
	game_over_label.add_theme_color_override("font_outline_color", Color.BLACK)
	game_over_label.add_theme_constant_override("outline_size", 6)


func spawn_enemy() -> void:
	if game_over:
		return

	var enemy = Enemy.new()
	enemy.target = player
	enemy.speed = randf_range(80.0, 130.0)
	enemy.collision_layer = 2
	enemy.collision_mask = 1

	var visual = ColorRect.new()
	visual.size = Vector2(24, 24)
	visual.position = Vector2(-12, -12)
	visual.color = Color.WHITE

	var shape = CollisionShape2D.new()
	var circle = CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle

	enemy.add_child(visual)
	enemy.add_child(shape)
	enemies.add_child(enemy)

	enemy.hit_player.connect(take_damage)

	var angle = randf() * TAU
	enemy.global_position = player.global_position + Vector2.RIGHT.rotated(angle) * 450.0


func _on_sucker_body_entered(body: Node2D) -> void:
	if body is Enemy and not game_over:
		var direction = player.global_position.direction_to(body.global_position)

		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT

		body.knockback = direction * 600.0
		score += 10
		update_ui()


func take_damage() -> void:
	if game_over:
		return

	health = max(health - 10, 0)
	update_ui()

	if health <= 0:
		end_game()


func update_ui() -> void:
	health_label.text = "HEALTH  " + str(health)
	score_label.text = "SCORE  " + str(score)


func end_game() -> void:
	if game_over:
		return

	game_over = true
	spawn_timer.stop()

	game_over_label.text = "GAME OVER\nSCORE: " + str(score) + "\nPRESS R TO RESTART"
	game_over_label.visible = true

	get_tree().paused = true


func _process(_delta: float) -> void:
	if game_over and Input.is_key_pressed(KEY_R):
		get_tree().paused = false
		get_tree().reload_current_scene()
