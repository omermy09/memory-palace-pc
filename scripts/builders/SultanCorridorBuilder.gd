class_name SultanCorridorBuilder
extends Node3D

## 36 padişah odacığı ve 109 Loci noktasını veri dosyasından üretir.

const DATA_PATH := "res://data/sultans.json"
const CORRIDOR_WIDTH := 5.0
const ENTRY_LENGTH := 4.0
const ROOM_WIDTH := 4.4
const ROOM_HEIGHT := 4.2
const ROOM_DEPTH := 4.4
const PARTITION := 0.8
const Z_STEP := 5.2
const FIRST_ROOM_Z := 7.0
const ROOM_COUNT := 18
const TOTAL_ROOMS := ROOM_COUNT * 2
const CORRIDOR_END_Z := 98.4
const STUDY_SCENE := "res://scenes/GrandStudyRoom.tscn"

const PERIOD_LABELS := {
    "kurulus": "Kuruluş",
    "yukselme": "Yükselme",
    "duraklama": "Duraklama",
    "gerileme": "Gerileme",
    "dagilma": "Dağılma / Islahat"
}

const PERIOD_THEMES := {
    "kurulus":
    {
        "wall": "#624735",
        "floor": "#352319",
        "accent": "#C49A52",
        "rug": "#713C2D",
        "light": "#FFC47A"
    },
    "yukselme":
    {
        "wall": "#493A58",
        "floor": "#251D2C",
        "accent": "#D2AC5C",
        "rug": "#563552",
        "light": "#FFD18A"
    },
    "duraklama":
    {
        "wall": "#5B503D",
        "floor": "#302A20",
        "accent": "#B9A06B",
        "rug": "#66513B",
        "light": "#FFD6A0"
    },
    "gerileme":
    {
        "wall": "#3E5055",
        "floor": "#202B2E",
        "accent": "#A6B1AA",
        "rug": "#35494C",
        "light": "#D5E4E8"
    },
    "dagilma":
    {
        "wall": "#493D3E",
        "floor": "#292225",
        "accent": "#A58C78",
        "rug": "#51383D",
        "light": "#E4C6A5"
    }
}

@export var auto_build: bool = true

var sultans: Array = []
var factory: ProceduralFactory
var prop_library: PropLibrary
var period_materials: Dictionary = {}
var _built: bool = false


func _ready() -> void:
    set_meta("palace_scene_path", "res://scenes/SultanCorridor.tscn")
    if auto_build:
        build()
    var audio := get_node_or_null("/root/AudioManager")
    if audio != null:
        audio.call("play_fireplace", false)
        audio.call("play_room_ambience", true)


func build() -> void:
    if _built:
        return
    if not _load_sultans():
        return
    _built = true
    factory = ProceduralFactory.new()
    _create_period_materials()
    prop_library = PropLibrary.new()
    prop_library.setup(factory, self)
    _build_corridor_shell()
    for index in range(sultans.size()):
        var sultan: Dictionary = sultans[index]
        _build_sultan_room(sultan, index)
    _build_entrance()
    _build_environment()
    _build_navigation_and_spawn()
    _ensure_loci_records()
    set_meta("schema_loaded", true)
    set_meta("sultan_room_count", sultans.size())
    set_meta("loci_point_count", 109)


func _load_sultans() -> bool:
    if not FileAccess.file_exists(DATA_PATH):
        push_error("Padişah veri dosyası bulunamadı: %s" % DATA_PATH)
        return false
    var file := FileAccess.open(DATA_PATH, FileAccess.READ)
    if file == null:
        push_error("Padişah veri dosyası açılamadı.")
        return false
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) != TYPE_ARRAY:
        push_error("Padişah veri dosyası JSON listesi olmalı.")
        return false
    sultans = parsed
    if sultans.size() != TOTAL_ROOMS:
        push_error("Koridor için 36 padişah kaydı bekleniyor; bulunan: %d" % sultans.size())
        return false
    return true


