extends Node3D
## Beasts, undead soldiers and the boss: wander, chase, telegraph, strike.

const Gen = preload("res://scripts/world/terrain_generator.gd")
const CharacterModel = preload("res://scripts/actors/character_model.gd")
const Effects = preload("res://scripts/actors/effects.gd")

const STATS: Dictionary = {
	"wolf": {"title": "Mist Wolf", "hp": 45.0, "damage": 8.0, "speed": 5.4, "range": 1.9, "windup": 0.45,
		"aggro": 13.0, "insight": 20, "stones": 1, "respawn": 30.0, "body": 0.7},
	"soldier": {"title": "Bone Soldier", "hp": 115.0, "damage": 17.0, "speed": 3.9, "range": 2.3, "windup": 0.65,
		"aggro": 15.0, "insight": 35, "stones": 2, "respawn": 45.0, "body": 0.7},
	"general": {"title": "The Hollow General", "hp": 750.0, "damage": 55.0, "speed": 3.3, "range": 4.2, "windup": 1.3,
		"aggro": 20.0, "insight": 150, "stones": 10, "respawn": 180.0, "body": 1.5},
}
const LEASH: float = 30.0

var kind: String = "wolf"
var gen: Gen
var target: Node3D
var home: Vector3 = Vector3.ZERO
var hp: float = 1.0
var alive: bool = true
var body_radius: float = 0.7

var _model: Node3D
var _label := Label3D.new()
var _warning := MeshInstance3D.new()
var _windup: float = -1.0
var _rest: float = 0.0
var _respawn: float = 0.0
var _wander: float = 0.0
var _heading: Vector3 = Vector3.ZERO
var _chasing: bool = false
var _phase: float = 0.0


func setup(enemy_kind: String, generator: Gen, player: Node3D, spot: Vector2) -> void:
	kind = enemy_kind
	gen = generator
	target = player
	home = Vector3(spot.x, gen.height(spot.x, spot.y), spot.y)


func stat(key: String) -> float:
	return float(STATS[kind][key])


func title() -> String:
	return str(STATS[kind]["title"])


func _ready() -> void:
	add_to_group("enemies")
	position = home
	hp = stat("hp")
	body_radius = stat("body")
	if kind == "wolf":
		_model = _make_wolf()
		add_child(_model)
	else:
		var figure := CharacterModel.new()
		add_child(figure)
		if kind == "general":
			figure.build(Color(0.30, 0.05, 0.08), Color(0.75, 0.55, 0.2), Color(0.72, 0.72, 0.66), Color(0.1, 0.1, 0.1), true)
			figure.scale = Vector3.ONE * 2.3
		else:
			figure.build(Color(0.33, 0.32, 0.30), Color(0.45, 0.20, 0.16), Color(0.82, 0.80, 0.70), Color(0.25, 0.23, 0.2), true)
		_model = figure

	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 36
	_label.outline_size = 10
	_label.pixel_size = 0.008
	_label.position.y = 5.3 if kind == "general" else 2.5
	_label.visibility_range_end = 30.0
	add_child(_label)
	_refresh_label()

	var disc := CylinderMesh.new()
	disc.top_radius = stat("range")
	disc.bottom_radius = stat("range")
	disc.height = 0.05
	_warning.mesh = disc
	_warning.material_override = Effects.glow_material(Color(1.0, 0.15, 0.05, 0.35))
	_warning.position.y = 0.2
	_warning.visible = false
	add_child(_warning)


func take_damage(amount: float) -> void:
	if not alive:
		return
	hp -= amount
	_chasing = true
	_refresh_label()
	Effects.ring(get_parent(), global_position + Vector3.UP, Color(1.0, 0.85, 0.5, 0.8), body_radius * 1.4, 0.25)
	if hp <= 0.0:
		_die()


func _die() -> void:
	alive = false
	visible = false
	_windup = -1.0
	_warning.visible = false
	_respawn = stat("respawn")
	GameState.insight += int(STATS[kind]["insight"])
	GameState.stones += int(STATS[kind]["stones"])
	GameState.toast.emit("%s defeated: +%d insight, +%d stones" % [title(), int(STATS[kind]["insight"]), int(STATS[kind]["stones"])])
	if kind == "general":
		GameState.flags["general"] = true
	GameState.notify_event("kill", kind)


func _restore() -> void:
	alive = true
	visible = true
	hp = stat("hp")
	position = home
	_chasing = false
	_refresh_label()


func _refresh_label() -> void:
	_label.text = "%s  %d/%d" % [title(), ceili(maxf(hp, 0.0)), int(stat("hp"))]


