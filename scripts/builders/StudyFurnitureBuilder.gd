class_name StudyFurnitureBuilder
extends RefCounted
## GrandStudyRoom JSON'undaki mobilya ve küçük eserlerin prosedürel inşası.
var factory: ProceduralFactory
var mats: Dictionary = {}
var book_materials: Array = []
var rng := RandomNumberGenerator.new()


func setup(
    factory_ref: ProceduralFactory, materials: Dictionary, palette: Array, random_seed: int
) -> void:
    factory = factory_ref
    mats = materials
    rng.seed = random_seed
    _ensure_material("paper", "#E7DDC8", 0.88, 0.0)
    _ensure_material("ink", "#151515", 0.42, 0.0)
    _ensure_material("bronze", "#6F4B28", 0.34, 0.82)
    _ensure_material("glass", "#A9C4C9", 0.18, 0.05)
    _ensure_material("black", "#111111", 0.65, 0.0)
    _ensure_material("fire", "#FF7A18", 0.7, 0.0)
    book_materials.clear()
    for index in range(palette.size()):
        var key := "book_%02d" % index
        _ensure_material(key, str(palette[index]), 0.72, 0.0)
        book_materials.append(mats[key])


func _ensure_material(key: String, hex: String, rough: float, metal: float) -> void:
    if not mats.has(key):
        mats[key] = factory.plain_material(key, hex, rough, metal)


func _mat(key: String) -> Material:
    if mats.has(key):
        return mats[key]
    return factory.plain_material("fallback_walnut", "#2B1910", 0.5, 0.0)


func _vec(value: Variant) -> Vector3:
    if value is Vector3:
        return value
    if value is Array and value.size() >= 3:
        return Vector3(float(value[0]), float(value[1]), float(value[2]))
    return Vector3.ZERO


func build(parent: Node3D, furniture: Dictionary) -> void:
    for zone_name in furniture:
        var items: Array = furniture[zone_name]
        for item in items:
            var spec: Dictionary = item
            build_item(parent, spec)


func build_item(parent: Node3D, spec: Dictionary) -> void:
    var id := str(spec.get("id", ""))
    match id:
        "executive_desk":
            _build_desk(parent, spec)
        "desk_chair":
            _build_chair(parent, spec)
        "armchair_left", "armchair_right", "chesterfield_sofa":
            _build_seating(parent, spec)
        "leather_ottoman":
            _build_ottoman(parent, spec)
        "round_coffee_table", "round_end_table":
            _build_round_table(parent, spec)
        "vintage_globe":
            _build_globe(parent, spec)
        "hearth_coffee_table":
            _build_table(parent, spec)
        _:
            _build_cabinet(parent, spec)


func _root(parent: Node3D, spec: Dictionary) -> Node3D:
    var root := Node3D.new()
    root.name = str(spec.get("id", "Mobilya"))
    root.position = _vec(spec.get("pos", [0, 0, 0]))
    root.rotation.y = deg_to_rad(float(spec.get("rot_y", 0.0)))
    root.set_meta("json_spec", spec.duplicate(true))
    root.set_meta("mobilya_stili", str(spec.get("style", "")))
    parent.add_child(root)
    return root


func _build_desk(parent: Node3D, spec: Dictionary) -> void:
    var root := _root(parent, spec)
    var size := _vec(spec.get("size", [2.35, 0.78, 1.12]))
    var mat := _mat(str(spec.get("mat", "walnut_tabletop")))
    factory.box(
        root, "MasaUstü", Vector3(size.x, 0.12, size.z), Vector3(0, size.y - 0.06, 0), mat, true
    )
    for side in [-1.0, 1.0]:
        var x: float = float(side) * (size.x * 0.5 - 0.27)
        factory.box(
            root,
            "MasaAyakKabini",
            Vector3(0.46, size.y - 0.16, size.z * 0.82),
            Vector3(x, (size.y - 0.16) * 0.5, 0),
            _mat("walnut_dark"),
            true
        )
        for z in [-0.32, 0.32]:
            factory.cylinder(
                root,
                "OymaliKonsol",
                0.075,
                0.22,
                Vector3(x, size.y - 0.22, z * size.z),
                _mat("brass_antique"),
                false,
                0.045,
                12
            )
    factory.box(
        root,
        "MasaArkaPanel",
        Vector3(size.x - 0.8, 0.34, 0.08),
        Vector3(0, 0.42, -size.z * 0.38),
        _mat("walnut_dark"),
        false
    )
    _add_top_props(root, spec.get("top_props", []), size.y, size.x)
    factory.area(
        root,
        "CalismamasasiEtkilesim",
        "Çalışma Masası",
        "desk",
        "",
        Vector3(0, size.y + 0.18, size.z * 0.5 + 0.18),
        Vector3(size.x * 0.85, 0.55, 0.35)
    )


