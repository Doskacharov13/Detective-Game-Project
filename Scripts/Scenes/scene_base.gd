extends Node2D
# One script for every scene. Put it on the root node and set the settings in the Inspector.
# The scene needs these nodes: Background, Hotspots, UI (with MessageLabel, BlacklightButton,
# BoardButton and the Inventory). A node called UVLayers is optional.

@export var scene_id: int = 0                  # this scene's id in the database
@export var scene_message: String = ""         # text shown when the scene starts
@export var normal_texture: Texture2D          # the normal picture
@export var blacklight_texture: Texture2D      # the picture while the blacklight is on (empty = darken the normal one)
@export var blacklight_tint: Color = Color(0.25, 0.3, 0.6)   # the dark blue look, used when there is no blacklight picture

@onready var background: Sprite2D = $Background
@onready var uv_layers = get_node_or_null("UVLayers")
@onready var message_label: Label = $UI/MessageLabel
@onready var blacklight_button: TextureButton = $UI/BlacklightButton
@onready var board_button: TextureButton = $UI/BoardButton
@onready var inventory = $UI/Inventory/InventoryContainer

var blacklight_on = false

func _ready():
	if normal_texture != null:
		background.texture = normal_texture

	_remove_collected_items()
	_restore_use_states()

	for hotspot in $Hotspots.get_children():
		hotspot.clicked.connect(_on_hotspot_clicked)
	blacklight_button.pressed.connect(_on_blacklight_pressed)
	board_button.pressed.connect(EvidenceBoard.open)
	DialogueBox.item_given.connect(_on_item_given)
	DialogueBox.finished.connect(_refresh_hotspots)

	# A "!" on the board button while there is a new clue and the board is closed
	NewBadge.attach(board_button, Vector2(86, -6), 44.0, func(): return GameDB.new_clue_ids.size() > 0 and not EvidenceBoard.visible)

	_update_blacklight()
	message_label.text = scene_message

# ---------- Blacklight ----------

func _on_blacklight_pressed():
	blacklight_on = not blacklight_on
	_update_blacklight()
	message_label.text = "The blacklight is on." if blacklight_on else "The blacklight is off."

func _update_blacklight():
	if blacklight_texture != null:
		background.texture = blacklight_texture if blacklight_on else normal_texture
	else:
		background.modulate = blacklight_tint if blacklight_on else Color.WHITE
	if uv_layers:
		uv_layers.visible = blacklight_on
	_refresh_hotspots()

# Turns each hotspot on or off, depending on the blacklight and on the clues the player has
func _refresh_hotspots():
	for hotspot in $Hotspots.get_children():
		if hotspot.is_queued_for_deletion():
			continue
		var on = true
		if hotspot.only_in_blacklight and not blacklight_on:
			on = false
		if hotspot.hide_in_blacklight and blacklight_on:
			on = false
		if hotspot.requires_clue_id > 0 and not GameDB.has_clue(GameDB.current_save_id, hotspot.requires_clue_id):
			on = false
		hotspot.set_active(on)

# ---------- Clicking a hotspot ----------

func _on_hotspot_clicked(hotspot):
	# A door or exit: change to another scene
	if hotspot.go_to_scene != "":
		get_tree().change_scene_to_file.call_deferred(hotspot.go_to_scene)
		return

	# A person: start the conversation
	if hotspot.character_id > 0:
		DialogueBox.start(hotspot.character_id, scene_id)
		return

	# An item: put it in the inventory
	if hotspot.pickup and hotspot.item_id > 0:
		_pick_up(hotspot)
		return

	# A clue (like the chemical trail): it goes on the evidence board
	if hotspot.clue_id > 0:
		GameDB.add_clue(GameDB.current_save_id, hotspot.clue_id)
		if hotspot.message != "":
			message_label.text = hotspot.message
		else:
			message_label.text = "You found a new clue. It is on the evidence board."
		_refresh_hotspots()
		return

	# A spot that needs an item (a lock, a drawer ...)
	if hotspot.required_item_id > 0:
		_use_item_on(hotspot)
		return

	message_label.text = hotspot.message

func _pick_up(hotspot):
	if inventory.add_item(hotspot.item_id):
		var item = GameDB.get_item(hotspot.item_id)
		# The matching clue card is now on the evidence board
		GameDB.add_clue_for_item(GameDB.current_save_id, hotspot.item_id)
		message_label.text = "Picked up: " + item["name"] + ". A new card is on the evidence board."

		# The picture of the item disappears from the scene too
		if not hotspot.linked_node.is_empty():
			var picture = hotspot.get_node_or_null(hotspot.linked_node)
			if picture:
				picture.queue_free()

		hotspot.queue_free()
	else:
		message_label.text = "Your inventory is full."

# A conversation gave the player an item (for example the almanac page from Marsh)
func _on_item_given(item_id):
	if inventory.add_item(item_id):
		var item = GameDB.get_item(item_id)
		GameDB.add_clue_for_item(GameDB.current_save_id, item_id)
		message_label.text = "You received: " + item["name"] + ". A new card is on the evidence board."
	else:
		message_label.text = "Your inventory is full."

# Items the player already picked up must not come back when the scene is loaded again
func _remove_collected_items():
	for hotspot in $Hotspots.get_children():
		if hotspot.pickup and hotspot.item_id > 0 and GameDB.has_picked_up(GameDB.current_save_id, hotspot.item_id):
			if not hotspot.linked_node.is_empty():
				var picture = hotspot.get_node_or_null(hotspot.linked_node)
				if picture:
					picture.queue_free()
			hotspot.queue_free()

# ---------- Using an item on a spot ----------

func _use_item_on(hotspot):
	var save_id = GameDB.current_save_id

	# Already opened before
	if GameDB.has_flag(save_id, hotspot.flag):
		message_label.text = hotspot.done_message
		return

	var selected = GameDB.selected_item_id
	if selected == 0:
		message_label.text = hotspot.message   # for example: "It is locked."
		return

	if selected != hotspot.required_item_id:
		message_label.text = hotspot.wrong_item_message
		return

	# The right item!
	GameDB.set_flag(save_id, hotspot.flag)
	message_label.text = hotspot.success_message
	if hotspot.consume_item:
		inventory.remove_item(selected)
	if hotspot.reward_item_id > 0:
		_give_item(hotspot.reward_item_id)
	_apply_open_state(hotspot)

# Shows or hides the pictures of an opened spot (for example an open drawer)
func _apply_open_state(hotspot):
	if not hotspot.reveal_node.is_empty():
		var shown = hotspot.get_node_or_null(hotspot.reveal_node)
		if shown:
			shown.visible = true
	if not hotspot.hide_node.is_empty():
		var hidden = hotspot.get_node_or_null(hotspot.hide_node)
		if hidden:
			hidden.visible = false

# When the scene is loaded again, spots that were opened before look opened
func _restore_use_states():
	for hotspot in $Hotspots.get_children():
		if hotspot.required_item_id > 0 and GameDB.has_flag(GameDB.current_save_id, hotspot.flag):
			_apply_open_state(hotspot)

func _give_item(item_id):
	if inventory.add_item(item_id):
		GameDB.add_clue_for_item(GameDB.current_save_id, item_id)
		message_label.text += " You received: " + GameDB.get_item(item_id)["name"] + "."
	else:
		message_label.text += " (Your inventory is full.)"
