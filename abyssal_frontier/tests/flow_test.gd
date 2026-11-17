extends Node
## Boots a persistent watcher that survives scene changes.

func _ready() -> void:
	var watcher := Node.new()
	watcher.name = "FlowWatcher"
	watcher.set_script(load("res://tests/flow_watcher.gd"))
	get_tree().root.add_child.call_deferred(watcher)
