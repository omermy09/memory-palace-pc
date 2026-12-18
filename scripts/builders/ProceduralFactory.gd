class_name ProceduralFactory
extends RefCounted

## Oda, koridor ve eserler için harici dosya gerektirmeyen üretim yardımcıları.

var _material_cache: Dictionary = {}
var _texture_cache: Dictionary = {}
var _material_library := MaterialLibrary.new()


func _unique_node_name(parent: Node, requested: String) -> String:
    var candidate := requested
    var suffix := 2
    while _has_named_child(parent, candidate):
        candidate = "%s_%d" % [requested, suffix]
        suffix += 1
    return candidate


func _has_named_child(parent: Node, candidate: String) -> bool:
    for child in parent.get_children():
        if str(child.name) == candidate:
            return true
    return false


func color_from_hex(hex: String) -> Color:
    return Color(hex)


func material(key: String, spec: Dictionary) -> StandardMaterial3D:
    if _material_cache.has(key):
        return _material_cache[key]
    var mat := StandardMaterial3D.new()
    mat.resource_name = key
    mat.albedo_color = color_from_hex(str(spec.get("hex", "#FFFFFF")))
    mat.roughness = float(spec.get("rough", 0.5))
    mat.metallic = float(spec.get("metal", 0.0))
    mat.clearcoat_enabled = float(spec.get("clearcoat", 0.0)) > 0.0
    mat.clearcoat = float(spec.get("clearcoat", 0.0))
    if spec.has("spec"):
        mat.metallic_specular = float(spec.get("spec", 0.5))
    if spec.has("emission_hex"):
        mat.emission_enabled = true
        mat.emission = color_from_hex(str(spec.get("emission_hex", "#000000")))
        mat.emission_energy_multiplier = float(spec.get("emission_e", 1.0))
    if _material_library.has_texture_set(key):
        _material_library.apply_textures(mat, key, _material_library.scale_for_key(key))
    _material_cache[key] = mat
    return mat


func plain_material(
    key: String, hex: String, rough: float = 0.5, metal: float = 0.0
) -> StandardMaterial3D:
    return material(key, {"hex": hex, "rough": rough, "metal": metal})


func textured_material(
    key: String, spec: Dictionary, pattern: String = "wood"
) -> StandardMaterial3D:
    var cache_key := "%s_%s" % [key, pattern]
    if _texture_cache.has(cache_key):
        return _texture_cache[cache_key]
    var mat := material(key, spec)
    var uv_scale := _material_library.scale_for_key(key)
    if _material_library.apply_textures(mat, key, uv_scale):
        _texture_cache[cache_key] = mat
        return mat
    mat.uv1_triplanar = true
    mat.uv1_world_triplanar = true
    mat.uv1_scale = Vector3.ONE * uv_scale
    mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
    var base := color_from_hex(str(spec.get("hex", "#FFFFFF")))
    var secondary := color_from_hex(str(spec.get("secondary", spec.get("hex", "#FFFFFF"))))
    for y in range(64):
        for x in range(64):
            var u := float(x) / 63.0
            var v := float(y) / 63.0
            var value := 0.0
            match pattern:
                "wood":
                    value = sin(u * 34.0 + sin(v * 8.0) * 2.4) * 0.055 + sin(v * 71.0) * 0.018
                "stone":
                    value = sin(u * 19.0 + v * 23.0) * 0.045 + sin(u * 47.0 - v * 31.0) * 0.025
                "rug":
                    var border := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
                    value = 0.10 if border < 0.09 else 0.0
                    value += sin(u * 28.0) * sin(v * 28.0) * 0.045
                _:
                    value = sin(u * 31.0 + v * 17.0) * 0.025
            var mixed := (
                base.lerp(secondary, clampf(0.5 + value, 0.0, 1.0)) if pattern == "rug" else base
            )
            mixed = mixed.lightened(maxf(value, 0.0)).darkened(maxf(-value, 0.0))
            image.set_pixel(x, y, mixed)
    mat.albedo_texture = ImageTexture.create_from_image(image)
    _texture_cache[cache_key] = mat
    return mat


func box(
    parent: Node,
    node_name: String,
    size: Vector3,
    pos: Vector3,
    mat: Material,
    collision: bool = false,
    layer: int = 1,
    rot_y: float = 0.0
) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = _unique_node_name(parent, node_name)
    var mesh := BoxMesh.new()
    mesh.size = size
    instance.mesh = mesh
    instance.material_override = mat
    instance.position = pos
    instance.rotation.y = rot_y
    parent.add_child(instance)
    if collision:
        add_box_collision(instance, size, layer)
    return instance


func add_box_collision(instance: Node3D, size: Vector3, layer: int = 1) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = "Carisma"
    body.collision_layer = layer
    body.collision_mask = 0
    instance.add_child(body)
    var shape := BoxShape3D.new()
    shape.size = size
    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)
    return body


