extends CanvasLayer
## Data-driven cinematic sequence and in-game video playback for ZERO MERCY.
signal sequence_started(sequence_id: String)
signal sequence_step_changed(sequence_id: String, step_index: int)
signal sequence_finished(sequence_id: String)
signal video_started(path: String)

const CUTSCENES_PATH := "res://data/story/cutscenes.json"
var definitions: Dictionary = {}
var active_sequence_id := ""
var _steps: Array = []
var _step_index := -1
var _elapsed := 0.0
var _paused_world := false
var _root: Control
var _video: VideoStreamPlayer
var _shade: ColorRect
var _speaker: Label
var _subtitle: Label
var _hint: Label
var _title: Label
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _camera: Camera3D
var _camera_home_position := Vector3.ZERO
var _camera_home_rotation := Vector3.ZERO
var _camera_home_fov := 75.0
var _camera_from_position := Vector3.ZERO
var _camera_to_position := Vector3.ZERO
var _camera_from_rotation := Vector3.ZERO
var _camera_to_rotation := Vector3.ZERO
var _camera_from_fov := 75.0
var _camera_to_fov := 75.0
var _shot_blend := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_definitions()
	_build_player()
	if MissionManager.has_signal("mission_completed"):
		MissionManager.mission_completed.connect(_on_mission_completed)

func _on_mission_completed(mission_id: String) -> void:
	if active_sequence_id != "":
		return
	var routes: Dictionary = definitions.get("mission_complete_routes", {})
	var sequence_id := str(routes.get(mission_id, ""))
	if sequence_id != "":
		play_sequence(sequence_id)

func _load_definitions() -> void:
	if not FileAccess.file_exists(CUTSCENES_PATH):
		return
	var file := FileAccess.open(CUTSCENES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		definitions = parsed

func _build_player() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_video = VideoStreamPlayer.new()
	_video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video.expand = true
	_video.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_video)
	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.0, 0.0, 0.0, 0.92)
	_top_bar.anchor_right = 1.0
	_top_bar.offset_bottom = 54
	_root.add_child(_top_bar)
	_bottom_bar = ColorRect.new()
	_bottom_bar.color = Color(0.0, 0.0, 0.0, 0.92)
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.offset_top = -54
	_root.add_child(_bottom_bar)
	_title = Label.new()
	_title.position = Vector2(36, 14)
	_title.add_theme_color_override("font_color", Color(0.1, 0.85, 1.0))
	_title.add_theme_font_size_override("font_size", 16)
	_root.add_child(_title)
	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.005, 0.008, 0.02, 0.72)
	_root.add_child(_shade)
	var stack := VBoxContainer.new()
	stack.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	stack.anchor_left = 0.08
	stack.anchor_right = 0.92
	stack.anchor_top = 0.68
	stack.anchor_bottom = 0.94
	stack.add_theme_constant_override("separation", 8)
	_root.add_child(stack)
	_speaker = Label.new()
	_speaker.add_theme_color_override("font_color", Color(0.1, 0.9, 1.0))
	_speaker.add_theme_font_size_override("font_size", 18)
	stack.add_child(_speaker)
	_subtitle = Label.new()
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	_subtitle.add_theme_font_size_override("font_size", 26)
	stack.add_child(_subtitle)
	_hint = Label.new()
	_hint.text = "C  //  SKIP CINEMATIC"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_color_override("font_color", Color(0.35, 0.72, 0.82))
	stack.add_child(_hint)
	_root.visible = false

func play_sequence(sequence_id: String, pause_world: bool = true) -> bool:
	if active_sequence_id != "" or not definitions.has(sequence_id):
		return false
	var sequence: Dictionary = definitions[sequence_id]
	var steps: Variant = sequence.get("steps", [])
	if typeof(steps) != TYPE_ARRAY or steps.is_empty():
		return false
	active_sequence_id = sequence_id
	_steps = steps
	_step_index = -1
	_elapsed = 0.0
	_paused_world = pause_world
	if pause_world:
		get_tree().paused = true
	_root.visible = true
	sequence_started.emit(sequence_id)
	_advance_step()
	return true

