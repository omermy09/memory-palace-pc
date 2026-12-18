class_name ModelLoader
extends RefCounted

## GLB dosyalarını boyut, taban ve merkez kontrolüyle güvenle yükler.

const MAX_MODEL_BYTES := 25 * 1024 * 1024
const GLTF_MAGIC := "glTF"

var fallback_material: Material


func load_model(
    path: String,
    target_size: Vector3 = Vector3.ZERO,
    target_height: float = 0.0,
    front_yaw_deg: float = 0.0,
    with_collision: bool = false
) -> Node3D:
    if not _valid_glb(path):
        return null
    var instance := _read_scene(path)
    if instance == null:
        return null
    var wrapper := Node3D.new()
    wrapper.name = "Model_%s" % path.get_file().get_basename()
    wrapper.add_child(instance)
    _prepare_meshes(instance)
    _normalize(instance, wrapper, target_size, target_height)
    wrapper.rotation.y = deg_to_rad(front_yaw_deg)
    if with_collision:
        _add_collision(wrapper)
    return wrapper


func _valid_glb(path: String) -> bool:
    if path.is_empty():
        return false
    var imported := ResourceLoader.exists(path)
    if not imported and not FileAccess.file_exists(path):
        return false
    if not FileAccess.file_exists(path):
        return imported
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return false
    if file.get_length() > MAX_MODEL_BYTES:
        file.close()
        push_warning("GLB dosyası 25 MB sınırını aşıyor: %s" % path)
        return false
    var header := file.get_buffer(4)
    file.close()
    return header.get_string_from_utf8() == GLTF_MAGIC


func _read_scene(path: String) -> Node:
    if ResourceLoader.exists(path):
        var packed := ResourceLoader.load(path) as PackedScene
        if packed != null:
            var instance := packed.instantiate()
            if instance is Node:
                return instance
            instance.free()
            return null
    if not FileAccess.file_exists(path):
        return null
    var document := GLTFDocument.new()
    var state := GLTFState.new()
    var error := document.append_from_file(ProjectSettings.globalize_path(path), state)
    if error != OK:
        push_warning("GLB okunamadı: %s (hata: %d)" % [path, error])
        return null
    var scene := document.generate_scene(state)
    if scene == null:
        push_warning("GLB sahnesi üretilemedi: %s" % path)
    return scene


func _prepare_meshes(root: Node) -> void:
    var meshes: Array = []
    if root is MeshInstance3D:
        meshes.append(root)
    meshes.append_array(root.find_children("*", "MeshInstance3D", true, false))
    for node in meshes:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance == null:
            continue
        mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        if mesh_instance.material_override == null and fallback_material != null:
            mesh_instance.material_override = fallback_material


func _normalize(
    instance: Node, wrapper: Node3D, target_size: Vector3, target_height: float
) -> void:
    if not (instance is Node3D):
        return
    var model := instance as Node3D
    var bounds := _combined_aabb(wrapper)
    if bounds.size.length_squared() <= 0.0001:
        return
    var scale_factor := 1.0
    var has_target := false
    if target_height > 0.0 and bounds.size.y > 0.0001:
        scale_factor = target_height / bounds.size.y
        has_target = true
    else:
        var axes := [target_size.x, target_size.y, target_size.z]
        var sizes := [bounds.size.x, bounds.size.y, bounds.size.z]
        for index in range(3):
            var desired := float(axes[index])
            var current := float(sizes[index])
            if desired > 0.0 and current > 0.0001:
                var factor := desired / current
                scale_factor = factor if not has_target else minf(scale_factor, factor)
                has_target = true
    if has_target and scale_factor > 0.0:
        model.scale *= scale_factor
    bounds = _combined_aabb(wrapper)
    var center := bounds.get_center()
    model.position.x -= center.x
    model.position.y -= bounds.position.y
    model.position.z -= center.z


func _combined_aabb(root: Node) -> AABB:
    var meshes: Array = []
    if root is MeshInstance3D:
        meshes.append(root)
    meshes.append_array(root.find_children("*", "MeshInstance3D", true, false))
    var combined := AABB()
    var has_bounds := false
    for node in meshes:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance == null or mesh_instance.mesh == null:
            continue
        var transform := _relative_transform(root, mesh_instance)
        var box := mesh_instance.mesh.get_aabb()
        for corner in _aabb_corners(box):
            var point: Vector3 = transform * corner
            if not has_bounds:
                combined = AABB(point, Vector3.ZERO)
                has_bounds = true
            else:
                combined = combined.expand(point)
    return combined


func _relative_transform(root: Node, node: Node) -> Transform3D:
    var result := Transform3D.IDENTITY
    var current: Node = node
    while current != null and current != root:
        if current is Node3D:
            result = (current as Node3D).transform * result
        current = current.get_parent()
    return result


func _aabb_corners(box: AABB) -> Array:
    var min_point := box.position
    var max_point := box.end
    return [
        Vector3(min_point.x, min_point.y, min_point.z),
        Vector3(min_point.x, min_point.y, max_point.z),
        Vector3(min_point.x, max_point.y, min_point.z),
        Vector3(min_point.x, max_point.y, max_point.z),
        Vector3(max_point.x, min_point.y, min_point.z),
        Vector3(max_point.x, min_point.y, max_point.z),
        Vector3(max_point.x, max_point.y, min_point.z),
        Vector3(max_point.x, max_point.y, max_point.z),
    ]


func _add_collision(wrapper: Node3D) -> void:
    var bounds := _combined_aabb(wrapper)
    if bounds.size.length_squared() <= 0.0001:
        return
    var body := StaticBody3D.new()
    body.name = "ModelCarisma"
    body.collision_layer = 1
    body.collision_mask = 0
    var shape := BoxShape3D.new()
    shape.size = Vector3(
        maxf(bounds.size.x, 0.01), maxf(bounds.size.y, 0.01), maxf(bounds.size.z, 0.01)
    )
    var collision := CollisionShape3D.new()
    collision.shape = shape
    collision.position = bounds.get_center()
    body.add_child(collision)
    wrapper.add_child(body)