func _build_cabinet(parent: Node3D, spec: Dictionary) -> void:
    var root := _root(parent, spec)
    var size := _vec(spec.get("size", [1.65, 0.76, 0.65]))
    var mat := _mat(str(spec.get("mat", "walnut_dark")))
    factory.box(root, "KabinGovdesi", size, Vector3(0, size.y * 0.5, 0), mat, true)
    factory.box(
        root,
        "KabinUstü",
        Vector3(size.x + 0.08, 0.07, size.z + 0.08),
        Vector3(0, size.y + 0.035, 0),
        _mat("walnut_tabletop"),
        true
    )
    for x in [-size.x * 0.25, size.x * 0.25]:
        factory.box(
            root,
            "KabinKapan",
            Vector3(size.x * 0.43, size.y * 0.72, 0.035),
            Vector3(x, size.y * 0.5, size.z * 0.5 + 0.02),
            _mat("walnut_tabletop"),
            false
        )
        factory.sphere(
            root,
            "PirinçTutamak",
            0.025,
            Vector3(x + (0.08 if x < 0 else -0.08), size.y * 0.52, size.z * 0.5 + 0.06),
            _mat("brass_antique")
        )
    _add_top_props(root, spec.get("top_props", []), size.y + 0.07, size.x)
    _add_lower_props(root, spec.get("lower_shelf_props", []), 0.16, size.x)


func _build_table(parent: Node3D, spec: Dictionary) -> void:
    var root := _root(parent, spec)
    var size := _vec(spec.get("size", [1.55, 0.45, 0.85]))
    var mat := _mat(str(spec.get("mat", "walnut_tabletop")))
    factory.box(
        root, "SehpaUstü", Vector3(size.x, 0.09, size.z), Vector3(0, size.y - 0.045, 0), mat, true
    )
    for x in [-size.x * 0.38, size.x * 0.38]:
        for z in [-size.z * 0.34, size.z * 0.34]:
            factory.cylinder(
                root,
                "SehpaAyak",
                0.045,
                size.y - 0.09,
                Vector3(x, (size.y - 0.09) * 0.5, z),
                _mat("walnut_dark"),
                true,
                -1.0,
                12
            )
    factory.box(
        root,
        "AltRaf",
        Vector3(size.x * 0.82, 0.055, size.z * 0.78),
        Vector3(0, 0.15, 0),
        _mat("walnut_dark"),
        false
    )
    _add_top_props(root, spec.get("top_props", []), size.y, size.x)
    _add_lower_props(root, spec.get("lower_shelf_props", []), 0.19, size.x)


func _build_round_table(parent: Node3D, spec: Dictionary) -> void:
    var root := _root(parent, spec)
    var radius := float(spec.get("radius", 0.58))
    var height := float(spec.get("h", 0.46))
    var mat := _mat(str(spec.get("mat", "walnut_tabletop")))
    factory.cylinder(root, "YuvarlakUst", radius, 0.08, Vector3(0, height, 0), mat, true, -1.0, 32)
    factory.cylinder(
        root,
        "MerkezAyak",
        0.075,
        height - 0.08,
        Vector3(0, (height - 0.08) * 0.5, 0),
        _mat("walnut_dark"),
        true,
        -1.0,
        16
    )
    factory.cylinder(
        root,
        "AyakTabani",
        radius * 0.62,
        0.055,
        Vector3(0, 0.028, 0),
        _mat("walnut_dark"),
        true,
        -1.0,
        24
    )
    if bool(spec.get("lower_shelf", false)):
        factory.cylinder(
            root,
            "AltRaf",
            radius * 0.72,
            0.045,
            Vector3(0, 0.16, 0),
            _mat("walnut_dark"),
            false,
            -1.0,
            24
        )
    _add_top_props(root, spec.get("top_props", []), height + 0.04, radius * 1.5)


