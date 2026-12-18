class_name PropLibrary
extends RefCounted

## sultans.json içindeki bütün eser anahtarlarını prosedürel modellerle üretir.

var factory: ProceduralFactory
var art: ProceduralArt
var _materials: Dictionary = {}
var _model_cache: Dictionary = {}


func setup(factory_ref: ProceduralFactory, art_parent: Node) -> void:
    factory = factory_ref
    art = ProceduralArt.new()
    art.name = "ProsedürelEserSanatları"
    art_parent.add_child(art)
    _materials.clear()
    _materials["walnut"] = factory.plain_material("eser_ceviz", "#3A2116", 0.46, 0.0)
    _materials["gold"] = factory.plain_material("eser_pirinç", "#B58D43", 0.28, 0.88)
    _materials["iron"] = factory.plain_material("eser_demir", "#242526", 0.42, 0.82)
    _materials["paper"] = factory.plain_material("eser_kagit", "#E8DCC2", 0.90, 0.0)
    _materials["ink"] = factory.plain_material("eser_murekkep", "#171515", 0.50, 0.0)
    _materials["red"] = factory.plain_material("eser_kirmizi", "#6E2421", 0.65, 0.0)
    _materials["blue"] = factory.plain_material("eser_lacivert", "#203B55", 0.58, 0.0)
    _materials["green"] = factory.plain_material("eser_yesil", "#294B38", 0.66, 0.0)
    _materials["ceramic"] = factory.plain_material("eser_cini", "#E8E4D8", 0.26, 0.0)


func _mat(key: String) -> Material:
    if _materials.has(key):
        return _materials[key]
    return factory.plain_material("eser_varsayilan", "#6B4428", 0.55, 0.0)


func build_prop(
    parent: Node3D,
    key: String,
    pos: Vector3,
    rot_y: float = 0.0,
    sultan: Dictionary = {},
    scale_value: float = 1.0
) -> Node3D:
    var root := Node3D.new()
    root.name = key
    root.position = pos
    root.rotation.y = rot_y
    root.scale = Vector3.ONE * scale_value
    root.set_meta("eser_anahtari", key)
    parent.add_child(root)
    _plinth(root, 0.72, 0.52)
    match key:
        "kilic_kalkan_migfer":
            _build_sword_shield_helmet(root, sultan)
        "hilafet_sancagi":
            _build_flag(root, sultan)
        "fetih_haritasi":
            _build_map(root)
        "ferman_rahlesi":
            _build_ferman(root, sultan)
        "sahi_topu":
            _build_cannon(root)
        "kulliye_kubbe_maketi":
            _build_kulliye(root)
        "divit_takimi":
            _build_divit(root)
        "hat_levhasi":
            _build_hat(root, sultan)
        "iznik_cini_panosu":
            _build_cini(root)
        "kadirga_maketi":
            _build_kadirga(root)
        "nisan_kutusu":
            _build_nisan(root)
        "dunya_kuresi":
            _build_globe(root)
        "usturlap":
            _build_usturlap(root)
        "matbaa_baski":
            _build_matbaa(root)
        _:
            push_error("Bilinmeyen eser anahtarı: %s" % key)
    return root


func build_portrait(parent: Node3D, sultan: Dictionary, pos: Vector3, rot_y: float) -> Node3D:
    var root := Node3D.new()
    root.name = "Portre_%s" % str(sultan.get("code", ""))
    root.position = pos
    root.rotation.y = rot_y
    root.set_meta("sultan_id", int(sultan.get("id", 0)))
    parent.add_child(root)
    var frame_mat := _mat("gold")
    factory.box(root, "PortreÇerçevesi", Vector3(1.34, 1.78, 0.10), Vector3.ZERO, frame_mat, false)
    factory.box(
        root,
        "PortreİçÇerçevesi",
        Vector3(1.18, 1.62, 0.06),
        Vector3(0, 0, 0.065),
        _mat("walnut"),
        false
    )
    var material := art.portrait_material(sultan)
    factory.quad(root, "ProsedürelPortre", Vector2(1.08, 1.50), Vector3(0, 0, 0.105), material)
    factory.label3d(
        root,
        "PortreUnvanı",
        str(sultan.get("name", "")),
        Vector3(0, -1.02, 0.12),
        28,
        Color(0.95, 0.82, 0.48)
    )
    return root


