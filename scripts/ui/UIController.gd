extends Control

## HUD ve bütün metin tabanlı uygulama panellerini yönetir.

signal sultan_travel_requested(sultan_id: int)

const PERIOD_KEYS = ["", "kurulus", "yukselme", "duraklama", "gerileme", "dagilma"]
const PERIOD_LABELS = {
    "": "Tümü",
    "kurulus": "Kuruluş",
    "yukselme": "Yükselme",
    "duraklama": "Duraklama",
    "gerileme": "Gerileme",
    "dagilma": "Dağılma / Islahat"
}
const QUIZ_MODES = ["mekana_bilgi", "bilgi_mekana"]
const QUIZ_FILTERS = ["tumu", "due", "period", "noted"]

var _game_manager: Node
var _loci: Node
var _audio: Node
var _day_night: Node
var _panels: Dictionary = {}
var _current_panel: String = ""

var _phase_label: Label
var _hud_hint: Label
var _crosshair: ColorRect
var _pomodoro_label: Label

var _loci_anchor: String = ""
var _loci_keyword: LineEdit
var _loci_note: TextEdit
var _loci_status: Label

var _desk_period: OptionButton
var _desk_progress: Label
var _desk_focus: SpinBox
var _desk_break: SpinBox

var _quiz_mode: OptionButton
var _quiz_filter: OptionButton
var _quiz_period: OptionButton
var _quiz_question: Label
var _quiz_answer: Label
var _quiz_input: LineEdit
var _quiz_show_button: Button
var _quiz_eval_buttons: Array = []
var _quiz_question_data: Dictionary = {}

var _pomodoro_active: bool = false
var _pomodoro_phase: String = "focus"
var _pomodoro_remaining: float = 0.0
var _pomodoro_focus_seconds: float = 1500.0
var _pomodoro_break_seconds: float = 300.0
var _pause_status: Label
var _music_track_ids: Array = []


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    add_to_group("ui_controller")
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _game_manager = get_node_or_null("/root/GameManager")
    _loci = get_node_or_null("/root/LociManager")
    _audio = get_node_or_null("/root/AudioManager")
    _day_night = get_node_or_null("/root/DayNightController")
    _build_hud()
    _build_panels()
    _connect_services()
    _update_phase_label()
    call_deferred("_bind_player")


func _connect_services() -> void:
    if _game_manager != null:
        _game_manager.connect(
            "quick_switch_requested", Callable(self, "_on_quick_switch_requested")
        )
        _game_manager.connect("recall_requested", Callable(self, "_on_recall_requested"))
        _game_manager.connect("pause_requested", Callable(self, "_on_pause_requested"))
        _game_manager.connect("settings_changed", Callable(self, "_on_settings_changed"))
    if _loci != null:
        _loci.connect("loci_changed", Callable(self, "_on_loci_changed"))
        _loci.connect("records_reset", Callable(self, "_on_records_reset"))
    if _day_night != null:
        _day_night.connect("phase_changed", Callable(self, "_on_phase_changed"))


func _bind_player() -> void:
    var players := get_tree().get_nodes_in_group("player")
    if players.is_empty():
        return
    bind_player(players[0])


func bind_player(player: Node) -> void:
    if player == null or not player.has_signal("interaction_hint_changed"):
        return
    if not player.is_connected(
        "interaction_hint_changed", Callable(self, "_on_interaction_hint_changed")
    ):
        player.connect("interaction_hint_changed", Callable(self, "_on_interaction_hint_changed"))


