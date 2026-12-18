class_name DetailedProps
extends RefCounted

## Harici GLB bulunamadığında kullanılan çok parçalı prosedürel modeller.


static func lamp(
    factory: ProceduralFactory,
    root: Node3D,
    height: float,
    tall: bool,
    brass: Material,
    shade: Material,
    glow: Material
) -> void:
    var base_radius := 0.14 if tall else 0.11
    factory.cylinder(
        root, "LambaTabanAlt", base_radius, 0.035, Vector3(0, 0.018, 0), brass, false, -1.0, 32
    )
    factory.cylinder(
        root,
        "LambaTabanÜst",
        base_radius * 0.82,
        0.040,
        Vector3(0, 0.055, 0),
        brass,
        false,
        base_radius * 0.65,
        32
    )
    factory.cylinder(
        root,
        "LambaGövde",
        0.040,
        height * 0.48,
        Vector3(0, height * 0.32, 0),
        brass,
        false,
        0.025,
        24
    )
    for index in range(3):
        var ring_y := 0.12 + height * 0.12 * float(index)
        factory.torus(
            root,
            "LambaBileziği",
            0.042,
            0.065,
            Vector3(0, ring_y, 0),
            brass,
            Vector3(PI * 0.5, 0, 0)
        )
    if tall:
        var urn := factory.sphere(root, "VazoinGövdesi", 0.105, Vector3(0, height * 0.43, 0), brass)
        urn.scale = Vector3(0.88, 1.35, 0.88)
        factory.cylinder(
            root, "VazoBoynu", 0.055, 0.12, Vector3(0, height * 0.57, 0), brass, false, 0.035, 24
        )
    factory.cylinder(
        root, "LambaBaşlıkDışı", 0.22, 0.25, Vector3(0, height * 0.80, 0), shade, false, 0.12, 32
    )
    factory.cylinder(
        root, "LambaBaşlıkİçi", 0.18, 0.22, Vector3(0, height * 0.80, 0), shade, false, 0.10, 32
    )
    factory.torus(
        root, "LambaBaşlıkAltKenarı", 0.19, 0.22, Vector3(0, height * 0.80 - 0.125, 0), brass
    )
    factory.torus(
        root, "LambaBaşlıkÜstKenarı", 0.10, 0.12, Vector3(0, height * 0.80 + 0.125, 0), brass
    )
    factory.sphere(root, "AmpulÇekirdeği", 0.045, Vector3(0, height * 0.70, 0), glow)
    var handle := factory.torus(
        root,
        "LambaTutamağı",
        0.075,
        0.105,
        Vector3(base_radius + 0.07, height * 0.40, 0),
        brass,
        Vector3(0, PI * 0.5, 0)
    )
    handle.scale = Vector3(0.65, 1.0, 1.0)


static func book_stack(
    factory: ProceduralFactory,
    root: Node3D,
    count: int,
    width: float,
    depth: float,
    covers: Array,
    paper: Material,
    gold: Material,
    fallback: Material
) -> void:
    for index in range(count):
        var cover: Material = fallback
        if not covers.is_empty():
            cover = covers[index % covers.size()]
        var y := 0.035 + float(index) * 0.065
        var angle := (float(index % 3) - 1.0) * 0.035
        factory.box(
            root,
            "KitapAltKapağı",
            Vector3(width, 0.018, depth),
            Vector3(0, y, 0),
            cover,
            false,
            1,
            angle
        )
        factory.box(
            root,
            "KitapSayfaBloğu",
            Vector3(width * 0.90, 0.035, depth * 0.92),
            Vector3(0.008, y + 0.027, 0.006),
            paper,
            false,
            1,
            angle
        )
        factory.box(
            root,
            "KitapÜstKapağı",
            Vector3(width, 0.018, depth),
            Vector3(0, y + 0.054, 0),
            cover,
            false,
            1,
            angle
        )
        factory.box(
            root,
            "KitapSırtı",
            Vector3(0.028, 0.065, depth),
            Vector3(-width * 0.50, y + 0.027, 0),
            cover,
            false,
            1,
            angle
        )
        for strip in range(2):
            factory.box(
                root,
                "KitapAltınŞerit",
                Vector3(width * 0.72, 0.006, 0.012),
                Vector3(0, y + 0.066, -depth * 0.28 + float(strip) * depth * 0.52),
                gold,
                false,
                1,
                angle
            )