func _build_seating(parent: Node3D, spec: Dictionary) -> Node3D:
    var root := _root(parent, spec)
    var size := _vec(spec.get("size", [0.95, 0.88, 0.92]))
    var mat := _mat(str(spec.get("mat", "leather_cognac")))
    factory.box(root, "OturmaYüzeyi", Vector3(size.x, 0.24, size.z), Vector3(0, 0.34, 0), mat, true)
    factory.box(
        root,
        "Sırtlık",
        Vector3(size.x, size.y * 0.72, 0.18),
        Vector3(0, size.y * 0.58, -size.z * 0.42),
        mat,
        true
    )
    for side in [-1.0, 1.0]:
        factory.box(
            root,
            "Kol",
            Vector3(0.16, 0.42, size.z),
            Vector3(side * size.x * 0.5, 0.52, 0),
            mat,
            true
        )
        var rolled_arm := factory.cylinder(
            root,
            "RuloKol",
            0.10,
            size.z * 0.92,
            Vector3(side * size.x * 0.5, 0.76, 0),
            mat,
            false,
            -1.0,
            16
        )
        rolled_arm.rotation.x = PI * 0.5
    for index in range(3):
        factory.sphere(
            root,
            "KadifeDüğme",
            0.018,
            Vector3((index - 1) * size.x * 0.24, size.y * 0.68, -size.z * 0.31),
            _mat("brass_antique")
        )
    var pillow: Dictionary = spec.get("pillow", {})
    root.set_meta("yastık_uçları", str(pillow.get("ends", "")))
    var pillow_count := int(pillow.get("count", 0))
    for index in range(pillow_count):
        var x := 0.0 if pillow_count == 1 else (index - 0.5) * size.x * 0.55
        if str(pillow.get("ends", "")) == "north_and_south_corners":
            x = (-0.32 if index == 0 else 0.32) * size.x
        factory.box(
            root,
            "DekorYastık",
            Vector3(size.x * 0.28, 0.22, 0.12),
            Vector3(x, 0.60, -size.z * 0.25),
            _mat(str(pillow.get("mat", "pillow_damask"))),
            false,
            1,
            0.12 * index
        )
    for x in [-size.x * 0.36, size.x * 0.36]:
        for z in [-size.z * 0.34, size.z * 0.34]:
            factory.cylinder(
                root,
                "MobilyaAyak",
                0.035,
                0.16,
                Vector3(x, 0.08, z),
                _mat("walnut_dark"),
                false,
                -1.0,
                10
            )
    return root


func _build_chair(parent: Node3D, spec: Dictionary) -> void:
    var root := _build_seating(parent, spec)
    factory.cylinder(
        root, "DönerTaban", 0.28, 0.06, Vector3(0, 0.04, 0), _mat("iron_blackened"), true, -1.0, 20
    )
    factory.cylinder(
        root, "DönerMil", 0.045, 0.25, Vector3(0, 0.18, 0), _mat("iron_blackened"), false, -1.0, 12
    )


func _build_ottoman(parent: Node3D, spec: Dictionary) -> void:
    var root := _root(parent, spec)
    var size := _vec(spec.get("size", [0.95, 0.43, 0.95]))
    var mat := _mat(str(spec.get("mat", "leather_cognac")))
    factory.box(root, "OtomânGövde", size, Vector3(0, size.y * 0.5, 0), mat, true)
    for x in [-0.22, 0.0, 0.22]:
        for z in [-0.22, 0.22]:
            factory.sphere(
                root, "OtomânDüğme", 0.018, Vector3(x, size.y + 0.01, z), _mat("brass_antique")
            )


