extends Node
# This script is an "Autoload": Godot loads it once when the game starts,
# and every other script can use it by its name:  GameDB.get_item(1)

const DB_SOURCE = "res://Database/detective_game.db"  # the file inside your project
const DB_COPY = "user://detective_game.db"            # the copy the game really uses
const VERSION_FILE = "user://db_version.txt"          # remembers which database version the copy is
const MENU_SCENE = "res://Scenes/main_menu.tscn"

# Change this number every time you change the database file in DB Browser.
# When it changes, the game makes a new copy of the database (and forgets old saved games).
const DB_VERSION = 1

# true = always start with a fresh database copy (then Continue does not work after a restart).
# Keep it false to use saving and the Continue button.
const RESET_COPY_ON_START = false

var db: SQLite
var current_save_id: int = 1   # which save we are playing (1 = the test save)
var selected_item_id: int = 0  # the item picked in the inventory (0 = none)
var new_item_ids: Array = []   # items the player has not looked at yet (they get a "!")
var new_clue_ids: Array = []   # clues the player has not looked at yet
var last_scene_file = ""       # the scene we last saved as "where the player is"

func _ready():
	_prepare_database_copy()

	db = SQLite.new()
	db.path = DB_COPY
	db.foreign_keys = true
	if not db.open_db():
		push_error("Could not open the database")
		return

	# While building: every run starts with no clues found and nothing solved
	if RESET_COPY_ON_START:
		start_new_game()

	print("Database opened. Items found: ", get_all_items().size())

# A finished game cannot write inside res://, so we work on a copy in user://
func _prepare_database_copy():
	var needs_copy = RESET_COPY_ON_START or not FileAccess.file_exists(DB_COPY) or _saved_version() != DB_VERSION
	if needs_copy:
		DirAccess.copy_absolute(DB_SOURCE, DB_COPY)
		var file = FileAccess.open(VERSION_FILE, FileAccess.WRITE)
		file.store_string(str(DB_VERSION))

func _saved_version() -> int:
	if not FileAccess.file_exists(VERSION_FILE):
		return 0
	var file = FileAccess.open(VERSION_FILE, FileAccess.READ)
	return int(file.get_as_text())

# Every time a new scene (not the menu) is shown, remember it as the place to continue from
func _process(_delta):
	if db == null:
		return
	var scene = get_tree().current_scene
	if scene == null:
		return
	var path = scene.scene_file_path
	if path == MENU_SCENE:
		last_scene_file = ""
		return
	if path != "" and path != last_scene_file:
		last_scene_file = path
		remember_scene(path)

# ---------- Reading game content ----------

func get_all_items() -> Array:
	db.query("SELECT * FROM items;")
	return db.query_result

func get_item(item_id: int) -> Dictionary:
	db.query_with_bindings("SELECT * FROM items WHERE item_id = ?;", [item_id])
	if db.query_result.is_empty():
		return {}
	return db.query_result[0]

func get_character(character_id: int) -> Dictionary:
	db.query_with_bindings("SELECT * FROM characters WHERE character_id = ?;", [character_id])
	if db.query_result.is_empty():
		return {}
	return db.query_result[0]

func get_dialogue(character_id: int, scene_id: int) -> Array:
	db.query_with_bindings(
		"SELECT * FROM dialogue WHERE character_id = ? AND scene_id = ? ORDER BY line_order;",
		[character_id, scene_id])
	return db.query_result

# All deductions (the puzzles of the evidence board)
func get_deductions() -> Array:
	db.query("SELECT * FROM deductions ORDER BY deduction_id;")
	return db.query_result

# The ids of the clues needed for one deduction, for example [1, 2]
func get_deduction_clue_ids(deduction_id: int) -> Array:
	db.query_with_bindings("SELECT clue_id FROM deduction_clues WHERE deduction_id = ?;", [deduction_id])
	var rows = db.query_result
	var ids = []
	for row in rows:
		ids.append(int(row["clue_id"]))
	return ids

# ---------- Reading and writing the save ----------

func start_new_game() -> void:
	db.query_with_bindings("DELETE FROM save_clues WHERE save_id = ?;", [current_save_id])
	db.query_with_bindings("DELETE FROM save_deductions WHERE save_id = ?;", [current_save_id])
	db.query_with_bindings("UPDATE save_inventory SET item_id = NULL WHERE save_id = ?;", [current_save_id])
	db.query_with_bindings("DELETE FROM save_flags WHERE save_id = ?;", [current_save_id])
	selected_item_id = 0
	new_item_ids.clear()
	new_clue_ids.clear()
	db.query_with_bindings("UPDATE saves SET current_scene_file = NULL WHERE save_id = ?;", [current_save_id])
	last_scene_file = ""