static func open_book(
    factory: ProceduralFactory,
    root: Node3D,
    copies: int,
    cover: Material,
    paper: Material,
    ink: Material,
    gold: Material
) -> Node3D:
    var book_root := Node3D.new()
    book_root.name = "AçıkKitapGrubu"
    root.add_child(book_root)
    for copy in range(copies):
        var copy_root := Node3D.new()
        copy_root.name = "Kitap_%d" % copy
        copy_root.position = Vector3(float(copy) * 0.46, float(copy) * 0.025, 0)
        book_root.add_child(copy_root)
        factory.box(
            copy_root, "AçıkKitapAltKapağı", Vector3(0.50, 0.022, 0.36), Vector3(0, 0.011, 0), cover
        )
        factory.box(
            copy_root,
            "AçıkKitapSayfaBloğu",
            Vector3(0.43, 0.026, 0.31),
            Vector3(0, 0.035, 0),
            paper
        )
        factory.box(copy_root, "AçıkKitapSırtı", Vector3(0.035, 0.045, 0.36), Vector3.ZERO, cover)
        for side in [-1.0, 1.0]:
            _curved_page(copy_root, float(side), paper)
            for line in range(3):
                factory.box(
                    copy_root,
                    "YazıÇizgisi",
                    Vector3(0.13, 0.003, 0.008),
                    Vector3(float(side) * 0.13, 0.075, -0.07 + float(line) * 0.055),
                    ink
                )
        factory.box(
            copy_root, "KitapAyracı", Vector3(0.018, 0.006, 0.24), Vector3(0, 0.082, 0.02), gold
        )
    return book_root


static func _curved_page(parent: Node3D, side: float, mat: Material) -> void:
    var page_material := mat.duplicate() as StandardMaterial3D
    if page_material != null:
        page_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_material(page_material)
    for segment in range(10):
        var t0 := float(segment) / 10.0
        var t1 := float(segment + 1) / 10.0
        var x0: float = side * (0.018 + t0 * 0.22)
        var x1: float = side * (0.018 + t1 * 0.22)
        var y0: float = 0.052 + sin(t0 * PI) * 0.035
        var y1: float = 0.052 + sin(t1 * PI) * 0.035
        var p00 := Vector3(x0, y0, -0.15)
        var p01 := Vector3(x0, y0, 0.15)
        var p10 := Vector3(x1, y1, -0.15)
        var p11 := Vector3(x1, y1, 0.15)
        _page_vertex(surface, p00, Vector2(t0, 0.0))
        _page_vertex(surface, p10, Vector2(t1, 0.0))
        _page_vertex(surface, p11, Vector2(t1, 1.0))
        _page_vertex(surface, p00, Vector2(t0, 0.0))
        _page_vertex(surface, p11, Vector2(t1, 1.0))
        _page_vertex(surface, p01, Vector2(t0, 1.0))
    surface.generate_normals()
    var instance := MeshInstance3D.new()
    instance.name = "KavisliSayfaYüzeyi"
    instance.mesh = surface.commit()
    parent.add_child(instance)


static func _page_vertex(surface: SurfaceTool, point: Vector3, uv: Vector2) -> void:
    surface.set_uv(uv)
    surface.add_vertex(point)