func _build_globe(parent: Node3D, spec: Dictionary) -> void:
    var root := _root(parent, spec)
    var stand := float(spec.get("stand_h", 0.86))
    var radius := float(spec.get("globe_r", 0.22))
    factory.cylinder(
        root,
        "KüreTabani",
        radius * 1.25,
        0.07,
        Vector3(0, 0.035, 0),
        _mat("walnut_dark"),
        true,
        -1.0,
        24
    )
    factory.cylinder(
        root,
        "KüreDirek",
        0.035,
        stand,
        Vector3(0, stand * 0.5, 0),
        _mat("brass_antique"),
        true,
        -1.0,
        12
    )
    var globe_mat := _globe_material(str(spec.get("mat_sphere", "#B6AC98")))
    factory.sphere(root, "KlasikKüre", radius, Vector3(0, stand + radius, 0), globe_mat)
    factory.torus(
        root,
        "EkvatorHalkası",
        radius * 1.05,
        radius * 1.18,
        Vector3(0, stand + radius, 0),
        _mat(str(spec.get("mat_ring", "brass_antique"))),
        Vector3(PI * 0.5, 0, 0)
    )
    factory.torus(
        root,
        "MeridyenHalkası",
        radius * 1.05,
        radius * 1.18,
        Vector3(0, stand + radius, 0),
        _mat(str(spec.get("mat_ring", "brass_antique"))),
        Vector3(0, 0, PI * 0.5)
    )
    factory.area(
        root,
        "KüreIndeksEtkilesim",
        "Sultan İndeksi / Klasik Küre",
        "index",
        "",
        Vector3(0, stand + radius, 0),
        Vector3(radius * 3.0, radius * 3.0, radius * 3.0)
    )


func _globe_material(base_hex: String) -> StandardMaterial3D:
    var key := "globe_%s" % base_hex
    if mats.has(key):
        return mats[key]
    var image := Image.create(128, 64, false, Image.FORMAT_RGBA8)
    var ocean := factory.color_from_hex(base_hex).darkened(0.35)
    var land := Color(0.28, 0.38, 0.20)
    for y in range(64):
        for x in range(128):
            var wave := (
                sin(float(x) * 0.17 + sin(float(y) * 0.21) * 3.0)
                + cos(float(y) * 0.31 + float(x) * 0.07)
            )
            image.set_pixel(x, y, land if wave > 0.72 else ocean)
    var mat := StandardMaterial3D.new()
    mat.albedo_texture = ImageTexture.create_from_image(image)
    mat.roughness = 0.72
    mats[key] = mat
    return mat


func _add_top_props(root: Node3D, props: Variant, default_y: float, width: float) -> void:
    if not props is Array:
        return
    for entry in props:
        var item_name := ""
        var pos := Vector3(0, default_y, 0)
        var spec: Dictionary = {}
        if entry is String:
            item_name = entry
            if item_name.ends_with("_left"):
                pos.x = -width * 0.28
            elif item_name.ends_with("_right"):
                pos.x = width * 0.28
        else:
            spec = entry
            item_name = str(spec.get("item", ""))
            if spec.has("offset"):
                pos = _vec(spec.get("offset"))
            elif spec.has("pos"):
                # JSON'da bazı küçük eser konumları odanın mutlak koordinatıdır.
                pos = _vec(spec.get("pos")) - root.position
        build_prop(root, item_name, pos, spec)


func _add_lower_props(root: Node3D, props: Variant, y: float, _width: float) -> void:
    if not props is Array:
        return
    for entry in props:
        var item_name := str(entry)
        build_prop(root, item_name, Vector3(0, y, 0), {})


