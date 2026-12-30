class_name ShopUI
extends Control
## Sleek Obsidian & Gold shop / inventory bag overlay for Marudham.
## Every button executes real gameplay logic (spending cash, healing HP, eating food,
## repairing vehicles, unlocking & equipping weapons, adding ammo, saving state).

signal closed()
signal action_feedback(msg: String, col: Color)

var _overlay: ColorRect = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _cash_lbl: Label = null
var _hp_lbl: Label = null
var _hp_bar: ProgressBar = null
var _btn_tab_shop: Button = null
var _btn_tab_bag: Button = null
var _list_box: VBoxContainer = null
var _is_open: bool = false
var _active_tab: String = "shop"
var _shop_kind: String = "food_shop"

var _round: RoundManager = null
var _player: CharacterBody3D = null
var _weapons: WeaponSystem = null
var _bag: Dictionary = {}
var _repair_cb: Callable = Callable()
var _save_cb: Callable = Callable()


func setup(round_mgr: RoundManager, player_node: CharacterBody3D, weapon_sys: WeaponSystem, repair_cb: Callable, save_cb: Callable) -> void:
	_round = round_mgr
	_player = player_node
	_weapons = weapon_sys
	_repair_cb = repair_cb
	_save_cb = save_cb
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func set_bag(bag_dict: Dictionary) -> void:
	_bag = bag_dict


func get_bag() -> Dictionary:
	return _bag


func get_bag_count() -> int:
	var total: int = 0
	for k: Variant in _bag.keys():
		total += maxi(0, int(_bag[k]))
	return total


func is_open() -> bool:
	return _is_open


func open_shop(shop_kind: String, custom_title: String = "") -> void:
	_shop_kind = shop_kind
	_active_tab = "shop"
	_is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _title_lbl != null:
		_title_lbl.text = custom_title.to_upper() if custom_title != "" else str(ShopCatalog.SHOP_TITLES.get(shop_kind, "SHOP"))
	if _sub_lbl != null:
		_sub_lbl.text = str(ShopCatalog.SHOP_SUBTITLES.get(shop_kind, ""))
	_rebuild_list()


func open_bag() -> void:
	_active_tab = "bag"
	_is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _title_lbl != null:
		_title_lbl.text = "MY BAG & WEAPONS"
	if _sub_lbl != null:
		_sub_lbl.text = "Eat saved food, use kits, or equip owned weapons"
	_rebuild_list()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()


func _build_ui() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.02, 0.03, 0.05, 0.78)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)

	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(cc)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 460)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.BG_PANEL, Color(UITheme.GOLD.r, UITheme.GOLD.g, UITheme.GOLD.b, 0.62), 20, 2, 22.0, 18.0))
	cc.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	# Top header row: Title + Cash + Close
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vb.add_child(hdr)

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_vb)

	_title_lbl = Label.new()
	_title_lbl.text = "MARUDHAM SHOP"
	_title_lbl.add_theme_font_size_override("font_size", 21)
	_title_lbl.add_theme_color_override("font_color", UITheme.GOLD)
	title_vb.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = ""
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	title_vb.add_child(_sub_lbl)

	var cash_pill: PanelContainer = PanelContainer.new()
	cash_pill.add_theme_stylebox_override("panel", UITheme.make_pill(UITheme.BG_OBSIDIAN, Color(UITheme.GREEN.r, UITheme.GREEN.g, UITheme.GREEN.b, 0.72), 999, 1, 14.0, 6.0))
	hdr.add_child(cash_pill)
	_cash_lbl = Label.new()
	_cash_lbl.text = "$ 12,500"
	_cash_lbl.add_theme_font_size_override("font_size", 15)
	_cash_lbl.add_theme_color_override("font_color", Color(0.46, 0.96, 0.60, 1.0))
	cash_pill.add_child(_cash_lbl)

	var b_close: Button = Button.new()
	b_close.text = "CLOSE"
	b_close.custom_minimum_size = Vector2(82, 38)
	b_close.focus_mode = Control.FOCUS_NONE
	UITheme.style_ghost_button(b_close, 12, 10)
	b_close.pressed.connect(close)
	hdr.add_child(b_close)

	# HP bar row + tabs
	var bar_row: HBoxContainer = HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 10)
	vb.add_child(bar_row)

	_btn_tab_shop = Button.new()
	_btn_tab_shop.text = "SHOP"
	_btn_tab_shop.custom_minimum_size = Vector2(108, 34)
	_btn_tab_shop.focus_mode = Control.FOCUS_NONE
	_btn_tab_shop.pressed.connect(func() -> void:
		_active_tab = "shop"
		_rebuild_list()
	)
	bar_row.add_child(_btn_tab_shop)

	_btn_tab_bag = Button.new()
	_btn_tab_bag.text = "MY BAG"
	_btn_tab_bag.custom_minimum_size = Vector2(126, 34)
	_btn_tab_bag.focus_mode = Control.FOCUS_NONE
	_btn_tab_bag.pressed.connect(func() -> void:
		_active_tab = "bag"
		_rebuild_list()
	)
	bar_row.add_child(_btn_tab_bag)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_row.add_child(spacer)

	_hp_lbl = Label.new()
	_hp_lbl.text = "HP 78/100"
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_lbl.add_theme_font_size_override("font_size", 12)
	_hp_lbl.add_theme_color_override("font_color", Color(0.54, 0.96, 0.68, 1.0))
	bar_row.add_child(_hp_lbl)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = 100.0
	_hp_bar.value = 78.0
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(128, 10)
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hp_bg: StyleBoxFlat = StyleBoxFlat.new(); hp_bg.bg_color = Color(0.08, 0.12, 0.14, 0.95); hp_bg.set_corner_radius_all(6)
	var hp_fg: StyleBoxFlat = StyleBoxFlat.new(); hp_fg.bg_color = UITheme.GREEN; hp_fg.set_corner_radius_all(6)
	_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_hp_bar.add_theme_stylebox_override("fill", hp_fg)
	bar_row.add_child(_hp_bar)

	# Scrollable item list
	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	sc.add_child(_list_box)


