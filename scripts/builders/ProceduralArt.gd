class_name ProceduralArt
extends Node

## Kodla üretilen portre, hat ve tuğra materyalleri.

var _pattern_cache: Dictionary = {}
var _canvas_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
    _rng.seed = 1299


func pattern_material(
    key: String, base_hex: String = "#6B4428", accent_hex: String = "#C49A52"
) -> StandardMaterial3D:
    if _pattern_cache.has(key):
        return _pattern_cache[key]
    var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
    var base := Color(base_hex)
    var accent := Color(accent_hex)
    for y in range(256):
        for x in range(256):
            var u := float(x) / 255.0
            var v := float(y) / 255.0
            var color := base
            match key:
                "fetih_haritasi", "dunya_kuresi":
                    var land := sin(u * 19.0 + sin(v * 13.0) * 2.0) + cos(v * 23.0 - u * 7.0)
                    color = Color(0.30, 0.43, 0.25) if land > 0.72 else Color(0.16, 0.35, 0.48)
                    if absf(u - 0.5) < 0.008 or absf(v - 0.5) < 0.008:
                        color = accent
                "iznik_cini_panosu":
                    var tile := int(u * 8.0) + int(v * 8.0)
                    color = base.lerp(accent, 0.35 + 0.25 * sin(float(tile)))
                    if int(u * 8.0) % 2 == int(v * 8.0) % 2:
                        color = color.lightened(0.12)
                    if (
                        absf(fposmod(u * 8.0, 1.0) - 0.5) < 0.08
                        or absf(fposmod(v * 8.0, 1.0) - 0.5) < 0.08
                    ):
                        color = accent
                "hat_levhasi", "hilafet_sancagi":
                    color = base.lerp(accent, 0.12 + 0.08 * sin(u * 31.0 + v * 17.0))
                    if absf(sin(u * 37.0 + sin(v * 11.0) * 3.0)) > 0.93:
                        color = accent
                "matbaa_baski":
                    color = base.lerp(accent, 0.10 + 0.06 * sin((u + v) * 80.0))
                    if int(v * 32.0) % 4 == 0:
                        color = color.darkened(0.16)
                _:
                    color = base.lerp(accent, 0.10 + 0.08 * sin(u * 41.0 + v * 29.0))
            image.set_pixel(x, y, color)
    var mat := StandardMaterial3D.new()
    mat.resource_name = key
    mat.albedo_texture = ImageTexture.create_from_image(image)
    mat.roughness = 0.72
    _pattern_cache[key] = mat
    return mat


func portrait_material(sultan: Dictionary) -> StandardMaterial3D:
    var id := str(sultan.get("id", 0))
    var optional_path := "res://assets/portraits/%s.png" % id
    if ResourceLoader.exists(optional_path):
        var texture := load(optional_path) as Texture2D
        if texture != null:
            var loaded := StandardMaterial3D.new()
            loaded.albedo_texture = texture
            loaded.roughness = 0.82
            return loaded
    var key := "portrait_%s" % id
    if _canvas_cache.has(key):
        return _canvas_cache[key]
    var title := str(sultan.get("name", "Padişah"))
    var subtitle := "%s  •  %s" % [str(sultan.get("epithet", "")), str(sultan.get("reign", ""))]
    var mat := _canvas_material(key, title, subtitle, "portrait", sultan)
    _canvas_cache[key] = mat
    return mat


func tughra_material(sultan: Dictionary) -> StandardMaterial3D:
    var code := str(sultan.get("code", "%02d" % int(sultan.get("id", 0))))
    var key := "tughra_%s" % code
    if _canvas_cache.has(key):
        return _canvas_cache[key]
    var mat := _canvas_material(
        key,
        str(sultan.get("name", "Osmanlı")),
        "TUĞRA  •  %s" % str(sultan.get("reign", "")),
        "tughra",
        sultan
    )
    _canvas_cache[key] = mat
    return mat


