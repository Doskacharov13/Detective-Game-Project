extends Button

var open_texture = preload("res://UI/Inventory/BackPackOpen.png")
var closed_texture = preload("res://UI/Inventory/BackPackClosed.png")

# The inventory panel is a sibling of this button in the scene tree
@onready var inventory_container = get_node("../InventoryContainer")

var is_open = false

func _ready():
	set_button_icon(closed_texture)
	toggle_mode = false
	pressed.connect(_on_pressed)
		# A "!" on the backpack while there is a new item and the inventory is closed
	NewBadge.attach(self, Vector2(size.x - 140, 10), 120.0, func(): return GameDB.new_item_ids.size() > 0 and not is_open)

func _on_pressed():
	is_open = !is_open
	inventory_container.visible = is_open

	if is_open:
		set_button_icon(open_texture)
	else:
		set_button_icon(closed_texture)