func _build_hud() -> void:
    var hud := PanelContainer.new()
    hud.name = "Hud"
    hud.position = Vector2(16.0, 16.0)
    hud.custom_minimum_size = Vector2(410.0, 0.0)
    hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(hud)
    var box := VBoxContainer.new()
    hud.add_child(box)
    _add_label(box, "Osmanlı Hafıza Sarayı", 20)
    _phase_label = _add_label(box, "Sabah", 16)
    _add_label(box, "WASD: Hareket   E: Etkileşim   Tab: İndeks   Q: Test", 12)

    _pomodoro_label = Label.new()
    _pomodoro_label.name = "PomodoroGostergesi"
    _pomodoro_label.anchor_left = 1.0
    _pomodoro_label.anchor_right = 1.0
    _pomodoro_label.offset_left = -290.0
    _pomodoro_label.offset_right = -16.0
    _pomodoro_label.offset_top = 16.0
    _pomodoro_label.offset_bottom = 52.0
    _pomodoro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _pomodoro_label.add_theme_font_size_override("font_size", 20)
    _pomodoro_label.visible = false
    add_child(_pomodoro_label)

    _hud_hint = Label.new()
    _hud_hint.name = "EtkilesimIpucu"
    _hud_hint.anchor_left = 0.5
    _hud_hint.anchor_right = 0.5
    _hud_hint.anchor_top = 1.0
    _hud_hint.anchor_bottom = 1.0
    _hud_hint.offset_left = -280.0
    _hud_hint.offset_right = 280.0
    _hud_hint.offset_top = -104.0
    _hud_hint.offset_bottom = -60.0
    _hud_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _hud_hint.add_theme_font_size_override("font_size", 20)
    add_child(_hud_hint)

    _crosshair = ColorRect.new()
    _crosshair.name = "Crosshair"
    _crosshair.anchor_left = 0.5
    _crosshair.anchor_right = 0.5
    _crosshair.anchor_top = 0.5
    _crosshair.anchor_bottom = 0.5
    _crosshair.offset_left = -2.0
    _crosshair.offset_right = 2.0
    _crosshair.offset_top = -2.0
    _crosshair.offset_bottom = 2.0
    _crosshair.color = Color(1.0, 1.0, 1.0, 0.85)
    _crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_crosshair)


func _build_panels() -> void:
    _panels["loci"] = _create_panel("LociPanel", "Loci ve Kişisel Not", 680.0, 570.0, true)
    _panels["desk"] = _create_panel("DeskPanel", "Çalışma Merkezi", 650.0, 590.0, true)
    _panels["quiz"] = _create_panel("QuizPanel", "Hafıza Testi", 700.0, 610.0, true)
    _panels["index"] = _create_panel("IndexPanel", "Sultan İndeksi / Hızlı Geçiş", 780.0, 630.0)
    _panels["pause"] = _create_panel("PausePanel", "Duraklatma / Ayarlar", 640.0, 680.0, true)


func _create_panel(
    panel_name: String, title: String, width: float, height: float, scrollable: bool = false
) -> Dictionary:
    var center := CenterContainer.new()
    center.name = panel_name
    center.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(width, height)
    center.add_child(panel)
    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 18)
    margin.add_theme_constant_override("margin_right", 18)
    margin.add_theme_constant_override("margin_top", 18)
    margin.add_theme_constant_override("margin_bottom", 18)
    panel.add_child(margin)
    var vertical := VBoxContainer.new()
    margin.add_child(vertical)
    var heading := Label.new()
    heading.text = title
    heading.add_theme_font_size_override("font_size", 24)
    vertical.add_child(heading)
    var content := VBoxContainer.new()
    content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if scrollable:
        content.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
        var scroll := ScrollContainer.new()
        scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
        scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        vertical.add_child(scroll)
        scroll.add_child(content)
    else:
        vertical.add_child(content)
    center.visible = false
    return {"root": center, "content": content}


func _add_label(parent: Container, text: String, font_size: int = 18) -> Label:
    var label := Label.new()
    label.text = text
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.add_theme_font_size_override("font_size", font_size)
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(label)
    return label


