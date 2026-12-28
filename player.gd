extends Node3D
## Shen Yao: movement, flying sword, techniques and meditation.

const Gen = preload("res://scripts/world/terrain_generator.gd")
const ChunkManager = preload("res://scripts/world/chunk_manager.gd")
const CharacterModel = preload("res://scripts/actors/character_model.gd")
const Enemy = preload("res://scripts/actors/enemy.gd")
const SwordQi = preload("res://scripts/actors/sword_qi.gd")
const Effects = preload("res://scripts/actors/effects.gd")

signal respawned

const WALK_SPEED: float = 7.5
const FLY_SPEED: float = 22.0
const RISE_SPEED: float = 11.0
const GRAVITY: float = 24.0
const JUMP_SPEED: float = 9.5
const MAX_ALTITUDE: float = 75.0
const BREAKTHROUGH_SECONDS: float = 3.0
const SPAWN := Vector2(0.0, 9.0)
const COOLDOWNS: Dictionary = {"attack": 0.42, "crescent": 1.2, "nova": 7.0, "dash": 1.4}
const CRESCENT_COST: float = 12.0
const NOVA_COST: float = 35.0
const NOVA_RADIUS: float = 9.0

var gen: Gen
var chunks: ChunkManager
var camera_yaw: float = 0.0
var move_input: Vector2 = Vector2.ZERO
var rise_input: float = 0.0

var flying: bool = false
var meditating: bool = false
var dead: bool = false
var on_ground: bool = true
var breakthrough_progress: float = 0.0
var cooldowns: Dictionary = {"attack": 0.0, "crescent": 0.0, "nova": 0.0, "dash": 0.0}

var _model := CharacterModel.new()
var _flying_sword := Node3D.new()
var _vertical_speed: float = 0.0
var _dash_time: float = 0.0
var _dash_direction: Vector3 = Vector3.ZERO
var _swing: float = -1.0
var _since_hurt: float = 99.0
var _down_time: float = 0.0
var _insight_fraction: float = 0.0
var _fen_fraction: float = 0.0


func _ready() -> void:
	add_child(_model)
	_model.build(Color(0.86, 0.91, 0.93), Color(0.10, 0.36, 0.42), Color(0.93, 0.76, 0.62), Color(0.06, 0.05, 0.07), true)
	_build_flying_sword()


func _build_flying_sword() -> void:
	var blade := BoxMesh.new()
	blade.size = Vector3(0.45, 0.07, 2.6)
	var instance := MeshInstance3D.new()
	instance.mesh = blade
	instance.material_override = Effects.glow_material(Color(0.5, 0.85, 1.0, 0.9))
	_flying_sword.add_child(instance)
	_flying_sword.position.y = -0.08
	_flying_sword.visible = false
	add_child(_flying_sword)


func forward() -> Vector3:
	return Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))


## Ground under a point, including the floating isle when above it.
func ground_at(point: Vector3) -> float:
	if Vector2(point.x, point.z).distance_to(Gen.ISLE) < Gen.ISLE_RADIUS and point.y >= Gen.ISLE_HEIGHT - 1.5:
		return Gen.ISLE_HEIGHT
	return gen.height(point.x, point.z)


func teleport(x: float, z: float) -> void:
	position = Vector3(x, gen.height(x, z), z)
	_vertical_speed = 0.0
	flying = false
	on_ground = true


# --- actions -----------------------------------------------------------------

func perform(action: String) -> bool:
	if dead:
		return false
	match action:
		"attack":
			return _attack()
		"crescent":
			return _crescent()
		"nova":
			return _nova()
		"dash":
			return _dash()
		"jump":
			return _jump()
		"fly":
			return _toggle_flight()
		"meditate":
			return _toggle_meditation()
	return false


func _ready_to(action: String) -> bool:
	return float(cooldowns[action]) <= 0.0


func _nearest_enemy(reach: float) -> Enemy:
	var best: Enemy = null
	var best_distance: float = reach
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.alive:
			continue
		var distance: float = global_position.distance_to(enemy.global_position) - enemy.body_radius
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


## Turns toward a nearby enemy, which makes touch combat far easier to aim.
func _aim(reach: float) -> void:
	var enemy: Enemy = _nearest_enemy(reach)
	if enemy != null:
		var gap: Vector3 = enemy.global_position - global_position
		rotation.y = atan2(-gap.x, -gap.z)