func _create_period_materials() -> void:
    period_materials.clear()
    for period in PERIOD_THEMES:
        var theme: Dictionary = PERIOD_THEMES[period]
        var values: Dictionary = {
            "wall":
            factory.textured_material(
                "koridor_%s_duvar" % period, {"hex": str(theme["wall"])}, "stone"
            ),
            "floor":
            factory.textured_material(
                "koridor_%s_zemin" % period, {"hex": str(theme["floor"])}, "wood"
            ),
            "accent":
            factory.plain_material("koridor_%s_aksen" % period, str(theme["accent"]), 0.32, 0.72),
            "rug":
            factory.textured_material(
                "koridor_%s_hali" % period,
                {"hex": str(theme["rug"]), "secondary": str(theme["wall"])},
                "rug"
            ),
            "light": str(theme["light"])
        }
        period_materials[period] = values


func _period_material(period: String, key: String) -> Material:
    if period_materials.has(period) and period_materials[period].has(key):
        return period_materials[period][key]
    return factory.plain_material("koridor_nötr", "#5B4635", 0.55, 0.0)


func _period_light(period: String) -> String:
    if period_materials.has(period):
        return str(period_materials[period]["light"])
    return "#FFC97A"


func _build_corridor_shell() -> void:
    var neutral_wall := factory.textured_material("koridor_orta_duvar", {"hex": "#4B3B2E"}, "stone")
    var neutral_floor := factory.textured_material("koridor_orta_zemin", {"hex": "#2D2119"}, "wood")
    factory.box(
        self,
        "OrtaKoridorZemini",
        Vector3(CORRIDOR_WIDTH, 0.10, CORRIDOR_END_Z),
        Vector3(0, -0.05, CORRIDOR_END_Z * 0.5),
        neutral_floor,
        true
    )
    factory.box(
        self,
        "OrtaKoridorTavanı",
        Vector3(CORRIDOR_WIDTH, 0.15, CORRIDOR_END_Z),
        Vector3(0, ROOM_HEIGHT, CORRIDOR_END_Z * 0.5),
        neutral_wall,
        true
    )
    for side in [-1.0, 1.0]:
        factory.box(
            self,
            "GirişHolüYanDuvarı",
            Vector3(0.20, ROOM_HEIGHT, ENTRY_LENGTH),
            Vector3(side * CORRIDOR_WIDTH * 0.5, ROOM_HEIGHT * 0.5, ENTRY_LENGTH * 0.5),
            neutral_wall,
            true
        )
    factory.box(
        self,
        "KoridorSonuDuvarı",
        Vector3(CORRIDOR_WIDTH + 0.4, ROOM_HEIGHT, 0.20),
        Vector3(0, ROOM_HEIGHT * 0.5, CORRIDOR_END_Z),
        neutral_wall,
        true
    )
    for bay_index in range(ROOM_COUNT):
        var z := room_z(bay_index)
        for side in [-1.0, 1.0]:
            var sultan_index: int = int(bay_index) * 2 + (0 if float(side) < 0.0 else 1)
            _build_corridor_wall_side(side, z, sultan_index)
    _build_corridor_partitions(neutral_wall)


func room_z(index: int) -> float:
    return FIRST_ROOM_Z + float(index) * Z_STEP