func build_prop(parent: Node3D, item_name: String, pos: Vector3, spec: Dictionary = {}) -> void:
    var root := Node3D.new()
    root.name = item_name
    root.position = pos
    root.rotation.y = deg_to_rad(float(spec.get("rot_y", 0.0)))
    parent.add_child(root)
    match item_name:
        "brass_table_lamp", "tall_brass_urn_lamp":
            _build_lamp(root, spec, item_name == "tall_brass_urn_lamp")
        "small_book_stack", "small_book_stack_left", "small_leather_book":
            _build_books(root, 3 if item_name != "small_leather_book" else 1, 0.28, 0.20)
        "stack_2_books_and_brass_box":
            _build_books(root, 2, 0.25, 0.18)
            factory.box(
                root,
                "PirinçKutu",
                Vector3(0.16, 0.10, 0.12),
                Vector3(0.16, 0.12, 0),
                _mat("brass_antique"),
                false
            )
        "stack_3_dark_books_and_dish":
            _build_books(root, 3, 0.25, 0.18)
            factory.cylinder(
                root,
                "SeramikTabak",
                0.13,
                0.025,
                Vector3(0.18, 0.03, 0),
                _mat("paper"),
                false,
                -1.0,
                20
            )
        "large_open_book", "two_open_folios":
            _build_open_book(root, 2 if item_name == "two_open_folios" else 1)
        "leather_blotter_and_ledger":
            factory.box(
                root,
                "DeriBlotter",
                Vector3(0.48, 0.025, 0.34),
                Vector3(0, 0.015, 0),
                _mat("leather_espresso"),
                false
            )
            var ledger := _build_open_book(root, 1)
            ledger.position.y = 0.04
        "inkwell_brass_set":
            factory.cylinder(
                root,
                "MürekkepTabani",
                0.09,
                0.035,
                Vector3(0, 0.018, 0),
                _mat("brass_antique"),
                false,
                -1.0,
                20
            )
            factory.cylinder(
                root,
                "MürekkepDanieli",
                0.055,
                0.10,
                Vector3(0, 0.08, 0),
                _mat("ink"),
                false,
                0.04,
                16
            )
            var pen := factory.cylinder(
                root, "Kalam", 0.012, 0.34, Vector3(0.08, 0.20, 0), _mat("paper"), false, 0.002, 8
            )
            pen.rotation.z = -0.35
        "floral_ceramic_bowl":
            _build_bowl(root, float(spec.get("r", 0.22)))
        "brass_tray_right":
            _build_tray(root)
        "stacked_magazines_center":
            _build_books(root, 4, 0.32, 0.24)
        "small_dark_frame":
            _build_frame(root, Vector2(0.30, 0.38), _mat("walnut_dark"))
        "classical_statuette":
            _build_statuette(root, _mat(str(spec.get("mat", "bronze"))))
        _:
            _build_ornament(root, item_name)


func _build_lamp(root: Node3D, spec: Dictionary, tall: bool) -> void:
    var height := float(spec.get("h", 0.78 if tall else 0.66))
    factory.cylinder(
        root,
        "LambaTabani",
        0.12 if tall else 0.10,
        0.045,
        Vector3(0, 0.022, 0),
        _mat("brass_antique"),
        false,
        -1.0,
        20
    )
    factory.cylinder(
        root,
        "LambaGövde",
        0.055 if tall else 0.04,
        height * 0.62,
        Vector3(0, height * 0.34, 0),
        _mat("brass_antique"),
        false,
        0.035,
        16
    )
    if tall:
        factory.sphere(
            root, "VazoinGövde", 0.13, Vector3(0, height * 0.48, 0), _mat("brass_antique")
        )
    factory.cylinder(
        root,
        "LambaŞapkası",
        0.20,
        0.24,
        Vector3(0, height * 0.82, 0),
        _mat("shade_cream"),
        false,
        0.11,
        24
    )
    factory.omni_light(
        root,
        "LambaIşığı",
        Vector3(0, height * 0.72, 0),
        "#FFC97A",
        float(spec.get("energy", 1.8)),
        float(spec.get("range", 5.0)),
        2500.0,
        false
    )


func _build_books(root: Node3D, count: int, width: float, depth: float) -> void:
    for index in range(count):
        var mat: Material = (
            book_materials[index % book_materials.size()]
            if not book_materials.is_empty()
            else _mat("walnut_dark")
        )
        var y := 0.025 + index * 0.052
        factory.box(
            root,
            "KitapKapağı",
            Vector3(width, 0.045, depth),
            Vector3(0, y, 0),
            mat,
            false,
            1,
            (index % 3 - 1) * 0.035
        )
        factory.box(
            root,
            "KitapYaprakları",
            Vector3(width * 0.90, 0.026, depth * 0.92),
            Vector3(0.008, y, 0.006),
            _mat("paper"),
            false
        )


