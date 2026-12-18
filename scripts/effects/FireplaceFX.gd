class_name FireplaceFX
extends Node3D

## Prosedürel ateş parçacıkları ve ışığın canlı titreşimi.

@export var fire_light: OmniLight3D
@export var particles: CPUParticles3D
@export var base_energy: float = 3.8
@export var enabled: bool = true

var _time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
    _rng.seed = 90210
    add_to_group("fireplace_fx")
    set_enabled(enabled)


func _process(delta: float) -> void:
    if not enabled:
        return
    _time += delta
    if fire_light != null and is_instance_valid(fire_light):
        var flicker := bool(fire_light.get_meta("flicker", true))
        var wave := (sin(_time * 11.7) * 0.13 + sin(_time * 23.1) * 0.07) if flicker else 0.0
        var noise := _rng.randf_range(-0.035, 0.035) if flicker else 0.0
        fire_light.light_energy = maxf(0.0, base_energy * (1.0 + wave + noise))


func set_enabled(value: bool) -> void:
    enabled = value
    if particles != null and is_instance_valid(particles):
        particles.emitting = value
    if fire_light != null and is_instance_valid(fire_light):
        fire_light.visible = value
        fire_light.light_energy = base_energy if value else 0.0