func _build_corridor_wall_side(side: float, z: float, index: int) -> void:
    var x := side * CORRIDOR_WIDTH * 0.5
    var z_min := z - ROOM_DEPTH * 0.5
    var z_max := z + ROOM_DEPTH * 0.5
    var door_half := 0.70
    var left_length := (z - door_half) - z_min
    var right_length := z_max - (z + door_half)
    factory.box(
        self,
        "KoridorDuvarı_%02d" % index,
        Vector3(0.20, ROOM_HEIGHT, left_length),
        Vector3(x, ROOM_HEIGHT * 0.5, z_min + left_length * 0.5),
        _period_material(str(sultans[index].get("period", "kurulus")), "wall"),
        true
    )
    factory.box(
        self,
        "KoridorDuvarı_%02d" % index,
        Vector3(0.20, ROOM_HEIGHT, right_length),
        Vector3(x, ROOM_HEIGHT * 0.5, z_max - right_length * 0.5),
        _period_material(str(sultans[index].get("period", "kurulus")), "wall"),
        true
    )
    factory.box(
        self,
        "KapıÜstüDuvarı_%02d" % index,
        Vector3(0.20, ROOM_HEIGHT - 2.60, door_half * 2.0),
        Vector3(x, 2.60 + (ROOM_HEIGHT - 2.60) * 0.5, z),
        _period_material(str(sultans[index].get("period", "kurulus")), "wall"),
        true
    )
    factory.box(
        self,
        "BölmeKoridorDuvarı_%02d" % index,
        Vector3(0.20, ROOM_HEIGHT, PARTITION),
        Vector3(x, ROOM_HEIGHT * 0.5, z - ROOM_DEPTH * 0.5 - PARTITION * 0.5),
        _period_material(str(sultans[index].get("period", "kurulus")), "wall"),
        true
    )
    _build_door_frame(x, z, side, index)


func _build_door_frame(x: float, z: float, side: float, index: int) -> void:
    var accent := _period_material(str(sultans[index].get("period", "kurulus")), "accent")
    for z_side in [-1.0, 1.0]:
        factory.box(
            self,
            "OdaKapısıDikmesi",
            Vector3(0.28, 2.72, 0.12),
            Vector3(x, 1.36, z + z_side * 0.70),
            accent,
            true
        )
    factory.box(
        self, "OdaKapısıLentosu", Vector3(0.28, 0.14, 1.52), Vector3(x, 2.67, z), accent, true
    )
    var sultan: Dictionary = sultans[index]
    var label := factory.label3d(
        self,
        "OdaAdı_%02d" % index,
        (
            "%s\n%s"
            % [
                str(sultan.get("name", "")),
                str(PERIOD_LABELS.get(str(sultan.get("period", "")), ""))
            ]
        ),
        Vector3(x - side * 0.16, 3.18, z),
        30,
        Color(0.95, 0.82, 0.52)
    )
    label.rotation.y = -side * PI * 0.5
    label.set_meta("sultan_id", int(sultan.get("id", 0)))


func _build_corridor_partitions(neutral_wall: Material) -> void:
    for index in range(ROOM_COUNT):
        var z := room_z(index) - ROOM_DEPTH * 0.5 - PARTITION * 0.5
        for side in [-1.0, 1.0]:
            factory.box(
                self,
                "OrtakBölme_%02d" % index,
                Vector3(ROOM_WIDTH, ROOM_HEIGHT, PARTITION),
                Vector3(side * (CORRIDOR_WIDTH * 0.5 + ROOM_WIDTH * 0.5), ROOM_HEIGHT * 0.5, z),
                neutral_wall,
                true
            )
    var last_z := room_z(ROOM_COUNT - 1) + ROOM_DEPTH * 0.5 + PARTITION * 0.5
    for side in [-1.0, 1.0]:
        factory.box(
            self,
            "SonOrtakBölme",
            Vector3(ROOM_WIDTH, ROOM_HEIGHT, PARTITION),
            Vector3(side * (CORRIDOR_WIDTH * 0.5 + ROOM_WIDTH * 0.5), ROOM_HEIGHT * 0.5, last_z),
            neutral_wall,
            true
        )
        factory.box(
            self,
            "SonBölmeKoridorDuvarı",
            Vector3(0.20, ROOM_HEIGHT, PARTITION),
            Vector3(side * CORRIDOR_WIDTH * 0.5, ROOM_HEIGHT * 0.5, last_z),
            neutral_wall,
            true
        )


