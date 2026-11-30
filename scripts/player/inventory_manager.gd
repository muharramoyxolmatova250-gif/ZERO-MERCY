extends Node
## Data-only inventory foundation. Physical world pickups stay in the world until
## the interaction controller confirms a successful pickup; this manager never
## teleports meshes or attaches objects to the player's hand.

signal inventory_changed(items: Array)
signal item_added(item_id: String, quantity: int)
signal item_removed(item_id: String, quantity: int)
signal selection_changed(slot_index: int, item: Dictionary)

@export_range(1, 60, 1) var slot_capacity: int = 24
var items: Array[Dictionary] = []
var selected_slot: int = 0


func _ready() -> void:
	items.resize(slot_capacity)
	for i in range(slot_capacity):
		items[i] = {}


func add_item(item_id: String, display_name: String, quantity: int = 1, max_stack: int = 20, metadata: Dictionary = {}) -> bool:
	if item_id.strip_edges().is_empty() or quantity <= 0:
		return false
	var remaining := quantity
	var stack_limit := maxi(1, max_stack)
	# Capacity check is atomic: never partially add an item while leaving its
	# physical world pickup untouched (that would duplicate the partial amount).
	var available := 0
	for slot in items:
		if str(slot.get("id", "")) == item_id:
			available += maxi(0, int(slot.get("max_stack", stack_limit)) - int(slot.get("quantity", 0)))
		elif slot.is_empty():
			available += stack_limit
	if available < quantity:
		return false
	for i in range(items.size()):
		var slot: Dictionary = items[i]
		if str(slot.get("id", "")) == item_id and int(slot.get("quantity", 0)) < int(slot.get("max_stack", stack_limit)):
			var room: int = int(slot.get("max_stack", stack_limit)) - int(slot.get("quantity", 0))
			var moved: int = mini(room, remaining)
			slot["quantity"] = int(slot["quantity"]) + moved
			items[i] = slot
			remaining -= moved
			if remaining == 0:
				item_added.emit(item_id, quantity)
				inventory_changed.emit(get_snapshot())
				return true
	for i in range(items.size()):
		if items[i].is_empty():
			var moved: int = mini(stack_limit, remaining)
			items[i] = {
				"id": item_id,
				"name": display_name,
				"quantity": moved,
				"max_stack": stack_limit,
				"metadata": metadata.duplicate(true)
			}
			remaining -= moved
			if remaining == 0:
				item_added.emit(item_id, quantity)
				inventory_changed.emit(get_snapshot())
				return true
	if remaining < quantity:
		item_added.emit(item_id, quantity - remaining)
		inventory_changed.emit(get_snapshot())
	return remaining == 0


func remove_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0 or count_item(item_id) < quantity:
		return false
	var remaining := quantity
	for i in range(items.size()):
		if str(items[i].get("id", "")) != item_id:
			continue
		var moved: int = mini(int(items[i].get("quantity", 0)), remaining)
		items[i]["quantity"] = int(items[i]["quantity"]) - moved
		remaining -= moved
		if int(items[i]["quantity"]) <= 0:
			items[i] = {}
		if remaining == 0:
			break
	item_removed.emit(item_id, quantity)
	inventory_changed.emit(get_snapshot())
	return true


func count_item(item_id: String) -> int:
	var total := 0
	for slot in items:
		if str(slot.get("id", "")) == item_id:
			total += int(slot.get("quantity", 0))
	return total


func select_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= items.size():
		return false
	selected_slot = slot_index
	selection_changed.emit(selected_slot, items[selected_slot].duplicate(true))
	return true


func get_selected_item() -> Dictionary:
	if selected_slot < 0 or selected_slot >= items.size():
		return {}
	return items[selected_slot].duplicate(true)


func get_snapshot() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for slot in items:
		snapshot.append(slot.duplicate(true))
	return snapshot


func restore_snapshot(snapshot: Array) -> void:
	items.clear()
	for i in range(slot_capacity):
		var slot: Variant = snapshot[i] if i < snapshot.size() else {}
		items.append(slot.duplicate(true) if typeof(slot) == TYPE_DICTIONARY else {})
	inventory_changed.emit(get_snapshot())
