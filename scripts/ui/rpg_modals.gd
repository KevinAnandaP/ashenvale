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


func _collect_entries(gm: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var w_cat: Dictionary = gm.get("WEAPON_CATALOG") as Dictionary
	var s_cat: Dictionary = gm.get("SHIELD_CATALOG") as Dictionary
	var i_cat: Dictionary = gm.get("ITEM_CATALOG") as Dictionary
	var q_cat: Dictionary = gm.get("QUEST_CATALOG") as Dictionary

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
					"desc": "Archetype: %s  |  Rarity: %s\nDamage: %d  |  Reach: %.1fm  |  Weight: %.1f kg\n\nPress Confirm to equip, or Drop to place it on the ground (-%.1f kg, stays 10 min)." % [
						str(w.get("style", "melee")).capitalize(), str(w.get("rarity", "Common")),
						dmg, float(w.get("range", 2.5)), wt, wt
					],
					"primary_label": "Equipped" if is_eq else "Equip Weapon",
					"tint": Color(1.20, 1.12, 0.78) if is_eq else Color.WHITE,
				})
		elif _tab_idx == 1:
			var eq_o: String = str(gm.get("equipped_offhand_id"))
			out.append({
				"action": "equip_offhand", "id": "", "droppable": false,
				"label": "Unequip Off-Hand%s" % (" [ACTIVE]" if eq_o.is_empty() else ""),
				"title": "Empty Off-Hand",
				"desc": "Fight two-handed or keep your left hand free.",
				"primary_label": "Unequip",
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
					"desc": "Type: %s  |  %s  |  Weight: %.1f kg\n\nEquip a Grimoire to unlock Spells (Slots 3-4), or drop unused gear to lighten your load (-%.1f kg)." % [
						kind.capitalize(), stat_txt, wt, wt
					],
					"primary_label": "Equipped" if is_eq else "Equip Off-Hand",
					"tint": Color(0.94, 0.90, 1.22) if kind == "book" else (Color(1.18, 1.12, 0.80) if is_eq else Color.WHITE),
				})
		else:
			var order: PackedStringArray = gm.get("ITEM_ORDER") as PackedStringArray
			for iid in order:
				var cnt: int = int(gm.call("get_item_count", iid))
				if cnt <= 0 or not i_cat.has(iid):
					continue
				var idata: Dictionary = i_cat[iid] as Dictionary
				var unit_wt: float = float(idata.get("weight", 0.5))
				var tot_wt: float = unit_wt * float(cnt)
				var is_cons: bool = str(idata.get("kind", "")) == "consumable"
				out.append({
					"action": "use_item", "id": iid, "droppable": true, "drop_kind": "item",
					"label": "%s x%d  —  %.1f kg (%.1f ea)" % [str(idata.get("name", iid)), cnt, tot_wt, unit_wt],
					"title": "%s (x%d)" % [str(idata.get("name", iid)), cnt],
					"desc": "%s\n\nWeight: %.1f kg each (%.1f kg stack).\nDrop removes 1 unit to the 3D ground (-%.1f kg, despawns after 10 min)." % [
						str(idata.get("description", "")), unit_wt, tot_wt, unit_wt
					],
					"primary_label": "Use Item" if is_cons else "Material Info",
					"tint": Color(0.92, 1.12, 0.94) if is_cons else Color.WHITE,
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
				"title": "Switch Armor Style", "desc": "Swap live between Ranger Armor and Peasant Tunic.", "primary_label": "Switch Outfit",
			})
			out.append({
				"action": "wardrobe", "wkey": "outfit_variant", "wval": 2 if cur_var == 1 else 1, "droppable": false,
				"label": "[Wardrobe] Color Palette: Variant %d" % cur_var,
				"title": "Switch Color Palette", "desc": "Toggle between Outfit Color Palette 1 and 2 live on your hero.", "primary_label": "Switch Palette",
			})
			out.append({
				"action": "wardrobe", "wkey": "show_hood", "wval": not cur_hood, "droppable": false,
				"label": "[Wardrobe] Ranger Hood: %s" % ("On" if cur_hood else "Off"),
				"title": "Toggle Hood", "desc": "Equip or lower your character's Hood live in the world.", "primary_label": "Toggle Hood",
			})
			out.append({
				"action": "wardrobe", "wkey": "show_pauldrons", "wval": not cur_paul, "droppable": false,
				"label": "[Wardrobe] Shoulder Pauldrons: %s" % ("On" if cur_paul else "Off"),
				"title": "Toggle Pauldrons", "desc": "Show or hide Shoulder Pauldrons on your hero.", "primary_label": "Toggle Pauldrons",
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
				var base_dmg: float = float((w_cat[wid] as Dictionary).get("damage", 18))
				var next_dmg: int = int(round(base_dmg * (1.0 + 0.18 * float(next_lvl))))
				var c_str: String = "MAXED (+5)" if max_r else ("%dg, %d Ingot%s" % [int(cost["gold"]), int(cost["ingots"]), (", %d Ember" % int(cost["embers"])) if int(cost["embers"]) > 0 else ""])
				out.append({
					"action": "upgrade_weapon", "id": wid, "droppable": false,
					"label": "%s  —  %s" % [disp, c_str],
					"title": "Hone %s" % disp,
					"desc": "Masterwork Blacksmith Upgrade (+18%% base ATK per tier).\n\nCurrent ATK: %d  ->  Next Tier (+%d): %d ATK\nCost: %s" % [cur_dmg, next_lvl, next_dmg, c_str],
					"primary_label": "Max Tier" if max_r else ("Forge +%d" % next_lvl),
					"tint": Color(1.22, 1.08, 0.72) if not max_r else Color(0.72, 0.72, 0.76),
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
				out.append({
					"action": "buy_weapon", "id": wid, "droppable": false,
					"label": "%s (%s)  —  %dg  |  %d ATK" % [str(w.get("name", wid)), str(w.get("rarity", "")), price, int(w.get("damage", 18))],
					"title": str(w.get("name", wid)),
					"desc": "Archetype: %s  |  Rarity: %s\nBase ATK: %d  |  Reach: %.1fm  |  Weight: %.1f kg\nPrice: %dg (auto-equips when forged)." % [
						str(w.get("style", "melee")).capitalize(), str(w.get("rarity", "Common")),
						int(w.get("damage", 18)), float(w.get("range", 2.5)), wt, price
					],
					"primary_label": "Forge (%dg)" % price,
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
				out.append({
					"action": "buy_offhand", "id": oid, "droppable": false,
					"label": "%s (%s)  —  %dg  |  %.1f kg" % [str(s.get("name", oid)), kind.capitalize(), price, wt],
					"title": str(s.get("name", oid)),
					"desc": "Type: %s  |  Defense: +%d  |  Weight: %.1f kg\nPrice: %dg." % [kind.capitalize(), int(s.get("defense", 6)), wt, price],
					"primary_label": "Buy (%dg)" % price,
				})

	elif _mode == "alchemy":
		if _tab_idx == 0:
			var fl_max: int = int(gm.get("max_potions"))
			var cap: int = int(gm.get("MAX_FLASK_CAP"))
			var tier: int = fl_max - int(gm.get("BASE_MAX_FLASKS")) + 1
			var fl_price: int = 120 * tier
			var fl_str: String = "MAXED (%d/%d)" % [cap, cap] if fl_max >= cap else ("%dg + %d Ember Shard" % [fl_price, tier])
			out.append({
				"action": "upgrade_flask", "id": "flask", "droppable": false,
				"label": "Reinforce Crimson Flask (%d -> %d Charges)  —  %s" % [fl_max, mini(cap, fl_max + 1), fl_str],
				"title": "Reinforce Crimson Flask",
				"desc": "Permanently increases your refillable Souls-like Crimson Flask capacity up to %d charges!\nCost: %s." % [cap, fl_str],
				"primary_label": "Maxed" if fl_max >= cap else "Reinforce Flask",
				"tint": Color(1.22, 0.96, 0.72),
			})
			for bid in ["healing_draught", "mana_elixir", "ironbark_tonic"]:
				var idata: Dictionary = i_cat[bid] as Dictionary
				var bg: int = int(idata.get("brew_gold", 15))
				var hc: int = int(idata.get("herb_cost", 1))
				out.append({
					"action": "brew_item", "id": bid, "droppable": false,
					"label": "Brew %s  —  %dg + %d Sunleaf Herb" % [str(idata["name"]), bg, hc],
					"title": "Brew %s" % str(idata["name"]),
					"desc": "%s\n\nDiscounted Apothecary Brew using gathered Sunleaf Herbs! Owned: %d" % [str(idata["description"]), int(gm.call("get_item_count", bid))],
					"primary_label": "Brew (%dg + Herb)" % bg,
				})
		else:
			for sid in ["healing_draught", "mana_elixir", "ironbark_tonic", "travel_ration", "field_scroll", "sunleaf_herb", "iron_ingot"]:
				if not i_cat.has(sid):
					continue
				var idata: Dictionary = i_cat[sid] as Dictionary
				var price: int = int(idata.get("cost", 25))
				out.append({
					"action": "buy_item", "id": sid, "droppable": false,
					"label": "%s  —  %dg  (Owned: %d  |  %.1f kg)" % [str(idata["name"]), price, int(gm.call("get_item_count", sid)), float(idata["weight"])],
					"title": str(idata["name"]),
					"desc": "%s\n\nWeight: %.1f kg  |  Price: %dg." % [str(idata["description"]), float(idata["weight"]), price],
					"primary_label": "Buy (%dg)" % price,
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
			var status: String = "[DONE]" if is_done else ("[CLAIM!]" if ready else (("[ACTIVE %d/%d]" % [cur, tgt]) if is_act else "[AVAILABLE]"))
			var rw_parts: PackedStringArray = PackedStringArray(["+%dg" % int(q["reward_gold"]), "+%d XP" % int(q["reward_xp"])])
			var rw_w: String = str(q.get("reward_weapon", ""))
			if not rw_w.is_empty() and w_cat.has(rw_w):
				rw_parts.append(str((w_cat[rw_w] as Dictionary).get("name", rw_w)))
			out.append({
				"action": "quest_interact", "id": qid, "droppable": false,
				"label": "%s  %s" % [status, str(q["title"])],
				"title": str(q["title"]),
				"desc": "%s\n\nProgress: %d / %d\nRewards: %s" % [str(q["description"]), cur, tgt, ", ".join(rw_parts)],
				"primary_label": "Completed" if is_done else ("Claim Reward!" if ready else ("Active (%d/%d)" % [cur, tgt] if is_act else "Accept Bounty")),
				"tint": Color(0.68, 0.72, 0.70) if is_done else (Color(1.24, 1.15, 0.68) if ready else Color.WHITE),
			})

	return out


func _set_selected_entry(ent: Dictionary) -> void:
	_selected_entry = ent
	if ent.is_empty():
		_detail_title.text = "Select an Entry"
		_detail_body.text = "Browse the list on the left to inspect stats, weights, and actions."
		_primary_btn.visible = false
		_drop_btn.visible = false
		return
	_detail_title.text = str(ent.get("title", ""))
	_detail_body.text = str(ent.get("desc", ""))
	_primary_btn.visible = true
	_primary_btn.text = str(ent.get("primary_label", "Confirm"))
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