func _refresh_header() -> void:
	if _round != null and _cash_lbl != null:
		_cash_lbl.text = "$ %s" % _fmt(_round.money)
	if _player != null and _hp_bar != null and _hp_lbl != null:
		var hp: float = float(_player.get("health"))
		var mhp: float = float(_player.get("max_health"))
		_hp_bar.max_value = mhp
		_hp_bar.value = hp
		_hp_lbl.text = "HP %d/%d" % [int(round(hp)), int(round(mhp))]
	if _btn_tab_shop != null and _btn_tab_bag != null:
		if _active_tab == "shop":
			UITheme.style_primary_button(_btn_tab_shop, 12, 10)
			UITheme.style_ghost_button(_btn_tab_bag, 12, 10)
		else:
			UITheme.style_ghost_button(_btn_tab_shop, 12, 10)
			UITheme.style_primary_button(_btn_tab_bag, 12, 10)
		_btn_tab_bag.text = "MY BAG (%d)" % get_bag_count()


func _rebuild_list() -> void:
	_refresh_header()
	for c: Node in _list_box.get_children():
		c.queue_free()

	if _active_tab == "shop":
		var items: Array[Dictionary] = ShopCatalog.get_shop_items(_shop_kind)
		for it: Dictionary in items:
			_add_shop_row(it)
	else:
		var any_bag: bool = false
		for id_k: Variant in _bag.keys():
			var qty: int = int(_bag[id_k])
			if qty <= 0:
				continue
			var it: Dictionary = ShopCatalog.get_item(str(id_k))
			if not it.is_empty():
				any_bag = true
				_add_bag_row(it, qty)
		if not any_bag:
			var empty_l: Label = Label.new()
			empty_l.text = "Your bag is empty. Visit Annapoorna Mess or Kaveri Mart to buy food & kits!"
			empty_l.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			empty_l.add_theme_font_size_override("font_size", 13)
			empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_list_box.add_child(empty_l)

		# Owned Weapons quick-equip section
		if _weapons != null:
			var wh: Label = Label.new()
			wh.text = "OWNED WEAPONS"
			wh.add_theme_color_override("font_color", UITheme.GOLD)
			wh.add_theme_font_size_override("font_size", 12)
			_list_box.add_child(wh)
			for wd: Dictionary in WeaponData.LIST:
				var wid: String = str(wd["id"])
				if _weapons.is_unlocked(wid):
					_add_weapon_bag_row(wd)


func _make_row_card(accent: Color) -> HBoxContainer:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.08, 0.12, 0.90), Color(accent.r, accent.g, accent.b, 0.42), 12, 1, 14.0, 10.0))
	_list_box.add_child(card)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	card.add_child(hb)

	var swatch: ColorRect = ColorRect.new()
	swatch.color = accent
	swatch.custom_minimum_size = Vector2(8, 36)
	hb.add_child(swatch)
	return hb


