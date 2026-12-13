@tool
extends SceneTree
## Export deterministic ZERO MERCY tile batches as JSON files.
## Run with:
## godot --headless --path . --script res://tools/world/export_procedural_batches.gd
## Optional args: -- --first=0 --last=342 --out=user://procedural_batches
##
## These are synthetic gameplay placeholders, NOT real OSM or measured DEM data.

const BATCH_SIZE := 256
const DEFAULT_FIRST_BATCH := 0
const DEFAULT_LAST_BATCH := 342
const DEFAULT_OUTPUT := "user://procedural_batches"

func _initialize() -> void:
	var first_batch := DEFAULT_FIRST_BATCH
	var last_batch := DEFAULT_LAST_BATCH
	var output_dir := DEFAULT_OUTPUT

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--first="):
			first_batch = int(arg.trim_prefix("--first="))
		elif arg.begins_with("--last="):
			last_batch = int(arg.trim_prefix("--last="))
		elif arg.begins_with("--out="):
			output_dir = arg.trim_prefix("--out=")

	if first_batch < 0 or last_batch < first_batch:
		push_error("Invalid batch range: %d..%d" % [first_batch, last_batch])
		quit(1)
		return

	var absolute_dir := ProjectSettings.globalize_path(output_dir)
	var dir_error := DirAccess.make_dir_recursive_absolute(absolute_dir)
	if dir_error != OK:
		push_error("Cannot create output directory: %s (error %d)" % [absolute_dir, dir_error])
		quit(1)
		return

	var exported_tiles := 0
	for batch_index in range(first_batch, last_batch + 1):
		var tiles := ProceduralTileProvider.get_batch(batch_index)
		if tiles.is_empty():
			push_error("Batch %d returned no tiles" % batch_index)
			quit(1)
			return

		var first_id: int = tiles[0]["tile_id"]
		var last_id: int = tiles[tiles.size() - 1]["tile_id"]
		var payload := {
			"format": "zero_mercy_procedural_batch_v1",
			"source": "SYNTHETIC_PROCEDURAL_GAME_DATA_NOT_REAL_OSM_OR_DEM",
			"batch_index": batch_index,
			"tile_count": tiles.size(),
			"tile_id_start": first_id,
			"tile_id_end": last_id,
			"tiles": tiles
		}
		var file_name := "batch_%05d.json" % batch_index
		var file_path := absolute_dir.path_join(file_name)
		var file := FileAccess.open(file_path, FileAccess.WRITE)
		if file == null:
			push_error("Cannot write %s (error %d)" % [file_path, FileAccess.get_open_error()])
			quit(1)
			return
		file.store_string(JSON.stringify(payload))
		file.close()
		exported_tiles += tiles.size()
		print("Exported batch %d: tile IDs %d..%d (%d tiles)" % [batch_index, first_id, last_id, tiles.size()])

	print("DONE: exported %d tiles across %d batches to %s" % [exported_tiles, last_batch - first_batch + 1, absolute_dir])
	quit(0)
