extends Node

## Sahne ışıklarını ve gökyüzünü dört zaman dilimi arasında geçişlerle yönetir.

signal phase_changed(phase: String)
signal lighting_applied(phase: String)

const PHASES = ["sabah", "gunduz", "aksamustu", "gece"]
const PHASE_LABELS = {
    "sabah": "Sabah", "gunduz": "Gündüz", "aksamustu": "Akşamüstü", "gece": "Gece"
}
var phase_presets: Dictionary = {
    "sabah":
    {
        "kelvin": 4500.0,
        "energy": 1.0,
        "rotation": Vector3(-32.0, -35.0, 0.0),
        "sky_top": Color(0.32, 0.52, 0.76),
        "sky_horizon": Color(0.82, 0.72, 0.58),
        "ground": Color(0.16, 0.13, 0.10),
        "ambient": Color(0.68, 0.73, 0.80),
        "ambient_energy": 0.42,
        "exposure": 1.0,
        "interior_factor": 0.82
    },
    "gunduz":
    {
        "kelvin": 6000.0,
        "energy": 1.15,
        "rotation": Vector3(-72.0, -20.0, 0.0),
        "sky_top": Color(0.24, 0.48, 0.82),
        "sky_horizon": Color(0.72, 0.82, 0.90),
        "ground": Color(0.18, 0.16, 0.13),
        "ambient": Color(0.78, 0.84, 0.92),
        "ambient_energy": 0.52,
        "exposure": 1.05,
        "interior_factor": 0.68
    },
    "aksamustu":
    {
        "kelvin": 3200.0,
        "energy": 0.82,
        "rotation": Vector3(-18.0, 38.0, 0.0),
        "sky_top": Color(0.30, 0.30, 0.52),
        "sky_horizon": Color(0.92, 0.52, 0.28),
        "ground": Color(0.15, 0.10, 0.07),
        "ambient": Color(0.82, 0.64, 0.48),
        "ambient_energy": 0.38,
        "exposure": 0.96,
        "interior_factor": 1.08
    },
    "gece":
    {
        "kelvin": 18000.0,
        "energy": 0.16,
        "rotation": Vector3(-58.0, 145.0, 0.0),
        "sky_top": Color(0.015, 0.025, 0.075),
        "sky_horizon": Color(0.055, 0.075, 0.16),
        "ground": Color(0.015, 0.018, 0.025),
        "ambient": Color(0.16, 0.22, 0.38),
        "ambient_energy": 0.20,
        "exposure": 0.82,
        "interior_factor": 1.22
    }
}

var current_phase: String = "sabah"
var current_phase_index: int = 0
var transition_duration: float = 1.2

var _bound_root: Node
var _environment: Environment
var _sun: DirectionalLight3D
var _interior_lights: Array = []
var _sky_material: ProceduralSkyMaterial
var _lighting_tween: Tween


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    call_deferred("_bind_current_scene")
    var manager := get_node_or_null("/root/GameManager")
    if manager != null and manager.has_signal("settings_changed"):
        manager.connect("settings_changed", Callable(self, "_on_settings_changed"))


func _bind_current_scene() -> void:
    var scene := get_tree().current_scene
    if scene != null and scene == _bound_root:
        return
    bind_scene(scene)


func bind_scene(root: Node) -> void:
    if root == null:
        return
    if _lighting_tween != null and _lighting_tween.is_valid():
        _lighting_tween.kill()
    _bound_root = root
    _environment = null
    _sun = null
    _interior_lights.clear()
    _sky_material = null
    _collect_lighting(root)
    _ensure_scene_lighting(root)
    _ensure_environment()
    _remember_interior_light_energy()
    _apply_phase(false)
    _apply_saved_light_preset()


func _collect_lighting(node: Node) -> void:
    var world := node as WorldEnvironment
    if world != null:
        if world.environment == null:
            world.environment = Environment.new()
        if _environment == null:
            _environment = world.environment
    var directional := node as DirectionalLight3D
    if directional != null and _sun == null:
        _sun = directional
    var point_light := node as OmniLight3D
    var spot_light := node as SpotLight3D
    if point_light != null or spot_light != null:
        _interior_lights.append(node)
    for child in node.get_children():
        _collect_lighting(child)