func _add_shop_row(it: Dictionary) -> void:
	var accent: Color = it.get("color", UITheme.GOLD) as Color
	var hb: HBoxContainer = _make_row_card(accent)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(info)

	var price: int = int(it.get("price", 0))
	var nm: Label = Label.new()
	nm.text = str(it.get("name", "Item"))
	nm.add_theme_font_size_override("font_size", 15)
	nm.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	info.add_child(nm)

	var ds: Label = Label.new()
	ds.text = str(it.get("desc", ""))
	ds.add_theme_font_size_override("font_size", 12)
	ds.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	info.add_child(ds)

	var kind: String = str(it.get("kind", "food"))
	var wid: String = str(it.get("weapon_id", ""))
	var already_owned: bool = (kind == "weapon" and _weapons != null and _weapons.is_unlocked(wid))

	if kind == "food":
		var b_eat: Button = Button.new()
		b_eat.text = "EAT $%d" % price
		b_eat.custom_minimum_size = Vector2(106, 36)
		b_eat.focus_mode = Control.FOCUS_NONE
		UITheme.style_primary_button(b_eat, 12, 10)
		b_eat.pressed.connect(func() -> void: buy_item(str(it["id"]), true))
		hb.add_child(b_eat)

		var b_bag: Button = Button.new()
		b_bag.text = "+BAG"
		b_bag.custom_minimum_size = Vector2(68, 36)
		b_bag.focus_mode = Control.FOCUS_NONE
		UITheme.style_secondary_button(b_bag, 12, 10)
		b_bag.pressed.connect(func() -> void: buy_item(str(it["id"]), false))
		hb.add_child(b_bag)
	elif kind == "repair":
		var b_use: Button = Button.new()
		b_use.text = "USE $%d" % price
		b_use.custom_minimum_size = Vector2(106, 36)
		b_use.focus_mode = Control.FOCUS_NONE
		UITheme.style_primary_button(b_use, 12, 10)
		b_use.pressed.connect(func() -> void: buy_item(str(it["id"]), true))
		hb.add_child(b_use)
		var b_keep: Button = Button.new()
		b_keep.text = "+BAG"
		b_keep.custom_minimum_size = Vector2(68, 36)
		b_keep.focus_mode = Control.FOCUS_NONE
		UITheme.style_secondary_button(b_keep, 12, 10)
		b_keep.pressed.connect(func() -> void: buy_item(str(it["id"]), false))
		hb.add_child(b_keep)
	elif kind == "weapon":
		if already_owned:
			var b_eq: Button = Button.new()
			b_eq.text = "EQUIP"
			b_eq.custom_minimum_size = Vector2(118, 36)
			b_eq.focus_mode = Control.FOCUS_NONE
			UITheme.style_secondary_button(b_eq, 12, 10)
			b_eq.pressed.connect(func() -> void:
				if _weapons != null:
					_weapons.equip_by_id(wid)
				action_feedback.emit("Equipped %s" % str(it["name"]), UITheme.TEAL)
			)
			hb.add_child(b_eq)
		else:
			var b_buy: Button = Button.new()
			b_buy.text = "BUY $%s" % _fmt(price)
			b_buy.custom_minimum_size = Vector2(118, 36)
			b_buy.focus_mode = Control.FOCUS_NONE
			UITheme.style_primary_button(b_buy, 12, 10)
			b_buy.pressed.connect(func() -> void: buy_item(str(it["id"]), true))
			hb.add_child(b_buy)
	else:
		var b_ammo: Button = Button.new()
		b_ammo.text = "BUY $%d" % price
		b_ammo.custom_minimum_size = Vector2(118, 36)
		b_ammo.focus_mode = Control.FOCUS_NONE
		UITheme.style_primary_button(b_ammo, 12, 10)
		b_ammo.pressed.connect(func() -> void: buy_item(str(it["id"]), true))
		hb.add_child(b_ammo)


func _add_bag_row(it: Dictionary, qty: int) -> void:
	var accent: Color = it.get("color", UITheme.TEAL) as Color
	var hb: HBoxContainer = _make_row_card(accent)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(info)

	var nm: Label = Label.new()
	nm.text = "%s  ×%d" % [str(it.get("name", "Item")), qty]
	nm.add_theme_font_size_override("font_size", 15)
	nm.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	info.add_child(nm)

	var ds: Label = Label.new()
	ds.text = str(it.get("desc", ""))
	ds.add_theme_font_size_override("font_size", 12)
	ds.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	info.add_child(ds)

	var b_use: Button = Button.new()
	var is_food: bool = str(it.get("kind", "food")) == "food"
	b_use.text = "EAT NOW" if is_food else "USE KIT"
	b_use.custom_minimum_size = Vector2(114, 36)
	b_use.focus_mode = Control.FOCUS_NONE
	UITheme.style_primary_button(b_use, 12, 10)
	b_use.pressed.connect(func() -> void: use_bag_item(str(it["id"])))
	hb.add_child(b_use)


