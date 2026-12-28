extends Node3D
## A villager who can be spoken to.

const CharacterModel = preload("res://scripts/actors/character_model.gd")

var npc_id: String = ""
var display_name: String = ""
var robe: Color = Color.GRAY
var hair: Color = Color.BLACK

var _model := CharacterModel.new()


func _ready() -> void:
	add_child(_model)
	_model.build(robe, Color(0.75, 0.6, 0.25), Color(0.93, 0.76, 0.62), hair, false)
	var label := Label3D.new()
	label.text = display_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.008
	label.modulate = Color(1.0, 0.9, 0.55)
	label.position.y = 2.5
	label.visibility_range_end = 35.0
	add_child(label)


func _process(delta: float) -> void:
	_model.animate(delta, 0.0, false, -1.0, false)