func _attack() -> bool:
	if not _ready_to("attack"):
		return false
	meditating = false
	cooldowns["attack"] = COOLDOWNS["attack"]
	_swing = 0.0
	_aim(5.0)
	var facing: Vector3 = forward()
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.alive:
			continue
		var gap: Vector3 = enemy.global_position - global_position
		var flat := Vector3(gap.x, 0.0, gap.z)
		var distance: float = flat.length() - enemy.body_radius
		if absf(gap.y) < 3.0 and distance < 2.8 and (distance < 1.0 or facing.dot(flat.normalized()) > 0.2):
			enemy.take_damage(GameState.power())
	return true


func _crescent() -> bool:
	if not _ready_to("crescent") or not GameState.spend_qi(CRESCENT_COST):
		return false
	meditating = false
	cooldowns["crescent"] = COOLDOWNS["crescent"]
	_swing = 0.0
	_aim(22.0)
	var wave := SwordQi.new()
	wave.direction = forward()
	wave.damage = GameState.power() * 1.6
	wave.position = global_position + Vector3.UP * 1.1 + wave.direction
	get_parent().add_child(wave)
	return true


func _nova() -> bool:
	if GameState.realm_index < GameState.FOUNDATION_REALM:
		GameState.toast.emit("Heaven Drum needs Foundation Establishment")
		return false
	if not _ready_to("nova") or not GameState.spend_qi(NOVA_COST):
		return false
	meditating = false
	cooldowns["nova"] = COOLDOWNS["nova"]
	Effects.ring(get_parent(), global_position + Vector3.UP * 0.6, Color(0.75, 0.6, 1.0, 1.0), NOVA_RADIUS, 0.55)
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy != null and enemy.alive and global_position.distance_to(enemy.global_position) < NOVA_RADIUS + enemy.body_radius:
			enemy.take_damage(GameState.power() * 2.6)
	return true


func _dash() -> bool:
	if not _ready_to("dash"):
		return false
	meditating = false
	cooldowns["dash"] = COOLDOWNS["dash"]
	_dash_time = 0.22
	var wanted: Vector3 = Vector3(move_input.x, 0.0, move_input.y).rotated(Vector3.UP, camera_yaw)
	_dash_direction = wanted.normalized() if wanted.length() > 0.1 else forward()
	Effects.ring(get_parent(), global_position + Vector3.UP * 0.8, Color(0.6, 0.9, 1.0, 0.8), 1.6, 0.3)
	return true


func _jump() -> bool:
	if flying or not on_ground:
		return false
	meditating = false
	_vertical_speed = JUMP_SPEED
	on_ground = false
	return true


func _toggle_flight() -> bool:
	meditating = false
	flying = not flying
	_vertical_speed = 0.0
	if flying:
		position.y = maxf(position.y, ground_at(position) + 2.5)
		on_ground = false
	return true


func _toggle_meditation() -> bool:
	if meditating:
		meditating = false
		return true
	if flying or not on_ground:
		GameState.toast.emit("Land before meditating")
		return false
	if _nearest_enemy(12.0) != null:
		GameState.toast.emit("Enemies are too close to meditate")
		return false
	meditating = true
	breakthrough_progress = 0.0
	if not GameState.can_breakthrough() and GameState.has_next_realm():
		GameState.toast.emit("Stillness. Breakthrough needs %d insight and %d stones" % [GameState.next_insight(), GameState.next_stones()])
	return true


func take_hit(amount: float) -> void:
	if dead or _dash_time > 0.0:
		return
	meditating = false
	_since_hurt = 0.0
	Effects.ring(get_parent(), global_position + Vector3.UP, Color(1.0, 0.2, 0.2, 0.8), 1.2, 0.25)
	if GameState.damage(amount):
		_fall()


func _fall() -> void:
	dead = true
	flying = false
	meditating = false
	_down_time = 3.0
	_model.rotation.x = -PI / 2.0
	GameState.toast.emit("Your qi scatters...")


# --- frame update ------------------------------------------------------------