func _plinth(root: Node3D, width: float, depth: float) -> void:
    factory.box(
        root, "EserKaidesi", Vector3(width, 0.18, depth), Vector3(0, 0.09, 0), _mat("walnut"), true
    )
    factory.box(
        root,
        "KaideÜstü",
        Vector3(width + 0.06, 0.045, depth + 0.06),
        Vector3(0, 0.20, 0),
        _mat("gold"),
        true
    )


func _build_sword_shield_helmet(root: Node3D, _sultan: Dictionary) -> void:
    var shield := factory.cylinder(
        root, "Kalkan", 0.40, 0.075, Vector3(-0.18, 0.93, 0.02), _mat("iron"), false, -1.0, 28
    )
    shield.rotation.x = PI * 0.5
    factory.torus(
        root,
        "KalkandaPirinçKenar",
        0.34,
        0.40,
        Vector3(-0.18, 0.93, 0.07),
        _mat("gold"),
        Vector3(PI * 0.5, 0, 0)
    )
    factory.box(
        root,
        "KılıçKını",
        Vector3(0.075, 1.12, 0.035),
        Vector3(0.43, 0.90, 0.02),
        _mat("iron"),
        false,
        1,
        -0.18
    )
    factory.box(
        root,
        "KılıçSapı",
        Vector3(0.06, 0.28, 0.06),
        Vector3(0.53, 1.55, 0.02),
        _mat("walnut"),
        false,
        1,
        -0.18
    )
    factory.box(
        root,
        "KılıçKoruyucusu",
        Vector3(0.28, 0.055, 0.07),
        Vector3(0.50, 1.40, 0.02),
        _mat("gold"),
        false,
        1,
        -0.18
    )
    var helmet := factory.sphere(root, "Migfer", 0.25, Vector3(-0.18, 1.48, 0.02), _mat("iron"))
    helmet.scale = Vector3(1.0, 0.82, 1.0)
    factory.cylinder(
        root, "MigferTepesi", 0.035, 0.22, Vector3(-0.18, 1.78, 0.02), _mat("gold"), false, 0.01, 10
    )


func _build_flag(root: Node3D, sultan: Dictionary) -> void:
    factory.cylinder(
        root, "SancakDireği", 0.035, 2.35, Vector3(-0.30, 1.35, 0), _mat("walnut"), true, -1.0, 12
    )
    factory.sphere(root, "SancakTepe", 0.075, Vector3(-0.30, 2.55, 0), _mat("gold"))
    var cloth := factory.quad(
        root,
        "TuğralıSancak",
        Vector2(1.00, 0.68),
        Vector3(0.23, 1.93, 0.02),
        art.tughra_material(sultan)
    )
    cloth.set_meta("tuğra_prosedürel", true)
    var flag_rod := factory.cylinder(
        root, "SancakÜstÇubuğu", 0.018, 1.05, Vector3(0.23, 2.29, 0), _mat("gold"), false, -1.0, 8
    )
    flag_rod.rotation.z = PI * 0.5


func _build_map(root: Node3D) -> void:
    for side in [-1.0, 1.0]:
        var leg := factory.cylinder(
            root,
            "HaritaSehpası",
            0.035,
            1.25,
            Vector3(side * 0.40, 0.72, -0.10),
            _mat("walnut"),
            true,
            -1.0,
            10
        )
        leg.rotation.z = side * 0.18
    factory.box(
        root,
        "HaritaÇerçevesi",
        Vector3(1.18, 0.88, 0.07),
        Vector3(0, 1.25, 0),
        _mat("walnut"),
        false
    )
    factory.quad(
        root,
        "FetihHaritası",
        Vector2(1.04, 0.74),
        Vector3(0, 1.25, 0.045),
        art.pattern_material("fetih_haritasi", "#B9A77D", "#6B4428")
    )
    for index in range(3):
        factory.sphere(
            root,
            "HaritaNoktası",
            0.025,
            Vector3(-0.30 + index * 0.28, 1.18 + index * 0.08, 0.07),
            _mat("red")
        )


