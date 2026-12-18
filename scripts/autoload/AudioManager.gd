extends Node

## Prosedürel sesler, ayrı ses kanalları ve seçilebilir arka plan müziği.

const MIX_RATE := 22050
const LOOP_SOUNDS = ["music", "fireplace", "room"]
const ONE_SHOT_SOUNDS = ["step", "door", "bell"]
const MUSIC_DIRECTORY := "res://assets/music"
const MUSIC_EXTENSIONS = ["ogg", "wav", "mp3"]
const MUSIC_TRACK_ORDER = ["saray", "koridor", "sessiz"]
const MUSIC_TRACK_LABELS = {
    "saray": "Saray Ambiyansı", "koridor": "Koridor Ezgisi", "sessiz": "Sessiz"
}

var _players: Dictionary = {}
var _streams: Dictionary = {}
var _master_volume: float = 0.8
var _music_volume: float = 0.45
var _ambience_volume: float = 0.55
var _footstep_volume: float = 0.70
var _fireplace_volume: float = 0.55
var _effects_volume: float = 0.70
var _muted: bool = false
var _fireplace_enabled: bool = false
var _room_enabled: bool = false
var _music_enabled: bool = true
var _music_track: String = "saray"
var _music_started: bool = false
var _active_music_track: String = ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _create_players()
    _read_settings()
    _apply_volumes()
    _music_started = true
    var manager := get_node_or_null("/root/GameManager")
    if manager != null and manager.has_signal("settings_changed"):
        manager.connect("settings_changed", Callable(self, "_on_settings_changed"))
    call_deferred("_sync_music")


func _create_players() -> void:
    for sound_name in LOOP_SOUNDS + ONE_SHOT_SOUNDS:
        var player := AudioStreamPlayer.new()
        player.name = "Ses_%s" % sound_name
        add_child(player)
        _players[sound_name] = player


func _read_settings() -> void:
    var manager := get_node_or_null("/root/GameManager")
    if manager == null:
        return
    var values: Variant = manager.get("settings")
    if typeof(values) == TYPE_DICTIONARY:
        var dictionary: Dictionary = values
        _on_settings_changed(dictionary)


func _on_settings_changed(values: Dictionary) -> void:
    _master_volume = clampf(float(values.get("master_volume", _master_volume)), 0.0, 1.0)
    _music_volume = clampf(float(values.get("music_volume", _music_volume)), 0.0, 1.0)
    _ambience_volume = clampf(float(values.get("ambience_volume", _ambience_volume)), 0.0, 1.0)
    _footstep_volume = clampf(float(values.get("footstep_volume", _footstep_volume)), 0.0, 1.0)
    _fireplace_volume = clampf(float(values.get("fireplace_volume", _fireplace_volume)), 0.0, 1.0)
    _effects_volume = clampf(float(values.get("effects_volume", _effects_volume)), 0.0, 1.0)
    _muted = bool(values.get("muted", _muted))
    _music_enabled = bool(values.get("music_enabled", _music_enabled))
    _music_track = str(values.get("music_track", _music_track))
    _apply_volumes()
    if _music_started:
        _sync_music()


func _volume_db(value: float) -> float:
    return linear_to_db(clampf(value, 0.0001, 1.0))


func _apply_volumes() -> void:
    AudioServer.set_bus_mute(0, _muted)
    AudioServer.set_bus_volume_db(0, _volume_db(_master_volume))
    var channel_volumes: Dictionary = {
        "music": _music_volume,
        "room": _ambience_volume,
        "fireplace": _fireplace_volume,
        "step": _footstep_volume,
        "door": _effects_volume,
        "bell": _effects_volume
    }
    for sound_name in _players:
        var player: AudioStreamPlayer = _players[sound_name]
        var channel_volume := float(channel_volumes.get(sound_name, 1.0))
        player.volume_db = _volume_db(channel_volume)


