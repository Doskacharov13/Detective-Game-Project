extends Node2D

const SCENE_ID = 1   # this scene's id in the database

# The two looks of the office: normal, and with the blacklight on
const DAY = preload("res://art/backgrounds/precinct_day.png")
const BLACKLIGHT_VIEW = preload("res://art/backgrounds/precinct_night_no_lamps.png")

@onready var background: Sprite2D = $Background
@onready var uv_layer: Sprite2D = $UVLayer
@onready var message_label: Label = $UI/MessageLabel
@onready var blacklight_button: TextureButton = $UI/BlacklightButton
@onready var board_button: TextureButton = $UI/BoardButton

@onready var inventory = $UI/Inventory/InventoryContainer

var blacklight_on = false

func _ready():
	_remove_collected_items()
	_restore_use_states()
	for hotspot in $Hotspots.get_children():
		hotspot.clicked.connect(_on_hotspot_clicked)
	blacklight_button.pressed.connect(_on_blacklight_pressed)
	board_button.pressed.connect(EvidenceBoard.open)
		# A "!" on the board button while there is a new clue and the board is closed
	NewBadge.attach(board_button, Vector2(86, -6), 44.0, func(): return GameDB.new_clue_ids.size() > 0 and not EvidenceBoard.visible)
	DialogueBox.item_given.connect(_on_item_given)
	_update_blacklight()
	message_label.text = "Precinct Office. Your desk."

func _on_blacklight_pressed():
	blacklight_on = not blacklight_on
	_update_blacklight()
	message_label.text = "The blacklight is on." if blacklight_on else "The blacklight is off."

func _update_blacklight():
	background.texture = BLACKLIGHT_VIEW if blacklight_on else DAY
	uv_layer.visible = blacklight_on
	for hotspot in $Hotspots.get_children():
		if hotspot.only_in_blacklight:
			hotspot.set_active(blacklight_on)
		elif hotspot.hide_in_blacklight:
			hotspot.set_active(not blacklight_on)

func _on_hotspot_clicked(hotspot):
	# A door or exit: change to another scene
	if hotspot.go_to_scene != "":
		get_tree().change_scene_to_file.call_deferred(hotspot.go_to_scene)
		return
		# A person: start the conversation
	if hotspot.character_id > 0:
		DialogueBox.start(hotspot.character_id, SCENE_ID)
		return
		
	# Hotspots that hold an item: put it in the inventory
	if hotspot.pickup and hotspot.item_id > 0:
		_pick_up(hotspot)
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
		hotspot.queue_free()   # the hotspot (and its picture) disappears from the scene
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
# A conversation gave the player an item (for example the photograph from the captain)
func _on_item_given(item_id):
	if inventory.add_item(item_id):
		var item = GameDB.get_item(item_id)
		GameDB.add_clue_for_item(GameDB.current_save_id, item_id)
		message_label.text = "You received: " + item["name"] + ". A new card is on the evidence board."
	else:
		message_label.text = "Your inventory is full."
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
