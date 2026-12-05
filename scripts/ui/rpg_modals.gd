class_name RPGModals
extends Control
## Controller-first Alagard + Pixel UI Pack 3 modal hub for Milestone 6:
## - Inventory & Equipment (Weapons, Off-Hand, Bag Items, Live Carry Weight Bar, Drop to 3D World, Wardrobe)
## - Garrick's Blacksmith Forge (Upgrade Weapons +1..+5, Forge New Weapons/Shields/Grimoires)
## - Mira's Wildwood Alchemy (Brew Elixirs, Buy Supplies, Reinforce Max Crimson Flasks 5 -> 7)
## - Rowan's Ashenvale Bounty Board (Accept & Claim 5 Outpost Quests)

signal modal_state_changed(is_open: bool)

var _mode: String = "" # "" | "inventory" | "forge" | "alchemy" | "bounty"
var _tab_idx: int = 0
var _using_gamepad: bool = false
var _selected_entry: Dictionary = {}
var _entry_buttons: Array[Button] = []

var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _title_lbl: Label = null
var _resources_lbl: Label = null
var _tab_row: HBoxContainer = null
var _tab_buttons: Array[Button] = []
var _list_box: VBoxContainer = null
var _list_scroll: ScrollContainer = null
var _stats_lbl: Label = null
var _weight_bar: ProgressBar = null
var _weight_lbl: Label = null
var _detail_title: Label = null
var _status_badge: Label = null
var _detail_body: Label = null
var _primary_btn: Button = null
var _drop_btn: Button = null
var _close_btn: Button = null
var _hint_lbl: Label = null


func _gm() -> Node:
	return get_node_or_null("/root/GameManager")


func _am() -> Node:
	return get_node_or_null("/root/AudioManager")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()

	var gm: Node = _gm()
	if gm != null:
		if gm.has_signal("inventory_changed"):
			gm.connect("inventory_changed", _on_data_changed)
		if gm.has_signal("stats_changed"):
			gm.connect("stats_changed", _on_data_changed)
		if gm.has_signal("gold_changed"):
			gm.connect("gold_changed", func(_g: int) -> void: _on_data_changed())
		if gm.has_signal("quests_changed"):
			gm.connect("quests_changed", _on_data_changed)


func set_using_gamepad(using_pad: bool) -> void:
	_using_gamepad = using_pad
	if visible:
		_refresh_hints()


func is_modal_open() -> bool:
	return visible and not _mode.is_empty()


func get_active_mode() -> String:
	return _mode if visible else ""


func open_modal(mode: String, tab: int = 0) -> void:
	_mode = mode
	_tab_idx = tab
	_selected_entry = {}
	visible = true
	modal_state_changed.emit(true)
	var am: Node = _am()
	if am != null:
		am.call("play_ui", "popup_open", -6.0)
	if mode == "inventory":
		var gm: Node = _gm()
		if gm != null:
			gm.emit_signal("tutorial_event", "inventory_opened")
	_rebuild_all(0)


func close_modal() -> void:
	if not visible:
		return
	_mode = ""
	visible = false
	_selected_entry = {}
	get_viewport().gui_release_focus()
	var am: Node = _am()
	if am != null:
		am.call("play_ui", "popup_close", -6.0)
	modal_state_changed.emit(false)


func _on_data_changed() -> void:
	if visible:
		_refresh_header_and_stats()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		close_modal()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed and not k.echo:
			if _mode == "inventory" and k.keycode == KEY_I:
				close_modal()
				get_viewport().set_input_as_handled()
				return
			elif _mode == "inventory" and k.keycode == KEY_X:
				_on_drop_pressed()
				get_viewport().set_input_as_handled()
				return
			elif k.keycode == KEY_Q:
				_cycle_tab(-1)
				get_viewport().set_input_as_handled()
				return
			elif k.keycode == KEY_E and _tab_buttons.size() > 1:
				_cycle_tab(1)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.35:
			_using_gamepad = true
			if get_viewport().gui_get_focus_owner() == null:
				_focus_first_entry()
		return
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if not jb.pressed:
			return
		_using_gamepad = true
		match jb.button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				close_modal()
				get_viewport().set_input_as_handled()
				return
			JOY_BUTTON_LEFT_SHOULDER:
				_cycle_tab(-1)
				get_viewport().set_input_as_handled()
				return
			JOY_BUTTON_RIGHT_SHOULDER:
				_cycle_tab(1)
				get_viewport().set_input_as_handled()
				return
			JOY_BUTTON_X:
				if _mode == "inventory":
					_on_drop_pressed()
					get_viewport().set_input_as_handled()
					return
		if get_viewport().gui_get_focus_owner() == null:
			_focus_first_entry()


func _cycle_tab(step: int) -> void:
	if _tab_buttons.size() <= 1:
		return
	_tab_idx = (_tab_idx + step + _tab_buttons.size()) % _tab_buttons.size()
	var am: Node = _am()
	if am != null:
		am.call("play_ui", "cursor", -7.0, 1.06)
	_rebuild_all(0)


func _focus_first_entry() -> void:
	if not _entry_buttons.is_empty() and is_instance_valid(_entry_buttons[0]):
		_entry_buttons[0].grab_focus()
	elif _close_btn != null:
		_close_btn.grab_focus()