func cylinder(
    parent: Node,
    node_name: String,
    radius: float,
    height: float,
    pos: Vector3,
    mat: Material,
    collision: bool = false,
    top_radius: float = -1.0,
    sides: int = 20
) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = _unique_node_name(parent, node_name)
    var mesh := CylinderMesh.new()
    mesh.bottom_radius = radius
    mesh.top_radius = radius if top_radius < 0.0 else top_radius
    mesh.height = height
    mesh.radial_segments = sides
    mesh.rings = 2
    instance.mesh = mesh
    instance.material_override = mat
    instance.position = pos
    parent.add_child(instance)
    if collision:
        var body := StaticBody3D.new()
        body.collision_layer = 1
        body.collision_mask = 0
        instance.add_child(body)
        var shape := CylinderShape3D.new()
        shape.radius = radius
        shape.height = height
        var collision_node := CollisionShape3D.new()
        collision_node.shape = shape
        body.add_child(collision_node)
    return instance


func sphere(
    parent: Node,
    node_name: String,
    radius: float,
    pos: Vector3,
    mat: Material,
    collision: bool = false
) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = _unique_node_name(parent, node_name)
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    mesh.radial_segments = 20
    mesh.rings = 12
    instance.mesh = mesh
    instance.material_override = mat
    instance.position = pos
    parent.add_child(instance)
    if collision:
        var body := StaticBody3D.new()
        body.collision_layer = 1
        body.collision_mask = 0
        instance.add_child(body)
        var shape := SphereShape3D.new()
        shape.radius = radius
        var collision_node := CollisionShape3D.new()
        collision_node.shape = shape
        body.add_child(collision_node)
    return instance