func _build_open_book(root: Node3D, copies: int) -> Node3D:
    var book_root := Node3D.new()
    book_root.name = "AçıkKitapGrubu"
    root.add_child(book_root)
    for copy in range(copies):
        var copy_root := Node3D.new()
        copy_root.name = "Kitap_%d" % copy
        copy_root.position = Vector3(copy * 0.42, copy * 0.025, 0)
        book_root.add_child(copy_root)
        factory.box(
            copy_root,
            "AçıkKitapKapağı",
            Vector3(0.48, 0.025, 0.34),
            Vector3.ZERO,
            _mat("leather_espresso"),
            false
        )
        for side in [-1.0, 1.0]:
            var page := factory.box(
                copy_root,
                "AçıkKitapYaprağı",
                Vector3(0.22, 0.018, 0.31),
                Vector3(side * 0.115, 0.025, 0),
                _mat("paper"),
                false
            )
            page.rotation.z = -side * 0.10
            for line in range(3):
                factory.box(
                    copy_root,
                    "YazıÇizgisi",
                    Vector3(0.14, 0.003, 0.008),
                    Vector3(side * 0.115, 0.037, -0.07 + line * 0.055),
                    _mat("ink"),
                    false
                )
    return book_root


func _build_bowl(root: Node3D, radius: float) -> void:
    factory.cylinder(
        root,
        "KaseTabani",
        radius * 0.55,
        0.055,
        Vector3(0, 0.028, 0),
        _mat("paper"),
        false,
        -1.0,
        24
    )
    factory.cylinder(
        root,
        "KaseGövde",
        radius,
        0.16,
        Vector3(0, 0.12, 0),
        _mat("paper"),
        false,
        radius * 0.72,
        24
    )
    factory.torus(
        root, "KaseKenarı", radius * 0.78, radius, Vector3(0, 0.20, 0), _mat("brass_antique")
    )
    for index in range(6):
        var angle := TAU * float(index) / 6.0
        factory.sphere(
            root,
            "ÇiniÇiçek",
            0.025,
            Vector3(cos(angle) * radius * 0.65, 0.21, sin(angle) * radius * 0.65),
            _mat("book_00")
        )


func _build_tray(root: Node3D) -> void:
    factory.cylinder(
        root,
        "PirinçTepsi",
        0.24,
        0.025,
        Vector3(0, 0.015, 0),
        _mat("brass_antique"),
        false,
        -1.0,
        28
    )
    factory.torus(root, "TepsiKenarı", 0.21, 0.24, Vector3(0, 0.035, 0), _mat("brass_antique"))
    factory.cylinder(
        root, "Fincan", 0.045, 0.07, Vector3(0.08, 0.065, 0), _mat("paper"), false, 0.035, 16
    )


func _build_frame(root: Node3D, size: Vector2, frame_mat: Material) -> void:
    factory.box(
        root,
        "Çerçeve",
        Vector3(size.x, size.y, 0.035),
        Vector3(0, size.y * 0.5, 0),
        frame_mat,
        false
    )
    factory.quad(
        root,
        "ÇerçeveSanatı",
        size * 0.82,
        Vector3(0, size.y * 0.5, 0.022),
        make_art_material("frame_art")
    )


func _build_statuette(root: Node3D, material_override: Material = null) -> void:
    var statue_mat := material_override if material_override != null else _mat("bronze")
    factory.cylinder(
        root, "HeykelKaidesi", 0.11, 0.06, Vector3(0, 0.03, 0), statue_mat, false, -1.0, 20
    )
    factory.cylinder(
        root, "HeykelGövde", 0.065, 0.28, Vector3(0, 0.20, 0), statue_mat, false, 0.045, 16
    )
    factory.sphere(root, "HeykelBaş", 0.055, Vector3(0, 0.39, 0), statue_mat)
    for side in [-1.0, 1.0]:
        var arm := factory.cylinder(
            root,
            "HeykelKol",
            0.018,
            0.22,
            Vector3(side * 0.075, 0.23, 0),
            statue_mat,
            false,
            -1.0,
            10
        )
        arm.rotation.z = side * 0.45


