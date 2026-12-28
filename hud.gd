extends CanvasLayer
## Read-only display: bars, objective, direction marker, messages and dialogue.

var marker_angle: float = 0.0
var marker_distance: float = -1.0

var _realm: Label
var _resources: Label
var _health: ProgressBar
var _qi: ProgressBar
var _objective: Label
var _banner: Label
var _toast: Label
var _meditation: ProgressBar
var _dialogue: PanelContainer
var _speaker: Label
var _line: Label
var _marker := Control.new()

var _lines := PackedStringArray()
var _line_index: int = 0
var _toasts: Array[String] = []
var _toast_time: float = 0.0
var _banner_time: float = 0.0


func _ready() -> void:
	_realm = _label(24, Color(1.0, 0.9, 0.6))
	_health = _bar(Color(0.80, 0.22, 0.22))
	_qi = _bar(Color(0.25, 0.60, 0.95))
	_resources = _label(18, Color.WHITE)
	_objective = _label(19, Color.WHITE)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner = _label(34, Color(1.0, 0.93, 0.7))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast = _label(21, Color(0.8, 1.0, 0.92))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meditation = _bar(Color(0.95, 0.76, 0.25))

	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.draw.connect(_draw_marker)
	add_child(_marker)

	_dialogue = PanelContainer.new()
	_dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.12, 0.15, 0.92)
	style.border_color = Color(0.93, 0.80, 0.50)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(22)
	_dialogue.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 22)
	_speaker.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	_line = Label.new()
	_line.add_theme_font_size_override("font_size", 23)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(760, 80)
	var hint := Label.new()
	hint.text = "Tap to continue"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.7, 0.8, 0.82))
	column.add_child(_speaker)
	column.add_child(_line)
	column.add_child(hint)
	_dialogue.add_child(column)
	_dialogue.visible = false
	add_child(_dialogue)

	GameState.toast.connect(show_toast)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	back.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	add_child(bar)
	return bar


func _layout() -> void:
	var s: Vector2 = get_viewport().get_visible_rect().size
	_realm.position = Vector2(32, 18)
	_health.position = Vector2(32, 56)
	_health.size = Vector2(320, 20)
	_qi.position = Vector2(32, 82)
	_qi.size = Vector2(320, 16)
	_resources.position = Vector2(32, 104)
	_objective.position = Vector2(s.x - 412, 20)
	_objective.size = Vector2(380, 160)
	_banner.position = Vector2(s.x * 0.5 - 300, 120)
	_banner.size = Vector2(600, 50)
	_toast.position = Vector2(s.x * 0.5 - 260, 172)
	_toast.size = Vector2(520, 60)
	_meditation.position = Vector2(s.x * 0.5 - 160, s.y * 0.66)
	_meditation.size = Vector2(320, 18)
	_marker.position = Vector2(s.x * 0.5, 62)
	_dialogue.position = Vector2(s.x * 0.5 - 402, s.y - 230)


func update_stats(breakthrough_progress: float, meditating: bool) -> void:
	_realm.text = GameState.realm_title()
	_health.max_value = GameState.max_hp()
	_health.value = GameState.hp
	_qi.max_value = GameState.max_qi()
	_qi.value = GameState.qi
	var next: String = ""
	if GameState.has_next_realm():
		next = "Insight %d/%d   Stones %d/%d" % [GameState.insight, GameState.next_insight(), GameState.stones, GameState.next_stones()]
	else:
		next = "Insight %d   Stones %d" % [GameState.insight, GameState.stones]
	if GameState.can_breakthrough():
		next += "\nReady to break through - meditate!"
	if GameState.herbs > 0:
		next += "\nHerbs %d" % GameState.herbs
	_resources.text = next
	_objective.text = GameState.objective_text()
	_meditation.visible = meditating
	_meditation.max_value = 1.0
	_meditation.value = breakthrough_progress
	_marker.queue_redraw()


func _draw_marker() -> void:
	if marker_distance < 0.0:
		return
	var points := PackedVector2Array()
	for point in [Vector2(0, -20), Vector2(13, 12), Vector2(0, 5), Vector2(-13, 12)]:
		points.append(point.rotated(marker_angle))
	_marker.draw_colored_polygon(points, Color(1.0, 0.85, 0.35, 0.95))
	_marker.draw_string(ThemeDB.fallback_font, Vector2(-60, 42), "%d m" % int(marker_distance), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 17)


func show_banner(text: String) -> void:
	_banner.text = text
	_banner_time = 3.0


func show_toast(text: String) -> void:
	if _toasts.is_empty() or _toasts.back() != text:
		_toasts.append(text)


func is_dialogue_open() -> bool:
	return _dialogue.visible


func show_dialogue(speaker: String, lines: PackedStringArray) -> void:
	if lines.is_empty():
		return
	_lines = lines
	_line_index = 0
	_speaker.text = speaker
	_line.text = _lines[0]
	_dialogue.visible = true


func advance_dialogue() -> void:
	_line_index += 1
	if _line_index >= _lines.size():
		_dialogue.visible = false
	else:
		_line.text = _lines[_line_index]


func _process(delta: float) -> void:
	_banner_time -= delta
	_banner.modulate.a = clampf(_banner_time, 0.0, 1.0)
	_toast_time -= delta
	if _toast_time <= 0.0:
		if _toasts.is_empty():
			_toast.text = ""
		else:
			_toast.text = _toasts.pop_front()
			_toast_time = 1.3 if _toasts.size() > 1 else 2.6
