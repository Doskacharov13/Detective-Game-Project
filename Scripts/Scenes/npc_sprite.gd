extends Sprite2D
# A person in a scene who "talks": while the character speaks, the mouth switches
# between two pictures (closed and open).

@export var character_id: int = 0            # the character's id in the database
@export var closed_texture: Texture2D        # picture with the mouth closed
@export var open_texture: Texture2D          # picture with the mouth open

var speaking = false
var mouth_open = false
var timer = 0.0
var next_switch = 0.12

func _ready():
	texture = closed_texture
	DialogueBox.speaking_changed.connect(_on_speaking_changed)

func _on_speaking_changed(id, is_speaking):
	if id != character_id:
		return
	speaking = is_speaking
	timer = 0.0
	_set_mouth(is_speaking)   # starts with the mouth open, ends with it closed

func _process(delta):
	if not speaking:
		return
	timer += delta
	if timer >= next_switch:
		timer = 0.0
		next_switch = randf_range(0.09, 0.2)   # a little random, so it looks natural
		_set_mouth(not mouth_open)

func _set_mouth(open: bool):
	mouth_open = open
	texture = open_texture if open else closed_texture
