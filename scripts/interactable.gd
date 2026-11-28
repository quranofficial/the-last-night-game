extends StaticBody3D

@export var item_id: String = ""
@export var display_name: String = "شـتێک"
@export_multiline var description: String = ""

func interact(actor: Node) -> void:
    var world := get_parent()
    if world and world.has_method("_on_world_interactable"):
        world._on_world_interactable(self, actor)
