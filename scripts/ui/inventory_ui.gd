extends CanvasLayer
## Cyberpunk inventory overlay. Press I to open; number keys select quick slots.
var _panel: PanelContainer
var _grid: GridContainer
var _status: Label
var _player: Node
var _open := false

func _ready() -> void:
	layer = 40
	_build_ui()
	_player = get_tree().get_first_node_in_group("player")
	visible = false
	InventoryManager.inventory_changed.connect(_refresh)
	InventoryManager.selection_changed.connect(_refresh_selection)
	_refresh(InventoryManager.get_snapshot())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_I:
			_open = not _open
			visible = _open
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _open else Input.MOUSE_MODE_CAPTURED
			if _open:
				_refresh(InventoryManager.get_snapshot())
			get_viewport().set_input_as_handled()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_6:
			InventoryManager.select_slot(event.keycode - KEY_1)
			get_viewport().set_input_as_handled()

func _build_ui() -> void:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.002, 0.008, 0.02, 0.78)
	overlay.add_child(dim)
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -360
	_panel.offset_right = 360
	_panel.offset_top = -275
	_panel.offset_bottom = 275
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.022, 0.04, 0.98)
	style.border_color = Color(0.0, 0.78, 0.95, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	_panel.add_theme_stylebox_override("panel", style)
	overlay.add_child(_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_panel.add_child(outer)
	var header := HBoxContainer.new()
	outer.add_child(header)
	var title := Label.new()
	title.text = "DARA OS  //  FIELD INVENTORY"
	title.add_theme_color_override("font_color", Color(0.1, 0.9, 1.0))
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "CLOSE  [I]"
	close.pressed.connect(func(): _set_open(false))
	header.add_child(close)
	var subtitle := Label.new()
	subtitle.text = "24 STORAGE SLOTS     •     1–6 QUICK SELECT"
	subtitle.add_theme_color_override("font_color", Color(0.4, 0.7, 0.78))
	outer.add_child(subtitle)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	outer.add_child(_grid)
	_status = Label.new()
	_status.text = "Select a slot to inspect an item."
	_status.add_theme_color_override("font_color", Color(0.25, 0.9, 1.0))
	outer.add_child(_status)
	var use_button := Button.new()
	use_button.text = "USE SELECTED ITEM"
	use_button.pressed.connect(_use_selected)
	outer.add_child(use_button)

func _set_open(value: bool) -> void:
	_open = value
	visible = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED

func _refresh(_items: Array) -> void:
	if _grid == null:
		return
	for child in _grid.get_children():
		child.queue_free()
	for i in range(24):
		var item: Dictionary = InventoryManager.items[i] if i < InventoryManager.items.size() else {}
		var button := Button.new()
		button.custom_minimum_size = Vector2(100, 78)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if item.is_empty():
			button.text = "%02d\n— EMPTY —" % (i + 1)
		else:
			button.text = "%02d\n%s\nx%d" % [i + 1, str(item.get("name", item.get("id", "ITEM"))), int(item.get("quantity", 1))]
		button.pressed.connect(InventoryManager.select_slot.bind(i))
		_grid.add_child(button)
	_refresh_selection(InventoryManager.selected_slot, InventoryManager.get_selected_item())

func _refresh_selection(slot_index: int, item: Dictionary) -> void:
	if _status == null:
		return
	if item.is_empty():
		_status.text = "SLOT %02d  //  EMPTY" % (slot_index + 1)
	else:
		_status.text = "SLOT %02d  //  %s  //  x%d" % [slot_index + 1, str(item.get("name", item.get("id", "ITEM"))), int(item.get("quantity", 1))]

func _use_selected() -> void:
	var item := InventoryManager.get_selected_item()
	if item.is_empty():
		return
	var data: Dictionary = item.get("metadata", {})
	var effect := str(data.get("effect", ""))
	if effect == "heal" and is_instance_valid(_player) and _player.has_method("heal"):
		_player.call("heal", float(data.get("amount", 25.0)))
	elif effect == "ammo" and is_instance_valid(_player) and _player.has_method("add_ammo"):
		_player.call("add_ammo", int(data.get("amount", 12)))
	else:
		_status.text = "This item has no usable action configured."
		return
	InventoryManager.remove_item(str(item.get("id", "")), 1)