func _build_ui() -> void:
	theme = UIThemeFactory.get_theme()

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.03, 0.04, 0.06, 0.72)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(960, 585)
	_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_bronze_panel_style())
	center.add_child(_panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	_panel.add_child(root_box)

	# --- Top Header Bar ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root_box.add_child(top_bar)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 28)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.46))
	top_bar.add_child(_title_lbl)

	_resources_lbl = Label.new()
	_resources_lbl.add_theme_font_size_override("font_size", 17)
	_resources_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.72))
	top_bar.add_child(_resources_lbl)

	_close_btn = Button.new()
	_close_btn.text = "Close [B]"
	_close_btn.custom_minimum_size = Vector2(128, 38)
	_close_btn.add_theme_font_size_override("font_size", 17)
	_close_btn.pressed.connect(close_modal)
	top_bar.add_child(_close_btn)

	# --- Tab Row ---
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 8)
	root_box.add_child(_tab_row)

	# --- Main Split: Left List + Right Details/Stats ---
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root_box.add_child(split)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.45
	left_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_compact_hud_panel_style())
	split.add_child(left_panel)

	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.follow_focus = true
	left_panel.add_child(_list_scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	_list_scroll.add_child(_list_box)

	# Right Column: Hero Stats + Carry Weight + Selected Item Detail + Actions
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.add_theme_constant_override("separation", 10)
	split.add_child(right_col)

	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_compact_hud_panel_style())
	right_col.add_child(stats_panel)

	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 6)
	stats_panel.add_child(stats_box)

	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 15)
	_stats_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84))
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_box.add_child(_stats_lbl)

	var wt_title := Label.new()
	wt_title.text = "CARRY WEIGHT"
	wt_title.add_theme_font_size_override("font_size", 13)
	wt_title.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
	stats_box.add_child(wt_title)

	_weight_bar = ProgressBar.new()
	_weight_bar.custom_minimum_size = Vector2(0, 20)
	_weight_bar.show_percentage = false
	_weight_bar.add_theme_stylebox_override("background", UIThemeFactory.make_pixel_bar_bg(false))
	_weight_bar.add_theme_stylebox_override("fill", UIThemeFactory.make_pixel_bar_fill("stamina"))
	stats_box.add_child(_weight_bar)

	_weight_lbl = Label.new()
	_weight_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weight_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weight_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weight_lbl.add_theme_font_size_override("font_size", 12)
	_weight_bar.add_child(_weight_lbl)

	# Selected Detail Card
	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", UIThemeFactory.make_compact_hud_panel_style())
	right_col.add_child(detail_panel)

	var det_box := VBoxContainer.new()
	det_box.add_theme_constant_override("separation", 8)
	detail_panel.add_child(det_box)

	_detail_title = Label.new()
	_detail_title.add_theme_font_size_override("font_size", 20)
	_detail_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.50))
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	det_box.add_child(_detail_title)

	_status_badge = Label.new()
	_status_badge.add_theme_font_size_override("font_size", 15)
	_status_badge.add_theme_color_override("font_color", Color(0.50, 1.0, 0.58))
	_status_badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	det_box.add_child(_status_badge)

	_detail_body = Label.new()
	_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_body.add_theme_font_size_override("font_size", 15)
	_detail_body.add_theme_color_override("font_color", Color(0.90, 0.90, 0.86))
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	det_box.add_child(_detail_body)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	det_box.add_child(btn_row)

	_primary_btn = Button.new()
	_primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_primary_btn.custom_minimum_size = Vector2(0, 40)
	_primary_btn.add_theme_font_size_override("font_size", 16)
	_primary_btn.pressed.connect(_on_primary_pressed)
	btn_row.add_child(_primary_btn)

	_drop_btn = Button.new()
	_drop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drop_btn.custom_minimum_size = Vector2(0, 40)
	_drop_btn.add_theme_font_size_override("font_size", 16)
	_drop_btn.modulate = Color(1.08, 0.84, 0.76, 1.0)
	_drop_btn.pressed.connect(_on_drop_pressed)
	btn_row.add_child(_drop_btn)

	# Bottom Hint Bar
	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 14)
	_hint_lbl.add_theme_color_override("font_color", Color(0.86, 0.84, 0.76))
	root_box.add_child(_hint_lbl)

	UIThemeFactory.bind_button_sfx(_panel)


func _rebuild_all(focus_index: int = 0) -> void:
	_rebuild_tabs()
	_refresh_header_and_stats()
	_rebuild_entries(focus_index)
	_refresh_hints()


func _rebuild_tabs() -> void:
	for c in _tab_row.get_children():
		c.queue_free()
	_tab_buttons.clear()

	var titles: PackedStringArray = []
	match _mode:
		"inventory":
			_title_lbl.text = "HERO INVENTORY & GEAR"
			titles = PackedStringArray(["Weapons", "Off-Hand", "Bag & Wardrobe"])
		"forge":
			_title_lbl.text = "GARRICK'S BLACKSMITH FORGE"
			titles = PackedStringArray(["Upgrade (+1..+5)", "Forge Weapons", "Shields & Tomes"])
		"alchemy":
			_title_lbl.text = "MIRA'S WILDWOOD ALCHEMY"
			titles = PackedStringArray(["Brew & Flasks", "Apothecary Goods"])
		"bounty":
			_title_lbl.text = "ASHENVALE BOUNTY BOARD"
			titles = PackedStringArray(["Outpost Bounties"])

	_tab_idx = clampi(_tab_idx, 0, maxi(0, titles.size() - 1))
	for i in titles.size():
		var tb := Button.new()
		tb.text = titles[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 38)
		tb.add_theme_font_size_override("font_size", 16)
		tb.modulate = Color(1.24, 1.14, 0.78) if i == _tab_idx else Color(0.84, 0.84, 0.88)
		var captured_i: int = i
		tb.pressed.connect(func() -> void:
			_tab_idx = captured_i
			_rebuild_all(0)
		)
		_tab_row.add_child(tb)
		_tab_buttons.append(tb)
	UIThemeFactory.bind_button_sfx(_tab_row)