func _ensure_scene_lighting(root: Node) -> void:
    if not (root is Node3D):
        return
    if _environment == null:
        var world := WorldEnvironment.new()
        world.name = "DünyaOrtamı"
        root.add_child(world)
        _environment = Environment.new()
        world.environment = _environment
    if _sun == null:
        _sun = DirectionalLight3D.new()
        _sun.name = "Güneş"
        _sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
        root.add_child(_sun)


func _ensure_environment() -> void:
    if _environment == null:
        return
    _environment.background_mode = Environment.BG_SKY
    _environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    _environment.tonemap_mode = Environment.TONE_MAPPER_ACES
    _environment.glow_enabled = true
    _environment.glow_intensity = 0.35
    _environment.glow_bloom = 0.15
    if _environment.sky == null:
        _environment.sky = Sky.new()
    if not (_environment.sky.sky_material is ProceduralSkyMaterial):
        _environment.sky.sky_material = ProceduralSkyMaterial.new()
    _sky_material = _environment.sky.sky_material as ProceduralSkyMaterial
    _apply_sdfgi_setting()


func _remember_interior_light_energy() -> void:
    for item in _interior_lights:
        var light: Light3D = item
        if is_instance_valid(light) and not light.has_meta("day_night_base_energy"):
            light.set_meta("day_night_base_energy", light.light_energy)


func _on_settings_changed(values: Dictionary) -> void:
    _apply_sdfgi_setting()
    var preset := str(values.get("light_preset", "otomatik"))
    if preset != "otomatik" and phase_presets.has(preset):
        set_phase(preset, false)


func _apply_sdfgi_setting() -> void:
    if _environment == null:
        return
    var enabled := false
    var manager := get_node_or_null("/root/GameManager")
    if manager != null and manager.has_method("get_setting"):
        enabled = bool(manager.call("get_setting", "sdfgi_enabled", false))
    # SDFGI Forward+ rendereri için tasarlanmıştır; Mobile'da motor tarafından yoksayılır.
    _environment.sdfgi_enabled = enabled


func set_sdfgi_enabled(enabled: bool) -> void:
    var manager := get_node_or_null("/root/GameManager")
    if manager != null and manager.has_method("set_setting"):
        manager.call("set_setting", "sdfgi_enabled", enabled)
    _apply_sdfgi_setting()


func get_phase_label() -> String:
    return str(PHASE_LABELS.get(current_phase, current_phase))


func set_phase(phase: String, animated: bool = true) -> void:
    var normalized := phase.to_lower()
    normalized = normalized.replace("ğ", "g").replace("ü", "u").replace("ş", "s").replace("ı", "i")
    var aliases := {
        "sabah": "sabah",
        "gunduz": "gunduz",
        "gündüz": "gunduz",
        "aksamustu": "aksamustu",
        "akşamüstü": "aksamustu",
        "gece": "gece"
    }
    if aliases.has(normalized):
        normalized = aliases[normalized]
    if not phase_presets.has(normalized):
        push_warning("Bilinmeyen gün ışığı evresi: %s" % phase)
        return

    current_phase = normalized
    current_phase_index = PHASES.find(normalized)
    _apply_phase(animated)
    phase_changed.emit(current_phase)


func cycle_phase() -> void:
    var manager := get_node_or_null("/root/GameManager")
    if manager != null and manager.has_method("set_setting"):
        manager.call("set_setting", "light_preset", "otomatik")
    current_phase_index = (current_phase_index + 1) % PHASES.size()
    set_phase(PHASES[current_phase_index], true)


func _apply_saved_light_preset() -> void:
    var manager := get_node_or_null("/root/GameManager")
    if manager == null or not manager.has_method("get_setting"):
        return
    var preset := str(manager.call("get_setting", "light_preset", "otomatik"))
    if preset != "otomatik" and phase_presets.has(preset):
        set_phase(preset, false)


