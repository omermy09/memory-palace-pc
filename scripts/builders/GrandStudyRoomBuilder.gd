class_name GrandStudyRoomBuilder
extends Node3D

## data/grand_study_room.json şemasını harici varlık olmadan 3B odaya dönüştürür.

const DATA_PATH := "res://data/grand_study_room.json"

@export var auto_build: bool = true

var data: Dictionary = {}
var factory: ProceduralFactory
var furniture_builder: StudyFurnitureBuilder
var mats: Dictionary = {}
var rng := RandomNumberGenerator.new()
var _built: bool = false


func _ready() -> void:
    set_meta("palace_scene_path", "res://scenes/GrandStudyRoom.tscn")
    if auto_build:
        build()
    _start_audio()


func _start_audio() -> void:
    var audio := get_node_or_null("/root/AudioManager")
    if audio == null:
        return
    audio.call("play_room_ambience", true)
    var manager := get_node_or_null("/root/GameManager")
    var fireplace_enabled := true
    if manager != null and manager.has_meta("fireplace_on"):
        fireplace_enabled = bool(manager.get_meta("fireplace_on"))
    audio.call("play_fireplace", fireplace_enabled)


func build() -> void:
    if _built:
        return
    if not _load_data():
        return
    _built = true
    rng.seed = 36036
    factory = ProceduralFactory.new()
    _create_materials()
    furniture_builder = StudyFurnitureBuilder.new()
    var palette: Array = data.get("materials_pbr", {}).get("book_palette", [])
    furniture_builder.setup(factory, mats, palette, 36036)
    _build_shell()
    _build_walls()
    _build_furniture()
    _build_environment()
    _build_navigation_and_spawn()
    _apply_player_spawn()
    set_meta("schema_loaded", true)
    set_meta("room_inner", data.get("meta", {}).get("room_inner", {}))


func _load_data() -> bool:
    if not FileAccess.file_exists(DATA_PATH):
        push_error("Çalışma odası şeması bulunamadı: %s" % DATA_PATH)
        return false
    var file := FileAccess.open(DATA_PATH, FileAccess.READ)
    if file == null:
        push_error("Çalışma odası şeması açılamadı.")
        return false
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        push_error("Çalışma odası şeması geçerli bir JSON nesnesi değil.")
        return false
    data = parsed
    var meta: Dictionary = data.get("meta", {})
    for key in meta:
        set_meta("json_%s" % str(key), meta[key])
    for key in ["engine", "unit", "origin", "axes", "style"]:
        if not meta.has(key):
            set_meta("json_%s" % key, str(meta.get(key, "")))
    return true


func _create_materials() -> void:
    mats.clear()
    var material_specs: Dictionary = data.get("materials_pbr", {})
    for key in material_specs:
        var value: Variant = material_specs[key]
        if value is Dictionary:
            var spec: Dictionary = value
            mats[str(key)] = factory.material(str(key), spec)
    var palette: Array = material_specs.get("book_palette", [])
    for index in range(palette.size()):
        var key := "book_%02d" % index
        mats[key] = factory.plain_material(key, str(palette[index]), 0.72, 0.0)
    # Ahşap, taş ve halı için kodla üretilmiş ince PBR dokuları ekle.
    for key in ["walnut_dark", "walnut_tabletop"]:
        if mats.has(key):
            factory.textured_material(key, material_specs.get(key, {}), "wood")
    if mats.has("slate_stone"):
        factory.textured_material("slate_stone", material_specs.get("slate_stone", {}), "stone")
    if mats.has("rug_persian"):
        factory.textured_material("rug_persian", material_specs.get("rug_persian", {}), "rug")


func _mat(key: String) -> Material:
    if mats.has(key):
        return mats[key]
    return factory.plain_material("eksik_malzeme", "#2B1910", 0.5, 0.0)


func _v3(value: Variant) -> Vector3:
    if value is Vector3:
        return value
    if value is Array and value.size() >= 3:
        return Vector3(float(value[0]), float(value[1]), float(value[2]))
    return Vector3.ZERO


func _v2(value: Variant) -> Vector2:
    if value is Vector2:
        return value
    if value is Array and value.size() >= 2:
        return Vector2(float(value[0]), float(value[1]))
    return Vector2.ZERO