func _build_ferman(root: Node3D, sultan: Dictionary) -> void:
    factory.box(
        root, "RahleGövdesi", Vector3(0.70, 0.72, 0.42), Vector3(0, 0.58, 0), _mat("walnut"), true
    )
    var top := factory.box(
        root, "RahleÜstü", Vector3(0.86, 0.07, 0.58), Vector3(0, 1.00, 0), _mat("walnut"), false
    )
    top.rotation.x = -0.22
    var paper := factory.quad(
        root, "FermanYaprağı", Vector2(0.62, 0.43), Vector3(0, 1.055, 0.02), _mat("paper")
    )
    paper.rotation.x = -0.22
    for index in range(4):
        var line := factory.box(
            root,
            "FermanYazısı",
            Vector3(0.43 - index * 0.035, 0.008, 0.012),
            Vector3(0, 1.09 + index * 0.035, 0.07 - index * 0.015),
            _mat("ink"),
            false
        )
        line.rotation.x = -0.22
    factory.torus(
        root,
        "FermanMühürü",
        0.055,
        0.09,
        Vector3(0.26, 1.10, 0.12),
        _mat("red"),
        Vector3(PI * 0.5, 0, 0)
    )
    factory.label3d(
        root,
        "FermanUnvanı",
        str(sultan.get("name", "Ferman")),
        Vector3(0, 1.52, 0),
        22,
        Color(0.85, 0.68, 0.35)
    )


func _build_cannon(root: Node3D) -> void:
    factory.box(
        root, "TopArabası", Vector3(1.10, 0.22, 0.55), Vector3(0, 0.46, 0), _mat("walnut"), true
    )
    var barrel := factory.cylinder(
        root, "SahiTopu", 0.18, 1.40, Vector3(0, 0.78, 0), _mat("iron"), false, 0.13, 20
    )
    barrel.rotation.z = PI * 0.5
    var muzzle := factory.torus(
        root, "TopAğzı", 0.12, 0.19, Vector3(0.72, 0.78, 0), _mat("iron"), Vector3(0, 0, PI * 0.5)
    )
    muzzle.set_meta("prosedürel_top", true)
    for x in [-0.40, 0.40]:
        for z in [-0.34, 0.34]:
            var wheel := factory.cylinder(
                root,
                "TopTekerleği",
                0.25,
                0.09,
                Vector3(x, 0.40, z),
                _mat("walnut"),
                false,
                -1.0,
                20
            )
            wheel.rotation.x = PI * 0.5
            factory.torus(
                root,
                "TekerlekDemiri",
                0.20,
                0.25,
                Vector3(x, 0.40, z + 0.05),
                _mat("iron"),
                Vector3(PI * 0.5, 0, 0)
            )
    factory.sphere(root, "TopGülle", 0.11, Vector3(-0.35, 0.31, 0.30), _mat("iron"))


func _build_kulliye(root: Node3D) -> void:
    factory.box(
        root, "KülliyeTabanı", Vector3(1.25, 0.16, 0.90), Vector3(0, 0.29, 0), _mat("ceramic"), true
    )
    factory.box(
        root, "KülliyeYapısı", Vector3(0.88, 0.62, 0.62), Vector3(0, 0.68, 0), _mat("ceramic"), true
    )
    var dome := factory.sphere(root, "KülliyeKubbe", 0.43, Vector3(0, 1.08, 0), _mat("green"))
    dome.scale = Vector3(1.0, 0.58, 1.0)
    factory.cylinder(
        root, "KubbeAlemi", 0.025, 0.20, Vector3(0, 1.38, 0), _mat("gold"), false, 0.005, 8
    )
    for x in [-0.53, 0.53]:
        for z in [-0.34, 0.34]:
            factory.cylinder(
                root, "Minar", 0.055, 1.20, Vector3(x, 0.88, z), _mat("ceramic"), false, 0.035, 12
            )
            factory.sphere(root, "MinarKubbe", 0.075, Vector3(x, 1.52, z), _mat("green"))
    for index in range(3):
        factory.arch_frame(
            root,
            "KülliyeKemerleri",
            Vector3((index - 1) * 0.26, 0.50, 0.33),
            0.20,
            0.36,
            0.05,
            _mat("gold"),
            "xy",
            false
        )