func _add_button(parent: Container, text: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.pressed.connect(callback)
    parent.add_child(button)
    return button


func _add_option(parent: Container, items: Array, callback: Callable) -> OptionButton:
    var option := OptionButton.new()
    for item in items:
        option.add_item(str(item))
    option.item_selected.connect(callback)
    parent.add_child(option)
    return option


func _add_spin(
    parent: Container, text: String, value: float, minimum: float, maximum: float, step: float = 1.0
) -> SpinBox:
    var row := HBoxContainer.new()
    parent.add_child(row)
    var label := Label.new()
    label.text = text
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(label)
    var spin := SpinBox.new()
    spin.min_value = minimum
    spin.max_value = maximum
    spin.step = step
    spin.value = value
    spin.custom_minimum_size = Vector2(100.0, 0.0)
    row.add_child(spin)
    return spin


func _add_close(parent: Container) -> void:
    var row := HBoxContainer.new()
    parent.add_child(row)
    _add_button(row, "Kapat", Callable(self, "close_panels"))


func _clear_content(content: VBoxContainer) -> void:
    for child in content.get_children():
        content.remove_child(child)
        child.queue_free()


func _show_panel(panel_key: String) -> void:
    for key in _panels:
        var root: CenterContainer = _panels[key]["root"]
        root.visible = str(key) == panel_key
    _current_panel = panel_key
    _crosshair.visible = false
    _hud_hint.visible = false
    get_tree().paused = panel_key == "pause"
    if _game_manager != null:
        _game_manager.call("set_ui_open", true)


func close_panels() -> void:
    for key in _panels:
        var root: CenterContainer = _panels[key]["root"]
        root.visible = false
    _current_panel = ""
    if is_instance_valid(_crosshair):
        _crosshair.visible = true
    if is_instance_valid(_hud_hint):
        _hud_hint.visible = true
    get_tree().paused = false
    if _game_manager != null:
        _game_manager.call("set_ui_open", false)


func open_loci(anchor_id: String) -> void:
    _loci_anchor = anchor_id
    var content: VBoxContainer = _panels["loci"]["content"]
    _clear_content(content)
    var record: Dictionary = _loci.call("get_record", anchor_id)
    var sultan: Dictionary = _loci.call("get_sultan_for_anchor", anchor_id)
    if sultan.is_empty():
        _add_label(content, "Çalışma Odası Loci", 24)
        _add_label(
            content,
            "Genel çalışma hedefini veya kendi anahtar notunu buraya sabitleyebilirsin.",
            18
        )
    else:
        _add_label(content, str(sultan.get("name", "")), 24)
        _add_label(content, str(sultan.get("epithet", "")), 18)
        _add_label(
            content,
            (
                "Saltanat: %s | Dönem: %s"
                % [str(sultan.get("reign", "")), _period_label(str(sultan.get("period", "")))]
            ),
            16
        )
        _add_label(content, str(sultan.get("summary", "")), 18)
        var description := "Portre, tuğra ve unvan kartı."
        if anchor_id.ends_with("_left"):
            description = str(sultan.get("left_desc", ""))
        elif anchor_id.ends_with("_right"):
            description = str(sultan.get("right_desc", ""))
        _add_label(content, "Eser kartı: %s" % description, 16)
    _loci_status = _add_label(content, "Durum: %s" % _status_text(record), 16)
    _add_label(content, "Anahtar kelime", 16)
    _loci_keyword = LineEdit.new()
    _loci_keyword.text = str(record.get("keyword", ""))
    content.add_child(_loci_keyword)
    _add_label(content, "Hikâye / çağrışım notu", 16)
    _loci_note = TextEdit.new()
    _loci_note.text = str(record.get("note", ""))
    _loci_note.custom_minimum_size = Vector2(0.0, 130.0)
    content.add_child(_loci_note)
    _add_button(content, "Notu Kaydet", Callable(self, "_save_loci_note"))
    _add_button(content, "Hafıza Testini Aç", Callable(self, "open_quiz"))
    _add_close(content)
    _show_panel("loci")


func _save_loci_note() -> void:
    if _loci == null or _loci_anchor.is_empty() or _loci_keyword == null or _loci_note == null:
        return
    _loci.call("set_note", _loci_anchor, _loci_keyword.text, _loci_note.text)
    var record: Dictionary = _loci.call("get_record", _loci_anchor)
    if _loci_status != null:
        _loci_status.text = "Durum: %s" % _status_text(record)


func _status_text(record: Dictionary) -> String:
    if _loci == null:
        return "Boş"
    return str(_loci.call("get_status_label", int(record.get("status", 0))))


func open_desk() -> void:
    var content: VBoxContainer = _panels["desk"]["content"]
    _clear_content(content)
    _add_label(content, "Dönem bazlı Loci ilerlemesi", 20)
    var period_items: Array = []
    for key in PERIOD_KEYS:
        period_items.append(PERIOD_LABELS[key])
    _desk_period = _add_option(content, period_items, Callable(self, "_on_desk_period_selected"))
    _desk_period.select(0)
    _desk_progress = _add_label(content, "", 16)
    _update_desk_progress("")
    _add_button(content, "Quiz / Tekrar Başlat", Callable(self, "open_quiz"))
    _add_label(content, "Pomodoro", 20)
    _desk_focus = _add_spin(
        content, "Odak süresi (dakika)", float(_setting("pomodoro_focus_minutes", 25.0)), 1.0, 120.0
    )
    _desk_break = _add_spin(
        content, "Mola süresi (dakika)", float(_setting("pomodoro_break_minutes", 5.0)), 1.0, 60.0
    )
    _desk_focus.value_changed.connect(_on_pomodoro_focus_changed)
    _desk_break.value_changed.connect(_on_pomodoro_break_changed)
    _add_button(content, "Pomodoro Başlat", Callable(self, "_start_pomodoro_from_desk"))
    _add_button(content, "Pomodoroyu Durdur", Callable(self, "stop_pomodoro"))
    _add_label(content, "Işık önayarı", 18)
    for key in ["otomatik", "sabah", "gunduz", "aksamustu", "gece"]:
        var text := "Otomatik" if key == "otomatik" else _period_label(key)
        if key == "gunduz":
            text = "Gündüz"
        elif key == "aksamustu":
            text = "Akşamüstü"
        _add_button(content, text, Callable(self, "_set_light_preset").bind(key))
    _add_close(content)
    _show_panel("desk")


func _on_desk_period_selected(index: int) -> void:
    var key := str(PERIOD_KEYS[clampi(index, 0, PERIOD_KEYS.size() - 1)])
    _update_desk_progress(key)


func _update_desk_progress(period: String) -> void:
    if _desk_progress == null or _loci == null:
        return
    var progress: Dictionary = _loci.call("get_progress", period)
    _desk_progress.text = (
        "Öğrenilen: %d/%d | Yüzde: %.1f"
        % [
            int(progress.get("learned", 0)),
            int(progress.get("total", 0)),
            float(progress.get("percent", 0.0))
        ]
    )


func _set_light_preset(key: String) -> void:
    if _game_manager != null:
        _game_manager.call("set_setting", "light_preset", key)
    if key != "otomatik" and _day_night != null:
        _day_night.call("set_phase", key, false)


func _start_pomodoro_from_desk() -> void:
    if _desk_focus == null or _desk_break == null:
        return
    start_pomodoro(_desk_focus.value, _desk_break.value)


func start_pomodoro(focus_minutes: float, break_minutes: float) -> void:
    if _game_manager != null:
        _game_manager.call("set_setting", "pomodoro_focus_minutes", focus_minutes)
        _game_manager.call("set_setting", "pomodoro_break_minutes", break_minutes)
    _pomodoro_focus_seconds = maxf(60.0, focus_minutes * 60.0)
    _pomodoro_break_seconds = maxf(60.0, break_minutes * 60.0)
    _pomodoro_phase = "focus"
    _pomodoro_remaining = _pomodoro_focus_seconds
    _pomodoro_active = true
    _pomodoro_label.visible = true
    _update_pomodoro_label()
    close_panels()


func stop_pomodoro() -> void:
    _pomodoro_active = false
    _pomodoro_remaining = 0.0
    if _pomodoro_label != null:
        _pomodoro_label.visible = false


func _process(delta: float) -> void:
    if not _pomodoro_active:
        return
    _pomodoro_remaining = maxf(0.0, _pomodoro_remaining - delta)
    if _pomodoro_remaining > 0.0:
        _update_pomodoro_label()
        return
    if _audio != null:
        _audio.call("play_bell")
    if _pomodoro_phase == "focus":
        _pomodoro_phase = "break"
        _pomodoro_remaining = _pomodoro_break_seconds
        _update_pomodoro_label()
    else:
        _pomodoro_active = false
        _pomodoro_label.text = "Pomodoro tamamlandı"


func _update_pomodoro_label() -> void:
    if _pomodoro_label == null:
        return
    var minutes := int(_pomodoro_remaining / 60.0)
    var seconds := int(_pomodoro_remaining) % 60
    var prefix := "Odak" if _pomodoro_phase == "focus" else "Mola"
    _pomodoro_label.text = "%s %02d:%02d" % [prefix, minutes, seconds]


func open_quiz() -> void:
    var content: VBoxContainer = _panels["quiz"]["content"]
    _clear_content(content)
    _quiz_eval_buttons.clear()
    _quiz_question_data = {}
    _add_label(content, "Soru modu", 16)
    _quiz_mode = _add_option(
        content,
        ["Mekân → Bilgi", "Bilgi → Mekân"],
        Callable(self, "_on_quiz_option_selected").bind("mode")
    )
    _add_label(content, "Filtre", 16)
    _quiz_filter = _add_option(
        content,
        ["Tümü", "Vakti Gelenler", "Döneme Göre", "Sadece Not Eklenenler"],
        Callable(self, "_on_quiz_option_selected").bind("filter")
    )
    _add_label(content, "Dönem", 16)
    var period_items: Array = []
    for key in PERIOD_KEYS:
        period_items.append(PERIOD_LABELS[key])
    _quiz_period = _add_option(
        content, period_items, Callable(self, "_on_quiz_option_selected").bind("period")
    )
    _quiz_question = _add_label(content, "Soru Hazırla düğmesine basarak başla.", 18)
    _quiz_answer = _add_label(content, "", 16)
    _add_label(content, "Cevabın", 16)
    _quiz_input = LineEdit.new()
    content.add_child(_quiz_input)
    _add_button(content, "Soru Hazırla", Callable(self, "_prepare_quiz_question"))
    _quiz_show_button = _add_button(content, "Cevabı Göster", Callable(self, "_show_quiz_answer"))
    _quiz_show_button.disabled = true
    for item in [["Tekrar", "tekrar"], ["Zor", "zor"], ["Biliyorum", "biliyorum"]]:
        var button := _add_button(
            content, str(item[0]), Callable(self, "_evaluate_quiz").bind(str(item[1]))
        )
        button.disabled = true
        _quiz_eval_buttons.append(button)
    _add_close(content)
    _show_panel("quiz")
    _prepare_quiz_question()


func _prepare_quiz_question() -> void:
    if _loci == null:
        return
    var candidates := _get_quiz_candidates()
    if candidates.is_empty():
        _quiz_question_data = {}
        _quiz_question.text = "Bu filtrede uygun Loci bulunamadı."
        _quiz_answer.text = ""
        _quiz_show_button.disabled = true
        _set_quiz_eval_enabled(false)
        return
    _quiz_question_data = candidates[randi() % candidates.size()]
    var sultan: Dictionary = _quiz_question_data["sultan"]
    var anchor_id := str(_quiz_question_data["anchor_id"])
    var suffix := str(_loci.call("get_suffix_label", anchor_id))
    var mode := _quiz_option_key(_quiz_mode, QUIZ_MODES)
    if mode == "mekana_bilgi":
        _quiz_question.text = (
            "Konum: %s (%s)\nBu Loci'nin padişahını ve saltanat yıllarını yaz."
            % [suffix, anchor_id]
        )
        _quiz_question_data["expected"] = (
            "%s | %s" % [str(sultan.get("name", "")), str(sultan.get("reign", ""))]
        )
    else:
        _quiz_question.text = (
            "%s\n%s\nBu olayın padişahını ve Loci duvarını yaz."
            % [str(sultan.get("name", "")), str(sultan.get("summary", ""))]
        )
        _quiz_question_data["expected"] = "%s | %s" % [str(sultan.get("name", "")), suffix]
    _quiz_answer.text = ""
    _quiz_input.text = ""
    _quiz_show_button.disabled = false
    _set_quiz_eval_enabled(false)


func _show_quiz_answer() -> void:
    if _quiz_question_data.is_empty():
        return
    _quiz_answer.text = "Cevap: %s" % str(_quiz_question_data.get("expected", ""))
    _quiz_show_button.disabled = true
    _set_quiz_eval_enabled(true)


func _evaluate_quiz(result: String) -> void:
    if _quiz_question_data.is_empty() or _loci == null:
        return
    var anchor_id := str(_quiz_question_data["anchor_id"])
    _loci.call("review", anchor_id, result)
    var record: Dictionary = _loci.call("get_record", anchor_id)
    _quiz_answer.text = (
        "Kayıt: %s | Sonraki tekrar: %s"
        % [_status_text(record), str(record.get("next_review", ""))]
    )
    _set_quiz_eval_enabled(false)


func _get_quiz_candidates() -> Array:
    var candidates: Array = []
    var due: Array = _loci.call("get_due_anchor_ids")
    var filter_key := _quiz_option_key(_quiz_filter, QUIZ_FILTERS)
    var period_key := _quiz_option_key(_quiz_period, PERIOD_KEYS)
    var values: Variant = _loci.get("sultans")
    var sultans: Array = []
    if typeof(values) == TYPE_ARRAY:
        sultans = values
    for item in sultans:
        var sultan: Dictionary = item
        if not period_key.is_empty() and str(sultan.get("period", "")) != period_key:
            continue
        var code := str(sultan.get("code", ""))
        for suffix in ["portrait", "left", "right"]:
            var anchor_id := "%s_%s" % [code, suffix]
            if filter_key == "due" and not due.has(anchor_id):
                continue
            var record: Dictionary = _loci.call("get_record", anchor_id)
            if (
                filter_key == "noted"
                and int(record.get("status", 0)) == 0
                and str(record.get("keyword", "")).is_empty()
                and str(record.get("note", "")).is_empty()
            ):
                continue
            candidates.append({"anchor_id": anchor_id, "sultan": sultan})
    if period_key.is_empty():
        var study_record: Dictionary = _loci.call("get_record", "study_niche_L2")
        var include_study := true
        if filter_key == "due" and not due.has("study_niche_L2"):
            include_study = false
        if (
            filter_key == "noted"
            and int(study_record.get("status", 0)) == 0
            and str(study_record.get("keyword", "")).is_empty()
            and str(study_record.get("note", "")).is_empty()
        ):
            include_study = false
        if include_study:
            candidates.append(
                {
                    "anchor_id": "study_niche_L2",
                    "sultan":
                    {
                        "name": "Çalışma Odası",
                        "epithet": "Genel çalışma Loci",
                        "reign": "Genel hedef",
                        "summary": "Çalışma odasındaki not ve çağrışım Loci'si.",
                        "period": ""
                    }
                }
            )
    return candidates


func _quiz_option_key(option: OptionButton, keys: Array) -> String:
    if option == null:
        return str(keys[0])
    return str(keys[clampi(option.selected, 0, keys.size() - 1)])


func _on_quiz_option_selected(_index: int, option: String) -> void:
    if option == "mode":
        _quiz_answer.text = ""
        _quiz_show_button.disabled = true
        _set_quiz_eval_enabled(false)
    else:
        _prepare_quiz_question()


func _set_quiz_eval_enabled(enabled: bool) -> void:
    for button in _quiz_eval_buttons:
        var quiz_button: Button = button
        quiz_button.disabled = not enabled


func open_index() -> void:
    var content: VBoxContainer = _panels["index"]["content"]
    _clear_content(content)
    _add_label(content, "Beş döneme göre 36 padişah; 108 Sultan Loci + çalışma odası", 18)
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(0.0, 410.0)
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.add_child(scroll)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(list)
    var values: Variant = _loci.get("sultans")
    var sultans: Array = []
    if typeof(values) == TYPE_ARRAY:
        sultans = values
    for period_key in ["kurulus", "yukselme", "duraklama", "gerileme", "dagilma"]:
        _add_label(list, _period_label(period_key), 20)
        for item in sultans:
            var sultan: Dictionary = item
            if str(sultan.get("period", "")) != period_key:
                continue
            var code := str(sultan.get("code", ""))
            var portrait: Dictionary = _loci.call("get_record", "%s_portrait" % code)
            var left: Dictionary = _loci.call("get_record", "%s_left" % code)
            var right: Dictionary = _loci.call("get_record", "%s_right" % code)
            var row := HBoxContainer.new()
            list.add_child(row)
            var info := Label.new()
            info.text = (
                "%s | P: %s | Sol: %s | Sağ: %s"
                % [
                    str(sultan.get("name", "")),
                    _status_text(portrait),
                    _status_text(left),
                    _status_text(right)
                ]
            )
            info.add_theme_font_size_override("font_size", 14)
            info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            row.add_child(info)
            _add_button(
                row, "Git", Callable(self, "_request_sultan_travel").bind(int(sultan.get("id", 0)))
            )
    _add_close(content)
    _show_panel("index")


func _request_sultan_travel(sultan_id: int) -> void:
    close_panels()
    var players := get_tree().get_nodes_in_group("player")
    if not players.is_empty() and players[0].has_method("teleport_to_sultan"):
        players[0].call("teleport_to_sultan", sultan_id)
    else:
        sultan_travel_requested.emit(sultan_id)


func open_pause() -> void:
    var content: VBoxContainer = _panels["pause"]["content"]
    _clear_content(content)
    _add_button(content, "Devam Et", Callable(self, "close_panels"))
    var sensitivity := _add_spin(
        content, "Fare hassasiyeti", float(_setting("mouse_sensitivity", 1.0)), 0.1, 3.0, 0.1
    )
    sensitivity.value_changed.connect(_on_sensitivity_changed)
    var fov := _add_spin(content, "FOV", float(_setting("fov", 60.0)), 60.0, 110.0, 1.0)
    fov.value_changed.connect(_on_fov_changed)
    _add_label(content, "Arka plan müziği", 18)
    var music_option := _add_option(content, [], Callable(self, "_on_music_track_selected"))
    _music_track_ids.clear()
    if _audio != null:
        var tracks: Array = _audio.call("get_music_tracks")
        for track in tracks:
            var track_data: Dictionary = track
            var track_id := str(track_data.get("id", "sessiz"))
            _music_track_ids.append(track_id)
            music_option.add_item(str(track_data.get("label", track_id)))
    if _music_track_ids.is_empty():
        _music_track_ids = ["saray", "koridor", "sessiz"]
        music_option.add_item("Saray Ambiyansı")
        music_option.add_item("Koridor Ezgisi")
        music_option.add_item("Sessiz")
    var current_track := str(_setting("music_track", "saray"))
    var music_index := _music_track_ids.find(current_track)
    music_option.select(maxi(0, music_index))
    var music_enabled := CheckBox.new()
    music_enabled.text = "Arka plan müziğini çal"
    music_enabled.button_pressed = bool(_setting("music_enabled", true))
    music_enabled.toggled.connect(_on_music_enabled_toggled)
    content.add_child(music_enabled)
    var master := _add_spin(
        content, "Ana ses", float(_setting("master_volume", 0.8)), 0.0, 1.0, 0.05
    )
    master.value_changed.connect(_on_master_volume_changed)
    var music := _add_spin(
        content, "Müzik sesi", float(_setting("music_volume", 0.45)), 0.0, 1.0, 0.05
    )
    music.value_changed.connect(_on_music_volume_changed)
    var ambience := _add_spin(
        content, "Ortam / ambiyans", float(_setting("ambience_volume", 0.55)), 0.0, 1.0, 0.05
    )
    ambience.value_changed.connect(_on_ambience_volume_changed)
    var footsteps := _add_spin(
        content, "Yürüme adımları", float(_setting("footstep_volume", 0.70)), 0.0, 1.0, 0.05
    )
    footsteps.value_changed.connect(_on_footstep_volume_changed)
    var fireplace := _add_spin(
        content, "Şömine sesi", float(_setting("fireplace_volume", 0.55)), 0.0, 1.0, 0.05
    )
    fireplace.value_changed.connect(_on_fireplace_volume_changed)
    var effects := _add_spin(
        content, "Kapı ve zil efektleri", float(_setting("effects_volume", 0.70)), 0.0, 1.0, 0.05
    )
    effects.value_changed.connect(_on_effects_volume_changed)
    var mute := CheckBox.new()
    mute.text = "Sesi Kapat"
    mute.button_pressed = bool(_setting("muted", false))
    mute.toggled.connect(_on_mute_toggled)
    content.add_child(mute)
    var fullscreen := CheckBox.new()
    fullscreen.text = "Tam Ekran"
    fullscreen.button_pressed = bool(_setting("fullscreen", false))
    fullscreen.toggled.connect(_on_fullscreen_toggled)
    content.add_child(fullscreen)
    var light_keys := ["otomatik", "sabah", "gunduz", "aksamustu", "gece"]
    var light_labels: Array = []
    for key in light_keys:
        light_labels.append("Otomatik" if key == "otomatik" else _period_label(key))
    var light_option := _add_option(
        content, light_labels, Callable(self, "_on_pause_light_selected")
    )
    light_option.select(maxi(0, light_keys.find(str(_setting("light_preset", "otomatik")))))
    var sdfgi := CheckBox.new()
    sdfgi.text = "SDFGI (Forward+)"
    sdfgi.button_pressed = bool(_setting("sdfgi_enabled", false))
    sdfgi.toggled.connect(_on_sdfgi_toggled)
    content.add_child(sdfgi)
    _add_button(content, "Ayarları Dışa Aktar", Callable(self, "_export_settings"))
    _add_button(content, "Loci Kayıtlarını Dışa Aktar", Callable(self, "_export_loci"))
    _add_button(content, "Ayarları Sıfırla", Callable(self, "_reset_settings"))
    _add_button(content, "Loci Kayıtlarını Sıfırla", Callable(self, "_reset_loci"))
    _pause_status = _add_label(content, "", 14)
    _add_close(content)
    _show_panel("pause")


func _setting(key: String, fallback: Variant) -> Variant:
    if _game_manager != null:
        return _game_manager.call("get_setting", key, fallback)
    return fallback


func _on_sensitivity_changed(value: float) -> void:
    if _game_manager != null:
        _game_manager.call("set_setting", "mouse_sensitivity", value)


func _on_fov_changed(value: float) -> void:
    if _game_manager != null:
        _game_manager.call("set_setting", "fov", value)


func _on_master_volume_changed(value: float) -> void:
    if _audio != null:
        _audio.call("set_master_volume", value)


func _on_ambience_volume_changed(value: float) -> void:
    if _audio != null:
        _audio.call("set_ambience_volume", value)


func _on_music_volume_changed(value: float) -> void:
    if _audio != null:
        _audio.call("set_music_volume", value)


func _on_footstep_volume_changed(value: float) -> void:
    if _audio != null:
        _audio.call("set_footstep_volume", value)


func _on_fireplace_volume_changed(value: float) -> void:
    if _audio != null:
        _audio.call("set_fireplace_volume", value)


func _on_effects_volume_changed(value: float) -> void:
    if _audio != null:
        _audio.call("set_effects_volume", value)


func _on_music_enabled_toggled(enabled: bool) -> void:
    if _audio != null:
        _audio.call("set_music_enabled", enabled)


func _on_music_track_selected(index: int) -> void:
    if _audio == null or index < 0 or index >= _music_track_ids.size():
        return
    _audio.call("set_music_track", str(_music_track_ids[index]))


func _on_sdfgi_toggled(enabled: bool) -> void:
    if _day_night != null:
        _day_night.call("set_sdfgi_enabled", enabled)


func _on_mute_toggled(enabled: bool) -> void:
    if _audio != null:
        _audio.call("set_muted", enabled)


func _on_fullscreen_toggled(enabled: bool) -> void:
    if _game_manager != null:
        _game_manager.call("set_setting", "fullscreen", enabled)


func _on_pause_light_selected(index: int) -> void:
    var keys := ["otomatik", "sabah", "gunduz", "aksamustu", "gece"]
    _set_light_preset(str(keys[clampi(index, 0, keys.size() - 1)]))


func _on_pomodoro_focus_changed(value: float) -> void:
    if _game_manager != null:
        _game_manager.call("set_setting", "pomodoro_focus_minutes", value)


func _on_pomodoro_break_changed(value: float) -> void:
    if _game_manager != null:
        _game_manager.call("set_setting", "pomodoro_break_minutes", value)


func _on_settings_changed(values: Dictionary) -> void:
    if not _pomodoro_active:
        _pomodoro_focus_seconds = maxf(
            60.0, float(values.get("pomodoro_focus_minutes", 25.0)) * 60.0
        )
        _pomodoro_break_seconds = maxf(
            60.0, float(values.get("pomodoro_break_minutes", 5.0)) * 60.0
        )
    if is_instance_valid(_desk_focus):
        _desk_focus.set_value_no_signal(float(values.get("pomodoro_focus_minutes", 25.0)))
    if is_instance_valid(_desk_break):
        _desk_break.set_value_no_signal(float(values.get("pomodoro_break_minutes", 5.0)))
    _update_phase_label()


func _export_settings() -> void:
    if _game_manager == null:
        return
    var success := bool(_game_manager.call("export_settings_to_file"))
    _pause_status.text = "Ayarlar dışa aktarıldı." if success else "Ayarlar dışa aktarılamadı."


func _export_loci() -> void:
    if _loci == null:
        return
    var success := bool(_loci.call("export_records_to_file"))
    _pause_status.text = (
        "Loci kayıtları dışa aktarıldı." if success else "Loci kayıtları dışa aktarılamadı."
    )


func _reset_settings() -> void:
    if _game_manager != null:
        _game_manager.call("reset_settings")
    _pause_status.text = "Ayarlar varsayılanlara döndürüldü."


func _reset_loci() -> void:
    if _loci != null:
        _loci.call("reset_records")
    _pause_status.text = "Loci kayıtları sıfırlandı."


func _on_quick_switch_requested() -> void:
    if _current_panel == "index":
        close_panels()
    else:
        open_index()


func _on_recall_requested() -> void:
    if _current_panel == "quiz":
        close_panels()
    else:
        open_quiz()


func _on_pause_requested() -> void:
    if _current_panel.is_empty():
        open_pause()
    else:
        close_panels()


func _on_interaction_hint_changed(text: String) -> void:
    if _hud_hint != null:
        _hud_hint.text = text


func _on_phase_changed(_phase: String) -> void:
    _update_phase_label()


func _update_phase_label() -> void:
    if _phase_label == null or _day_night == null:
        return
    _phase_label.text = str(_day_night.call("get_phase_label"))


func _on_loci_changed(anchor_id: String, record: Dictionary) -> void:
    if _current_panel == "loci" and anchor_id == _loci_anchor and _loci_status != null:
        _loci_status.text = "Durum: %s" % _status_text(record)
    elif _current_panel == "index":
        open_index()


func _on_records_reset() -> void:
    if _current_panel == "index":
        open_index()
    elif _current_panel == "loci" and not _loci_anchor.is_empty():
        open_loci(_loci_anchor)


func _period_label(key: String) -> String:
    if key == "sabah":
        return "Sabah"
    if key == "gunduz":
        return "Gündüz"
    if key == "aksamustu":
        return "Akşamüstü"
    if key == "gece":
        return "Gece"
    return str(PERIOD_LABELS.get(key, key))


func _exit_tree() -> void:
    if is_inside_tree():
        get_tree().paused = false
    if _game_manager != null and not _current_panel.is_empty():
        _game_manager.call("set_ui_open", false)