func _refresh_header_and_stats() -> void:
	var gm: Node = _gm()
	if gm == null:
		return
	var g_val: int = int(gm.get("gold"))
	var ingots: int = int(gm.call("get_item_count", "iron_ingot"))
	var embers: int = int(gm.call("get_item_count", "ember_shard"))
	var herbs: int = int(gm.call("get_item_count", "sunleaf_herb"))
	_resources_lbl.text = "%dg  |  Ingots: %d  |  Embers: %d  |  Herbs: %d" % [g_val, ingots, embers, herbs]

	var prof: Dictionary = gm.get("hero_profile") as Dictionary
	var lvl: int = int(gm.get("level"))
	var xp_v: int = int(gm.get("xp"))
	var xp_n: int = int(gm.get("xp_to_next"))
	var atk_v: int = int(gm.call("get_attack_damage", 1.0))
	var def_v: int = int(gm.call("get_defense_rating"))
	var fl_cur: int = int(gm.get("potions"))
	var fl_max: int = int(gm.get("max_potions"))
	var w_name: String = str(gm.call("get_weapon_display_name", str(gm.get("equipped_weapon_id"))))
	_stats_lbl.text = "%s — Lvl %d  (XP %d / %d)\nWeapon: %s\nATK: %d  |  DEF: %d  |  Flasks: %d/%d" % [
		str(prof.get("name", "Hero")), lvl, xp_v, xp_n, w_name, atk_v, def_v, fl_cur, fl_max
	]

	var wt: float = float(gm.call("get_carry_weight"))
	var wt_max: float = float(gm.call("get_max_carry_weight"))
	var tier: String = str(gm.call("get_encumbrance_tier"))
	_weight_bar.max_value = maxf(1.0, wt_max)
	_weight_bar.value = minf(wt, wt_max)
	_weight_lbl.text = "%.1f / %.1f kg  (%s)" % [wt, wt_max, tier]
	if tier == "Overencumbered":
		_weight_bar.add_theme_stylebox_override("fill", UIThemeFactory.make_pixel_bar_fill("red"))
		_weight_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.85))
	elif tier == "Heavy":
		_weight_bar.add_theme_stylebox_override("fill", UIThemeFactory.make_pixel_bar_fill("exhausted"))
		_weight_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	else:
		_weight_bar.add_theme_stylebox_override("fill", UIThemeFactory.make_pixel_bar_fill("stamina"))
		_weight_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.92))


func _rebuild_entries(focus_index: int) -> void:
	for c in _list_box.get_children():
		c.queue_free()
	_entry_buttons.clear()
	_selected_entry = {}

	var gm: Node = _gm()
	if gm == null:
		return

	var entries: Array[Dictionary] = _collect_entries(gm)
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Nothing here yet."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 18)
		empty_lbl.add_theme_color_override("font_color", Color(0.76, 0.76, 0.74))
		_list_box.add_child(empty_lbl)
		_set_selected_entry({})
		_close_btn.call_deferred("grab_focus")
		return

	var clamped_idx: int = clampi(focus_index, 0, entries.size() - 1)
	for i in entries.size():
		var ent: Dictionary = entries[i]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 44)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 16)
		btn.text = str(ent.get("label", "Item"))
		if ent.has("tint"):
			btn.modulate = ent["tint"] as Color
		var captured_ent: Dictionary = ent
		var captured_idx: int = i
		btn.focus_entered.connect(func() -> void: _set_selected_entry(captured_ent))
		btn.mouse_entered.connect(func() -> void: _set_selected_entry(captured_ent))
		btn.pressed.connect(func() -> void:
			_set_selected_entry(captured_ent)
			_execute_primary(captured_ent, captured_idx)
		)
		_list_box.add_child(btn)
		_entry_buttons.append(btn)

	UIThemeFactory.bind_button_sfx(_list_box)
	_set_selected_entry(entries[clamped_idx])
	_entry_buttons[clamped_idx].call_deferred("grab_focus")


func _format_requirements(
	have_gold: int,
	need_gold: int,
	have_ingots: int = 0,
	need_ingots: int = 0,
	have_embers: int = 0,
	need_embers: int = 0,
	have_herbs: int = 0,
	need_herbs: int = 0
) -> String:
	var lines: PackedStringArray = PackedStringArray()
	if need_gold > 0:
		var ok_g: bool = have_gold >= need_gold
		lines.append("  %s Gold: %d / %dg%s" % ["[✓]" if ok_g else "[✗]", have_gold, need_gold, "" if ok_g else (" (need %dg more)" % (need_gold - have_gold))])
	if need_ingots > 0:
		var ok_i: bool = have_ingots >= need_ingots
		lines.append("  %s Iron Ingots: %d / %d%s" % ["[✓]" if ok_i else "[✗]", have_ingots, need_ingots, "" if ok_i else (" (need %d more)" % (need_ingots - have_ingots))])
	if need_embers > 0:
		var ok_e: bool = have_embers >= need_embers
		lines.append("  %s Ember Shards: %d / %d%s" % ["[✓]" if ok_e else "[✗]", have_embers, need_embers, "" if ok_e else (" (need %d more)" % (need_embers - have_embers))])
	if need_herbs > 0:
		var ok_h: bool = have_herbs >= need_herbs
		lines.append("  %s Sunleaf Herbs: %d / %d%s" % ["[✓]" if ok_h else "[✗]", have_herbs, need_herbs, "" if ok_h else (" (need %d more)" % (need_herbs - have_herbs))])
	return "\n".join(lines)