# ---------- Where the player is (for the Continue button) ----------

func remember_scene(path: String) -> void:
	db.query_with_bindings(
		"UPDATE saves SET current_scene_file = ?, updated_at = CURRENT_TIMESTAMP WHERE save_id = ?;",
		[path, current_save_id])

func get_saved_scene_file() -> String:
	db.query_with_bindings("SELECT current_scene_file FROM saves WHERE save_id = ?;", [current_save_id])
	if db.query_result.is_empty() or db.query_result[0]["current_scene_file"] == null:
		return ""
	return db.query_result[0]["current_scene_file"]

func has_saved_game() -> bool:
	return get_saved_scene_file() != ""

func get_inventory(save_id: int) -> Array:
	db.query_with_bindings(
		"SELECT si.slot_index, si.item_id, i.name, i.icon_file " +
		"FROM save_inventory si LEFT JOIN items i ON i.item_id = si.item_id " +
		"WHERE si.save_id = ? ORDER BY si.slot_index;", [save_id])
	return db.query_result

func set_slot_item(save_id: int, slot_index: int, item_id) -> void:
	db.query_with_bindings(
		"UPDATE save_inventory SET item_id = ? WHERE save_id = ? AND slot_index = ?;",
		[item_id, save_id, slot_index])

# --- clues ---

func add_clue(save_id: int, clue_id: int) -> void:
	if not has_clue(save_id, clue_id):
		new_clue_ids.append(clue_id)   # a new clue: it gets a "!" on the board
	db.query_with_bindings(
		"INSERT OR IGNORE INTO save_clues (save_id, clue_id) VALUES (?, ?);", [save_id, clue_id])

# When the player picks up an item, the matching clue card is found too
func add_clue_for_item(save_id: int, item_id: int) -> void:
	db.query_with_bindings("SELECT clue_id FROM clues WHERE item_id = ?;", [item_id])
	var rows = db.query_result
	for row in rows:
		add_clue(save_id, int(row["clue_id"]))

func has_clue(save_id: int, clue_id: int) -> bool:
	db.query_with_bindings(
		"SELECT 1 FROM save_clues WHERE save_id = ? AND clue_id = ?;", [save_id, clue_id])
	return not db.query_result.is_empty()
	
	# True if the player already picked up this item (so it does not come back when a scene is loaded again)
func has_picked_up(save_id: int, item_id: int) -> bool:
	db.query_with_bindings(
		"SELECT 1 FROM save_clues sc JOIN clues c ON c.clue_id = sc.clue_id " +
		"WHERE sc.save_id = ? AND c.item_id = ?;", [save_id, item_id])
	return not db.query_result.is_empty()

# The clues the player has found (name, description ...)
func get_found_clues(save_id: int) -> Array:
	db.query_with_bindings(
		"SELECT c.* FROM save_clues sc JOIN clues c ON c.clue_id = sc.clue_id " +
		"WHERE sc.save_id = ? ORDER BY sc.found_at, c.clue_id;", [save_id])
	return db.query_result

# --- deductions ---

# --- flags: things the player has done (for example "drawer_open") ---

func set_flag(save_id: int, flag: String) -> void:
	db.query_with_bindings("INSERT OR IGNORE INTO save_flags (save_id, flag) VALUES (?, ?);", [save_id, flag])

func has_flag(save_id: int, flag: String) -> bool:
	db.query_with_bindings("SELECT 1 FROM save_flags WHERE save_id = ? AND flag = ?;", [save_id, flag])
	return not db.query_result.is_empty()

func mark_deduction_solved(save_id: int, deduction_id: int) -> void:
	db.query_with_bindings(
		"INSERT OR IGNORE INTO save_deductions (save_id, deduction_id) VALUES (?, ?);",
		[save_id, deduction_id])

func is_deduction_solved(save_id: int, deduction_id: int) -> bool:
	db.query_with_bindings(
		"SELECT 1 FROM save_deductions WHERE save_id = ? AND deduction_id = ?;",
		[save_id, deduction_id])
	return not db.query_result.is_empty()

# The conclusions of the solved deductions, as a list of texts
func get_solved_conclusions(save_id: int) -> Array:
	db.query_with_bindings(
		"SELECT d.conclusion FROM save_deductions sd JOIN deductions d ON d.deduction_id = sd.deduction_id " +
		"WHERE sd.save_id = ? ORDER BY d.deduction_id;", [save_id])
	var rows = db.query_result
	var texts = []
	for row in rows:
		texts.append(row["conclusion"])
	return texts

func _exit_tree():
	if db:
		db.close_db()
