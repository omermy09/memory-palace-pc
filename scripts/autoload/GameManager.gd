extends Node

## Uygulamanın sahne geçişleri, ayarları ve ortak kısayollarını yönetir.

signal scene_change_started(target_scene: String)
signal scene_change_finished(target_scene: String)
signal settings_changed(values: Dictionary)
signal game_mode_changed(mode: String)
signal quick_switch_requested
signal recall_requested
signal pause_requested
signal ui_state_changed(open: bool)

const SETTINGS_PATH := "user://settings.json"
const STUDY_ROOM_SCENE := "res://scenes/GrandStudyRoom.tscn"
const CORRIDOR_SCENE := "res://scenes/SultanCorridor.tscn"
const DEFAULT_SETTINGS = {
    "mouse_sensitivity": 1.0,
    "fov": 60.0,
    "master_volume": 0.8,
    "music_volume": 0.45,
    "ambience_volume": 0.55,
    "footstep_volume": 0.70,
    "fireplace_volume": 0.55,
    "effects_volume": 0.70,
    "music_enabled": true,
    "music_track": "saray",
    "muted": false,
    "light_preset": "otomatik",
    "sdfgi_enabled": false,
    "pomodoro_focus_minutes": 25,
    "pomodoro_break_minutes": 5,
    "fullscreen": false
}

var settings: Dictionary = {}
var game_mode: String = "kesif"
var current_scene_path: String = ""
var is_transitioning: bool = false
var ui_open: bool = false

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _ensure_input_actions()
    load_settings()
    _build_fade_layer()
    call_deferred("_register_initial_scene")
    call_deferred("_apply_window_settings")


func _register_initial_scene() -> void:
    var scene := get_tree().current_scene
    if scene != null:
        var palace_path := str(scene.get_meta("palace_scene_path", scene.scene_file_path))
        register_scene(scene, palace_path)


func _ensure_input_actions() -> void:
    _add_key_action("move_forward", [KEY_W, KEY_UP])
    _add_key_action("move_back", [KEY_S, KEY_DOWN])
    _add_key_action("move_left", [KEY_A, KEY_LEFT])
    _add_key_action("move_right", [KEY_D, KEY_RIGHT])
    _add_key_action("run", [KEY_SHIFT])
    _add_key_action("interact", [KEY_E])
    _add_key_action("quick_switch", [KEY_TAB])
    _add_key_action("recall", [KEY_Q])
    _add_key_action("cycle_time", [KEY_T])
    _add_key_action("toggle_mute", [KEY_M])
    _add_key_action("pause", [KEY_ESCAPE])


func _add_key_action(action: StringName, keys: Array) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    for key in keys:
        var event := InputEventKey.new()
        event.physical_keycode = key
        if not InputMap.action_has_event(action, event):
            InputMap.action_add_event(action, event)


func _build_fade_layer() -> void:
    _fade_layer = CanvasLayer.new()
    _fade_layer.name = "SahneGecisiKatmani"
    _fade_layer.layer = 100
    add_child(_fade_layer)

    _fade_rect = ColorRect.new()
    _fade_rect.name = "SiyahPerde"
    _fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
    _fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _fade_layer.add_child(_fade_rect)
    _fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    get_viewport().size_changed.connect(_resize_fade)
    _resize_fade()


func _resize_fade() -> void:
    if is_instance_valid(_fade_rect):
        _fade_rect.position = Vector2.ZERO
        _fade_rect.size = get_viewport().get_visible_rect().size


func load_settings() -> void:
    settings = DEFAULT_SETTINGS.duplicate(true)
    if not FileAccess.file_exists(SETTINGS_PATH):
        return

    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        push_error("Ayar dosyası okunamadı: %s" % SETTINGS_PATH)
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        push_error("Ayar dosyası geçerli bir JSON nesnesi değil.")
        return

    var loaded: Dictionary = parsed
    for key in loaded:
        if DEFAULT_SETTINGS.has(key):
            settings[key] = loaded[key]
    set_meta("fov_customized", loaded.has("fov"))
    settings_changed.emit(settings)


func save_settings() -> bool:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_error("Ayar dosyası yazılamadı: %s" % SETTINGS_PATH)
        return false
    file.store_string(JSON.stringify(settings, "\t"))
    file.close()
    settings_changed.emit(settings)
    return true


func set_setting(key: String, value: Variant) -> void:
    if not DEFAULT_SETTINGS.has(key):
        push_warning("Bilinmeyen ayar anahtarı: %s" % key)
        return
    settings[key] = value
    if key == "fov":
        set_meta("fov_customized", true)
    save_settings()
    if key == "fullscreen":
        _apply_window_settings()