func _add_weapon_bag_row(wd: Dictionary) -> void:
	var hb: HBoxContainer = _make_row_card(wd["color"] as Color)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(info)
	var nm: Label = Label.new()
	nm.text = "[%d] %s" % [int(wd["slot"]), str(wd["name"])]
	nm.add_theme_font_size_override("font_size", 14)
	nm.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	info.add_child(nm)
	var b_eq: Button = Button.new()
	b_eq.text = "EQUIP"
	b_eq.custom_minimum_size = Vector2(94, 34)
	b_eq.focus_mode = Control.FOCUS_NONE
	UITheme.style_secondary_button(b_eq, 12, 10)
	var wid: String = str(wd["id"])
	b_eq.pressed.connect(func() -> void:
		if _weapons != null:
			_weapons.equip_by_id(wid)
		action_feedback.emit("Equipped %s" % str(wd["name"]), UITheme.TEAL)
	)
	hb.add_child(b_eq)


func buy_item(item_id: String, use_now: bool) -> bool:
	var it: Dictionary = ShopCatalog.get_item(item_id)
	if it.is_empty() or _round == null:
		return false
	var price: int = int(it.get("price", 0))
	var kind: String = str(it.get("kind", "food"))
	var wid: String = str(it.get("weapon_id", ""))
	if kind == "weapon" and _weapons != null and _weapons.is_unlocked(wid):
		return false
	if not _round.spend_money(price):
		ProceduralAudio.play_one_shot(self, "blocked", -5.0, 1.0)
		action_feedback.emit("Not enough cash! Complete checkpoints to earn more.", Color(1.0, 0.44, 0.34, 1.0))
		return false

	ProceduralAudio.play_one_shot(self, "cash", -4.0, 1.0)
	match kind:
		"food":
			if use_now and _player != null:
				_player.call("eat_food", str(it["name"]), float(it.get("heal", 25.0)))
				action_feedback.emit("Ate %s (+%d HP)!" % [str(it["name"]), int(it.get("heal", 25.0))], Color(0.46, 0.96, 0.62, 1.0))
			else:
				_bag[item_id] = int(_bag.get(item_id, 0)) + 1
				action_feedback.emit("Added %s to Bag!" % str(it["name"]), UITheme.GOLD)
		"repair":
			if use_now and _repair_cb.is_valid():
				_repair_cb.call()
				action_feedback.emit("All vehicles repaired to 100%!", UITheme.TEAL)
			else:
				_bag[item_id] = int(_bag.get(item_id, 0)) + 1
				action_feedback.emit("Added Repair Kit to Bag!", UITheme.GOLD)
		"weapon":
			if _weapons != null:
				_weapons.unlock_weapon(wid, int(it.get("bonus_ammo", 32)))
				action_feedback.emit("Bought & equipped %s!" % str(it["name"]), UITheme.GOLD)
		"ammo":
			if _weapons != null:
				_weapons.add_ammo_for(wid, int(it.get("ammo_amount", 24)))
				action_feedback.emit("Bought %s!" % str(it["name"]), UITheme.TEAL)

	if _save_cb.is_valid():
		_save_cb.call()
	_rebuild_list()
	return true


func use_bag_item(item_id: String) -> bool:
	var qty: int = int(_bag.get(item_id, 0))
	if qty <= 0:
		return false
	var it: Dictionary = ShopCatalog.get_item(item_id)
	if it.is_empty():
		return false
	_bag[item_id] = qty - 1
	if int(_bag[item_id]) <= 0:
		_bag.erase(item_id)

	var kind: String = str(it.get("kind", "food"))
	if kind == "food" and _player != null:
		_player.call("eat_food", str(it["name"]), float(it.get("heal", 25.0)))
		action_feedback.emit("Ate %s (+%d HP)!" % [str(it["name"]), int(it.get("heal", 25.0))], Color(0.46, 0.96, 0.62, 1.0))
	elif kind == "repair" and _repair_cb.is_valid():
		_repair_cb.call()
		action_feedback.emit("All vehicles repaired to 100%!", UITheme.TEAL)

	if _save_cb.is_valid():
		_save_cb.call()
	_rebuild_list()
	return true


func _fmt(val: int) -> String:
	var s: String = str(absi(val))
	var out: String = ""
	var cnt: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		if cnt > 0 and cnt % 3 == 0:
			out = "," + out
		out = s[i] + out
		cnt += 1
	return out