static func sword_shield_helmet(
    factory: ProceduralFactory, root: Node3D, iron: Material, gold: Material, walnut: Material
) -> void:
    var shield := factory.cylinder(
        root, "KalkanGövdesi", 0.40, 0.075, Vector3(-0.18, 0.93, 0.02), iron, false, -1.0, 32
    )
    shield.rotation.x = PI * 0.5
    factory.sphere(root, "KalkanGöbeği", 0.13, Vector3(-0.18, 0.93, 0.09), gold)
    factory.torus(
        root,
        "KalkanDışKenarı",
        0.34,
        0.40,
        Vector3(-0.18, 0.93, 0.07),
        gold,
        Vector3(PI * 0.5, 0, 0)
    )
    factory.torus(
        root,
        "KalkanİçKenarı",
        0.20,
        0.24,
        Vector3(-0.18, 0.93, 0.08),
        iron,
        Vector3(PI * 0.5, 0, 0)
    )
    for index in range(8):
        var angle := TAU * float(index) / 8.0
        factory.sphere(
            root,
            "KalkanPerçini",
            0.022,
            Vector3(-0.18 + cos(angle) * 0.29, 0.93 + sin(angle) * 0.29, 0.10),
            gold
        )
    for index in range(7):
        var t := float(index) / 6.0
        var blade := factory.box(
            root,
            "YatağanBıçağı",
            Vector3(0.075 - 0.045 * t, 0.19, 0.025),
            Vector3(0.36 + 0.10 * t, 0.48 + float(index) * 0.17, 0.02),
            iron,
            false,
            1,
            -0.15 - 0.10 * t
        )
        blade.rotation.z = -0.15 - 0.10 * t
    var blade_tip := factory.cylinder(
        root, "YatağanUcu", 0.025, 0.18, Vector3(0.47, 1.63, 0.02), iron, false, 0.001, 12
    )
    blade_tip.rotation.z = -0.35
    factory.box(
        root,
        "KılıçKoruyucusu",
        Vector3(0.30, 0.055, 0.07),
        Vector3(0.34, 1.37, 0.02),
        gold,
        false,
        1,
        -0.15
    )
    var hilt := factory.cylinder(
        root, "KılıçSapı", 0.035, 0.28, Vector3(0.30, 1.52, 0.02), walnut, false, -1.0, 16
    )
    hilt.rotation.z = -0.15
    factory.sphere(root, "KılıçTopuzu", 0.055, Vector3(0.28, 1.67, 0.02), gold)
    var helmet := factory.sphere(root, "TulgaGövdesi", 0.25, Vector3(-0.18, 1.48, 0.02), iron)
    helmet.scale = Vector3(1.0, 0.82, 1.0)
    factory.cylinder(
        root, "TulgaSiperliği", 0.27, 0.055, Vector3(-0.18, 1.37, 0.02), iron, false, 0.24, 24
    )
    factory.box(
        root, "TulgaBurunluğu", Vector3(0.045, 0.25, 0.035), Vector3(-0.18, 1.43, 0.25), iron
    )
    factory.box(
        root, "TulgaSolYanlık", Vector3(0.055, 0.22, 0.16), Vector3(-0.40, 1.35, 0.02), iron
    )
    factory.box(root, "TulgaSağYanlık", Vector3(0.055, 0.22, 0.16), Vector3(0.04, 1.35, 0.02), iron)
    factory.cylinder(
        root, "TulgaTepesi", 0.035, 0.22, Vector3(-0.18, 1.78, 0.02), gold, false, 0.01, 12
    )


