extends Node
## The project's first scene: puts up the start's loading screen (boot_veil.gd - on the root: it stays over the change to
## the title) and nothing else.


func _ready() -> void:
	preload("res://scripts/core/late.gd").hold(true)   # (the world's code waits for the title's own scripts: boot_veil.gd lets it go)
	get_tree().root.add_child.call_deferred(load("res://scripts/ui/boot_veil.gd").new())