func _build_divit(root: Node3D) -> void:
    factory.cylinder(
        root, "DivitTepsisi", 0.36, 0.045, Vector3(0, 0.25, 0), _mat("gold"), false, -1.0, 28
    )
    factory.cylinder(
        root, "DivitDanieli", 0.10, 0.18, Vector3(-0.13, 0.36, 0), _mat("ink"), false, 0.07, 18
    )
    factory.cylinder(
        root, "DivitKapağı", 0.11, 0.045, Vector3(-0.13, 0.47, 0), _mat("gold"), false, -1.0, 18
    )
    var pen := factory.cylinder(
        root, "DivitKalemi", 0.018, 0.62, Vector3(0.15, 0.48, 0), _mat("paper"), false, 0.003, 8
    )
    pen.rotation.z = -0.48
    factory.box(
        root,
        "DivitKağıdı",
        Vector3(0.42, 0.018, 0.30),
        Vector3(0.13, 0.27, -0.16),
        _mat("paper"),
        false,
        1,
        0.12
    )


func _build_hat(root: Node3D, sultan: Dictionary) -> void:
    factory.box(
        root,
        "HatLevhasıÇerçevesi",
        Vector3(1.20, 0.86, 0.08),
        Vector3(0, 1.20, 0),
        _mat("walnut"),
        false
    )
    factory.quad(
        root,
        "ProsedürelHatLevhası",
        Vector2(1.06, 0.72),
        Vector3(0, 1.20, 0.05),
        art.tughra_material(sultan)
    )
    factory.label3d(
        root,
        "Hatİmzası",
        str(sultan.get("name", "")),
        Vector3(0, 0.66, 0.08),
        20,
        Color(0.85, 0.68, 0.35)
    )


func _build_cini(root: Node3D) -> void:
    factory.box(
        root,
        "ÇiniPanosuÇerçevesi",
        Vector3(1.20, 1.00, 0.08),
        Vector3(0, 1.15, 0),
        _mat("gold"),
        false
    )
    factory.quad(
        root,
        "İznikÇiniPanosu",
        Vector2(1.06, 0.86),
        Vector3(0, 1.15, 0.05),
        art.pattern_material("iznik_cini_panosu", "#E8E4D8", "#1F5C88")
    )
    for index in range(4):
        factory.sphere(
            root, "ÇiniSüsNoktası", 0.035, Vector3(-0.42 + index * 0.28, 1.52, 0.08), _mat("red")
        )


func _build_kadirga(root: Node3D) -> void:
    var hull := factory.box(
        root, "KadırgaGövdesi", Vector3(1.45, 0.24, 0.42), Vector3(0, 0.52, 0), _mat("walnut"), true
    )
    hull.rotation.z = 0.04
    for side in [-1.0, 1.0]:
        var bow := factory.cylinder(
            root,
            "KadırgaBow",
            0.12,
            0.48,
            Vector3(side * 0.76, 0.60, 0),
            _mat("walnut"),
            false,
            0.02,
            12
        )
        bow.rotation.z = side * 0.75
    factory.cylinder(
        root, "KadırgaDireği", 0.035, 1.30, Vector3(0, 1.20, 0), _mat("walnut"), false, -1.0, 10
    )
    factory.quad(root, "KadırgaYelkeni", Vector2(0.72, 0.62), Vector3(0, 1.42, 0.03), _mat("paper"))
    for index in range(5):
        var oar := factory.cylinder(
            root,
            "KadırgaKüreği",
            0.018,
            0.65,
            Vector3(-0.48 + index * 0.24, 0.48, 0.30),
            _mat("walnut"),
            false,
            -1.0,
            8
        )
        oar.rotation.x = 0.85


func _build_nisan(root: Node3D) -> void:
    factory.box(
        root, "NişânKutusu", Vector3(0.82, 0.30, 0.52), Vector3(0, 0.40, 0), _mat("walnut"), true
    )
    factory.box(
        root, "NişânKutuKapağı", Vector3(0.86, 0.06, 0.56), Vector3(0, 0.58, 0), _mat("gold"), false
    )
    factory.box(
        root,
        "NişânKurdele",
        Vector3(0.18, 0.42, 0.035),
        Vector3(0, 0.92, 0),
        _mat("red"),
        false,
        1,
        0.18
    )
    factory.torus(
        root, "NişânHalkası", 0.16, 0.23, Vector3(0, 1.20, 0), _mat("gold"), Vector3(PI * 0.5, 0, 0)
    )
    factory.sphere(root, "NişânYıldızı", 0.10, Vector3(0, 1.20, 0.03), _mat("gold"))


