extends Control
## Multitouch controls: floating joystick on the left, camera drag and action
## buttons on the right. Each finger is tracked by its own index.

signal action(id: String)
signal look(delta: Vector2)

const STICK_RADIUS: float = 90.0
const DEAD_ZONE: float = 0.12

var move_vector: Vector2 = Vector2.ZERO
var dialogue_open: bool = false
var flying: bool = false
var nova_unlocked: bool = false
var use_label: String = ""
var cooling: Dictionary = {} # id -> 0..1 remaining

var _stick_finger: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _look_finger: int = -1
var _held: Dictionary = {} # finger -> button id


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_held(id: String) -> bool:
	return _held.values().has(id)


func release_all() -> void:
	_stick_finger = -1
	_look_finger = -1
	_held.clear()
	move_vector = Vector2.ZERO
	queue_redraw()


func buttons() -> Dictionary:
	var s: Vector2 = get_viewport_rect().size
	var result: Dictionary = {
		"attack": ["Strike", s + Vector2(-135, -135), 70.0],
		"crescent": ["Crescent", s + Vector2(-295, -100), 50.0],
		"dash": ["Step", s + Vector2(-160, -292), 48.0],
		"jump": ["Rise" if flying else "Jump", s + Vector2(-55, -262), 45.0],
		"fly": ["Land" if flying else "Sword", s + Vector2(-270, -335), 45.0],
		"meditate": ["Meditate", s + Vector2(-405, -75), 48.0],
	}
	if flying:
		result["descend"] = ["Fall", s + Vector2(-55, -368), 45.0]
	if nova_unlocked:
		result["nova"] = ["Drum", s + Vector2(-275, -220), 50.0]
	if not use_label.is_empty():
		result["use"] = [use_label, s + Vector2(-430, -210), 56.0]
	return result


func _button_at(point: Vector2) -> String:
	var all: Dictionary = buttons()
	for id in all:
		if point.distance_to(all[id][1]) <= float(all[id][2]) * 1.1:
			return id
	return ""


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)


func _press(finger: int, point: Vector2) -> void:
	if dialogue_open:
		action.emit("advance")
		return
	var id: String = _button_at(point)
	if not id.is_empty():
		_held[finger] = id
		action.emit(id)
	elif point.x < get_viewport_rect().size.x * 0.45 and _stick_finger < 0:
		_stick_finger = finger
		_stick_origin = point
	elif _look_finger < 0:
		_look_finger = finger
	queue_redraw()


func _release(finger: int) -> void:
	_held.erase(finger)
	if finger == _stick_finger:
		_stick_finger = -1
		move_vector = Vector2.ZERO
	if finger == _look_finger:
		_look_finger = -1
	queue_redraw()


func _drag(finger: int, point: Vector2, relative: Vector2) -> void:
	if finger == _stick_finger:
		var raw: Vector2 = ((point - _stick_origin) / STICK_RADIUS).limit_length(1.0)
		move_vector = raw if raw.length() > DEAD_ZONE else Vector2.ZERO
		queue_redraw()
	elif finger == _look_finger:
		look.emit(relative)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if dialogue_open:
		return
	var s: Vector2 = get_viewport_rect().size
	var origin: Vector2 = _stick_origin if _stick_finger >= 0 else Vector2(170, s.y - 160)
	draw_circle(origin, STICK_RADIUS, Color(1, 1, 1, 0.10))
	draw_arc(origin, STICK_RADIUS, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 2.0)
	draw_circle(origin + move_vector * STICK_RADIUS, 36.0, Color(1, 1, 1, 0.40))

	var font: Font = ThemeDB.fallback_font
	var all: Dictionary = buttons()
	for id in all:
		var label: String = all[id][0]
		var center: Vector2 = all[id][1]
		var radius: float = all[id][2]
		var fill := Color(0.05, 0.18, 0.22, 0.55)
		if is_held(id):
			fill = Color(0.25, 0.60, 0.62, 0.75)
		draw_circle(center, radius, fill)
		var left: float = float(cooling.get(id, 0.0))
		if left > 0.0:
			draw_arc(center, radius - 5.0, -PI / 2.0, -PI / 2.0 + TAU * left, 32, Color(1, 0.8, 0.3, 0.9), 7.0)
		draw_arc(center, radius, 0.0, TAU, 40, Color(0.93, 0.80, 0.50, 0.85), 2.0)
		draw_string(font, center + Vector2(-radius, 6), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 19)