func _build_ornament(root: Node3D, item_name: String) -> void:
    factory.cylinder(
        root, "SüsKaidesi", 0.09, 0.04, Vector3(0, 0.02, 0), _mat("brass_antique"), false, -1.0, 16
    )
    factory.cylinder(
        root, "SüsGövde", 0.055, 0.20, Vector3(0, 0.14, 0), _mat("walnut_dark"), false, 0.025, 16
    )
    factory.sphere(root, "SüsÜst", 0.065, Vector3(0, 0.28, 0), _mat("brass_antique"))
    root.set_meta("eser_turu", item_name)


func make_art_material(key: String) -> StandardMaterial3D:
    if mats.has(key):
        return mats[key]
    var image := Image.create(96, 64, false, Image.FORMAT_RGBA8)
    for y in range(64):
        for x in range(96):
            var sky := Color(0.55, 0.68, 0.72).lerp(Color(0.90, 0.72, 0.45), float(y) / 63.0)
            var ground := Color(0.20, 0.30, 0.16) if y > 38 else sky
            if sin(float(x) * 0.19 + float(y) * 0.11) > 0.65 and y > 24:
                ground = Color(0.12, 0.24, 0.12)
            image.set_pixel(x, y, ground)
    var mat := StandardMaterial3D.new()
    mat.albedo_texture = ImageTexture.create_from_image(image)
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mats[key] = mat
    return mat


func build_bookshelf(parent: Node3D, spec: Dictionary, pos: Vector3, rot_y: float) -> void:
    var root := Node3D.new()
    root.name = str(spec.get("id", "Kitaplık"))
    root.position = pos
    root.rotation.y = rot_y
    parent.add_child(root)
    var width := float(spec.get("w", 2.1))
    var height := 2.65
    var depth := 0.38
    var rows := maxi(1, int(spec.get("rows", 6)))
    var fill := clampf(float(spec.get("fill", 0.9)), 0.0, 1.0)
    factory.box(
        root,
        "KitaplıkSırtlık",
        Vector3(width, height, 0.06),
        Vector3(0, height * 0.5, -depth * 0.5),
        _mat("walnut_dark"),
        true
    )
    for side in [-1.0, 1.0]:
        factory.box(
            root,
            "KitaplıkYan",
            Vector3(0.08, height, depth),
            Vector3(side * width * 0.5, height * 0.5, 0),
            _mat("walnut_dark"),
            true
        )
    factory.box(
        root,
        "KitaplıkTaban",
        Vector3(width, 0.10, depth),
        Vector3(0, 0.05, 0),
        _mat("walnut_dark"),
        true
    )
    factory.box(
        root,
        "KitaplıkÜst",
        Vector3(width + 0.10, 0.10, depth + 0.05),
        Vector3(0, height, 0),
        _mat("walnut_tabletop"),
        true
    )
    for row in range(rows):
        var y := 0.16 + float(row) * (height - 0.30) / float(rows)
        factory.box(
            root,
            "Raf",
            Vector3(width - 0.12, 0.045, depth),
            Vector3(0, y, 0),
            _mat("walnut_tabletop"),
            false
        )
        var count := maxi(3, int(14.0 * fill))
        for book in range(count):
            var book_width := width * 0.72 / float(count) * rng.randf_range(0.72, 1.05)
            var book_height := rng.randf_range(0.22, 0.38)
            var x := -width * 0.40 + (float(book) + 0.5) * width * 0.80 / float(count)
            var mat: Material = (
                book_materials[(row + book) % book_materials.size()]
                if not book_materials.is_empty()
                else _mat("walnut_dark")
            )
            factory.box(
                root,
                "Kitap",
                Vector3(book_width, book_height, 0.22),
                Vector3(x, y + 0.025 + book_height * 0.5, 0.035),
                mat,
                false,
                1,
                rng.randf_range(-0.025, 0.025)
            )
            factory.box(
                root,
                "KitapYaprağı",
                Vector3(book_width * 0.82, book_height * 0.90, 0.012),
                Vector3(x, y + 0.025 + book_height * 0.5, 0.151),
                _mat("paper"),
                false
            )
    var frieze: Array = spec.get("frieze_art", [0.88, 0.56])
    var frieze_size := Vector2(float(frieze[0]), float(frieze[1]))
    factory.quad(
        root,
        "FrizSanatı",
        frieze_size,
        Vector3(0, height + 0.20, depth * 0.5 + 0.02),
        make_art_material("frieze_%s" % str(spec.get("id", "")))
    )
    factory.box(
        root,
        "FrizÇerçeve",
        Vector3(frieze_size.x + 0.08, frieze_size.y + 0.08, 0.04),
        Vector3(0, height + 0.20, depth * 0.5),
        _mat("gilt_frame"),
        false
    )
    if bool(spec.get("arch_top", false)):
        factory.arch_frame(
            root,
            "KitaplıkKemeri",
            Vector3(0, height - 0.35, 0),
            width,
            0.65,
            0.12,
            _mat("walnut_dark"),
            "xy",
            false
        )