func torus(
    parent: Node,
    node_name: String,
    inner_radius: float,
    outer_radius: float,
    pos: Vector3,
    mat: Material,
    rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = _unique_node_name(parent, node_name)
    var mesh := TorusMesh.new()
    mesh.inner_radius = inner_radius
    mesh.outer_radius = outer_radius
    mesh.rings = 32
    mesh.ring_segments = 12
    instance.mesh = mesh
    instance.material_override = mat
    instance.position = pos
    instance.rotation = rot
    parent.add_child(instance)
    return instance


func quad(
    parent: Node,
    node_name: String,
    size: Vector2,
    pos: Vector3,
    mat: Material,
    rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = _unique_node_name(parent, node_name)
    var mesh := QuadMesh.new()
    mesh.size = size
    instance.mesh = mesh
    instance.material_override = mat
    instance.position = pos
    instance.rotation = rot
    parent.add_child(instance)
    return instance


func label3d(
    parent: Node,
    node_name: String,
    text: String,
    pos: Vector3,
    font_size: int = 42,
    color: Color = Color.WHITE,
    billboard: bool = false
) -> Label3D:
    var label := Label3D.new()
    label.name = _unique_node_name(parent, node_name)
    label.text = text
    label.position = pos
    label.font_size = font_size
    label.pixel_size = 0.002
    label.modulate = color
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.billboard = (
        BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
    )
    parent.add_child(label)
    return label


func area(
    parent: Node,
    node_name: String,
    label: String,
    type: String,
    anchor_id: String,
    pos: Vector3,
    size: Vector3,
    target_scene: String = ""
) -> Interactable:
    var area_node := Interactable.new()
    area_node.name = _unique_node_name(parent, node_name)
    area_node.label = label
    area_node.type = type
    area_node.anchor_id = anchor_id
    area_node.target_scene = target_scene
    area_node.position = pos
    var shape := BoxShape3D.new()
    shape.size = size
    var collision := CollisionShape3D.new()
    collision.shape = shape
    area_node.add_child(collision)
    parent.add_child(area_node)
    return area_node


func navigation_rect(
    parent: Node,
    node_name: String,
    min_x: float,
    max_x: float,
    min_z: float,
    max_z: float,
    y: float = 0.025
) -> NavigationRegion3D:
    var region := NavigationRegion3D.new()
    region.name = _unique_node_name(parent, node_name)
    var nav_mesh := NavigationMesh.new()
    nav_mesh.cell_size = 0.25
    nav_mesh.agent_radius = 0.30
    nav_mesh.agent_height = 2.0
    nav_mesh.agent_max_slope = 45.0
    nav_mesh.vertices = PackedVector3Array(
        [
            Vector3(min_x, y, max_z),
            Vector3(max_x, y, max_z),
            Vector3(max_x, y, min_z),
            Vector3(min_x, y, min_z)
        ]
    )
    nav_mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
    region.navigation_mesh = nav_mesh
    parent.add_child(region)
    return region


func add_trimesh_collision(instance: MeshInstance3D, layer: int = 1) -> void:
    if instance.mesh == null:
        return
    var body := StaticBody3D.new()
    body.name = "MeshCarisma"
    body.collision_layer = layer
    body.collision_mask = 0
    instance.add_child(body)
    var collision := CollisionShape3D.new()
    collision.shape = instance.mesh.create_trimesh_shape()
    body.add_child(collision)


func barrel_vault(
    parent: Node,
    node_name: String,
    width: float,
    length: float,
    spring_y: float,
    peak_y: float,
    mat: Material,
    collision: bool = true
) -> MeshInstance3D:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_material(mat)
    var arch_steps := 28
    var z_steps := 12
    for z_index in range(z_steps):
        var z0 := -length * 0.5 + length * float(z_index) / float(z_steps)
        var z1 := -length * 0.5 + length * float(z_index + 1) / float(z_steps)
        for arch_index in range(arch_steps):
            var a0 := PI * float(arch_index) / float(arch_steps)
            var a1 := PI * float(arch_index + 1) / float(arch_steps)
            var p00 := _vault_point(width, spring_y, peak_y, a0, z0)
            var p01 := _vault_point(width, spring_y, peak_y, a1, z0)
            var p10 := _vault_point(width, spring_y, peak_y, a0, z1)
            var p11 := _vault_point(width, spring_y, peak_y, a1, z1)
            _surface_vertex(surface, p00, Vector2(float(arch_index), float(z_index)))
            _surface_vertex(surface, p10, Vector2(float(arch_index), float(z_index + 1)))
            _surface_vertex(surface, p11, Vector2(float(arch_index + 1), float(z_index + 1)))
            _surface_vertex(surface, p00, Vector2(float(arch_index), float(z_index)))
            _surface_vertex(surface, p11, Vector2(float(arch_index + 1), float(z_index + 1)))
            _surface_vertex(surface, p01, Vector2(float(arch_index + 1), float(z_index)))
    surface.generate_normals()
    var instance := MeshInstance3D.new()
    instance.name = _unique_node_name(parent, node_name)
    instance.mesh = surface.commit()
    parent.add_child(instance)
    if collision:
        add_trimesh_collision(instance)
    return instance


func _vault_point(width: float, spring_y: float, peak_y: float, angle: float, z: float) -> Vector3:
    return Vector3(-width * 0.5 * cos(angle), spring_y + (peak_y - spring_y) * sin(angle), z)


func _surface_vertex(surface: SurfaceTool, point: Vector3, uv: Vector2) -> void:
    surface.set_uv(uv)
    surface.add_vertex(point)


func arch_frame(
    parent: Node,
    node_name: String,
    center: Vector3,
    width: float,
    height: float,
    depth: float,
    mat: Material,
    plane: String = "xy",
    collision: bool = false
) -> Node3D:
    var root := Node3D.new()
    root.name = _unique_node_name(parent, node_name)
    root.position = center
    parent.add_child(root)
    var radius := width * 0.5
    var straight_height := maxf(0.05, height - radius)
    var thickness := 0.14
    if plane == "xy":
        box(
            root,
            "SolAyak",
            Vector3(thickness, straight_height, depth),
            Vector3(-radius, straight_height * 0.5, 0.0),
            mat,
            collision
        )
        box(
            root,
            "SagAyak",
            Vector3(thickness, straight_height, depth),
            Vector3(radius, straight_height * 0.5, 0.0),
            mat,
            collision
        )
        for index in range(11):
            var angle := PI * float(index) / 10.0
            var segment_length := PI * radius / 10.0 * 1.12
            var segment := box(
                root,
                "KemerTasi",
                Vector3(segment_length, thickness, depth),
                Vector3(cos(angle) * radius, straight_height + sin(angle) * radius, 0.0),
                mat,
                false
            )
            segment.rotation.z = angle + PI * 0.5
    else:
        box(
            root,
            "SolAyak",
            Vector3(depth, straight_height, thickness),
            Vector3(0.0, straight_height * 0.5, -radius),
            mat,
            collision
        )
        box(
            root,
            "SagAyak",
            Vector3(depth, straight_height, thickness),
            Vector3(0.0, straight_height * 0.5, radius),
            mat,
            collision
        )
        for index in range(11):
            var angle := PI * float(index) / 10.0
            var segment_length := PI * radius / 10.0 * 1.12
            var segment := box(
                root,
                "KemerTasi",
                Vector3(depth, thickness, segment_length),
                Vector3(0.0, straight_height + sin(angle) * radius, cos(angle) * radius),
                mat,
                false
            )
            segment.rotation.x = -angle - PI * 0.5
    return root


func kelvin_color(kelvin: float) -> Color:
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
    elif temperature > 19.0:
        blue = 138.5177312231 * log(temperature - 10.0) - 305.0447927307
    return Color(
        clampf(red / 255.0, 0.0, 1.0),
        clampf(green / 255.0, 0.0, 1.0),
        clampf(blue / 255.0, 0.0, 1.0)
    )


func omni_light(
    parent: Node,
    node_name: String,
    pos: Vector3,
    hex: String,
    energy: float,
    range_value: float,
    kelvin: float = 0.0,
    shadows: bool = false
) -> OmniLight3D:
    var light := OmniLight3D.new()
    light.name = _unique_node_name(parent, node_name)
    light.position = pos
    light.light_color = kelvin_color(kelvin) if kelvin > 0.0 else color_from_hex(hex)
    light.light_energy = energy
    light.omni_range = range_value
    light.shadow_enabled = shadows
    light.omni_attenuation = 1.0
    parent.add_child(light)
    return light