func _save_setting(key: String, value: Variant) -> void:
    var manager := get_node_or_null("/root/GameManager")
    if manager != null and manager.has_method("set_setting"):
        manager.call("set_setting", key, value)


func set_master_volume(value: float) -> void:
    _master_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()
    _save_setting("master_volume", _master_volume)


func set_music_volume(value: float) -> void:
    _music_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()
    _save_setting("music_volume", _music_volume)


func set_ambience_volume(value: float) -> void:
    _ambience_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()
    _save_setting("ambience_volume", _ambience_volume)


func set_footstep_volume(value: float) -> void:
    _footstep_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()
    _save_setting("footstep_volume", _footstep_volume)


func set_fireplace_volume(value: float) -> void:
    _fireplace_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()
    _save_setting("fireplace_volume", _fireplace_volume)


func set_effects_volume(value: float) -> void:
    _effects_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()
    _save_setting("effects_volume", _effects_volume)


func set_music_enabled(value: bool) -> void:
    _music_enabled = value
    _save_setting("music_enabled", _music_enabled)
    if _music_started:
        _sync_music()


func set_music_track(track_id: String) -> void:
    _music_track = track_id
    _save_setting("music_track", _music_track)
    if _music_started:
        _sync_music()


func set_muted(value: bool) -> void:
    _muted = value
    _apply_volumes()
    _save_setting("muted", _muted)


func toggle_mute() -> void:
    set_muted(not _muted)


func is_muted() -> bool:
    return _muted


func get_music_tracks() -> Array:
    var tracks: Array = []
    for track_id in MUSIC_TRACK_ORDER:
        tracks.append(
            {"id": str(track_id), "label": str(MUSIC_TRACK_LABELS.get(track_id, track_id))}
        )
    for file_name in _get_music_files():
        tracks.append({"id": "file:%s" % file_name, "label": str(file_name)})
    return tracks


func _get_music_files() -> Array:
    var files: Array = []
    if not DirAccess.dir_exists_absolute(MUSIC_DIRECTORY):
        return files
    var directory := DirAccess.open(MUSIC_DIRECTORY)
    if directory == null:
        return files
    directory.list_dir_begin()
    var file_name := directory.get_next()
    while not file_name.is_empty():
        if not directory.current_is_dir() and _is_music_file(file_name):
            files.append(file_name)
        file_name = directory.get_next()
    directory.list_dir_end()
    files.sort()
    return files


func _is_music_file(file_name: String) -> bool:
    return MUSIC_EXTENSIONS.has(file_name.get_extension().to_lower())


func _music_path(track_id: String) -> String:
    if not track_id.begins_with("file:"):
        return ""
    return "%s/%s" % [MUSIC_DIRECTORY, track_id.substr(5)]


func _new_wav(sample_count: int, looped: bool) -> AudioStreamWAV:
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = MIX_RATE
    stream.stereo = false
    stream.data = PackedByteArray()
    stream.data.resize(sample_count * 2)
    if looped:
        stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
        stream.loop_begin = 0
        stream.loop_end = sample_count
    return stream


func _write_sample(stream: AudioStreamWAV, index: int, value: float) -> void:
    var sample := int(clampf(value, -1.0, 1.0) * 32767.0)
    stream.data.encode_s16(index * 2, sample)