func play_video(path: String, pause_world: bool = true) -> bool:
	if active_sequence_id != "" or not ResourceLoader.exists(path):
		return false
	active_sequence_id = "__video__"
	_steps = [{"video": path, "duration": 3600.0, "subtitle": "", "speaker": ""}]
	_step_index = -1
	_paused_world = pause_world
	if pause_world:
		get_tree().paused = true
	_root.visible = true
	sequence_started.emit(active_sequence_id)
	_advance_step()
	return true

func _process(delta: float) -> void:
	if active_sequence_id == "":
		return
	_elapsed += delta
	_update_camera_shot(delta)
	var step: Dictionary = _steps[_step_index]
	var duration := maxf(0.1, float(step.get("duration", 4.0)))
	if _elapsed >= duration:
		_advance_step()

func _unhandled_input(event: InputEvent) -> void:
	if active_sequence_id == "":
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		finish_sequence()
		get_viewport().set_input_as_handled()

func _advance_step() -> void:
	_step_index += 1
	if _step_index >= _steps.size():
		finish_sequence()
		return
	var step: Dictionary = _steps[_step_index]
	_elapsed = 0.0
	_title.text = str(definitions.get(active_sequence_id, {}).get("title", "ZERO MERCY // CINEMATIC")).to_upper()
	_set_camera_shot(step.get("camera", {}))
	_speaker.text = str(step.get("speaker", "")).to_upper()
	_subtitle.text = str(step.get("subtitle", ""))
	var video_path := str(step.get("video", ""))
	if video_path != "" and ResourceLoader.exists(video_path):
		var stream := load(video_path) as VideoStream
		if stream != null:
			_video.stream = stream
			_video.play()
			video_started.emit(video_path)
		else:
			_video.stop()
	else:
		_video.stop()
	sequence_step_changed.emit(active_sequence_id, _step_index)


func _set_camera_shot(config: Variant) -> void:
	if typeof(config) != TYPE_DICTIONARY:
		return
	if not is_instance_valid(_camera):
		var player := get_tree().get_first_node_in_group("player")
		_camera = player.get_node_or_null("CameraPivot/Camera3D") as Camera3D if player != null else null
		if _camera == null:
			return
		_camera_home_position = _camera.position
		_camera_home_rotation = _camera.rotation
		_camera_home_fov = _camera.fov
	_camera_from_position = _camera.position
	_camera_from_rotation = _camera.rotation
	_camera_from_fov = _camera.fov
	_camera_to_position = _camera_home_position + Vector3(
		float(config.get("x", 0.0)),
		float(config.get("y", 0.0)),
		float(config.get("z", 0.0))
	)
	_camera_to_rotation = _camera_home_rotation + Vector3(
		deg_to_rad(float(config.get("pitch", 0.0))),
		deg_to_rad(float(config.get("yaw", 0.0))),
		deg_to_rad(float(config.get("roll", 0.0)))
	)
	_camera_to_fov = clampf(float(config.get("fov", _camera_home_fov)), 35.0, 90.0)
	_shot_blend = 0.0

func _update_camera_shot(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	_shot_blend = minf(1.0, _shot_blend + delta * 0.65)
	var weight := _shot_blend * _shot_blend * (3.0 - 2.0 * _shot_blend)
	_camera.position = _camera_from_position.lerp(_camera_to_position, weight)
	_camera.rotation = _camera_from_rotation.lerp(_camera_to_rotation, weight)
	_camera.fov = lerpf(_camera_from_fov, _camera_to_fov, weight)

func _restore_camera() -> void:
	if is_instance_valid(_camera):
		_camera.position = _camera_home_position
		_camera.rotation = _camera_home_rotation
		_camera.fov = _camera_home_fov
	_camera = null

func finish_sequence() -> void:
	if active_sequence_id == "":
		return
	var finished_id := active_sequence_id
	_video.stop()
	_restore_camera()
	_root.visible = false
	active_sequence_id = ""
	_steps.clear()
	_step_index = -1
	if _paused_world:
		get_tree().paused = false
	_paused_world = false
	sequence_finished.emit(finished_id)

func is_playing() -> bool:
	return active_sequence_id != ""
