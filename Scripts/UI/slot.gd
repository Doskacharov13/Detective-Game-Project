extends Panel
signal changed   # sent when the item in this slot changes
@onready var item: TextureRect = $Item

var item_id: int = 0   # the item's id in the database (0 = no id)
var is_active = false  # true when this slot is the selected one

var normal_style: StyleBox
var active_style: StyleBoxTexture

func _ready():
	# Let the Slot itself receive the mouse, not the picture inside it
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# All slots join one group so we can find them together
	add_to_group("slots")
	
	# A "!" on a new item, until the player looks at it
	NewBadge.attach(self, Vector2(96, 4), 60.0, func(): return not is_empty() and GameDB.new_item_ids.has(item_id))
	mouse_entered.connect(_on_slot_hovered)



	# Remember the normal look, and prepare the glowing "active" look
	normal_style = get_theme_stylebox("panel")
	active_style = StyleBoxTexture.new()
	active_style.texture = preload("res://UI/Inventory/Inventory_Slot_Active.png")

# ---------- Content of the slot ----------

func is_empty() -> bool:
	return item.texture == null

func put_item(new_id: int, new_texture: Texture2D):
	item_id = new_id
	item.texture = new_texture
	if is_active:
		GameDB.selected_item_id = item_id
	changed.emit()

func clear_item():
	item_id = 0
	item.texture = null
	if is_active:
		GameDB.selected_item_id = 0
	changed.emit()

# ---------- Active slot ----------

# Click on a slot to make it the active one
# Left click: select this slot. Right click: select nothing.
func _gui_input(event):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			set_active()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			deselect()

func _on_slot_hovered():
	GameDB.new_item_ids.erase(item_id)   # the player looked at it, so it is not new any more

# This slot becomes active, all the others go back to normal.
# The item in it is now the "selected item" the player can use on things.
func set_active():
	for slot in get_tree().get_nodes_in_group("slots"):
		slot.set_highlight(slot == self)
	GameDB.selected_item_id = item_id if not is_empty() else 0

func deselect():
	set_highlight(false)
	GameDB.selected_item_id = 0

func set_highlight(on: bool):
	is_active = on
	if on:
		add_theme_stylebox_override("panel", active_style)
	else:
		add_theme_stylebox_override("panel", normal_style)

# ---------- Drag and drop ----------

# Godot calls this when you press and drag on this slot
func _get_drag_data(_at_position):
	if is_empty():
		return null # empty slot, nothing to drag

	# Small picture that follows the mouse while dragging
	var preview = TextureRect.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE # IMPORTANT: otherwise it blocks the drop
	preview.texture = item.texture
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = Vector2(100, 100)
	preview.position = -preview.size / 2 # centered on the mouse
	var holder = Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(preview)
	set_drag_preview(holder)

	# Fade the item in its original slot while dragging
	item.modulate.a = 0.3

	return {"from_slot": self, "item_id": item_id, "texture": item.texture}

# Godot calls this on the slot under the mouse: can the item be dropped here?
func _can_drop_data(_at_position, data):
	return typeof(data) == TYPE_DICTIONARY and data.has("from_slot")

# Godot calls this when you release the mouse over this slot
func _drop_data(_at_position, data):
	var from_slot = data["from_slot"]
	if from_slot == self:
		return

	# Swap: if this slot is empty, the item simply moves here
	var my_id = item_id
	var my_texture = item.texture
	put_item(data["item_id"], data["texture"])
	from_slot.put_item(my_id, my_texture)

	# The slot you dropped on becomes the active one
	set_active()

# Restore the item's look when any drag ends (dropped or cancelled)
func _notification(what):
	if what == NOTIFICATION_DRAG_END:
		item.modulate.a = 1.0