func _build_sultan_room(sultan: Dictionary, index: int) -> void:
    var id := int(sultan.get("id", index + 1))
    var code := str(sultan.get("code", "%02d" % id))
    var period := str(sultan.get("period", "kurulus"))
    var side := -1.0 if id % 2 == 1 else 1.0
    var bay_index := int((id - 1) / 2)
    var z := room_z(bay_index)
    var room_center_x := side * (CORRIDOR_WIDTH * 0.5 + ROOM_WIDTH * 0.5)
    var room := Node3D.new()
    room.name = "Sultan_%s" % code
    room.position = Vector3(room_center_x, 0, z)
    room.set_meta("sultan_id", id)
    room.set_meta("dönem", period)
    room.set_meta("koridor_tarafı", str(sultan.get("corridor_side", "")))
    add_child(room)
    _build_room_shell(room, side, period, index)
    _build_room_portrait(room, sultan, side)
    _build_room_prop_group(room, sultan, side, true)
    _build_room_prop_group(room, sultan, side, false)
    factory.omni_light(
        room, "OdaAydınlatması", Vector3(0, 3.45, 0), _period_light(period), 1.55, 6.5, 0.0, false
    )


func _build_room_shell(room: Node3D, side: float, period: String, index: int) -> void:
    factory.box(
        room,
        "OdaZemini",
        Vector3(ROOM_WIDTH, 0.10, ROOM_DEPTH),
        Vector3(0, -0.05, 0),
        _period_material(period, "floor"),
        true
    )
    factory.box(
        room,
        "OdaTavanı",
        Vector3(ROOM_WIDTH, 0.15, ROOM_DEPTH),
        Vector3(0, ROOM_HEIGHT, 0),
        _period_material(period, "wall"),
        true
    )
    factory.box(
        room,
        "OdaDışDuvarı",
        Vector3(0.20, ROOM_HEIGHT, ROOM_DEPTH),
        Vector3(side * ROOM_WIDTH * 0.5, ROOM_HEIGHT * 0.5, 0),
        _period_material(period, "wall"),
        true
    )
    factory.box(
        room,
        "OdaHalı",
        Vector3(2.75, 0.018, 3.20),
        Vector3(0, 0.012, 0),
        _period_material(period, "rug"),
        false
    )
    factory.box(
        room,
        "DönemAksenŞeridi",
        Vector3(0.08, 0.16, ROOM_DEPTH - 0.30),
        Vector3(-side * (ROOM_WIDTH * 0.5 - 0.16), 3.70, 0),
        _period_material(period, "accent"),
        false
    )
    for beam_z in [-1.45, 0.0, 1.45]:
        factory.box(
            room,
            "TavanKirişi",
            Vector3(ROOM_WIDTH - 0.20, 0.12, 0.12),
            Vector3(0, ROOM_HEIGHT - 0.12, beam_z),
            _period_material(period, "accent"),
            false
        )
    factory.label3d(
        room,
        "OdaDönemEtiketi",
        str(PERIOD_LABELS.get(period, period)),
        Vector3(0, 3.82, -1.85),
        26,
        Color(0.95, 0.82, 0.52)
    )
    room.set_meta("oda_indexi", index)


func _build_room_portrait(room: Node3D, sultan: Dictionary, side: float) -> void:
    var code := str(sultan.get("code", "%02d" % int(sultan.get("id", 0))))
    var portrait := prop_library.build_portrait(
        room, sultan, Vector3(side * (ROOM_WIDTH * 0.5 - 0.16), 1.75, 0), -side * PI * 0.5
    )
    var interaction := factory.area(
        portrait,
        "PortreLoci",
        "%s Portresi" % str(sultan.get("name", "")),
        "loci",
        "%s_portrait" % code,
        Vector3(0, 0, 0.48),
        Vector3(1.50, 1.95, 0.48)
    )
    interaction.set_meta("sultan_id", int(sultan.get("id", 0)))
    var lamp := LociLamp.new()
    lamp.name = "PortreDurumLambası"
    lamp.anchor_id = "%s_portrait" % code
    lamp.position = Vector3(0.48, 0.82, 0.18)
    portrait.add_child(lamp)