func _build_music(variant: int) -> AudioStreamWAV:
    var duration := 8.0
    var sample_count := int(MIX_RATE * duration)
    var stream := _new_wav(sample_count, true)
    var roots: Array = [110.0, 130.81, 98.0, 146.83]
    var ratios: Array = [1.0, 1.5, 2.0, 1.5]
    if variant == 1:
        roots = [98.0, 116.54, 130.81, 87.31]
        ratios = [1.0, 1.25, 1.5, 2.0]
    for index in range(sample_count):
        var time := float(index) / float(MIX_RATE)
        var chord_index := int(time / 2.0) % 4
        var local_time := fmod(time, 2.0)
        var root := float(roots[chord_index])
        var ratio := float(ratios[int(local_time * 2.0) % 4])
        var envelope := minf(local_time * 3.0, 1.0) * minf((2.0 - local_time) * 3.0, 1.0)
        var edge := minf(time / 0.08, (duration - time) / 0.08)
        var value := sin(TAU * root * time) * 0.10
        value += sin(TAU * root * 1.5 * time) * 0.045
        value += sin(TAU * root * ratio * time) * 0.035
        value *= (0.72 + 0.28 * envelope) * clampf(edge, 0.0, 1.0)
        _write_sample(stream, index, value)
    return stream


func _build_fireplace() -> AudioStreamWAV:
    var sample_count := int(MIX_RATE * 4.0)
    var stream := _new_wav(sample_count, true)
    _rng.seed = 1103
    var smoothed := 0.0
    for index in range(sample_count):
        var white := _rng.randf_range(-1.0, 1.0)
        smoothed = lerpf(smoothed, white, 0.08)
        var time := float(index) / float(MIX_RATE)
        var crackle := 0.0
        if _rng.randf() < 0.002:
            crackle = _rng.randf_range(-0.65, 0.65)
        var value := smoothed * 0.12 + sin(PI * 2.0 * 55.0 * time) * 0.012 + crackle
        _write_sample(stream, index, value)
    return stream


func _build_room() -> AudioStreamWAV:
    var sample_count := int(MIX_RATE * 4.0)
    var stream := _new_wav(sample_count, true)
    _rng.seed = 2207
    var brown := 0.0
    for index in range(sample_count):
        brown = clampf(brown * 0.995 + _rng.randf_range(-1.0, 1.0) * 0.02, -1.0, 1.0)
        var time := float(index) / float(MIX_RATE)
        var value := brown * 0.035 + sin(PI * 2.0 * 42.0 * time) * 0.004
        _write_sample(stream, index, value)
    return stream


func _build_step() -> AudioStreamWAV:
    var sample_count := int(MIX_RATE * 0.24)
    var stream := _new_wav(sample_count, false)
    _rng.seed = 3301
    for index in range(sample_count):
        var time := float(index) / float(MIX_RATE)
        var envelope := exp(-time * 18.0)
        var noise := _rng.randf_range(-1.0, 1.0) * 0.22
        var thump := sin(PI * 2.0 * 90.0 * time) * 0.32
        _write_sample(stream, index, (noise + thump) * envelope)
    return stream


func _build_door() -> AudioStreamWAV:
    var sample_count := int(MIX_RATE * 0.85)
    var stream := _new_wav(sample_count, false)
    _rng.seed = 4409
    for index in range(sample_count):
        var time := float(index) / float(MIX_RATE)
        var progress := time / 0.85
        var envelope := sin(PI * progress)
        var creak_frequency := 170.0 + sin(progress * PI * 3.0) * 65.0
        var creak := sin(PI * 2.0 * creak_frequency * time) * 0.16
        var noise := _rng.randf_range(-1.0, 1.0) * 0.045
        _write_sample(stream, index, (creak + noise) * envelope)
    return stream


func _build_bell() -> AudioStreamWAV:
    var sample_count := int(MIX_RATE * 1.8)
    var stream := _new_wav(sample_count, false)
    for index in range(sample_count):
        var time := float(index) / float(MIX_RATE)
        var envelope := exp(-time * 2.8)
        var value := sin(PI * 2.0 * 660.0 * time) * 0.24
        value += sin(PI * 2.0 * 990.0 * time) * 0.12
        value += sin(PI * 2.0 * 1320.0 * time) * 0.06
        _write_sample(stream, index, value * envelope)
    return stream