func _apply_phase(animated: bool) -> void:
    if _environment == null and _sun == null:
        lighting_applied.emit(current_phase)
        return

    _ensure_environment()
    var preset: Dictionary = phase_presets[current_phase]
    var sun_color := _kelvin_to_color(float(preset["kelvin"]))
    var sun_energy := float(preset["energy"])
    var sun_rotation: Vector3 = preset["rotation"]
    var ambient_color: Color = preset["ambient"]
    var ambient_energy := float(preset["ambient_energy"])
    var exposure := float(preset["exposure"])
    var interior_factor := float(preset["interior_factor"])
    var sky_top: Color = preset["sky_top"]
    var sky_horizon: Color = preset["sky_horizon"]
    var ground: Color = preset["ground"]

    if _lighting_tween != null and _lighting_tween.is_valid():
        _lighting_tween.kill()

    if not animated:
        _set_lighting_immediate(
            sun_color,
            sun_energy,
            sun_rotation,
            ambient_color,
            ambient_energy,
            exposure,
            interior_factor,
            sky_top,
            sky_horizon,
            ground
        )
        lighting_applied.emit(current_phase)
        return

    _lighting_tween = create_tween()
    _lighting_tween.set_parallel(true)
    if is_instance_valid(_sun):
        _lighting_tween.tween_property(_sun, "light_color", sun_color, transition_duration)
        _lighting_tween.tween_property(_sun, "light_energy", sun_energy, transition_duration)
        _lighting_tween.tween_property(_sun, "rotation_degrees", sun_rotation, transition_duration)
    if _environment != null:
        _lighting_tween.tween_property(
            _environment, "ambient_light_color", ambient_color, transition_duration
        )
        _lighting_tween.tween_property(
            _environment, "ambient_light_energy", ambient_energy, transition_duration
        )
        _lighting_tween.tween_property(
            _environment, "tonemap_exposure", exposure, transition_duration
        )
    if is_instance_valid(_sky_material):
        _lighting_tween.tween_property(_sky_material, "sky_top_color", sky_top, transition_duration)
        _lighting_tween.tween_property(
            _sky_material, "sky_horizon_color", sky_horizon, transition_duration
        )
        _lighting_tween.tween_property(
            _sky_material, "ground_bottom_color", ground, transition_duration
        )
        _lighting_tween.tween_property(
            _sky_material, "ground_horizon_color", sky_horizon.darkened(0.18), transition_duration
        )
    for item in _interior_lights:
        var light: Light3D = item
        if not is_instance_valid(light):
            continue
        var base_energy := float(light.get_meta("day_night_base_energy", light.light_energy))
        _lighting_tween.tween_property(
            light, "light_energy", base_energy * interior_factor, transition_duration
        )
    lighting_applied.emit(current_phase)


func _set_lighting_immediate(
    sun_color: Color,
    sun_energy: float,
    sun_rotation: Vector3,
    ambient_color: Color,
    ambient_energy: float,
    exposure: float,
    interior_factor: float,
    sky_top: Color,
    sky_horizon: Color,
    ground: Color
) -> void:
    if is_instance_valid(_sun):
        _sun.light_color = sun_color
        _sun.light_energy = sun_energy
        _sun.rotation_degrees = sun_rotation
    if _environment != null:
        _environment.ambient_light_color = ambient_color
        _environment.ambient_light_energy = ambient_energy
        _environment.tonemap_exposure = exposure
    if is_instance_valid(_sky_material):
        _sky_material.sky_top_color = sky_top
        _sky_material.sky_horizon_color = sky_horizon
        _sky_material.ground_bottom_color = ground
        _sky_material.ground_horizon_color = sky_horizon.darkened(0.18)
    for item in _interior_lights:
        var light: Light3D = item
        if not is_instance_valid(light):
            continue
        var base_energy := float(light.get_meta("day_night_base_energy", light.light_energy))
        light.light_energy = base_energy * interior_factor


func _kelvin_to_color(kelvin: float) -> Color:
    # Tanner Helland'ın yaklaşık Kelvin - RGB eğrisi; harici renk dosyası gerekmez.
    var temperature := clampf(kelvin, 1000.0, 40000.0) / 100.0
    var red := 0.0
    var green := 0.0
    var blue := 0.0
    if temperature <= 66.0:
        red = 255.0
        green = 99.4708025861 * log(temperature) - 161.1195681661
    else:
        red = 329.698727446 * pow(temperature - 60.0, -0.1332047592)
        green = 288.1221695283 * pow(temperature - 60.0, -0.0755148492)
    if temperature >= 66.0:
        blue = 255.0
    elif temperature <= 19.0:
        blue = 0.0
    else:
        blue = 138.5177312231 * log(temperature - 10.0) - 305.0447927307
    return Color(
        clampf(red / 255.0, 0.0, 1.0),
        clampf(green / 255.0, 0.0, 1.0),
        clampf(blue / 255.0, 0.0, 1.0)
    )
