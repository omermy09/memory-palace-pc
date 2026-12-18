extends Node

## Loci notları, padişah verileri ve Leitner aralıklı tekrar kayıtlarını yönetir.

signal loci_changed(anchor_id: String, record: Dictionary)
signal records_loaded
signal records_saved
signal records_reset

const SAVE_PATH := "user://loci_save.json"
const SULTANS_PATH := "res://data/sultans.json"
const STATUS_EMPTY := 0
const STATUS_ASSIGNED := 1
const STATUS_LEARNED := 2
const LEITNER_INTERVALS = [1, 3, 7, 14, 30]
const STUDY_ANCHOR_ID := "study_niche_L2"

var sultans: Array = []
var records: Dictionary = {}


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    load_sultans()
    load_records()
    var changed := false
    for anchor_id in get_all_anchor_ids():
        if not records.has(anchor_id):
            ensure_anchor(str(anchor_id))
            changed = true
    if changed:
        save_records()


func load_sultans() -> bool:
    var file := FileAccess.open(SULTANS_PATH, FileAccess.READ)
    if file == null:
        push_error("Padişah veri dosyası okunamadı: %s" % SULTANS_PATH)
        sultans = []
        return false
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) != TYPE_ARRAY:
        push_error("Padişah veri dosyası bir JSON listesi olmalı.")
        sultans = []
        return false
    sultans = parsed
    return true


func load_records() -> void:
    records.clear()
    if not FileAccess.file_exists(SAVE_PATH):
        records_loaded.emit()
        return

    var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
    if file == null:
        push_error("Loci kayıt dosyası okunamadı: %s" % SAVE_PATH)
        records_loaded.emit()
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        push_error("Loci kayıt dosyası geçerli bir JSON nesnesi değil.")
        records_loaded.emit()
        return

    var loaded: Dictionary = parsed
    # records/loci sarmalayıcılı eski kayıtları da okuyabiliyoruz.
    if loaded.has("records") and typeof(loaded["records"]) == TYPE_DICTIONARY:
        loaded = loaded["records"]
    elif loaded.has("loci") and typeof(loaded["loci"]) == TYPE_DICTIONARY:
        loaded = loaded["loci"]

    for anchor_id in loaded:
        var source: Variant = loaded[anchor_id]
        if typeof(source) != TYPE_DICTIONARY:
            continue
        var source_dictionary: Dictionary = source
        var key := str(anchor_id)
        records[key] = _normalize_record(key, source_dictionary)
    records_loaded.emit()


func _normalize_record(anchor_id: String, source: Dictionary) -> Dictionary:
    var record := _empty_record(anchor_id)
    for key in record:
        if source.has(key):
            record[key] = source[key]
    record["anchor_id"] = anchor_id
    record["keyword"] = str(record.get("keyword", ""))
    record["note"] = str(record.get("note", ""))
    record["status"] = clampi(int(record.get("status", STATUS_EMPTY)), STATUS_EMPTY, STATUS_LEARNED)
    record["review_count"] = maxi(0, int(record.get("review_count", 0)))
    record["correct_count"] = maxi(0, int(record.get("correct_count", 0)))
    record["interval_days"] = maxi(1, int(record.get("interval_days", 1)))
    record["last_reviewed"] = str(record.get("last_reviewed", ""))
    record["next_review"] = str(record.get("next_review", ""))
    return record


func _empty_record(anchor_id: String) -> Dictionary:
    return {
        "anchor_id": anchor_id,
        "keyword": "",
        "note": "",
        "status": STATUS_EMPTY,
        "review_count": 0,
        "correct_count": 0,
        "interval_days": 1,
        "last_reviewed": "",
        "next_review": ""
    }


func save_records() -> bool:
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        push_error("Loci kayıt dosyası yazılamadı: %s" % SAVE_PATH)
        return false
    file.store_string(JSON.stringify(records, "\t"))
    file.close()
    records_saved.emit()
    return true


func get_record(anchor_id: String) -> Dictionary:
    if not records.has(anchor_id):
        return _empty_record(anchor_id)
    var record: Dictionary = records[anchor_id]
    return record.duplicate(true)


func ensure_anchor(anchor_id: String) -> Dictionary:
    var is_new := not records.has(anchor_id)
    if is_new:
        records[anchor_id] = _empty_record(anchor_id)
    var record: Dictionary = records[anchor_id]
    if is_new:
        loci_changed.emit(anchor_id, record.duplicate(true))
    return record.duplicate(true)


func set_note(anchor_id: String, keyword: String, note: String) -> Dictionary:
    var record := get_record(anchor_id)
    record["keyword"] = keyword.strip_edges()
    record["note"] = note.strip_edges()
    if str(record["keyword"]).is_empty() and str(record["note"]).is_empty():
        record["status"] = STATUS_EMPTY
        record["next_review"] = ""
    elif int(record["status"]) == STATUS_EMPTY:
        record["status"] = STATUS_ASSIGNED
        record["next_review"] = _now_iso()
    records[anchor_id] = record
    save_records()
    loci_changed.emit(anchor_id, record.duplicate(true))
    return record.duplicate(true)