func build_display_niche(parent: Node3D, spec: Dictionary, pos: Vector3, rot_y: float) -> void:
    var root := Node3D.new()
    root.name = str(spec.get("id", "L2"))
    root.position = pos
    root.rotation.y = rot_y
    parent.add_child(root)
    var width := float(spec.get("w", 2.1))
    factory.box(
        root,
        "NişSırtlık",
        Vector3(width, 2.75, 0.08),
        Vector3(0, 1.375, -0.20),
        _mat("walnut_dark"),
        true
    )
    for side in [-1.0, 1.0]:
        factory.box(
            root,
            "NişYan",
            Vector3(0.12, 2.75, 0.46),
            Vector3(side * width * 0.5, 1.375, 0),
            _mat("walnut_dark"),
            true
        )
    factory.box(
        root,
        "NişTaban",
        Vector3(width, 0.12, 0.46),
        Vector3(0, 0.06, 0),
        _mat("walnut_tabletop"),
        true
    )
    factory.box(
        root,
        "NişÜst",
        Vector3(width + 0.12, 0.12, 0.50),
        Vector3(0, 2.75, 0),
        _mat("walnut_tabletop"),
        true
    )
    var items: Array = spec.get("items", [])
    for index in range(items.size()):
        var item := str(items[index])
        if item == "large_gilt_framed_relief_y090":
            factory.box(
                root,
                "AltınReliefÇerçevesi",
                Vector3(0.88, 1.10, 0.08),
                Vector3(0, 1.35, 0.02),
                _mat("gilt_frame"),
                false
            )
            factory.quad(
                root,
                "ReliefSanatı",
                Vector2(0.72, 0.92),
                Vector3(0, 1.35, 0.07),
                make_art_material("niche_relief")
            )
        elif item == "standing_bronze_statue_right":
            var niche_statue := Node3D.new()
            niche_statue.position = Vector3(0.48, 0.12, 0.18)
            niche_statue.scale = Vector3.ONE * 1.35
            root.add_child(niche_statue)
            _build_statuette(niche_statue)
        elif item == "upper_carved_sculpture_y225":
            factory.torus(
                root,
                "OymalıÜstSüs",
                0.16,
                0.24,
                Vector3(0, 2.25, 0.16),
                _mat("bronze"),
                Vector3(PI * 0.5, 0, 0)
            )
            factory.sphere(root, "OymalıÜstMerkez", 0.10, Vector3(0, 2.25, 0.16), _mat("bronze"))
    factory.arch_frame(
        root,
        "NişKemeri",
        Vector3(0, 2.10, 0.02),
        width,
        0.65,
        0.14,
        _mat("gilt_frame"),
        "xy",
        false
    )
    factory.area(
        root,
        "StudyNicheLoci",
        "Çalışma Odası Loci",
        "loci",
        "study_niche_L2",
        Vector3(0, 1.25, 0.48),
        Vector3(width * 0.82, 2.10, 0.35)
    )
    var lamp := LociLamp.new()
    lamp.name = "StudyNicheDurum"
    lamp.anchor_id = "study_niche_L2"
    lamp.position = Vector3(width * 0.36, 2.48, 0.30)
    root.add_child(lamp)