func _prepare_music_loop(stream: AudioStream) -> void:
    if stream is AudioStreamWAV:
        var wav := stream as AudioStreamWAV
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = maxi(1, int(wav.get_length() * float(wav.mix_rate)))
    elif stream is AudioStreamOggVorbis:
        (stream as AudioStreamOggVorbis).loop = true
    elif stream is AudioStreamMP3:
        (stream as AudioStreamMP3).loop = true


func _get_music_stream() -> AudioStream:
    if not _music_enabled or _music_track == "sessiz":
        return null
    var cache_key := "music:%s" % _music_track
    if _streams.has(cache_key):
        var cached: AudioStream = _streams[cache_key]
        return cached
    var stream: AudioStream = null
    if _music_track == "saray":
        stream = _build_music(0)
    elif _music_track == "koridor":
        stream = _build_music(1)
    elif _music_track.begins_with("file:"):
        var path := _music_path(_music_track)
        if ResourceLoader.exists(path):
            stream = load(path) as AudioStream
            if stream != null:
                _prepare_music_loop(stream)
        else:
            push_warning("Müzik dosyası bulunamadı: %s" % path)
    if stream == null:
        return null
    _streams[cache_key] = stream
    return stream


func _get_stream(sound_name: String) -> AudioStream:
    if sound_name == "music":
        return _get_music_stream()
    if _streams.has(sound_name):
        var cached: AudioStream = _streams[sound_name]
        return cached
    var stream: AudioStream
    match sound_name:
        "fireplace":
            stream = _build_fireplace()
        "room":
            stream = _build_room()
        "step":
            stream = _build_step()
        "door":
            stream = _build_door()
        "bell":
            stream = _build_bell()
        _:
            return null
    _streams[sound_name] = stream
    return stream


func _sync_music() -> void:
    if not _players.has("music"):
        return
    var player: AudioStreamPlayer = _players["music"]
    if not _music_enabled or _music_track == "sessiz":
        player.stop()
        _active_music_track = ""
        return
    var stream := _get_music_stream()
    if stream == null:
        player.stop()
        _active_music_track = ""
        return
    if _active_music_track == _music_track and player.playing and player.stream == stream:
        return
    player.stop()
    player.stream = stream
    player.play()
    _active_music_track = _music_track


func _play_loop(sound_name: String) -> void:
    if sound_name == "music":
        _sync_music()
        return
    if not _players.has(sound_name):
        return
    var player: AudioStreamPlayer = _players[sound_name]
    var stream := _get_stream(sound_name)
    if stream == null:
        return
    player.stop()
    player.stream = stream
    player.play()


func play_music(enabled: bool) -> void:
    _music_enabled = enabled
    if _music_started:
        _sync_music()


func play_fireplace(enabled: bool) -> void:
    if enabled == _fireplace_enabled:
        return
    _fireplace_enabled = enabled
    if not _players.has("fireplace"):
        return
    var player: AudioStreamPlayer = _players["fireplace"]
    if enabled:
        _play_loop("fireplace")
    else:
        player.stop()


func play_room_ambience(enabled: bool) -> void:
    if enabled == _room_enabled:
        return
    _room_enabled = enabled
    if not _players.has("room"):
        return
    var player: AudioStreamPlayer = _players["room"]
    if enabled:
        _play_loop("room")
    else:
        player.stop()


func play_step() -> void:
    _play_one_shot("step")


func play_door() -> void:
    _play_one_shot("door")


func play_bell() -> void:
    _play_one_shot("bell")


func _play_one_shot(sound_name: String) -> void:
    if not _players.has(sound_name):
        return
    var player: AudioStreamPlayer = _players[sound_name]
    var stream := _get_stream(sound_name)
    if stream == null:
        return
    player.stop()
    player.stream = stream
    player.play()


func stop_all() -> void:
    _fireplace_enabled = false
    _room_enabled = false
    _music_enabled = false
    _active_music_track = ""
    for player in _players.values():
        var audio_player: AudioStreamPlayer = player
        audio_player.stop()
