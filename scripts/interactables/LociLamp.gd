class_name LociLamp
extends MeshInstance3D

## Loci durumunu yansıtan küçük emisyon küresi.

@export var anchor_id: String = ""
var lamp_radius: float = 0.055
var _lamp_material: StandardMaterial3D


func _ready() -> void:
    if mesh == null:
        var sphere_mesh := SphereMesh.new()
        sphere_mesh.radius = lamp_radius
        sphere_mesh.height = lamp_radius * 2.0
        sphere_mesh.radial_segments = 12
        sphere_mesh.rings = 6
        mesh = sphere_mesh
    _lamp_material = StandardMaterial3D.new()
    _lamp_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _lamp_material.emission_enabled = true
    material_override = _lamp_material
    var loci := get_node_or_null("/root/LociManager")
    if loci != null and not loci.is_connected("loci_changed", Callable(self, "_on_loci_changed")):
        loci.connect("loci_changed", Callable(self, "_on_loci_changed"))
    if loci != null and not loci.is_connected("records_reset", Callable(self, "_on_records_reset")):
        loci.connect("records_reset", Callable(self, "_on_records_reset"))
    refresh()


func _on_records_reset() -> void:
    refresh()


func _on_loci_changed(changed_anchor: String, _record: Dictionary) -> void:
    if changed_anchor == anchor_id:
        refresh()


func refresh() -> void:
    if _lamp_material == null:
        return
    var loci := get_node_or_null("/root/LociManager")
    var status := 0
    if loci != null:
        var record: Dictionary = loci.call("get_record", anchor_id)
        status = int(record.get("status", 0))
    var color := Color(0.25, 0.25, 0.25)
    if status == 1:
        color = Color(1.0, 0.55, 0.12)
    elif status == 2:
        color = Color(0.05, 0.80, 0.35)
    _lamp_material.albedo_color = color
    _lamp_material.emission = color
    _lamp_material.emission_energy_multiplier = 0.85