func get_status_label(status: int) -> String:
    match status:
        STATUS_ASSIGNED:
            return "Atandı"
        STATUS_LEARNED:
            return "Öğrenildi"
        _:
            return "Boş"


func get_suffix_label(anchor_id: String) -> String:
    if anchor_id.ends_with("_portrait"):
        return "Portre"
    if anchor_id.ends_with("_left"):
        return "Sol"
    if anchor_id.ends_with("_right"):
        return "Sağ"
    return "Çalışma Odası"


func get_sultan_by_id(sultan_id: int) -> Dictionary:
    for item in sultans:
        var sultan: Dictionary = item
        if int(sultan.get("id", -1)) == sultan_id:
            return sultan.duplicate(true)
    return {}


func get_sultan_for_anchor(anchor_id: String) -> Dictionary:
    var pieces := anchor_id.split("_")
    if pieces.is_empty() or not pieces[0].is_valid_int():
        return {}
    return get_sultan_by_id(int(pieces[0]))


func get_all_anchor_ids() -> Array:
    var anchors: Array = []
    for item in sultans:
        var sultan: Dictionary = item
        var code := str(sultan.get("code", "%02d" % int(sultan.get("id", 0))))
        for suffix in ["portrait", "left", "right"]:
            anchors.append("%s_%s" % [code, suffix])
    anchors.append(STUDY_ANCHOR_ID)
    return anchors


func get_due_anchor_ids() -> Array:
    var now := int(Time.get_unix_time_from_system())
    var due: Array = []
    for anchor_id in records:
        var record: Dictionary = records[anchor_id]
        if int(record.get("status", STATUS_EMPTY)) == STATUS_EMPTY:
            continue
        var next_review := str(record.get("next_review", ""))
        if next_review.is_empty():
            continue
        var next_timestamp := Time.get_unix_time_from_datetime_string(next_review)
        if next_timestamp <= float(now):
            due.append(str(anchor_id))
    due.sort()
    return due


func is_due(anchor_id: String) -> bool:
    return get_due_anchor_ids().has(anchor_id)


func _next_leitner_interval(current_interval: int) -> int:
    for interval in LEITNER_INTERVALS:
        if current_interval < int(interval):
            return int(interval)
    return int(LEITNER_INTERVALS[LEITNER_INTERVALS.size() - 1])


func _now_iso() -> String:
    return Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()))


func _iso_after_days(days: int) -> String:
    var timestamp := int(Time.get_unix_time_from_system()) + days * 86400
    return Time.get_datetime_string_from_unix_time(timestamp)


func review(anchor_id: String, result: String) -> Dictionary:
    var action := result.to_lower()
    if not ["tekrar", "zor", "biliyorum"].has(action):
        push_warning("Bilinmeyen değerlendirme: %s" % result)
        return get_record(anchor_id)

    var record := get_record(anchor_id)
    var old_interval := maxi(1, int(record.get("interval_days", 1)))
    record["review_count"] = int(record.get("review_count", 0)) + 1
    record["last_reviewed"] = _now_iso()

    match action:
        "tekrar":
            record["status"] = STATUS_ASSIGNED
            record["interval_days"] = 1
        "zor":
            record["status"] = STATUS_ASSIGNED
            record["interval_days"] = maxi(1, int(ceil(old_interval * 1.3)))
        "biliyorum":
            record["status"] = STATUS_LEARNED
            record["interval_days"] = _next_leitner_interval(old_interval)
            record["correct_count"] = int(record.get("correct_count", 0)) + 1

    record["next_review"] = _iso_after_days(int(record["interval_days"]))
    records[anchor_id] = record
    save_records()
    loci_changed.emit(anchor_id, record.duplicate(true))
    return record.duplicate(true)


func get_progress(period: String = "") -> Dictionary:
    var total := 0
    var learned := 0
    var assigned := 0
    for item in sultans:
        var sultan: Dictionary = item
        if not period.is_empty() and str(sultan.get("period", "")) != period:
            continue
        var code := str(sultan.get("code", "%02d" % int(sultan.get("id", 0))))
        for suffix in ["portrait", "left", "right"]:
            total += 1
            var record := get_record("%s_%s" % [code, suffix])
            match int(record.get("status", STATUS_EMPTY)):
                STATUS_ASSIGNED:
                    assigned += 1
                STATUS_LEARNED:
                    learned += 1
    if period.is_empty():
        total += 1
        match int(get_record(STUDY_ANCHOR_ID).get("status", STATUS_EMPTY)):
            STATUS_ASSIGNED:
                assigned += 1
            STATUS_LEARNED:
                learned += 1
    return {
        "total": total,
        "assigned": assigned,
        "learned": learned,
        "percent": 0.0 if total == 0 else float(learned) * 100.0 / float(total)
    }


func reset_records() -> void:
    records.clear()
    for anchor_id in get_all_anchor_ids():
        records[str(anchor_id)] = _empty_record(str(anchor_id))
    save_records()
    records_reset.emit()


func export_records() -> String:
    return JSON.stringify(records, "\t")


func export_records_to_file(path: String = "user://loci_export.json") -> bool:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        push_error("Loci kayıtları dışa aktarılamadı: %s" % path)
        return false
    file.store_string(export_records())
    file.close()
    return true
