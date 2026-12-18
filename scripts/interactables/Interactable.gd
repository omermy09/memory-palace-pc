class_name Interactable
extends Area3D

## Bütün etkileşimli nesneler için ortak arayüz.

signal activated(interactable: Node)
signal state_changed(state: bool)

@export var label: String = "İncele"
@export var type: String = "loci"
@export var anchor_id: String = ""
@export var target_scene: String = ""

var fireplace_on: bool = false


func _ready() -> void:
    add_to_group("interactable")
    collision_layer = 2
    collision_mask = 0
    monitorable = true


func get_interaction_text() -> String:
    var action := label.strip_edges()
    if action.is_empty():
        action = "Etkileşime gir"
    return "[E] %s" % action


func trigger() -> void:
    match type:
        "door":
            _play_audio("play_door")
            _change_scene()
        "loci":
            _open_ui("open_loci", anchor_id)
        "desk":
            _open_ui("open_desk", "")
        "index":
            _open_ui("open_index", "")
        "fireplace":
            _toggle_fireplace()
        _:
            pass
    activated.emit(self)


func _change_scene() -> void:
    var manager := get_node_or_null("/root/GameManager")
    if manager == null:
        return
    var destination := target_scene
    if destination.is_empty():
        var current_path := str(manager.get("current_scene_path"))
        if current_path.is_empty() or current_path == "res://scenes/Main.tscn":
            var scene := get_tree().current_scene
            if scene != null:
                current_path = str(scene.get_meta("palace_scene_path", scene.scene_file_path))
        if current_path == "res://scenes/SultanCorridor.tscn":
            destination = "res://scenes/GrandStudyRoom.tscn"
        else:
            destination = "res://scenes/SultanCorridor.tscn"
    if not destination.is_empty():
        manager.call("change_scene", destination)


func _open_ui(method: String, argument: String) -> void:
    for ui in get_tree().get_nodes_in_group("ui_controller"):
        if not ui.has_method(method):
            continue
        if argument.is_empty():
            ui.call(method)
        else:
            ui.call(method, argument)


func _play_audio(method: String) -> void:
    var audio := get_node_or_null("/root/AudioManager")
    if audio != null and audio.has_method(method):
        audio.call(method)


func _toggle_fireplace() -> void:
    fireplace_on = not fireplace_on
    var audio := get_node_or_null("/root/AudioManager")
    if audio != null and audio.has_method("play_fireplace"):
        audio.call("play_fireplace", fireplace_on)
    var manager := get_node_or_null("/root/GameManager")
    if manager != null:
        manager.set_meta("fireplace_on", fireplace_on)
    state_changed.emit(fireplace_on)