func _build_globe(root: Node3D) -> void:
    factory.cylinder(
        root, "KüreTabanı", 0.30, 0.07, Vector3(0, 0.25, 0), _mat("walnut"), true, -1.0, 24
    )
    factory.cylinder(
        root, "KüreDireği", 0.035, 0.82, Vector3(0, 0.67, 0), _mat("gold"), false, -1.0, 12
    )
    factory.sphere(
        root,
        "DünyaKüre",
        0.34,
        Vector3(0, 1.15, 0),
        art.pattern_material("dunya_kuresi", "#B6AC98", "#315B45")
    )
    factory.torus(
        root,
        "KüreMeridyeni",
        0.36,
        0.40,
        Vector3(0, 1.15, 0),
        _mat("gold"),
        Vector3(0, 0, PI * 0.5)
    )


func _build_usturlap(root: Node3D) -> void:
    factory.cylinder(
        root, "UsturlapTabanı", 0.28, 0.07, Vector3(0, 0.25, 0), _mat("walnut"), true, -1.0, 24
    )
    factory.cylinder(
        root, "UsturlapDireği", 0.035, 0.70, Vector3(0, 0.62, 0), _mat("gold"), false, -1.0, 12
    )
    var disk := factory.cylinder(
        root,
        "UsturlapDiski",
        0.43,
        0.055,
        Vector3(0, 1.18, 0),
        art.pattern_material("usturlap", "#B58D43", "#3A2116"),
        false,
        -1.0,
        32
    )
    disk.rotation.x = PI * 0.5
    factory.torus(
        root,
        "UsturlapDışHalkası",
        0.38,
        0.45,
        Vector3(0, 1.18, 0.04),
        _mat("gold"),
        Vector3(PI * 0.5, 0, 0)
    )
    factory.torus(
        root,
        "UsturlapİçHalkası",
        0.22,
        0.25,
        Vector3(0, 1.18, 0.05),
        _mat("iron"),
        Vector3(PI * 0.5, 0, 0)
    )
    for index in range(12):
        var angle := TAU * float(index) / 12.0
        var mark := factory.box(
            root,
            "UsturlapDerecesi",
            Vector3(0.025, 0.10, 0.025),
            Vector3(cos(angle) * 0.34, 1.18 + sin(angle) * 0.34, 0.07),
            _mat("ink"),
            false
        )
        mark.rotation.z = angle
    var pointer := factory.box(
        root,
        "UsturlapGöstergesi",
        Vector3(0.035, 0.68, 0.035),
        Vector3(0, 1.18, 0.09),
        _mat("red"),
        false
    )
    pointer.rotation.z = -0.42
    factory.sphere(root, "UsturlapMerkezi", 0.055, Vector3(0, 1.18, 0.10), _mat("gold"))


func _build_matbaa(root: Node3D) -> void:
    for x in [-0.42, 0.42]:
        factory.box(
            root,
            "MatbaaDikmesi",
            Vector3(0.10, 1.35, 0.16),
            Vector3(x, 0.88, 0),
            _mat("walnut"),
            true
        )
    factory.box(
        root,
        "MatbaaÜstKirişi",
        Vector3(1.00, 0.12, 0.20),
        Vector3(0, 1.55, 0),
        _mat("walnut"),
        true
    )
    factory.cylinder(
        root, "MatbaaVidası", 0.055, 0.70, Vector3(0, 1.25, 0), _mat("iron"), false, -1.0, 12
    )
    factory.box(
        root, "MatbaaPresi", Vector3(0.72, 0.10, 0.48), Vector3(0, 0.92, 0), _mat("iron"), true
    )
    factory.box(
        root,
        "MatbaaKağıdı",
        Vector3(0.56, 0.018, 0.38),
        Vector3(0, 1.00, 0.02),
        _mat("paper"),
        false
    )
    var press_handle := factory.cylinder(
        root, "MatbaaKolı", 0.025, 0.70, Vector3(0.55, 1.25, 0), _mat("iron"), false, -1.0, 10
    )
    press_handle.rotation.z = PI * 0.5
