class_name MaterialLibrary
extends RefCounted

## Yerel PBR setlerini güvenli biçimde yükler ve ortak material ayarlarını uygular.

const TEXTURE_ROOT := "res://assets/textures"

var _texture_cache: Dictionary = {}


func apply_textures(mat: StandardMaterial3D, key: String, uv_scale: float = 1.0) -> bool:
    if mat == null:
        return false
    var folder := TEXTURE_ROOT.path_join(key)
    var albedo_path := _find_image(folder, ["albedo.jpg", "albedo.png"])
    if albedo_path.is_empty():
        return false
    var albedo := load_texture(albedo_path)
    if albedo == null:
        return false
    mat.albedo_texture = albedo
    mat.albedo_color = Color.WHITE
    var normal_path := _find_image(folder, ["normal_gl.png", "normal_gl.jpg"])
    if not normal_path.is_empty():
        var normal := load_texture(normal_path)
        if normal != null:
            mat.normal_enabled = true
            mat.normal_texture = normal
            mat.normal_scale = 0.85
    var roughness_path := _find_image(folder, ["roughness.jpg", "roughness.png"])
    if not roughness_path.is_empty():
        var roughness := load_texture(roughness_path)
        if roughness != null:
            mat.roughness_texture = roughness
            mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
    mat.uv1_triplanar = true
    mat.uv1_world_triplanar = true
    mat.uv1_scale = Vector3.ONE * maxf(uv_scale, 0.01)
    mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    return true


func load_texture(path: String) -> Texture2D:
    if path.is_empty():
        return null
    if _texture_cache.has(path):
        return _texture_cache[path] as Texture2D
    if ResourceLoader.exists(path):
        var resource := ResourceLoader.load(path)
        if resource is Texture2D:
            _texture_cache[path] = resource
            return resource as Texture2D
    if not FileAccess.file_exists(path):
        return null
    var image := Image.new()
    var error := image.load_from_file(ProjectSettings.globalize_path(path))
    if error != OK:
        push_warning("Görsel yüklenemedi: %s (hata: %d)" % [path, error])
        return null
    var texture := ImageTexture.create_from_image(image)
    _texture_cache[path] = texture
    return texture


func has_texture_set(key: String) -> bool:
    var folder := TEXTURE_ROOT.path_join(key)
    return not _find_image(folder, ["albedo.jpg", "albedo.png"]).is_empty()


func scale_for_key(key: String) -> float:
    var scales := {
        "walnut_dark": 0.65,
        "walnut_tabletop": 0.65,
        "wood_floor_parquet": 0.65,
        "slate_stone": 0.45,
        "sandstone_kurulus": 0.45,
        "marble_dark_bronze": 0.45,
        "marble_cream_baroque": 0.45,
        "emerald_plaster_late": 0.45,
        "iznik_tile": 1.0,
        "rug_persian": 1.5,
        "corridor_carpet_runner": 1.5,
        "curtain_taupe": 1.5,
        "pillow_damask": 1.5,
        "book_paper_edges": 1.5,
        "book_leather_atlas": 1.5,
        "leather_cognac": 1.5,
        "leather_espresso": 1.5,
    }
    return float(scales.get(key, 1.0))


func _find_image(folder: String, names: Array) -> String:
    for name in names:
        var path := folder.path_join(str(name))
        if ResourceLoader.exists(path) or FileAccess.file_exists(path):
            return path
    return ""