func _collect_entries(gm: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var w_cat: Dictionary = gm.get("WEAPON_CATALOG") as Dictionary
	var s_cat: Dictionary = gm.get("SHIELD_CATALOG") as Dictionary
	var i_cat: Dictionary = gm.get("ITEM_CATALOG") as Dictionary
	var q_cat: Dictionary = gm.get("QUEST_CATALOG") as Dictionary
	var have_gold: int = int(gm.get("gold"))
	var have_ingots: int = int(gm.call("get_item_count", "iron_ingot"))
	var have_embers: int = int(gm.call("get_item_count", "ember_shard"))
	var have_herbs: int = int(gm.call("get_item_count", "sunleaf_herb"))
	var col_ready_row := Color(0.84, 1.20, 0.84)
	var col_need_row := Color(1.0, 0.66, 0.62, 0.88)
	var col_max_row := Color(0.72, 0.76, 0.82)
	var col_ready_txt := Color(0.46, 1.0, 0.56)
	var col_need_txt := Color(1.0, 0.44, 0.40)
	var col_info_txt := Color(1.0, 0.88, 0.46)

	if _mode == "inventory":
		if _tab_idx == 0:
			var owned_w: Array = gm.get("unlocked_weapons") as Array
			var eq_w: String = str(gm.get("equipped_weapon_id"))
			for item in owned_w:
				var wid: String = str(item)
				if not w_cat.has(wid):
					continue
				var w: Dictionary = w_cat[wid] as Dictionary
				var disp: String = str(gm.call("get_weapon_display_name", wid))
				var dmg: int = int(gm.call("get_weapon_effective_damage", wid))
				var wt: float = float(gm.call("get_weapon_weight", wid))
				var is_eq: bool = (wid == eq_w)
				var badge: String = " [EQUIPPED]" if is_eq else ""
				out.append({
					"action": "equip_weapon", "id": wid, "droppable": true, "drop_kind": "weapon",
					"label": "%s%s  —  %d ATK  |  %.1f kg" % [disp, badge, dmg, wt],
					"title": disp,
					"status_text": "★ CURRENTLY EQUIPPED" if is_eq else "✓ READY TO EQUIP",
					"status_color": col_info_txt if is_eq else col_ready_txt,
					"desc": "Archetype: %s  |  Rarity: %s\nDamage: %d  |  Reach: %.1fm  |  Weight: %.1f kg\n\nPress Confirm to equip, or Drop to place it on the ground (-%.1f kg, stays 10 min)." % [
						str(w.get("style", "melee")).capitalize(), str(w.get("rarity", "Common")),
						dmg, float(w.get("range", 2.5)), wt, wt
					],
					"primary_label": "Equipped" if is_eq else "✓ Equip Weapon",
					"primary_tint": col_max_row if is_eq else col_ready_row,
					"tint": Color(1.20, 1.12, 0.78) if is_eq else Color.WHITE,
				})
		elif _tab_idx == 1:
			var eq_o: String = str(gm.get("equipped_offhand_id"))
			out.append({
				"action": "equip_offhand", "id": "", "droppable": false,
				"label": "Unequip Off-Hand%s" % (" [ACTIVE]" if eq_o.is_empty() else ""),
				"title": "Empty Off-Hand",
				"status_text": "★ CURRENTLY ACTIVE" if eq_o.is_empty() else "✓ FREE OFF-HAND",
				"status_color": col_info_txt,
				"desc": "Fight two-handed or keep your left hand free.",
				"primary_label": "Active" if eq_o.is_empty() else "Unequip",
				"primary_tint": col_max_row if eq_o.is_empty() else Color.WHITE,
			})
			var owned_o: Array = gm.get("unlocked_offhands") as Array
			for item in owned_o:
				var oid: String = str(item)
				if not s_cat.has(oid):
					continue
				var s: Dictionary = s_cat[oid] as Dictionary
				var wt: float = float(gm.call("get_offhand_weight", oid))
				var is_eq: bool = (oid == eq_o)
				var kind: String = str(s.get("kind", "shield"))
				var stat_txt: String = ("Spell x%.2f" % float(s.get("spell_power", 1.15))) if kind == "book" else ("+%d DEF" % int(s.get("defense", 6)))
				out.append({
					"action": "equip_offhand", "id": oid, "droppable": true, "drop_kind": "offhand",
					"label": "%s%s  —  %s  |  %.1f kg" % [str(s.get("name", oid)), " [EQUIPPED]" if is_eq else "", stat_txt, wt],
					"title": str(s.get("name", oid)),
					"status_text": "★ CURRENTLY EQUIPPED" if is_eq else "✓ READY TO EQUIP",
					"status_color": col_info_txt if is_eq else col_ready_txt,
					"desc": "Type: %s  |  %s  |  Weight: %.1f kg\n\nEquip a Grimoire to unlock Spells (Slots 3-4), or drop unused gear to lighten your load (-%.1f kg)." % [
						kind.capitalize(), stat_txt, wt, wt
					],
					"primary_label": "Equipped" if is_eq else "✓ Equip Off-Hand",
					"primary_tint": col_max_row if is_eq else col_ready_row,
					"tint": Color(0.94, 0.90, 1.22) if kind == "book" else (Color(1.18, 1.12, 0.80) if is_eq else Color.WHITE),
				})
		else:
			var cur_hp: float = float(gm.get("hp"))
			var max_hp_v: float = float(gm.get("max_hp"))
			var cur_mp: float = float(gm.get("mana"))
			var max_mp_v: float = float(gm.get("max_mana"))
			var cur_st: float = float(gm.get("stamina"))
			var max_st_v: float = float(gm.get("max_stamina"))
			var order: PackedStringArray = gm.get("ITEM_ORDER") as PackedStringArray
			for iid in order:
				var cnt: int = int(gm.call("get_item_count", iid))
				if cnt <= 0 or not i_cat.has(iid):
					continue
				var idata: Dictionary = i_cat[iid] as Dictionary
				var unit_wt: float = float(idata.get("weight", 0.5))
				var tot_wt: float = unit_wt * float(cnt)
				var is_cons: bool = str(idata.get("kind", "")) == "consumable"
				var can_use_now: bool = false
				if is_cons:
					match iid:
						"healing_draught":
							can_use_now = cur_hp < max_hp_v - 0.5
						"mana_elixir":
							can_use_now = cur_mp < max_mp_v - 0.5
						"travel_ration":
							can_use_now = (cur_hp < max_hp_v - 0.5) or (cur_st < max_st_v - 0.5)
						_:
							can_use_now = true
				var tag: String = "[USE]" if (is_cons and can_use_now) else ("[FULL]" if is_cons else "[MAT]")
				var st_txt: String = "✓ READY TO USE" if (is_cons and can_use_now) else ("• VITALS ALREADY FULL" if is_cons else "• FORGE / ALCHEMY MATERIAL")
				var st_col: Color = col_ready_txt if (is_cons and can_use_now) else col_info_txt
				out.append({
					"action": "use_item", "id": iid, "droppable": true, "drop_kind": "item",
					"label": "%s %s x%d  —  %.1f kg (%.1f ea)" % [tag, str(idata.get("name", iid)), cnt, tot_wt, unit_wt],
					"title": "%s (x%d)" % [str(idata.get("name", iid)), cnt],
					"status_text": st_txt,
					"status_color": st_col,
					"desc": "%s\n\nWeight: %.1f kg each (%.1f kg stack).\nDrop removes 1 unit to the 3D ground (-%.1f kg, despawns after 10 min)." % [
						str(idata.get("description", "")), unit_wt, tot_wt, unit_wt
					],
					"primary_label": "✓ Use Item" if (is_cons and can_use_now) else ("Vitals Full" if is_cons else "Material Info"),
					"primary_tint": col_ready_row if (is_cons and can_use_now) else col_max_row,
					"tint": col_ready_row if (is_cons and can_use_now) else Color.WHITE,
				})
			# Live Hero Wardrobe Customization toggles!
			var prof: Dictionary = gm.get("hero_profile") as Dictionary
			var cur_outfit: String = str(prof.get("outfit", "ranger"))
			var cur_var: int = int(prof.get("outfit_variant", 1))
			var cur_hood: bool = bool(prof.get("show_hood", false))
			var cur_paul: bool = bool(prof.get("show_pauldrons", true))
			out.append({
				"action": "wardrobe", "wkey": "outfit", "wval": "peasant" if cur_outfit == "ranger" else "ranger", "droppable": false,
				"label": "[Wardrobe] Armor Style: %s" % cur_outfit.capitalize(),
				"title": "Switch Armor Style", "status_text": "✓ COSMETIC TOGGLE", "status_color": col_info_txt,
				"desc": "Swap live between Ranger Armor and Peasant Tunic.", "primary_label": "Switch Outfit",
			})
			out.append({
				"action": "wardrobe", "wkey": "outfit_variant", "wval": 2 if cur_var == 1 else 1, "droppable": false,
				"label": "[Wardrobe] Color Palette: Variant %d" % cur_var,
				"title": "Switch Color Palette", "status_text": "✓ COSMETIC TOGGLE", "status_color": col_info_txt,
				"desc": "Toggle between Outfit Color Palette 1 and 2 live on your hero.", "primary_label": "Switch Palette",
			})
			out.append({
				"action": "wardrobe", "wkey": "show_hood", "wval": not cur_hood, "droppable": false,
				"label": "[Wardrobe] Ranger Hood: %s" % ("On" if cur_hood else "Off"),
				"title": "Toggle Hood", "status_text": "✓ COSMETIC TOGGLE", "status_color": col_info_txt,
				"desc": "Equip or lower your character's Hood live in the world.", "primary_label": "Toggle Hood",
			})
			out.append({
				"action": "wardrobe", "wkey": "show_pauldrons", "wval": not cur_paul, "droppable": false,
				"label": "[Wardrobe] Shoulder Pauldrons: %s" % ("On" if cur_paul else "Off"),
				"title": "Toggle Pauldrons", "status_text": "✓ COSMETIC TOGGLE", "status_color": col_info_txt,
				"desc": "Show or hide Shoulder Pauldrons on your hero.", "primary_label": "Toggle Pauldrons",
			})

	elif _mode == "forge":
		if _tab_idx == 0:
			var owned_w: Array = gm.get("unlocked_weapons") as Array
			for item in owned_w:
				var wid: String = str(item)
				if not w_cat.has(wid):
					continue
				var disp: String = str(gm.call("get_weapon_display_name", wid))
				var cur_dmg: int = int(gm.call("get_weapon_effective_damage", wid))
				var cost: Dictionary = gm.call("get_upgrade_cost", wid) as Dictionary
				var max_r: bool = bool(cost.get("max_reached", false))
				var next_lvl: int = int(cost.get("next_lvl", 1))
				var g_need: int = int(cost["gold"])
				var i_need: int = int(cost["ingots"])
				var e_need: int = int(cost["embers"])
				var can_forge: bool = (not max_r) and (have_gold >= g_need) and (have_ingots >= i_need) and (have_embers >= e_need)
				var base_dmg: float = float((w_cat[wid] as Dictionary).get("damage", 18))
				var next_dmg: int = int(round(base_dmg * (1.0 + 0.18 * float(next_lvl))))
				var c_str: String = "MAXED (+5)" if max_r else ("%dg, %d Ingot%s" % [g_need, i_need, (", %d Ember" % e_need) if e_need > 0 else ""])
				var req_blk: String = "Maximum forging tier reached!" if max_r else ("Requirements:\n" + _format_requirements(have_gold, g_need, have_ingots, i_need, have_embers, e_need))
				var row_tag: String = "[MAX]" if max_r else ("[READY]" if can_forge else "[NEED]")
				out.append({
					"action": "upgrade_weapon", "id": wid, "droppable": false,
					"label": "%s %s  —  %s" % [row_tag, disp, c_str],
					"title": "Hone %s" % disp,
					"status_text": "★ MAX TIER (+5)" if max_r else ("✓ ENOUGH TO FORGE UPGRADE" if can_forge else "✗ NOT ENOUGH TO FORGE"),
					"status_color": col_info_txt if max_r else (col_ready_txt if can_forge else col_need_txt),
					"desc": "Masterwork Upgrade (+18%% base ATK per tier).\nCurrent ATK: %d  ->  +%d: %d ATK\n\n%s" % [cur_dmg, next_lvl, next_dmg, req_blk],
					"primary_label": "Max Tier" if max_r else ("✓ Forge +%d" % next_lvl if can_forge else "✗ Not Enough"),
					"primary_tint": col_max_row if max_r else (col_ready_row if can_forge else col_need_row),
					"tint": col_max_row if max_r else (col_ready_row if can_forge else col_need_row),
				})
		elif _tab_idx == 1:
			var owned_w: Array = gm.get("unlocked_weapons") as Array
			var keys: Array = w_cat.keys()
			keys.sort()
			for wk in keys:
				var wid: String = str(wk)
				if owned_w.has(wid):
					continue
				var w: Dictionary = w_cat[wid] as Dictionary
				var price: int = maxi(25, int(w.get("cost", 50)))
				var wt: float = float(gm.call("get_weapon_weight", wid))
				var can_buy: bool = have_gold >= price
				var row_tag: String = "[READY]" if can_buy else "[NEED]"
				var req_blk: String = "Requirements:\n" + _format_requirements(have_gold, price)
				out.append({
					"action": "buy_weapon", "id": wid, "droppable": false,
					"label": "%s %s (%s)  —  %dg  |  %d ATK" % [row_tag, str(w.get("name", wid)), str(w.get("rarity", "")), price, int(w.get("damage", 18))],
					"title": str(w.get("name", wid)),
					"status_text": "✓ ENOUGH TO FORGE" if can_buy else "✗ NOT ENOUGH GOLD TO FORGE",
					"status_color": col_ready_txt if can_buy else col_need_txt,
					"desc": "Archetype: %s  |  Rarity: %s\nBase ATK: %d  |  Reach: %.1fm  |  Weight: %.1f kg\n\n%s" % [
						str(w.get("style", "melee")).capitalize(), str(w.get("rarity", "Common")),
						int(w.get("damage", 18)), float(w.get("range", 2.5)), wt, req_blk
					],
					"primary_label": ("✓ Forge (%dg)" % price) if can_buy else ("✗ Need %dg" % (price - have_gold)),
					"primary_tint": col_ready_row if can_buy else col_need_row,
					"tint": col_ready_row if can_buy else col_need_row,
				})
		else:
			var owned_o: Array = gm.get("unlocked_offhands") as Array
			for sk in s_cat.keys():
				var oid: String = str(sk)
				if owned_o.has(oid):
					continue
				var s: Dictionary = s_cat[oid] as Dictionary
				var price: int = maxi(25, int(s.get("cost", 50)))
				var wt: float = float(gm.call("get_offhand_weight", oid))
				var kind: String = str(s.get("kind", "shield"))
				var can_buy: bool = have_gold >= price
				var row_tag: String = "[READY]" if can_buy else "[NEED]"
				var req_blk: String = "Requirements:\n" + _format_requirements(have_gold, price)
				out.append({
					"action": "buy_offhand", "id": oid, "droppable": false,
					"label": "%s %s (%s)  —  %dg  |  %.1f kg" % [row_tag, str(s.get("name", oid)), kind.capitalize(), price, wt],
					"title": str(s.get("name", oid)),
					"status_text": "✓ ENOUGH TO FORGE" if can_buy else "✗ NOT ENOUGH GOLD TO FORGE",
					"status_color": col_ready_txt if can_buy else col_need_txt,
					"desc": "Type: %s  |  Defense: +%d  |  Weight: %.1f kg\n\n%s" % [kind.capitalize(), int(s.get("defense", 6)), wt, req_blk],
					"primary_label": ("✓ Forge (%dg)" % price) if can_buy else ("✗ Need %dg" % (price - have_gold)),
					"primary_tint": col_ready_row if can_buy else col_need_row,
					"tint": col_ready_row if can_buy else col_need_row,
				})

	elif _mode == "alchemy":
		if _tab_idx == 0:
			var fl_max: int = int(gm.get("max_potions"))
			var cap: int = int(gm.get("MAX_FLASK_CAP"))
			var max_fl: bool = fl_max >= cap
			var tier: int = fl_max - int(gm.get("BASE_MAX_FLASKS")) + 1
			var fl_price: int = 120 * tier
			var can_fl: bool = (not max_fl) and (have_gold >= fl_price) and (have_embers >= tier)
			var fl_str: String = "MAXED (%d/%d)" % [cap, cap] if max_fl else ("%dg + %d Ember" % [fl_price, tier])
			var fl_req: String = "Crimson Flask is at maximum capacity!" if max_fl else ("Requirements:\n" + _format_requirements(have_gold, fl_price, 0, 0, have_embers, tier))
			var fl_tag: String = "[MAX]" if max_fl else ("[READY]" if can_fl else "[NEED]")
			out.append({
				"action": "upgrade_flask", "id": "flask", "droppable": false,
				"label": "%s Reinforce Flask (%d -> %d)  —  %s" % [fl_tag, fl_max, mini(cap, fl_max + 1), fl_str],
				"title": "Reinforce Crimson Flask",
				"status_text": "★ MAX FLASKS (%d/%d)" % [cap, cap] if max_fl else ("✓ ENOUGH TO REINFORCE" if can_fl else "✗ NOT ENOUGH TO REINFORCE"),
				"status_color": col_info_txt if max_fl else (col_ready_txt if can_fl else col_need_txt),
				"desc": "Permanently increases refillable Crimson Flask capacity up to %d charges.\n\n%s" % [cap, fl_req],
				"primary_label": "Maxed" if max_fl else ("✓ Reinforce Flask" if can_fl else "✗ Not Enough"),
				"primary_tint": col_max_row if max_fl else (col_ready_row if can_fl else col_need_row),
				"tint": col_max_row if max_fl else (col_ready_row if can_fl else col_need_row),
			})
			for bid in ["healing_draught", "mana_elixir", "ironbark_tonic"]:
				var idata: Dictionary = i_cat[bid] as Dictionary
				var bg: int = int(idata.get("brew_gold", 15))
				var hc: int = int(idata.get("herb_cost", 1))
				var can_brew: bool = (have_gold >= bg) and (have_herbs >= hc)
				var b_tag: String = "[READY]" if can_brew else "[NEED]"
				var b_req: String = "Requirements:\n" + _format_requirements(have_gold, bg, 0, 0, 0, 0, have_herbs, hc)
				out.append({
					"action": "brew_item", "id": bid, "droppable": false,
					"label": "%s Brew %s  —  %dg + %d Herb (Bag: %d)" % [b_tag, str(idata["name"]), bg, hc, int(gm.call("get_item_count", bid))],
					"title": "Brew %s" % str(idata["name"]),
					"status_text": "✓ ENOUGH TO BREW" if can_brew else "✗ NOT ENOUGH TO BREW",
					"status_color": col_ready_txt if can_brew else col_need_txt,
					"desc": "%s\nOwned in Bag: %d\n\n%s" % [str(idata["description"]), int(gm.call("get_item_count", bid)), b_req],
					"primary_label": ("✓ Brew (%dg + Herb)" % bg) if can_brew else "✗ Not Enough",
					"primary_tint": col_ready_row if can_brew else col_need_row,
					"tint": col_ready_row if can_brew else col_need_row,
				})
		else:
			for sid in ["healing_draught", "mana_elixir", "ironbark_tonic", "travel_ration", "field_scroll", "sunleaf_herb", "iron_ingot"]:
				if not i_cat.has(sid):
					continue
				var idata: Dictionary = i_cat[sid] as Dictionary
				var price: int = int(idata.get("cost", 25))
				var can_buy: bool = have_gold >= price
				var row_tag: String = "[READY]" if can_buy else "[NEED]"
				var req_blk: String = "Requirements:\n" + _format_requirements(have_gold, price)
				out.append({
					"action": "buy_item", "id": sid, "droppable": false,
					"label": "%s %s  —  %dg  (Bag: %d | %.1f kg)" % [row_tag, str(idata["name"]), price, int(gm.call("get_item_count", sid)), float(idata["weight"])],
					"title": str(idata["name"]),
					"status_text": "✓ ENOUGH TO BUY" if can_buy else "✗ NOT ENOUGH GOLD",
					"status_color": col_ready_txt if can_buy else col_need_txt,
					"desc": "%s\nWeight: %.1f kg  |  Owned: %d\n\n%s" % [str(idata["description"]), float(idata["weight"]), int(gm.call("get_item_count", sid)), req_blk],
					"primary_label": ("✓ Buy (%dg)" % price) if can_buy else ("✗ Need %dg" % (price - have_gold)),
					"primary_tint": col_ready_row if can_buy else col_need_row,
					"tint": col_ready_row if can_buy else col_need_row,
				})

	elif _mode == "bounty":
		var q_order: PackedStringArray = gm.get("QUEST_ORDER") as PackedStringArray
		var act_q: Array = gm.get("active_quests") as Array
		var done_q: Array = gm.get("completed_quests") as Array
		for qid in q_order:
			if not q_cat.has(qid):
				continue
			var q: Dictionary = q_cat[qid] as Dictionary
			var prog: Dictionary = gm.call("get_quest_progress", qid) as Dictionary
			var cur: int = int(prog["current"])
			var tgt: int = int(prog["target"])
			var ready: bool = bool(prog["ready"])
			var is_done: bool = done_q.has(qid)
			var is_act: bool = act_q.has(qid)
			var status: String = "[DONE]" if is_done else ("[CLAIM!]" if ready else (("[ACTIVE %d/%d]" % [cur, tgt]) if is_act else "[OPEN]"))
			var rw_parts: PackedStringArray = PackedStringArray(["+%dg" % int(q["reward_gold"]), "+%d XP" % int(q["reward_xp"])])
			var rw_w: String = str(q.get("reward_weapon", ""))
			if not rw_w.is_empty() and w_cat.has(rw_w):
				rw_parts.append(str((w_cat[rw_w] as Dictionary).get("name", rw_w)))
			var st_txt: String = "✓ BOUNTY COMPLETED" if is_done else ("✓ READY TO CLAIM REWARD!" if ready else ("• IN PROGRESS (%d / %d)" % [cur, tgt] if is_act else "• AVAILABLE TO ACCEPT"))
			var st_col: Color = col_max_row if is_done else (col_ready_txt if ready else (col_need_txt if is_act else col_info_txt))
			var row_col: Color = col_max_row if is_done else (col_ready_row if ready else (Color.WHITE if is_act else Color(0.92, 1.04, 1.18)))
			out.append({
				"action": "quest_interact", "id": qid, "droppable": false,
				"label": "%s  %s" % [status, str(q["title"])],
				"title": str(q["title"]),
				"status_text": st_txt,
				"status_color": st_col,
				"desc": "%s\n\nProgress: %d / %d\nRewards: %s" % [str(q["description"]), cur, tgt, ", ".join(rw_parts)],
				"primary_label": "✓ Completed" if is_done else ("✓ Claim Reward!" if ready else ("✗ Incomplete (%d/%d)" % [cur, tgt] if is_act else "Accept Bounty")),
				"primary_tint": col_max_row if is_done else (col_ready_row if ready else (col_need_row if is_act else Color(0.92, 1.08, 1.24))),
				"tint": row_col,
			})

	return out


func _set_selected_entry(ent: Dictionary) -> void:
	_selected_entry = ent
	if ent.is_empty():
		_detail_title.text = "Select an Entry"
		_status_badge.text = ""
		_detail_body.text = "Browse the list on the left to inspect stats, weights, and actions."
		_primary_btn.visible = false
		_drop_btn.visible = false
		return
	_detail_title.text = str(ent.get("title", ""))
	_status_badge.text = str(ent.get("status_text", ""))
	if ent.has("status_color"):
		_status_badge.add_theme_color_override("font_color", ent["status_color"] as Color)
	_detail_body.text = str(ent.get("desc", ""))
	_primary_btn.visible = true
	_primary_btn.text = str(ent.get("primary_label", "Confirm"))
	_primary_btn.modulate = (ent["primary_tint"] as Color) if ent.has("primary_tint") else Color.WHITE
	_drop_btn.visible = bool(ent.get("droppable", false))
	_drop_btn.text = "Drop to Ground [X]"


func _on_primary_pressed() -> void:
	if _selected_entry.is_empty():
		return
	var idx: int = _find_focused_index()
	_execute_primary(_selected_entry, idx)


func _execute_primary(ent: Dictionary, idx: int) -> void:
	var gm: Node = _gm()
	if gm == null:
		return
	var act: String = str(ent.get("action", ""))
	var eid: String = str(ent.get("id", ""))
	match act:
		"equip_weapon":
			gm.call("equip_weapon", eid)
		"equip_offhand":
			gm.call("equip_offhand", eid)
		"use_item":
			gm.call("use_bag_item", eid)
		"wardrobe":
			gm.call("update_hero_wardrobe", str(ent.get("wkey", "")), ent.get("wval"))
		"upgrade_weapon":
			gm.call("upgrade_weapon", eid)
		"buy_weapon":
			gm.call("buy_weapon", eid)
		"buy_offhand":
			gm.call("buy_offhand", eid)
		"upgrade_flask":
			gm.call("upgrade_max_flasks")
		"brew_item":
			gm.call("brew_or_buy_item", eid, true)
		"buy_item":
			gm.call("brew_or_buy_item", eid, false)
		"quest_interact":
			var done_q: Array = gm.get("completed_quests") as Array
			if not done_q.has(eid):
				var prog: Dictionary = gm.call("get_quest_progress", eid) as Dictionary
				if bool(prog.get("ready", false)):
					gm.call("claim_quest_reward", eid)
				else:
					gm.call("accept_quest", eid)
	_rebuild_all(idx)


func _on_drop_pressed() -> void:
	if _mode != "inventory" or _selected_entry.is_empty() or not bool(_selected_entry.get("droppable", false)):
		return
	var gm: Node = _gm()
	if gm == null:
		return
	var idx: int = _find_focused_index()
	var dk: String = str(_selected_entry.get("drop_kind", "item"))
	var eid: String = str(_selected_entry.get("id", ""))
	if dk == "weapon":
		gm.call("drop_weapon", eid)
	elif dk == "offhand":
		gm.call("drop_offhand", eid)
	else:
		gm.call("drop_bag_item", eid, 1)
	_rebuild_all(idx)


func _find_focused_index() -> int:
	var owner_ctrl: Control = get_viewport().gui_get_focus_owner()
	if owner_ctrl != null and owner_ctrl is Button:
		var found: int = _entry_buttons.find(owner_ctrl as Button)
		if found != -1:
			return found
	return 0


func _refresh_hints() -> void:
	if _close_btn != null:
		_close_btn.text = "Close [B]" if _using_gamepad else "Close [Esc]"
	if _mode == "inventory":
		if _using_gamepad:
			_hint_lbl.text = "LS / D-Pad: Browse  |  A: Equip / Use  |  X: Drop to 3D Ground (-Weight)  |  LB / RB: Switch Tab  |  B: Close"
		else:
			_hint_lbl.text = "Click / Enter: Equip or Use  |  [X]: Drop to 3D Ground (-Weight, 10m timer)  |  [Q]/[E]: Switch Tab  |  [I]/[Esc]: Close"
	else:
		if _using_gamepad:
			_hint_lbl.text = "LS / D-Pad: Browse  |  A: Confirm  |  LB / RB: Switch Tab  |  B: Close"
		else:
			_hint_lbl.text = "Click / Enter: Confirm  |  [Q]/[E]: Switch Tab  |  [Esc]: Close"
