class_name PlayerController
extends CharacterBody3D

## Birinci şahıs karakter denetimi ve raycast tabanlı etkileşim.

signal interaction_hint_changed(text: String)
signal interacted(interactable: Node)

@export var walk_speed: float = 3.2
@export var run_speed: float = 5.4
@export var mouse_sensitivity: float = 1.0
@export var look_sensitivity: float = 0.002
@export var interaction_distance: float = 3.5

var _game_manager: Node
var _audio: Node
var _step_timer: float = 0.0
var _current_interactable: Node
var _last_hint: String = ""

@onready var camera: Camera3D = $Camera3D
@onready var interaction_ray: RayCast3D = $Camera3D/InteractionRay


func _ready() -> void:
    add_to_group("player")
    collision_layer = 4
    collision_mask = 3
    camera.current = true
    interaction_ray.target_position = Vector3(0.0, 0.0, -interaction_distance)
    interaction_ray.collision_mask = 3
    interaction_ray.collide_with_areas = true
    interaction_ray.collide_with_bodies = true

    _game_manager = get_node_or_null("/root/GameManager")
    _audio = get_node_or_null("/root/AudioManager")
    if _game_manager != null:
        _game_manager.connect("settings_changed", Callable(self, "_on_settings_changed"))
        _game_manager.connect("ui_state_changed", Callable(self, "_on_ui_state_changed"))
        var values: Variant = _game_manager.get("settings")
        if typeof(values) == TYPE_DICTIONARY:
            var dictionary: Dictionary = values
            _on_settings_changed(dictionary)
    if not _is_ui_open():
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_settings_changed(values: Dictionary) -> void:
    mouse_sensitivity = float(values.get("mouse_sensitivity", mouse_sensitivity))
    camera.fov = float(values.get("fov", camera.fov))


func _on_ui_state_changed(open: bool) -> void:
    if open:
        _current_interactable = null
        _last_hint = ""
        interaction_hint_changed.emit("")
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    else:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _is_ui_open() -> bool:
    if _game_manager != null:
        return bool(_game_manager.get("ui_open"))
    return get_tree().paused


func _unhandled_input(event: InputEvent) -> void:
    var mouse_click := event as InputEventMouseButton
    var interact_clicked := (
        mouse_click != null
        and mouse_click.button_index == MOUSE_BUTTON_LEFT
        and mouse_click.pressed
    )
    if event is InputEventMouseMotion and not _is_ui_open():
        if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
            var motion := event as InputEventMouseMotion
            rotate_y(-motion.relative.x * mouse_sensitivity * look_sensitivity)
            camera.rotate_x(-motion.relative.y * mouse_sensitivity * look_sensitivity)
            camera.rotation.x = clampf(camera.rotation.x, -1.45, 1.45)
            get_viewport().set_input_as_handled()
    elif (event.is_action_pressed("interact") or interact_clicked) and not _is_ui_open():
        _try_interact()
        get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
    if _is_ui_open():
        if not _last_hint.is_empty():
            _last_hint = ""
            interaction_hint_changed.emit("")
        return
    var looking := _get_looking_interactable()
    _current_interactable = looking
    var hint := ""
    if looking != null:
        hint = str(looking.call("get_interaction_text"))
    if hint != _last_hint:
        _last_hint = hint
        interaction_hint_changed.emit(hint)


func _physics_process(delta: float) -> void:
    if _is_ui_open() or get_tree().paused:
        velocity = Vector3.ZERO
        _step_timer = 0.0
        return

    var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var direction := (transform.basis * Vector3(input_vector.x, 0.0, input_vector.y)).normalized()
    var speed := run_speed if Input.is_action_pressed("run") else walk_speed
    var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.81))
    if not is_on_floor():
        velocity.y -= gravity * delta
    elif velocity.y < 0.0:
        velocity.y = 0.0
    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    move_and_slide()
    _update_footsteps(delta, direction.length_squared())


func _update_footsteps(delta: float, movement_strength: float) -> void:
    if movement_strength < 0.01 or not is_on_floor():
        _step_timer = 0.0
        return
    _step_timer -= delta
    if _step_timer > 0.0:
        return
    if _audio != null and _audio.has_method("play_step"):
        _audio.call("play_step")
    _step_timer = 0.38 if Input.is_action_pressed("run") else 0.55


func _try_interact() -> void:
    interaction_ray.force_raycast_update()
    var looking := _get_looking_interactable()
    if looking == null:
        return
    _current_interactable = looking
    looking.call("trigger")
    interacted.emit(looking)


func _get_looking_interactable() -> Node:
    if not interaction_ray.is_colliding():
        return null
    var node := interaction_ray.get_collider() as Node
    while node != null:
        if node.has_method("trigger") and node.has_method("get_interaction_text"):
            return node
        node = node.get_parent()
    return null


func teleport_to(target_position: Vector3, yaw: float = 0.0) -> void:
    global_position = target_position
    rotation.y = yaw
    camera.rotation.x = 0.0
    velocity = Vector3.ZERO
    interaction_ray.force_raycast_update()


func teleport_to_sultan(sultan_id: int) -> void:
    if sultan_id < 1 or sultan_id > 36:
        return
    var scene_path := _current_scene_path()
    if scene_path != "res://scenes/SultanCorridor.tscn":
        if _game_manager != null:
            _game_manager.set_meta("pending_sultan_id", sultan_id)
            _game_manager.call("change_scene", "res://scenes/SultanCorridor.tscn")
        return

    # Oda merkezinde dur; portre etkileşim alanı 3.5 m raycast menzilinde kalsın.
    var bay_index := int((sultan_id - 1) / 2)
    var side := -1.0 if sultan_id % 2 == 1 else 1.0
    var z := 8.0 + float(bay_index) * 6.8
    var target := Vector3(side * 6.2, 0.08, z)
    teleport_to(target, -side * PI / 2.0)


func _current_scene_path() -> String:
    if _game_manager != null:
        var path := str(_game_manager.get("current_scene_path"))
        if not path.is_empty() and path != "res://scenes/Main.tscn":
            return path
    var scene := get_tree().current_scene
    if scene != null:
        var palace_path := str(scene.get_meta("palace_scene_path", scene.scene_file_path))
        if not palace_path.is_empty():
            return palace_path
        return scene.scene_file_path
    return ""