func get_setting(key: String, fallback: Variant = null) -> Variant:
    return settings.get(key, fallback)


func reset_settings() -> void:
    settings = DEFAULT_SETTINGS.duplicate(true)
    if has_meta("fov_customized"):
        remove_meta("fov_customized")
    save_settings()
    _apply_window_settings()


func _apply_window_settings() -> void:
    if DisplayServer.get_name() == "headless":
        return
    var fullscreen := bool(settings.get("fullscreen", false))
    DisplayServer.window_set_mode(
        DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
    )


func export_settings() -> String:
    return JSON.stringify(settings, "\t")


func export_settings_to_file(path: String = "user://settings_export.json") -> bool:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        push_error("Ayarlar dışa aktarılamadı: %s" % path)
        return false
    file.store_string(export_settings())
    file.close()
    return true


func set_ui_open(open: bool) -> void:
    if ui_open == open:
        return
    ui_open = open
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
    ui_state_changed.emit(ui_open)


func is_ui_open() -> bool:
    return ui_open


func set_game_mode(mode: String) -> void:
    game_mode = mode
    game_mode_changed.emit(game_mode)


func register_scene(root: Node, scene_path: String) -> void:
    current_scene_path = scene_path
    call_deferred("_bind_scene_lighting", root)
    call_deferred("_apply_pending_sultan_travel")


func _bind_scene_lighting(root: Node) -> void:
    if not is_instance_valid(root) or get_tree().current_scene != root:
        return
    var controller := get_node_or_null("/root/DayNightController")
    if controller != null and controller.has_method("bind_scene"):
        controller.call("bind_scene", root)


func _apply_pending_sultan_travel() -> void:
    if current_scene_path != CORRIDOR_SCENE or not has_meta("pending_sultan_id"):
        return
    var sultan_id := int(get_meta("pending_sultan_id"))
    remove_meta("pending_sultan_id")
    for player in get_tree().get_nodes_in_group("player"):
        if player.has_method("teleport_to_sultan"):
            player.call("teleport_to_sultan", sultan_id)
            break


func change_scene(target_scene: String, duration: float = 0.35) -> void:
    if is_transitioning:
        return
    if not ResourceLoader.exists(target_scene):
        push_error("Hedef sahne bulunamadı: %s" % target_scene)
        return
    if not is_instance_valid(_fade_rect):
        push_error("Geçiş perdesi hazır değil.")
        return

    is_transitioning = true
    scene_change_started.emit(target_scene)
    var cover := create_tween()
    cover.tween_property(_fade_rect, "color:a", 1.0, maxf(duration, 0.01))
    await cover.finished

    var error := get_tree().change_scene_to_file(target_scene)
    if error != OK:
        push_error("Sahne açılamadı: %s (hata: %d)" % [target_scene, error])
        var restore := create_tween()
        restore.tween_property(_fade_rect, "color:a", 0.0, maxf(duration, 0.01))
        await restore.finished
        is_transitioning = false
        return

    current_scene_path = target_scene
    await get_tree().process_frame
    await get_tree().process_frame
    var new_scene := get_tree().current_scene
    if new_scene != null:
        register_scene(new_scene, target_scene)
        _apply_pending_sultan_travel()
    var reveal := create_tween()
    reveal.tween_property(_fade_rect, "color:a", 0.0, maxf(duration, 0.01))
    await reveal.finished
    is_transitioning = false
    scene_change_finished.emit(target_scene)


func _is_text_input_focused() -> bool:
    var focused := get_viewport().gui_get_focus_owner()
    if focused == null or not focused.is_visible_in_tree():
        return false
    return focused is LineEdit or focused is TextEdit


func _input(event: InputEvent) -> void:
    if _is_text_input_focused() and not event.is_action_pressed("pause"):
        return
    if event.is_action_pressed("quick_switch"):
        quick_switch_requested.emit()
        get_viewport().set_input_as_handled()
    elif event.is_action_pressed("recall"):
        recall_requested.emit()
        get_viewport().set_input_as_handled()
    elif event.is_action_pressed("cycle_time"):
        var controller := get_node_or_null("/root/DayNightController")
        if controller != null and controller.has_method("cycle_phase"):
            controller.call("cycle_phase")
        get_viewport().set_input_as_handled()
    elif event.is_action_pressed("toggle_mute"):
        var audio := get_node_or_null("/root/AudioManager")
        if audio != null and audio.has_method("toggle_mute"):
            audio.call("toggle_mute")
        get_viewport().set_input_as_handled()
    elif event.is_action_pressed("pause"):
        pause_requested.emit()
        get_viewport().set_input_as_handled()