func _build_room_prop_group(room: Node3D, sultan: Dictionary, side: float, is_left: bool) -> void:
    var code := str(sultan.get("code", "%02d" % int(sultan.get("id", 0))))
    var suffix := "left" if is_left else "right"
    var keys: Array = sultan.get("%s_props" % suffix, [])
    var description := str(sultan.get("%s_desc" % suffix, ""))
    var group_z := -1.25 if is_left else 1.25
    var group := Node3D.new()
    group.name = "SolEserGrubu" if is_left else "SağEserGrubu"
    group.position = Vector3(0, 0, group_z)
    room.add_child(group)
    for index in range(keys.size()):
        var x := (float(index) - 0.5) * 1.25
        prop_library.build_prop(
            group, str(keys[index]), Vector3(x, 0, 0), -side * PI * 0.5, sultan, 0.72
        )
    var interaction := factory.area(
        group,
        "%sEserLoci" % suffix,
        "%s — %s" % [str(sultan.get("name", "")), description],
        "loci",
        "%s_%s" % [code, suffix],
        Vector3(0, 1.15, 0.10),
        Vector3(2.85, 2.05, 1.05)
    )
    interaction.set_meta("sultan_id", int(sultan.get("id", 0)))
    interaction.set_meta("eser_listesi", keys.duplicate())
    factory.label3d(
        group,
        "EserGrubuAdı",
        "Sol Eserler" if is_left else "Sağ Eserler",
        Vector3(0, 2.45, 0),
        24,
        Color(0.95, 0.82, 0.52)
    )
    var lamp := LociLamp.new()
    lamp.name = "EserGrubuDurumLambası"
    lamp.anchor_id = "%s_%s" % [code, suffix]
    lamp.position = Vector3(1.12, 2.15, 0.12)
    group.add_child(lamp)


func _build_entrance() -> void:
    var wall := factory.textured_material("giriş_duvarı", {"hex": "#4B3B2E"}, "stone")
    factory.box(
        self,
        "GirişDuvarı",
        Vector3(CORRIDOR_WIDTH + 0.4, ROOM_HEIGHT, 0.20),
        Vector3(0, ROOM_HEIGHT * 0.5, 0),
        wall,
        true
    )
    factory.box(
        self,
        "GirişHolüHalı",
        Vector3(3.4, 0.018, 3.2),
        Vector3(0, 0.012, 2.0),
        _period_material("kurulus", "rug"),
        false
    )
    for side in [-1.0, 1.0]:
        factory.box(
            self,
            "GirişKapıKanadı",
            Vector3(1.02, 3.0, 0.12),
            Vector3(side * 0.53, 1.50, 0.15),
            _mat_walnut(),
            true
        )
        factory.sphere(self, "GirişKapıKolı", 0.045, Vector3(side * 0.10, 1.45, 0.25), _mat_gold())
    var corridor_title := factory.label3d(
        self,
        "KoridorBaşlığı",
        "OSMANLI HAFIZA SARAYI\nSultan Koridoru",
        Vector3(0, 3.45, 3.85),
        38,
        Color(0.95, 0.82, 0.52)
    )
    corridor_title.rotation.y = PI
    var interaction := factory.area(
        self,
        "ÇalışmaOdasınaDönüş",
        "Çalışma Odasına Dön",
        "door",
        "",
        Vector3(0, 1.45, 0.48),
        Vector3(2.20, 2.80, 0.50),
        STUDY_SCENE
    )
    interaction.set_meta("giriş_holü_m", ENTRY_LENGTH)


func _mat_walnut() -> Material:
    return factory.plain_material("koridor_kapı_cevizi", "#3A2116", 0.46, 0.0)


