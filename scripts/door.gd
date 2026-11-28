extends StaticBody3D

var is_open := false
var display_name := "دەرگای کۆشکی کۆن"

func interact(actor: Node) -> void:
    var world := get_parent()
    if world and world.has_method("_on_cabin_door_interact"):
        world._on_cabin_door_interact(self, actor)

func open_door() -> void:
    if is_open:
        return
    is_open = true
    var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
    if collision:
        collision.set_deferred("disabled", true)
    var tween := create_tween()
    tween.set_trans(Tween.TRANS_SINE)
    tween.set_ease(Tween.EASE_IN_OUT)
    tween.tween_property(self, "rotation:y", deg_to_rad(-92.0), 0.75)
