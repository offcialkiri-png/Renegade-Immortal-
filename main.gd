extends Node3D
## Assembles the world and routes input between the systems.

const Gen = preload("res://scripts/world/terrain_generator.gd")
const ChunkManager = preload("res://scripts/world/chunk_manager.gd")
const SkyCycle = preload("res://scripts/world/sky_cycle.gd")
const Landmarks = preload("res://scripts/world/landmarks.gd")
const Player = preload("res://scripts/actors/player.gd")
const CameraRig = preload("res://scripts/actors/camera_rig.gd")
const Enemy = preload("res://scripts/actors/enemy.gd")
const Npc = preload("res://scripts/actors/npc.gd")
const Pickup = preload("res://scripts/actors/pickup.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const TouchControls = preload("res://scripts/ui/touch_controls.gd")

const AUTOSAVE_SECONDS: float = 20.0
const USE_RANGE: float = 3.8

const ENEMY_SPOTS: Array = [
	["wolf", Vector2(30, -34)], ["wolf", Vector2(40, -30)], ["wolf", Vector2(54, -62)],
	["wolf", Vector2(72, -74)], ["wolf", Vector2(-46, 14)], ["wolf", Vector2(-66, -6)],
	["soldier", Vector2(102, -116)], ["soldier", Vector2(138, -116)],
	["soldier", Vector2(106, -146)], ["general", Vector2(128, -140)],
]
const STONE_SPOTS: Array = [
	Vector2(8, 14), Vector2(-9, 12), Vector2(13, -6), Vector2(-12, -16), Vector2(2, -24),
	Vector2(22, 14), Vector2(-24, 8), Vector2(9, 24), Vector2(-70, 8), Vector2(62, -68),
	Vector2(112, -128), Vector2(-140, 30),
]
const HERB_SPOTS: Array = [
	Vector2(30, 30), Vector2(26, 44), Vector2(36, 24), Vector2(68, 34), Vector2(44, 76), Vector2(-108, 34),
]

var gen: Gen
var chunks: ChunkManager
var sky: SkyCycle
var landmarks: Landmarks
var player: Player
var camera_rig: CameraRig
var hud: Hud
var controls: TouchControls
var npcs: Array[Npc] = []

var _region: String = ""
var _use_target: String = ""
var _autosave: float = 0.0


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	if OS.has_feature("mobile"):
		get_viewport().scaling_3d_scale = 0.75
	GameState.load_game()

	gen = Gen.new()
	chunks = ChunkManager.new()
	chunks.setup(gen)
	add_child(chunks)

	sky = SkyCycle.new()
	add_child(sky)

	landmarks = Landmarks.new()
	add_child(landmarks)
	landmarks.setup(gen, chunks.foliage_material())
	landmarks.set_chest_open(GameState.flags.has("isle_chest"))
	chunks.static_obstacles = landmarks.obstacles

	player = Player.new()
	player.gen = gen
	player.chunks = chunks
	add_child(player)
	if GameState.has_saved_position:
		player.teleport(GameState.saved_position.x, GameState.saved_position.z)
		if Vector2(player.position.x, player.position.z).distance_to(Gen.ISLE) < Gen.ISLE_RADIUS \
				and GameState.saved_position.y >= Gen.ISLE_HEIGHT - 1.5:
			player.position.y = Gen.ISLE_HEIGHT
	else:
		player.teleport(Player.SPAWN.x, Player.SPAWN.y)
	chunks.load_now(player.position, 2)

	camera_rig = CameraRig.new()
	camera_rig.gen = gen
	camera_rig.target = player
	add_child(camera_rig)
	player.respawned.connect(_on_respawned)

	_spawn_npc("elder", "Elder Tao", Vector2(0, -8), Color(0.22, 0.28, 0.50), Color(0.85, 0.85, 0.88))
	_spawn_npc("healer", "Su Qinghe", Vector2(14, 9), Color(0.45, 0.72, 0.60), Color(0.12, 0.07, 0.06))

	for entry in ENEMY_SPOTS:
		var enemy := Enemy.new()
		enemy.setup(entry[0], gen, player, entry[1])
		add_child(enemy)
	for spot in STONE_SPOTS:
		_spawn_pickup("stone", spot)
	for spot in HERB_SPOTS:
		_spawn_pickup("herb", spot)

	hud = Hud.new()
	add_child(hud)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	controls = TouchControls.new()
	layer.add_child(controls)
	controls.action.connect(do_action)
	controls.look.connect(camera_rig.turn)


func _spawn_npc(id: String, title: String, spot: Vector2, robe: Color, hair: Color) -> void:
	var npc := Npc.new()
	npc.npc_id = id
	npc.display_name = title
	npc.robe = robe
	npc.hair = hair
	npc.position = Vector3(spot.x, gen.height(spot.x, spot.y), spot.y)
	npc.rotation.y = PI
	add_child(npc)
	npcs.append(npc)


func _spawn_pickup(kind: String, spot: Vector2) -> void:
	var pickup := Pickup.new()
	pickup.kind = kind
	pickup.target = player
	pickup.position = Vector3(spot.x, maxf(gen.height(spot.x, spot.y), 0.0), spot.y)
	add_child(pickup)


func do_action(id: String) -> void:
	match id:
		"advance":
			hud.advance_dialogue()
		"use":
			_use()
		"descend":
			pass # held button, read every frame
		_:
			player.perform(id)


func _use() -> void:
	if _use_target == "isle_chest":
		if GameState.open_chest("isle_chest"):
			landmarks.set_chest_open(true)
			save_now()
		return
	for npc in npcs:
		if npc.npc_id == _use_target:
			controls.release_all()
			hud.show_dialogue(npc.display_name, GameState.talk(npc.npc_id))
			save_now()


func _unhandled_input(event: InputEvent) -> void:
	# Keyboard shortcuts for testing on a computer.
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if hud.is_dialogue_open():
		do_action("advance")
		return
	var keys: Dictionary = {
		KEY_J: "attack", KEY_K: "crescent", KEY_L: "nova", KEY_SHIFT: "dash",
		KEY_SPACE: "jump", KEY_F: "fly", KEY_M: "meditate", KEY_E: "use",
	}
	if keys.has(event.physical_keycode):
		do_action(keys[event.physical_keycode])


func _keyboard_move() -> Vector2:
	var move := Vector2.ZERO
	move.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	move.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	return move.limit_length(1.0)


func _process(delta: float) -> void:
	var talking: bool = hud.is_dialogue_open()
	var move: Vector2 = controls.move_vector
	if move == Vector2.ZERO:
		move = _keyboard_move()
	player.move_input = Vector2.ZERO if talking else move
	var rising: bool = controls.is_held("jump") or Input.is_physical_key_pressed(KEY_SPACE)
	var falling: bool = controls.is_held("descend") or Input.is_physical_key_pressed(KEY_C)
	player.rise_input = float(rising) - float(falling)
	player.camera_yaw = camera_rig.yaw

	chunks.update_around(player.position)

	var region: String = gen.region_at(player.position.x, player.position.z)
	if region != _region:
		_region = region
		hud.show_banner(gen.region_title(region))
	sky.set_miasma(region == "fen", delta)

	_update_use_target()
	controls.dialogue_open = talking
	controls.flying = player.flying
	controls.nova_unlocked = GameState.realm_index >= GameState.FOUNDATION_REALM
	for id in player.cooldowns:
		controls.cooling[id] = float(player.cooldowns[id]) / float(Player.COOLDOWNS[id])

	_update_marker()
	hud.update_stats(player.breakthrough_progress, player.meditating)

	_autosave += delta
	if _autosave >= AUTOSAVE_SECONDS:
		save_now()


func _update_use_target() -> void:
	_use_target = ""
	var label: String = ""
	for npc in npcs:
		if player.global_position.distance_to(npc.global_position) < USE_RANGE:
			_use_target = npc.npc_id
			label = "Talk"
	if player.global_position.distance_to(landmarks.chest_position) < USE_RANGE and not GameState.flags.has("isle_chest"):
		_use_target = "isle_chest"
		label = "Open"
	controls.use_label = label


## Where the current quest points, or null when there is nowhere to go.
func quest_target() -> Variant:
	var quest: Dictionary = GameState.current_quest()
	if quest.is_empty():
		return null
	match str(quest["kind"]):
		"talk":
			return npcs[0].global_position
		"open":
			return landmarks.chest_position
		"collect":
			return _nearest_in_group("pickups", "stone")
		"kill":
			return _nearest_in_group("enemies", str(quest["target"]))
	return null


func _nearest_in_group(group: String, kind: String) -> Variant:
	var best: Variant = null
	var best_distance: float = INF
	for node in get_tree().get_nodes_in_group(group):
		var spatial := node as Node3D
		if str(spatial.get("kind")) != kind or not spatial.visible:
			continue
		var distance: float = player.global_position.distance_to(spatial.global_position)
		if distance < best_distance:
			best = spatial.global_position
			best_distance = distance
	return best


func _update_marker() -> void:
	var goal: Variant = quest_target()
	if goal == null:
		hud.marker_distance = -1.0
		return
	var gap: Vector3 = goal - player.global_position
	var local: Vector3 = gap.rotated(Vector3.UP, -camera_rig.yaw)
	hud.marker_angle = atan2(local.x, -local.z)
	hud.marker_distance = gap.length()


func _on_respawned() -> void:
	chunks.load_now(player.position, 1)
	camera_rig.snap()


func save_now() -> void:
	_autosave = 0.0
	if not player.dead:
		GameState.saved_position = player.position
		GameState.has_saved_position = true
		GameState.save_game()


func _notification(what: int) -> void:
	if player == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		controls.release_all()
		save_now()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		save_now()
		get_tree().quit()