func _process(delta: float) -> void:
	if dead:
		_down_time -= delta
		if _down_time <= 0.0:
			dead = false
			_model.rotation.x = 0.0
			GameState.revive()
			teleport(SPAWN.x, SPAWN.y)
			respawned.emit()
		return

	for key in cooldowns:
		cooldowns[key] = maxf(float(cooldowns[key]) - delta, 0.0)
	_since_hurt += delta

	var direction: Vector3 = Vector3(move_input.x, 0.0, move_input.y).rotated(Vector3.UP, camera_yaw)
	if meditating and direction.length() > 0.2:
		meditating = false
	if meditating:
		direction = Vector3.ZERO

	_move(delta, direction)
	_cultivate(delta)
	_hazards(delta)

	if _swing >= 0.0:
		_swing += delta / 0.28
		if _swing > 1.0:
			_swing = -1.0
	_flying_sword.visible = flying
	if _model.sword != null:
		_model.sword.visible = not flying
	_model.animate(delta, direction.length(), flying, _swing, meditating)


func _move(delta: float, direction: Vector3) -> void:
	var speed: float = FLY_SPEED if flying else WALK_SPEED
	if not flying and position.y < Gen.WATER_LEVEL - 0.3:
		speed *= 0.55
	var velocity: Vector3 = direction.limit_length(1.0) * speed
	if _dash_time > 0.0:
		_dash_time -= delta
		velocity = _dash_direction * 26.0

	var next: Vector3 = position + velocity * delta
	var flat: Vector2 = Vector2(next.x, next.z).limit_length(Gen.WORLD_RADIUS)
	next.x = flat.x
	next.z = flat.y
	if next.y - gen.height(next.x, next.z) < 4.0:
		next = chunks.resolve_obstacles(next, 0.4)

	if flying:
		next.y += rise_input * RISE_SPEED * delta
		next.y = clampf(next.y, maxf(ground_at(next) + 1.2, Gen.WATER_LEVEL + 1.0), MAX_ALTITUDE)
		# The underside of the floating isle is solid rock.
		if flat.distance_to(Gen.ISLE) < Gen.ISLE_RADIUS and next.y < Gen.ISLE_HEIGHT - 1.5 and next.y > Gen.ISLE_HEIGHT - 9.0:
			next.y = Gen.ISLE_HEIGHT - 9.0
	else:
		var floor_height: float = maxf(ground_at(next), Gen.WATER_LEVEL - 0.9)
		_vertical_speed -= GRAVITY * delta
		next.y += _vertical_speed * delta
		var sticking: bool = on_ground and _vertical_speed <= 0.0 and next.y - floor_height < 0.7
		if next.y <= floor_height or sticking:
			next.y = floor_height
			_vertical_speed = 0.0
			on_ground = true
		else:
			on_ground = false
	position = next

	if direction.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(delta * 12.0, 1.0))


func _cultivate(delta: float) -> void:
	if meditating:
		GameState.heal(GameState.max_hp() * 0.08 * delta)
		GameState.restore_qi(GameState.max_qi() * 0.12 * delta)
		if GameState.can_breakthrough():
			breakthrough_progress += delta / BREAKTHROUGH_SECONDS
			if breakthrough_progress >= 1.0:
				breakthrough_progress = 0.0
				meditating = false
				GameState.breakthrough()
				Effects.ring(get_parent(), global_position + Vector3.UP * 0.5, Color(1.0, 0.85, 0.35, 1.0), 14.0, 1.4)
		else:
			_insight_fraction += delta * 2.0
			var whole: int = int(_insight_fraction)
			GameState.insight += whole
			_insight_fraction -= whole
	else:
		breakthrough_progress = 0.0
		GameState.restore_qi(3.0 * delta)
		if _since_hurt > 6.0:
			GameState.heal(1.5 * delta)


func _hazards(delta: float) -> void:
	var exposed: bool = gen.region_at(position.x, position.z) == "fen" \
		and GameState.realm_index < GameState.FOUNDATION_REALM \
		and position.y - gen.height(position.x, position.z) < 6.0
	if not exposed:
		_fen_fraction = 0.0
		return
	_fen_fraction += delta
	if _fen_fraction >= 1.0:
		_fen_fraction -= 1.0
		GameState.toast.emit("The miasma gnaws at your meridians")
		take_hit(6.0)
