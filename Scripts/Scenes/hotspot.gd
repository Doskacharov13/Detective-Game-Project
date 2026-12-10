extends Area2D
# A clickable spot in a scene. Put a CollisionShape2D (rectangle) inside it.

signal clicked(hotspot)

@export var hotspot_name: String = "Hotspot"
@export_multiline var message: String = ""   # text shown when clicked (empty = automatic text)
@export var item_id: int = 0                 # the item's id in the database (0 = not an item)
@export var pickup: bool = false             # true = clicking puts the item in the inventory
@export var clue_id: int = 0                 # a clue card this spot gives (0 = none)
@export var linked_node: NodePath            # a picture that disappears when the item is picked up
@export var character_id: int = 0            # a person: clicking starts a conversation with them
@export_file("*.tscn") var go_to_scene: String = ""   # clicking changes to this scene (empty = stay)
@export var only_in_blacklight: bool = false # only exists while the blacklight is on
@export var hide_in_blacklight: bool = false # only exists while the blacklight is off
@export var show_outline: bool = false       # turn this ON if you want to see the yellow boxes
@export var requires_clue_id: int = 0          # only exists once the player has found this clue (0 = always)
@export_group("Use an item on this spot")
@export var required_item_id: int = 0          # the item the player must use here (0 = none)
@export var flag: String = ""                  # a name saved when it is opened, for example "drawer_open"
@export var wrong_item_message: String = "That doesn't work here."
@export_multiline var success_message: String = ""
@export var done_message: String = "It is already open."
@export var consume_item: bool = false        # true = the item disappears from the inventory
@export var reward_item_id: int = 0            # an item the player receives (0 = none)
@export var reveal_node: NodePath              # a picture that appears (for example an open drawer)
@export var hide_node: NodePath                # a picture that disappears (for example the closed drawer)

var hovering = false

func _ready():
	input_pickable = true
	input_event.connect(_on_input_event)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	if only_in_blacklight:
		set_active(false)

# Turns the hotspot on or off (invisible and not clickable when off)
func set_active(on: bool):
	visible = on
	input_pickable = on
	$CollisionShape2D.set_deferred("disabled", not on)
	if not on:
		hovering = false
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()

func _on_input_event(_viewport, event, _shape_idx):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)

func _on_mouse_entered():
	hovering = true
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	queue_redraw()

func _on_mouse_exited():
	hovering = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()

# Draws a yellow box so you can see where the hotspot is
func _draw():
	if not show_outline:
		return
	var shape = $CollisionShape2D.shape as RectangleShape2D
	var rect = Rect2(-shape.size / 2, shape.size)
	var alpha = 0.45 if hovering else 0.18
	draw_rect(rect, Color(1, 0.9, 0.4, alpha), true)
	draw_rect(rect, Color(1, 0.9, 0.4, 0.9), false, 2.0)

# Stops the hand cursor from getting stuck when the hotspot is removed
func _exit_tree():
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