func _build_shell() -> void:
    var shell: Dictionary = data.get("shell", {})
    var room: Dictionary = data.get("meta", {}).get("room_inner", {})
    var floor_spec: Dictionary = shell.get("floor", {})
    factory.box(
        self,
        "AhşapZemin",
        _v3(floor_spec.get("size", [10.5, 0.1, 13.5])),
        _v3(floor_spec.get("pos", [0, -0.05, 0])),
        _mat(str(floor_spec.get("mat", "walnut_dark"))),
        bool(floor_spec.get("collision", true))
    )
    var rug_spec: Dictionary = shell.get("rug", {})
    var rug := factory.box(
        self,
        "PersHalısı",
        _v3(rug_spec.get("size", [8.6, 0.012, 11.8])),
        _v3(rug_spec.get("pos", [0, 0.006, 0])),
        _mat(str(rug_spec.get("mat", "rug_persian"))),
        false
    )
    rug.set_meta("dokulu_desen", str(rug_spec.get("pattern", "")))
    _build_vault(shell.get("ceiling_vault", {}), room)
    var chandeliers: Array = shell.get("chandeliers", [])
    for spec in chandeliers:
        _build_chandelier(spec)


func _build_vault(spec: Dictionary, room: Dictionary) -> void:
    var width := float(room.get("w_x", 10.0))
    var length := float(room.get("l_z", 13.0))
    var spring := float(spec.get("spring_y", room.get("wall_h", 3.4)))
    var peak := float(spec.get("peak_y", room.get("vault_peak_y", 5.8)))
    var vault_mat := _mat(str(spec.get("mat", "walnut_dark"))).duplicate() as Material
    if vault_mat is StandardMaterial3D:
        (vault_mat as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
    var vault := factory.barrel_vault(
        self, "KemerliKafesTavan", width, length, spring, peak, vault_mat, true
    )
    vault.set_meta("tavan_tipi", str(spec.get("type", "")))
    var rib_size := _v2(spec.get("rib_size", [0.42, 0.32]))
    var ribs: Array = spec.get("transverse_ribs_z", [])
    for z_value in ribs:
        _build_vault_rib(float(z_value), width, spring, peak, rib_size, vault_mat)
    var beams: Array = spec.get("longitudinal_beams_x", [])
    for x_value in beams:
        var x := float(x_value)
        var normalized := clampf(absf(x) / (width * 0.5), 0.0, 0.98)
        var y := spring + (peak - spring) * sqrt(1.0 - normalized * normalized)
        factory.box(
            self,
            "BoyunaTavanKirişi",
            Vector3(0.12, 0.12, length),
            Vector3(x, y - 0.08, 0),
            vault_mat,
            false
        )


func _build_vault_rib(
    z: float, width: float, spring: float, peak: float, rib_size: Vector2, mat: Material
) -> void:
    var root := Node3D.new()
    root.name = "EnineKaburga"
    root.position.z = z
    root.set_meta("kaburga_olculeri", rib_size)
    add_child(root)
    var segments := 24
    for index in range(segments):
        var angle := PI * (float(index) + 0.5) / float(segments)
        var x := -width * 0.5 * cos(angle)
        var y := spring + (peak - spring) * sin(angle)
        var arc_length := PI * width * 0.5 / float(segments) * 1.18
        var segment := factory.box(
            root,
            "KaburgaParçası",
            Vector3(arc_length, rib_size.x * 0.32, rib_size.y),
            Vector3(x, y, 0),
            mat,
            false
        )
        segment.rotation.z = angle + PI * 0.5


func _build_chandelier(spec: Dictionary) -> void:
    var root := Node3D.new()
    root.name = str(spec.get("id", "Avize"))
    root.position = _v3(spec.get("pos", [0, 3.85, 0]))
    root.set_meta("avize_bicimi", str(spec.get("shape", "")))
    add_child(root)
    var radius := float(spec.get("radius", 0.38))
    var height := float(spec.get("h", 0.72))
    var mat := _mat(str(spec.get("mat", "iron_blackened")))
    var chain_top := float(spec.get("chain_to_y", 5.8)) - root.position.y
    factory.cylinder(
        root,
        "AvizeZinciri",
        0.018,
        maxf(0.05, chain_top),
        Vector3(0, chain_top * 0.5, 0),
        mat,
        false,
        -1.0,
        8
    )
    factory.torus(root, "AvizeAltHalkası", radius * 0.82, radius, Vector3(0, -height * 0.5, 0), mat)
    factory.torus(root, "AvizeÜstHalkası", radius * 0.82, radius, Vector3(0, height * 0.5, 0), mat)
    var bulbs := maxi(1, int(spec.get("bulbs", 6)))
    for index in range(bulbs):
        var angle := TAU * float(index) / float(bulbs)
        var x := cos(angle) * radius
        var z := sin(angle) * radius
        factory.cylinder(
            root, "AvizeKafesÇubuğu", 0.018, height, Vector3(x, 0, z), mat, false, -1.0, 8
        )
        factory.sphere(
            root,
            "AvizeAmpulü",
            0.055,
            Vector3(x * 0.72, -height * 0.18, z * 0.72),
            _mat("shade_cream")
        )
    factory.omni_light(
        root,
        "AvizeIşığı",
        Vector3(0, -height * 0.15, 0),
        "#FFC97A",
        float(spec.get("energy", 3.0)),
        float(spec.get("range", 10.0)),
        float(spec.get("kelvin", 2400)),
        false
    )


func _build_walls() -> void:
    var walls: Dictionary = data.get("walls", {})
    _build_north_wall(walls.get("north_back_z_neg65", {}))
    _build_side_wall(walls.get("west_left_x_neg50", {}), -1.0)
    _build_side_wall(walls.get("east_right_x_pos50", {}), 1.0)
    _build_south_wall(walls.get("south_entry_z_pos65_gap_fill", {}))


func _build_north_wall(spec: Dictionary) -> void:
    var room: Dictionary = data.get("meta", {}).get("room_inner", {})
    var width := float(room.get("w_x", 10.0)) + float(room.get("wall_thick", 0.25))
    var height := float(room.get("wall_h", 3.4))
    var z := float(spec.get("plane_z", -6.5))
    factory.box(
        self,
        "KuzeyDuvarı",
        Vector3(width, height, float(room.get("wall_thick", 0.25))),
        Vector3(0, height * 0.5, z),
        _mat(str(spec.get("mat", "walnut_dark"))),
        true
    )
    var fireplace: Dictionary = spec.get("fireplace", {})
    if not fireplace.is_empty():
        _build_fireplace(fireplace)
    var windows: Array = spec.get("windows", [])
    for window_spec in windows:
        _build_window(window_spec, "north")
    var console_spec: Dictionary = spec.get("corner_console_right", {})
    if not console_spec.is_empty():
        var console := console_spec.duplicate(true)
        console["id"] = "corner_console_right"
        furniture_builder.build_item(self, console)


func _build_side_wall(spec: Dictionary, side: float) -> void:
    var room: Dictionary = data.get("meta", {}).get("room_inner", {})
    var length := float(room.get("l_z", 13.0)) + float(room.get("wall_thick", 0.25))
    var height := float(room.get("wall_h", 3.4))
    var plane := float(spec.get("plane_x", side * 5.0))
    factory.box(
        self,
        "YanDuvar",
        Vector3(float(room.get("wall_thick", 0.25)), height, length),
        Vector3(plane, height * 0.5, 0),
        _mat("walnut_dark"),
        true
    )
    var protrusion := float(spec.get("protrusion_to_x", side * 4.55))
    var cabinet_h := float(spec.get("lower_cabinets_h", 0.75))
    var cabinet_center := (plane + protrusion) * 0.5
    var pilasters: Array = spec.get("pilasters_z", [])
    for z_value in pilasters:
        factory.box(
            self,
            "DuvarPilastırı",
            Vector3(0.28, height, float(spec.get("pilaster_w", 0.50))),
            Vector3(plane - side * 0.12, height * 0.5, float(z_value)),
            _mat("walnut_tabletop"),
            true
        )
    var bays: Array = spec.get("bays", [])
    for bay_spec in bays:
        var bay: Dictionary = bay_spec
        var z := float(bay.get("z", 0.0))
        factory.box(
            self,
            "AlçakKabin",
            Vector3(absf(protrusion - plane) + 0.10, cabinet_h, float(bay.get("w", 2.1)) * 0.94),
            Vector3(cabinet_center, cabinet_h * 0.5, z),
            _mat("walnut_dark"),
            true
        )
        _build_cabinet_fronts(cabinet_center, z, float(bay.get("w", 2.1)), cabinet_h, side)
        var rotation := side * -PI * 0.5
        var root_x := plane - side * 0.40
        if str(bay.get("type", "bookshelf")) == "display_niche":
            furniture_builder.build_display_niche(self, bay, Vector3(root_x, 0, z), rotation)
        else:
            furniture_builder.build_bookshelf(self, bay, Vector3(root_x, 0, z), rotation)
    var sconces: Array = spec.get("sconces", [])
    for sconce_spec in sconces:
        _build_sconce(sconce_spec, "side")


func _build_cabinet_fronts(x: float, z: float, width: float, height: float, side: float) -> void:
    var front_x := x - side * 0.24
    for index in range(2):
        var offset := (float(index) - 0.5) * width * 0.43
        factory.box(
            self,
            "KabinKapağı",
            Vector3(0.035, height * 0.72, width * 0.40),
            Vector3(front_x, height * 0.5, z + offset),
            _mat("walnut_tabletop"),
            false
        )
        factory.sphere(
            self,
            "KabinTutamağı",
            0.025,
            Vector3(front_x - side * 0.035, height * 0.52, z + offset),
            _mat("brass_antique")
        )


func _build_south_wall(spec: Dictionary) -> void:
    var room: Dictionary = data.get("meta", {}).get("room_inner", {})
    var width := float(room.get("w_x", 10.0)) + float(room.get("wall_thick", 0.25))
    var height := float(room.get("wall_h", 3.4))
    var z := float(spec.get("plane_z", 6.5))
    factory.box(
        self,
        "GüneyDuvarı",
        Vector3(width, height, float(room.get("wall_thick", 0.25))),
        Vector3(0, height * 0.5, z),
        _mat("walnut_dark"),
        true
    )
    var door: Dictionary = spec.get("double_door", {})
    if not door.is_empty():
        _build_double_door(door)
    var transom: Dictionary = spec.get("lunette_transom", {})
    if not transom.is_empty():
        _build_lunette(transom, "south")
    var sconces: Array = spec.get("sconces", [])
    for sconce_spec in sconces:
        _build_sconce(sconce_spec, "south")
    var bays: Array = spec.get("flanking_bays", [])
    for bay_spec in bays:
        var bay: Dictionary = bay_spec
        furniture_builder.build_bookshelf(
            self, bay, Vector3(float(bay.get("x", 0.0)), 0, z - 0.40), PI
        )


func _build_double_door(spec: Dictionary) -> void:
    var root := Node3D.new()
    root.name = "ÇiftKanatlıKapı"
    root.position = _v3(spec.get("pos", [0, 0, 6.45]))
    root.position.z -= 0.18
    root.set_meta("etkilesim_tetikleyicisi", str(spec.get("trigger", "")))
    add_child(root)
    var width := float(spec.get("w", 2.20))
    var height := float(spec.get("h", 3.20))
    var mat := _mat(str(spec.get("mat", "walnut_dark")))
    for side in [-1.0, 1.0]:
        factory.box(
            root,
            "KapıKanadı",
            Vector3(width * 0.48, height, 0.14),
            Vector3(side * width * 0.25, height * 0.5, 0),
            mat,
            true
        )
        for row in range(3):
            factory.box(
                root,
                "KapıPaneli",
                Vector3(width * 0.34, height * 0.20, 0.035),
                Vector3(side * width * 0.25, height * (0.22 + row * 0.25), -0.09),
                _mat("walnut_tabletop"),
                false
            )
        factory.sphere(
            root,
            "PirinçKapıKolı",
            0.055,
            Vector3(side * 0.10, height * 0.48, -0.12),
            _mat(str(spec.get("handles", "brass_antique")))
        )
    if bool(spec.get("arch_top", false)):
        factory.arch_frame(
            root,
            "KapıKemeri",
            Vector3(0, height - width * 0.5, 0),
            width,
            width * 0.5,
            0.18,
            mat,
            "xy",
            false
        )
    var interaction := factory.area(
        root,
        "KoridorKapısı",
        "Sultan Koridoruna Geç",
        "door",
        "",
        Vector3(0, height * 0.48, -0.42),
        Vector3(width * 0.92, height * 0.82, 0.45),
        "res://scenes/SultanCorridor.tscn"
    )
    interaction.set_meta("json_trigger", str(spec.get("trigger", "")))


func _build_window(spec: Dictionary, wall: String) -> void:
    var root := Node3D.new()
    root.name = str(spec.get("id", "Pencere"))
    root.position = _v3(spec.get("pos", [0, 0.7, -6.48]))
    if wall == "north":
        root.position.z += 0.16
    elif wall == "south":
        root.position.z -= 0.16
    root.set_meta("dis_manzara", str(spec.get("exterior", "")))
    add_child(root)
    var width := float(spec.get("w", 1.30))
    var height := float(spec.get("h", 3.00))
    var exterior := furniture_builder.make_art_material(
        "window_%s" % str(spec.get("exterior", "sunlit_green_trees"))
    )
    factory.quad(
        root, "PencereManzarası", Vector2(width, height), Vector3(0, height * 0.5, 0), exterior
    )
    var frame_mat := _mat("iron_blackened")
    var grid := str(spec.get("grid", "4x6_dark_mullion"))
    var grid_parts := grid.split("x")
    var columns := 4
    var rows := 6
    if grid_parts.size() >= 2:
        columns = maxi(1, int(grid_parts[0].split("_")[0]))
        rows = maxi(1, int(grid_parts[1].split("_")[0]))
    for index in range(1, columns):
        factory.box(
            root,
            "DikeyDoğrama",
            Vector3(0.035, height, 0.055),
            Vector3(-width * 0.5 + width * float(index) / float(columns), height * 0.5, 0.035),
            frame_mat,
            false
        )
    for index in range(1, rows):
        factory.box(
            root,
            "YatayDoğrama",
            Vector3(width, 0.035, 0.055),
            Vector3(0, height * float(index) / float(rows), 0.035),
            frame_mat,
            false
        )
    for side in [-1.0, 1.0]:
        factory.box(
            root,
            "PencereKenarı",
            Vector3(0.07, height + 0.10, 0.10),
            Vector3(side * width * 0.5, height * 0.5, 0.04),
            frame_mat,
            false
        )
    factory.box(
        root,
        "PencereAltlığı",
        Vector3(width + 0.16, 0.08, 0.18),
        Vector3(0, 0, 0.06),
        _mat("slate_stone"),
        false
    )
    if bool(spec.get("arch_top", false)):
        _build_arch_window(root, width, height, exterior, frame_mat)
    var curtain_x := float(spec.get("curtain_x", root.position.x + width))
    var curtain_w := float(spec.get("curtain_w", 0.65))
    var curtain_h := float(spec.get("curtain_h", 3.95))
    _build_curtain(
        root,
        Vector3(curtain_x - root.position.x, curtain_h * 0.5, 0.0),
        curtain_w,
        curtain_h,
        _mat(str(spec.get("mat", "curtain_taupe")))
    )
    if wall == "south":
        root.rotation.y = PI


func _build_arch_window(
    root: Node3D, width: float, height: float, exterior: Material, frame_mat: Material
) -> void:
    var radius := width * 0.5
    var mesh := _semicircle_mesh(radius, exterior)
    var instance := MeshInstance3D.new()
    instance.name = "KemerliPencereÜstü"
    instance.mesh = mesh
    instance.position = Vector3(0, height, 0.005)
    root.add_child(instance)
    for index in range(5):
        var angle := PI * float(index) / 4.0
        var bar := factory.box(
            root,
            "KemerDoğraması",
            Vector3(0.035, radius, 0.05),
            Vector3(cos(angle) * radius * 0.5, height + sin(angle) * radius * 0.5, 0.04),
            frame_mat,
            false
        )
        bar.rotation.z = angle - PI * 0.5


func _build_curtain(root: Node3D, pos: Vector3, width: float, height: float, mat: Material) -> void:
    var curtain := Node3D.new()
    curtain.name = "KadifePerde"
    curtain.position = pos
    root.add_child(curtain)
    for index in range(5):
        var x := (float(index) - 2.0) * width / 5.0
        factory.cylinder(
            curtain,
            "PerdeKıvrımı",
            width * 0.075,
            height,
            Vector3(x, 0, 0),
            mat,
            false,
            width * 0.055,
            10
        )
    var curtain_rod := factory.cylinder(
        curtain,
        "PerdeDemiri",
        0.025,
        width * 1.3,
        Vector3(0, height * 0.5, 0),
        _mat("brass_antique"),
        false,
        -1.0,
        10
    )
    curtain_rod.rotation.z = PI * 0.5


func _build_fireplace(spec: Dictionary) -> void:
    var root := Node3D.new()
    root.name = "Şömine"
    root.position = _v3(spec.get("pos", [0, 0, -6.12]))
    add_child(root)
    var mantel_w := float(spec.get("mantel_w", 2.6))
    var mantel_h := float(spec.get("mantel_h", 1.65))
    var hearth: Dictionary = spec.get("hearth_slab", {})
    var hearth_pos := _v3(hearth.get("pos", [0, 0.04, -5.82])) - root.position
    factory.box(
        root,
        "ŞömineHearth",
        _v3(hearth.get("size", [2.75, 0.08, 0.90])),
        hearth_pos,
        _mat(str(hearth.get("mat", "slate_stone"))),
        true
    )
    var surround: Dictionary = spec.get("firebox_surround", {})
    var surround_size := _v3(surround.get("size", [2.05, 1.38, 0.45]))
    var opening := _v2(surround.get("opening", [1.42, 1.05]))
    var surround_mat := _mat(str(surround.get("mat", "slate_stone")))
    var side_width := (surround_size.x - opening.x) * 0.5
    for side in [-1.0, 1.0]:
        factory.box(
            root,
            "ŞömineYanTaşı",
            Vector3(side_width, surround_size.y, surround_size.z),
            Vector3(side * (opening.x * 0.5 + side_width * 0.5), surround_size.y * 0.5, 0),
            surround_mat,
            true
        )
    factory.box(
        root,
        "ŞömineÜstTaşı",
        Vector3(surround_size.x, surround_size.y - opening.y, surround_size.z),
        Vector3(0, opening.y + (surround_size.y - opening.y) * 0.5, 0),
        surround_mat,
        true
    )
    factory.box(
        root,
        "ŞömineİçKaranlık",
        Vector3(opening.x, opening.y, 0.06),
        Vector3(0, opening.y * 0.5, -0.20),
        _mat("black"),
        false
    )
    factory.box(
        root,
        "ŞömineManteli",
        Vector3(mantel_w, 0.14, 0.58),
        Vector3(0, mantel_h, 0.06),
        _mat("walnut_tabletop"),
        true
    )
    var fire: Dictionary = spec.get("fire_fx", {})
    _build_fire(root, fire, opening)
    var fx := FireplaceFX.new()
    fx.name = "AteşEfektiKontrolü"
    root.add_child(fx)
    var fire_light := root.get_node_or_null("AteşIşığı") as OmniLight3D
    var fire_particles := root.get_node_or_null("AteşParçacıkları") as CPUParticles3D
    fx.fire_light = fire_light
    fx.particles = fire_particles
    fx.base_energy = float(fire.get("energy", 3.8))
    fx.enabled = true
    var props: Array = spec.get("mantel_props", [])
    for prop_spec in props:
        var prop: Dictionary = prop_spec
        var prop_pos := _v3(prop.get("pos", [0, mantel_h, 0])) - root.position
        furniture_builder.build_prop(
            root, str(prop.get("item", "")), prop_pos, {"mat": str(prop.get("mat", ""))}
        )
    var painting: Dictionary = spec.get("overmantel_painting", {})
    _build_painting(root, painting)
    _build_overmantel_panel(root, spec, painting, mantel_w)
    var sconces: Array = spec.get("flanking_sconces", [])
    for sconce_spec in sconces:
        var sconce: Dictionary = sconce_spec
        _build_sconce(sconce, "fireplace")
    var lunette: Dictionary = spec.get("lunette_window", {})
    if not lunette.is_empty():
        _build_lunette(lunette, "north")
    var interaction := factory.area(
        root,
        "ŞömineEtkileşimi",
        "Şömineyi Aç / Kapat",
        "fireplace",
        "",
        Vector3(0, 0.85, 0.55),
        Vector3(opening.x + 0.3, 1.5, 0.65)
    )
    var fireplace_enabled := true
    var manager := get_node_or_null("/root/GameManager")
    if manager != null and manager.has_meta("fireplace_on"):
        fireplace_enabled = bool(manager.get_meta("fireplace_on"))
    interaction.fireplace_on = fireplace_enabled
    interaction.state_changed.connect(fx.set_enabled)
    fx.enabled = fireplace_enabled
    fx.set_enabled(fireplace_enabled)
    var audio := get_node_or_null("/root/AudioManager")
    if audio != null:
        audio.call("play_fireplace", fireplace_enabled)


func _build_fire(root: Node3D, spec: Dictionary, opening: Vector2) -> void:
    var grate_mat := _mat(str(spec.get("grate_mat", "iron_blackened")))
    var log_count := maxi(1, int(spec.get("logs", 4)))
    for index in range(log_count):
        var log := factory.cylinder(
            root,
            "AteşKütüğü",
            0.075,
            opening.x * 0.72,
            Vector3(0, 0.16 + index * 0.07, -0.02 + (index % 2) * 0.10),
            _mat("walnut_dark"),
            false,
            -1.0,
            10
        )
        log.rotation.z = PI * 0.5
        log.rotation.y = (index - 1.5) * 0.18
    for index in range(5):
        factory.box(
            root,
            "AteşIzgarası",
            Vector3(0.035, 0.22, 0.42),
            Vector3((float(index) - 2.0) * 0.22, 0.12, 0.04),
            grate_mat,
            false
        )
    var particles := CPUParticles3D.new()
    particles.name = "AteşParçacıkları"
    particles.position = Vector3(0, 0.28, 0.02)
    var particle_kind := str(spec.get("particles", "fire_and_embers"))
    particles.amount = 48 if particle_kind == "fire_and_embers" else 32
    particles.set_meta("parçacık_türü", particle_kind)
    particles.lifetime = 1.35
    particles.emitting = true
    particles.direction = Vector3(0, 1, 0)
    particles.spread = 24.0
    particles.gravity = Vector3(0, 0.35, 0)
    particles.initial_velocity_min = 0.25
    particles.initial_velocity_max = 0.85
    particles.scale_amount_min = 0.012
    particles.scale_amount_max = 0.035
    particles.color = Color(1.0, 0.30, 0.035, 0.85)
    particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    particles.emission_box_extents = Vector3(opening.x * 0.34, 0.06, 0.12)
    var particle_mesh := BoxMesh.new()
    particle_mesh.size = Vector3.ONE
    particles.mesh = particle_mesh
    root.add_child(particles)
    var light := factory.omni_light(
        root,
        "AteşIşığı",
        Vector3(0, 0.55, 0.20),
        str(spec.get("light_hex", "#FF7A18")),
        float(spec.get("energy", 3.8)),
        float(spec.get("range", 7.5)),
        0.0,
        false
    )
    light.set_meta("flicker", bool(spec.get("flicker", true)))


func _build_overmantel_panel(
    root: Node3D, spec: Dictionary, painting: Dictionary, mantel_w: float
) -> void:
    if painting.is_empty():
        return
    var top_y := float(spec.get("overmantel_top_y", 3.65))
    var painting_pos := _v3(painting.get("pos", [0, 2.48, -6.03])) - root.position
    var painting_size := _v2(painting.get("size", [1.18, 0.94]))
    var panel_bottom := painting_pos.y + painting_size.y * 0.5
    var panel_height := maxf(0.05, top_y - panel_bottom)
    factory.box(
        root,
        "ÜstŞömineAhşapPaneli",
        Vector3(mantel_w * 0.72, panel_height, 0.06),
        Vector3(0, panel_bottom + panel_height * 0.5, painting_pos.z - 0.03),
        _mat("walnut_dark"),
        false
    )
    factory.box(
        root,
        "ÜstŞöminePanelAkseni",
        Vector3(mantel_w * 0.76, 0.055, 0.08),
        Vector3(0, top_y, painting_pos.z - 0.02),
        _mat("gilt_frame"),
        false
    )


func _build_painting(root: Node3D, spec: Dictionary) -> void:
    if spec.is_empty():
        return
    var size := _v2(spec.get("size", [1.18, 0.94]))
    var pos := _v3(spec.get("pos", [0, 2.48, -6.03]))
    pos -= root.position
    var frame_mat := _mat(str(spec.get("frame", "gilt_frame")))
    factory.box(
        root,
        "ÜstŞömineTablosuÇerçevesi",
        Vector3(size.x + 0.12, size.y + 0.12, 0.07),
        pos,
        frame_mat,
        false
    )
    var art := furniture_builder.make_art_material(str(spec.get("art", "pastoral_landscape")))
    factory.quad(root, "PastoralManzara", size, pos + Vector3(0, 0, 0.045), art)


func _build_sconce(spec: Dictionary, wall: String) -> void:
    var root := Node3D.new()
    root.name = "DuvarŞamdanı"
    root.position = _v3(spec.get("pos", [0, 1.95, 0]))
    if wall == "side":
        root.rotation.y = -PI * 0.5 if root.position.x > 0.0 else PI * 0.5
    elif wall == "south":
        root.rotation.y = PI
    add_child(root)
    var mat := _mat(str(spec.get("mat", "brass_antique")))
    factory.box(
        root, "ŞamdanDuvarPlakası", Vector3(0.16, 0.34, 0.06), Vector3(0, 0, -0.04), mat, false
    )
    var sconce_arm := factory.cylinder(
        root, "ŞamdanKol", 0.025, 0.28, Vector3(0, -0.08, 0.10), mat, false, -1.0, 10
    )
    sconce_arm.rotation.x = PI * 0.35
    factory.cylinder(
        root, "ŞamdanMumu", 0.035, 0.24, Vector3(0, 0.10, 0.18), _mat("paper"), false, -1.0, 12
    )
    factory.cylinder(
        root,
        "ŞamdanAbajuru",
        0.13,
        0.18,
        Vector3(0, 0.28, 0.18),
        _mat(str(spec.get("shade", "shade_cream"))),
        false,
        0.07,
        20
    )
    factory.omni_light(
        root,
        "ŞamdanIşığı",
        Vector3(0, 0.24, 0.22),
        "#FFC97A",
        float(spec.get("energy", 1.1)),
        float(spec.get("range", 4.2)),
        2400.0,
        false
    )


func _build_lunette(spec: Dictionary, wall: String) -> void:
    var root := Node3D.new()
    root.name = "YarıDaireselLünet"
    root.position = _v3(spec.get("pos", [0, 4.1, -6.48]))
    if wall == "north":
        root.position.z += 0.16
    elif wall == "south":
        root.position.z -= 0.16
        root.rotation.y = PI
    add_child(root)
    var radius := float(spec.get("radius", 0.56))
    var glass := furniture_builder.make_art_material("lunette_%s" % wall)
    var instance := MeshInstance3D.new()
    instance.name = "LünetCamı"
    instance.mesh = _semicircle_mesh(radius, glass)
    root.add_child(instance)
    for index in range(5):
        var angle := PI * float(index) / 4.0
        var bar := factory.box(
            root,
            "LünetRadyalDoğraması",
            Vector3(0.025, radius, 0.045),
            Vector3(cos(angle) * radius * 0.5, sin(angle) * radius * 0.5, 0.025),
            _mat("iron_blackened"),
            false
        )
        bar.rotation.z = angle - PI * 0.5
    root.set_meta("lünet_tipi", str(spec.get("type", "")))


func _semicircle_mesh(radius: float, mat: Material) -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_material(mat)
    var steps := 24
    for index in range(steps):
        var a0 := PI * float(index) / float(steps)
        var a1 := PI * float(index + 1) / float(steps)
        _surface_vertex(surface, Vector3.ZERO, Vector2(0.5, 0.0))
        _surface_vertex(
            surface,
            Vector3(cos(a0) * radius, sin(a0) * radius, 0),
            Vector2(float(index) / float(steps), 1.0)
        )
        _surface_vertex(
            surface,
            Vector3(cos(a1) * radius, sin(a1) * radius, 0),
            Vector2(float(index + 1) / float(steps), 1.0)
        )
    surface.generate_normals()
    return surface.commit()


func _surface_vertex(surface: SurfaceTool, point: Vector3, uv: Vector2) -> void:
    surface.set_uv(uv)
    surface.add_vertex(point)


func _build_furniture() -> void:
    var furniture: Dictionary = data.get("furniture", {})
    var zone_names := ["zone_study_left", "zone_fireplace_lounge", "zone_right_conversation"]
    for zone_name in zone_names:
        var items: Array = furniture.get(zone_name, [])
        set_meta("mobilya_bölgesi_%s" % str(zone_name), items.size())
    furniture_builder.build(self, furniture)


func _build_environment() -> void:
    var spec: Dictionary = data.get("environment_lighting", {})
    var world := WorldEnvironment.new()
    world.name = "ÇalışmaOdasıOrtamı"
    add_child(world)
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.24, 0.43, 0.68)
    sky_material.sky_horizon_color = Color(0.82, 0.72, 0.55)
    sky_material.ground_bottom_color = Color(0.12, 0.10, 0.08)
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    environment.ambient_light_energy = 0.45
    environment.tonemap_mode = (
        Environment.TONE_MAPPER_ACES
        if str(spec.get("tonemap", "ACES")) == "ACES"
        else Environment.TONE_MAPPER_LINEAR
    )
    environment.ssao_enabled = bool(spec.get("ssao", true))
    var glow: Dictionary = spec.get("glow_bloom", {})
    environment.glow_enabled = bool(glow.get("enabled", true))
    environment.glow_intensity = float(glow.get("intensity", 0.35))
    environment.glow_bloom = float(glow.get("bloom", 0.15))
    var manager := get_node_or_null("/root/GameManager")
    environment.sdfgi_enabled = (
        bool(manager.call("get_setting", "sdfgi_enabled", false)) if manager != null else false
    )
    environment.set_meta("gi_yontemi", str(spec.get("gi", "")))
    world.environment = environment
    var exterior: Dictionary = spec.get("exterior_windows_sky_default", {})
    var sun := DirectionalLight3D.new()
    sun.name = "PencereGüneşi"
    sun.light_color = factory.kelvin_color(float(exterior.get("kelvin", 6000)))
    sun.light_energy = float(exterior.get("energy", 1.15))
    sun.rotation_degrees = Vector3(-58.0, 180.0, 0.0)
    sun.set_meta("odaya_yansıma", str(exterior.get("dir_bounce_into_room", "+Z")))
    add_child(sun)
    var practical := str(spec.get("interior_practical_kelvin", ""))
    set_meta("iç_ışık_kelvin", practical)