func _canvas_material(
    key: String, title: String, subtitle: String, kind: String, sultan: Dictionary
) -> StandardMaterial3D:
    var initial := pattern_material(
        "canvas_%s" % kind, "#241A18" if kind == "portrait" else "#F0E4C9", "#B58D43"
    )
    var mat := StandardMaterial3D.new()
    mat.resource_name = key
    mat.albedo_texture = initial.albedo_texture
    mat.roughness = 0.80
    var viewport := SubViewport.new()
    viewport.name = "ProsedürelTuval_%s" % key
    viewport.size = Vector2i(256, 320) if kind == "portrait" else Vector2i(384, 192)
    viewport.transparent_bg = false
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(viewport)
    var background := ColorRect.new()
    background.color = Color(0.12, 0.085, 0.065) if kind == "portrait" else Color(0.91, 0.84, 0.68)
    background.position = Vector2.ZERO
    background.size = Vector2(float(viewport.size.x), float(viewport.size.y))
    viewport.add_child(background)
    _add_canvas_border(viewport, kind)
    if kind == "portrait":
        _add_portrait_silhouette(viewport, sultan)
    else:
        _add_tughra_ornament(viewport)
    var title_label := Label.new()
    title_label.text = title
    title_label.position = Vector2(18, 218) if kind == "portrait" else Vector2(20, 112)
    title_label.size = Vector2(viewport.size.x - 36, 48)
    title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title_label.add_theme_font_size_override("font_size", 25 if kind == "portrait" else 30)
    title_label.add_theme_color_override(
        "font_color", Color(0.95, 0.82, 0.48) if kind == "portrait" else Color(0.20, 0.12, 0.07)
    )
    viewport.add_child(title_label)
    var subtitle_label := Label.new()
    subtitle_label.text = subtitle
    subtitle_label.position = Vector2(14, 266) if kind == "portrait" else Vector2(18, 148)
    subtitle_label.size = Vector2(viewport.size.x - 28, 42)
    subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    subtitle_label.add_theme_font_size_override("font_size", 13 if kind == "portrait" else 16)
    subtitle_label.add_theme_color_override(
        "font_color", Color(0.85, 0.78, 0.65) if kind == "portrait" else Color(0.28, 0.18, 0.10)
    )
    viewport.add_child(subtitle_label)
    _capture_canvas.call_deferred(viewport, mat)
    return mat


func _add_canvas_border(viewport: SubViewport, kind: String) -> void:
    var color := Color(0.72, 0.53, 0.23) if kind == "portrait" else Color(0.38, 0.23, 0.10)
    for rect in [
        Rect2(8, 8, viewport.size.x - 16, 5),
        Rect2(8, viewport.size.y - 13, viewport.size.x - 16, 5),
        Rect2(8, 8, 5, viewport.size.y - 16),
        Rect2(viewport.size.x - 13, 8, 5, viewport.size.y - 16)
    ]:
        var border := ColorRect.new()
        border.color = color
        border.position = rect.position
        border.size = rect.size
        viewport.add_child(border)


func _add_portrait_silhouette(viewport: SubViewport, sultan: Dictionary) -> void:
    var image := Image.create(128, 160, false, Image.FORMAT_RGBA8)
    image.fill(Color(0, 0, 0, 0))
    var skin := Color(0.64, 0.43, 0.28)
    var robe := Color(0.16, 0.20, 0.25)
    var gold := Color(0.72, 0.53, 0.23)
    for y in range(160):
        for x in range(128):
            var dx := float(x - 64) / 64.0
            var dy := float(y - 48) / 48.0
            if dx * dx + dy * dy < 1.0:
                image.set_pixel(x, y, skin)
            if y > 88 and absf(float(x - 64)) < 48.0 - (y - 88) * 0.12:
                image.set_pixel(x, y, robe)
            if y < 30 and absf(float(x - 64)) < 35.0:
                image.set_pixel(x, y, gold)
    var texture := ImageTexture.create_from_image(image)
    var portrait := TextureRect.new()
    portrait.texture = texture
    portrait.position = Vector2(64, 24)
    portrait.size = Vector2(128, 160)
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    viewport.add_child(portrait)
    var initials := Label.new()
    initials.text = str(sultan.get("code", ""))
    initials.position = Vector2(18, 20)
    initials.add_theme_font_size_override("font_size", 22)
    initials.add_theme_color_override("font_color", Color(0.85, 0.67, 0.32))
    viewport.add_child(initials)


func _add_tughra_ornament(viewport: SubViewport) -> void:
    for index in range(5):
        var line := ColorRect.new()
        line.color = Color(0.36, 0.20, 0.08, 0.65)
        line.position = Vector2(48 + index * 8, 38 + index * 10)
        line.size = Vector2(viewport.size.x - 96 - index * 16, 3)
        line.rotation = -0.08 + index * 0.04
        viewport.add_child(line)
    var mark := Label.new()
    mark.text = "عثماني"
    mark.position = Vector2(20, 24)
    mark.size = Vector2(viewport.size.x - 40, 70)
    mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mark.add_theme_font_size_override("font_size", 42)
    mark.add_theme_color_override("font_color", Color(0.30, 0.16, 0.07))
    viewport.add_child(mark)


func _capture_canvas(viewport: SubViewport, mat: StandardMaterial3D) -> void:
    await RenderingServer.frame_post_draw
    if not is_instance_valid(viewport) or not is_instance_valid(mat):
        return
    var texture := viewport.get_texture()
    if texture == null:
        viewport.queue_free()
        return
    var image := texture.get_image()
    if image != null and image.get_width() > 0 and image.get_height() > 0:
        mat.albedo_texture = ImageTexture.create_from_image(image)
    viewport.queue_free()