func _process(delta: float) -> void:
	if not alive:
		_respawn -= delta
		# Do not reappear on top of the player.
		if _respawn <= 0.0 and target.global_position.distance_to(home) > 18.0:
			_restore()
		return

	var to_player: Vector3 = target.global_position - global_position
	var flat := Vector3(to_player.x, 0.0, to_player.z)
	var distance: float = flat.length()
	if distance > 80.0:
		return

	_rest = maxf(_rest - delta, 0.0)
	var player_dead: bool = target.get("dead")
	var reachable: bool = not player_dead and absf(to_player.y) < 4.0

	if _windup >= 0.0:
		_windup -= delta
		if _windup < 0.0:
			_strike(distance, to_player.y)
		return

	if reachable and distance < stat("aggro"):
		_chasing = true
	if global_position.distance_to(home) > LEASH or not reachable:
		if _chasing:
			hp = stat("hp")
			_refresh_label()
		_chasing = false

	var move := Vector3.ZERO
	if _chasing:
		if distance > stat("range") * 0.75:
			move = flat.normalized() * stat("speed")
		elif _rest <= 0.0:
			_windup = stat("windup")
			_warning.visible = true
		_face(flat)
	else:
		var back: Vector3 = home - global_position
		back.y = 0.0
		if back.length() > 7.0:
			move = back.normalized() * stat("speed") * 0.6
		else:
			_wander -= delta
			if _wander <= 0.0:
				_wander = randf_range(2.0, 5.0)
				var angle: float = randf() * TAU
				_heading = Vector3(cos(angle), 0.0, sin(angle)) if randf() < 0.6 else Vector3.ZERO
			move = _heading * stat("speed") * 0.25
		_face(move)

	position += move * delta
	position.y = maxf(gen.height(position.x, position.z), -0.6)
	_animate(delta, move.length() / stat("speed"))


func _strike(distance: float, height_gap: float) -> void:
	_warning.visible = false
	_rest = 1.1
	if kind == "general":
		Effects.ring(get_parent(), global_position + Vector3.UP * 0.4, Color(1.0, 0.3, 0.1, 0.9), stat("range"), 0.45)
	if distance <= stat("range") and absf(height_gap) < 3.0 and target.has_method("take_hit"):
		target.call("take_hit", stat("damage"))


func _face(direction: Vector3) -> void:
	if direction.length() > 0.05:
		_model.rotation.y = atan2(-direction.x, -direction.z)


func _animate(delta: float, speed_ratio: float) -> void:
	if kind == "wolf":
		_phase += delta * 10.0 * speed_ratio
		_model.position.y = absf(sin(_phase)) * 0.18 * speed_ratio
	else:
		_model.call("animate", delta, speed_ratio, false, -1.0, false)


func _make_wolf() -> Node3D:
	var root := Node3D.new()
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.55, 0.60, 0.70)
	var eyes: StandardMaterial3D = Effects.glow_material(Color(0.4, 0.9, 1.0, 1.0))
	var parts: Array = [
		[Vector3(0.55, 0.55, 1.2), Vector3(0, 0.75, 0.05), fur],
		[Vector3(0.42, 0.42, 0.45), Vector3(0, 1.05, -0.65), fur],
		[Vector3(0.22, 0.2, 0.32), Vector3(0, 0.96, -0.98), fur],
		[Vector3(0.1, 0.22, 0.08), Vector3(-0.14, 1.35, -0.6), fur],
		[Vector3(0.1, 0.22, 0.08), Vector3(0.14, 1.35, -0.6), fur],
		[Vector3(0.14, 0.14, 0.75), Vector3(0, 0.95, 0.92), fur],
		[Vector3(0.14, 0.55, 0.14), Vector3(-0.2, 0.28, -0.4), fur],
		[Vector3(0.14, 0.55, 0.14), Vector3(0.2, 0.28, -0.4), fur],
		[Vector3(0.14, 0.55, 0.14), Vector3(-0.2, 0.28, 0.5), fur],
		[Vector3(0.14, 0.55, 0.14), Vector3(0.2, 0.28, 0.5), fur],
		[Vector3(0.07, 0.05, 0.02), Vector3(-0.1, 1.12, -0.885), eyes],
		[Vector3(0.07, 0.05, 0.02), Vector3(0.1, 1.12, -0.885), eyes],
	]
	for part in parts:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.position = part[1]
		instance.material_override = part[2]
		instance.visibility_range_end = 100.0
		root.add_child(instance)
	return root