static func kulliye(
    factory: ProceduralFactory,
    root: Node3D,
    ceramic: Material,
    green: Material,
    gold: Material,
    walnut: Material
) -> void:
    factory.box(
        root, "KülliyeMermerKaidesi", Vector3(1.35, 0.16, 1.00), Vector3(0, 0.29, 0), ceramic, true
    )
    factory.box(
        root, "KülliyeAnaYapı", Vector3(0.88, 0.55, 0.62), Vector3(0, 0.65, 0), ceramic, true
    )
    factory.cylinder(
        root, "KubbeKasnağı", 0.34, 0.16, Vector3(0, 0.99, 0), ceramic, false, -1.0, 32
    )
    var dome := factory.sphere(root, "AnaKubbe", 0.43, Vector3(0, 1.16, 0), green)
    dome.scale = Vector3(1.0, 0.62, 1.0)
    factory.torus(root, "KubbeTabanBileziği", 0.34, 0.40, Vector3(0, 1.04, 0), gold)
    factory.cylinder(
        root, "KubbeAlemDireği", 0.025, 0.24, Vector3(0, 1.48, 0), gold, false, 0.008, 12
    )
    factory.sphere(root, "KubbeAlemi", 0.055, Vector3(0, 1.62, 0), gold)
    for x in [-0.56, 0.56]:
        for z in [-0.36, 0.36]:
            factory.cylinder(
                root, "MinareGövdesi", 0.055, 1.20, Vector3(x, 0.88, z), ceramic, false, 0.035, 20
            )
            factory.cylinder(
                root, "ŞerefeTabanı", 0.10, 0.045, Vector3(x, 1.20, z), gold, false, -1.0, 20
            )
            factory.torus(root, "ŞerefeKorkuluğu", 0.075, 0.11, Vector3(x, 1.25, z), gold)
            factory.cylinder(
                root, "MinareÜstKüpesi", 0.065, 0.20, Vector3(x, 1.48, z), green, false, 0.015, 20
            )
            factory.sphere(root, "MinareAlemi", 0.035, Vector3(x, 1.62, z), gold)
    for index in range(3):
        factory.arch_frame(
            root,
            "RevakKemerleri",
            Vector3((float(index) - 1.0) * 0.26, 0.50, 0.34),
            0.20,
            0.36,
            0.05,
            gold,
            "xy",
            false
        )
    factory.box(
        root, "KülliyeAhşapKapı", Vector3(0.18, 0.32, 0.035), Vector3(0, 0.48, 0.33), walnut
    )


static func cannon(
    factory: ProceduralFactory, root: Node3D, iron: Material, walnut: Material, gold: Material
) -> void:
    factory.box(root, "TopArabası", Vector3(1.10, 0.22, 0.55), Vector3(0, 0.46, 0), walnut, true)
    factory.box(root, "TopArabasıÜstü", Vector3(0.92, 0.10, 0.42), Vector3(0, 0.60, 0), walnut)
    for index in range(4):
        var radius := 0.19 - float(index) * 0.025
        var barrel := factory.cylinder(
            root,
            "NamluSegmenti",
            radius,
            0.34,
            Vector3(-0.48 + float(index) * 0.32, 0.82, 0),
            iron,
            false,
            radius * 0.90,
            24
        )
        barrel.rotation.z = PI * 0.5
        factory.torus(
            root,
            "NamluTakviyeHalkası",
            radius * 0.88,
            radius * 1.08,
            Vector3(-0.31 + float(index) * 0.32, 0.82, 0),
            gold,
            Vector3(0, 0, PI * 0.5)
        )
    factory.torus(
        root, "TopAğzı", 0.13, 0.20, Vector3(0.72, 0.82, 0), iron, Vector3(0, 0, PI * 0.5)
    )
    factory.sphere(root, "KuyrukTopuzu", 0.13, Vector3(-0.72, 0.82, 0), iron)
    for x in [-0.40, 0.40]:
        for z in [-0.34, 0.34]:
            var wheel := factory.cylinder(
                root, "TopTekerleği", 0.25, 0.09, Vector3(x, 0.40, z), walnut, false, -1.0, 24
            )
            wheel.rotation.x = PI * 0.5
            factory.torus(
                root,
                "TekerlekDemiri",
                0.20,
                0.25,
                Vector3(x, 0.40, z + 0.05),
                iron,
                Vector3(PI * 0.5, 0, 0)
            )
    for index in range(6):
        var row := index / 3
        var column := index % 3
        factory.sphere(
            root,
            "GüllePiramidi",
            0.075,
            Vector3(
                -0.30 + float(column) * 0.15 + float(row) * 0.075, 0.29 + float(row) * 0.13, 0.34
            ),
            iron
        )