func _apply_player_spawn() -> void:
    var spawn := get_node_or_null("OyuncuBaşlangıcı") as Node3D
    if spawn == null:
        return
    for player in get_tree().get_nodes_in_group("player"):
        if player.has_method("teleport_to"):
            player.call("teleport_to", spawn.global_position, spawn.rotation.y)
            var camera := player.get_node_or_null("Camera3D") as Camera3D
            var manager := get_node_or_null("/root/GameManager")
            var use_schema_fov := manager == null
            if manager != null:
                use_schema_fov = not bool(manager.get_meta("fov_customized", false))
            if camera != null and use_schema_fov:
                camera.fov = float(spawn.get_meta("camera_fov", camera.fov))
            break


func _build_navigation_and_spawn() -> void:
    factory.navigation_rect(self, "YürüyebilirÇalışmaOdası", -4.35, 4.35, -5.85, 5.85, 0.025)
    var meta: Dictionary = data.get("meta", {})
    var reference: Dictionary = meta.get("ref_camera", {})
    var reference_position := _v3(reference.get("pos", [0.35, 1.52, 4.45]))
    var target := _v3(reference.get("look_at", [-0.05, 1.65, -6.5]))
    var spawn := Node3D.new()
    spawn.name = "OyuncuBaşlangıcı"
    spawn.position = Vector3(reference_position.x, 0.08, reference_position.z)
    add_child(spawn)
    spawn.look_at(Vector3(target.x, spawn.position.y, target.z))
    spawn.set_meta("camera_fov", float(reference.get("fov", 60)))
    spawn.set_meta("camera_height", reference_position.y)
    var camera := Camera3D.new()
    camera.name = "ŞemaReferansKamerası"
    camera.position = reference_position
    camera.fov = float(reference.get("fov", 60))
    camera.current = false
    add_child(camera)
    camera.look_at(target)