func _mat_gold() -> Material:
    return factory.plain_material("koridor_kapı_pirinç", "#B58D43", 0.28, 0.88)


func _build_environment() -> void:
    var world := WorldEnvironment.new()
    world.name = "KoridorOrtamı"
    add_child(world)
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.12, 0.18, 0.28)
    sky_material.sky_horizon_color = Color(0.55, 0.43, 0.30)
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    environment.ambient_light_energy = 0.38
    environment.tonemap_mode = Environment.TONE_MAPPER_ACES
    environment.ssao_enabled = true
    environment.glow_enabled = true
    environment.glow_intensity = 0.25
    environment.glow_bloom = 0.10
    var manager := get_node_or_null("/root/GameManager")
    environment.sdfgi_enabled = (
        bool(manager.call("get_setting", "sdfgi_enabled", false)) if manager != null else false
    )
    world.environment = environment
    var sun := DirectionalLight3D.new()
    sun.name = "KoridorGünIşığı"
    sun.light_color = factory.kelvin_color(6000)
    sun.light_energy = 0.65
    sun.rotation_degrees = Vector3(-65, 35, 0)
    add_child(sun)


func _build_navigation_and_spawn() -> void:
    factory.navigation_rect(
        self, "OrtaKoridorYürümeAlanı", -2.25, 2.25, 0.20, CORRIDOR_END_Z - 0.20, 0.025
    )
    for index in range(sultans.size()):
        var sultan: Dictionary = sultans[index]
        var id := int(sultan.get("id", index + 1))
        var side := -1.0 if id % 2 == 1 else 1.0
        var bay_index := int((id - 1) / 2)
        var z := room_z(bay_index)
        var center_x := side * (CORRIDOR_WIDTH * 0.5 + ROOM_WIDTH * 0.5)
        var min_x := minf(center_x - ROOM_WIDTH * 0.5, center_x + ROOM_WIDTH * 0.5) + 0.25
        var max_x := maxf(center_x - ROOM_WIDTH * 0.5, center_x + ROOM_WIDTH * 0.5) - 0.25
        factory.navigation_rect(
            self,
            "OdaYürümeAlanı_%02d" % index,
            min_x,
            max_x,
            z - ROOM_DEPTH * 0.5 + 0.25,
            z + ROOM_DEPTH * 0.5 - 0.25,
            0.025
        )
        var link := NavigationLink3D.new()
        link.name = "OdaGeçişi_%02d" % index
        link.position = Vector3(side * CORRIDOR_WIDTH * 0.5, 0.05, z)
        link.start_transform = Transform3D(Basis(), Vector3(-side * 0.50, 0, 0))
        link.end_transform = Transform3D(Basis(), Vector3(side * 0.50, 0, 0))
        link.bidirectional = true
        add_child(link)
    var spawn := Node3D.new()
    spawn.name = "KoridorOyuncuBaşlangıcı"
    spawn.position = Vector3(0, 0.08, 2.0)
    spawn.rotation.y = PI
    add_child(spawn)
    var camera := Camera3D.new()
    camera.name = "KoridorReferansKamerası"
    camera.position = Vector3(0, 1.62, 2.0)
    camera.rotation.y = PI
    camera.current = false
    add_child(camera)
    _apply_player_spawn(spawn)


func _apply_player_spawn(spawn: Node3D) -> void:
    for player in get_tree().get_nodes_in_group("player"):
        if player.has_method("teleport_to"):
            player.call("teleport_to", spawn.global_position, spawn.rotation.y)
            break


func _ensure_loci_records() -> void:
    var loci := get_node_or_null("/root/LociManager")
    if loci == null:
        return
    for sultan in sultans:
        var code := str(sultan.get("code", ""))
        for suffix in ["portrait", "left", "right"]:
            loci.call("ensure_anchor", "%s_%s" % [code, suffix])
    loci.call("ensure_anchor", "study_niche_L2")
    loci.call("save_records")
