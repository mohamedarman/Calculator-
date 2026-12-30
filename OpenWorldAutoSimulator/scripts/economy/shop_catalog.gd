class_name ShopCatalog
extends RefCounted
## Complete catalog of buyable items for Marudham's Food Shops, General Stores,
## and Gun Shop (Marudham Armory). Every item executes real gameplay effects.

const SHOP_TITLES: Dictionary = {
	"food_shop": "ANNAPOORNA MESS & CHAI",
	"general_shop": "KAVERI MART",
	"gun_shop": "MARUDHAM ARMORY",
}

const SHOP_SUBTITLES: Dictionary = {
	"food_shop": "Hot South Indian food · Eat now or save in Bag",
	"general_shop": "Drinks, first aid & vehicle repair kits",
	"gun_shop": "Fictional weapons & ammo packs · Owned weapons stay saved",
}

const ITEMS: Dictionary = {
	# --- Food items ---
	"filter_coffee": {
		"id": "filter_coffee",
		"name": "Filter Coffee",
		"desc": "Hot brass-tumbler coffee · +18 HP",
		"price": 25,
		"kind": "food",
		"heal": 18.0,
		"color": Color(0.76, 0.50, 0.24, 1.0),
	},
	"samosa_plate": {
		"id": "samosa_plate",
		"name": "Samosa Plate",
		"desc": "Crispy spiced snacks · +26 HP",
		"price": 40,
		"kind": "food",
		"heal": 26.0,
		"color": Color(0.92, 0.66, 0.22, 1.0),
	},
	"idli_sambar": {
		"id": "idli_sambar",
		"name": "Idli Sambar",
		"desc": "Steamed idli with sambar · +38 HP",
		"price": 55,
		"kind": "food",
		"heal": 38.0,
		"color": Color(0.96, 0.94, 0.84, 1.0),
	},
	"masala_dosa": {
		"id": "masala_dosa",
		"name": "Masala Dosa",
		"desc": "Crispy roast dosa & chutney · +52 HP",
		"price": 80,
		"kind": "food",
		"heal": 52.0,
		"color": Color(0.95, 0.72, 0.24, 1.0),
	},
	"biryani": {
		"id": "biryani",
		"name": "Marudham Biryani",
		"desc": "Full meal · Restores +85 HP",
		"price": 140,
		"kind": "food",
		"heal": 85.0,
		"color": Color(0.94, 0.44, 0.18, 1.0),
	},
	# --- General store items ---
	"tender_coconut": {
		"id": "tender_coconut",
		"name": "Tender Coconut",
		"desc": "Fresh highway elaneer · +22 HP",
		"price": 30,
		"kind": "food",
		"heal": 22.0,
		"color": Color(0.36, 0.82, 0.44, 1.0),
	},
	"energy_drink": {
		"id": "energy_drink",
		"name": "Delta Fizz Drink",
		"desc": "Cool energy boost · +40 HP",
		"price": 60,
		"kind": "food",
		"heal": 40.0,
		"color": Color(0.24, 0.82, 0.96, 1.0),
	},
	"first_aid": {
		"id": "first_aid",
		"name": "First Aid Kit",
		"desc": "Full medical kit · Restores 100 HP",
		"price": 180,
		"kind": "food",
		"heal": 100.0,
		"color": Color(0.96, 0.34, 0.32, 1.0),
	},
	"repair_kit": {
		"id": "repair_kit",
		"name": "Vehicle Repair Kit",
		"desc": "Repairs all nearby vehicles to 100%",
		"price": 250,
		"kind": "repair",
		"color": Color(0.34, 0.72, 0.98, 1.0),
	},
	# --- Gun shop (Marudham Armory) items ---
	"ammo_dart": {
		"id": "ammo_dart",
		"name": "Dart Pistol Ammo",
		"desc": "+36 reserve rounds",
		"price": 90,
		"kind": "ammo",
		"weapon_id": "dart_pistol",
		"ammo_amount": 36,
		"color": Color(0.28, 0.88, 1.0, 1.0),
	},
	"wpn_arc_repeater": {
		"id": "wpn_arc_repeater",
		"name": "Arc Repeater",
		"desc": "Rapid-fire auto rifle · Slot 3",
		"price": 850,
		"kind": "weapon",
		"weapon_id": "arc_repeater",
		"bonus_ammo": 84,
		"color": Color(1.0, 0.46, 0.20, 1.0),
	},
	"ammo_arc": {
		"id": "ammo_arc",
		"name": "Arc Repeater Ammo",
		"desc": "+56 reserve rounds",
		"price": 120,
		"kind": "ammo",
		"weapon_id": "arc_repeater",
		"ammo_amount": 56,
		"color": Color(1.0, 0.56, 0.28, 1.0),
	},
	"wpn_sonic_shotgun": {
		"id": "wpn_sonic_shotgun",
		"name": "Sonic Shotgun",
		"desc": "6-pellet close-range blaster · Slot 4",
		"price": 1250,
		"kind": "weapon",
		"weapon_id": "sonic_shotgun",
		"bonus_ammo": 24,
		"color": Color(0.98, 0.78, 0.24, 1.0),
	},
	"ammo_sonic": {
		"id": "ammo_sonic",
		"name": "Sonic Shotgun Ammo",
		"desc": "+24 reserve shells",
		"price": 140,
		"kind": "ammo",
		"weapon_id": "sonic_shotgun",
		"ammo_amount": 24,
		"color": Color(0.98, 0.82, 0.34, 1.0),
	},
	"wpn_plasma_carbine": {
		"id": "wpn_plasma_carbine",
		"name": "Plasma Carbine",
		"desc": "Heavy long-range pulse rifle · Slot 5",
		"price": 1900,
		"kind": "weapon",
		"weapon_id": "plasma_carbine",
		"bonus_ammo": 72,
		"color": Color(0.76, 0.36, 1.0, 1.0),
	},
	"ammo_plasma": {
		"id": "ammo_plasma",
		"name": "Plasma Carbine Ammo",
		"desc": "+48 reserve cells",
		"price": 160,
		"kind": "ammo",
		"weapon_id": "plasma_carbine",
		"ammo_amount": 48,
		"color": Color(0.82, 0.48, 1.0, 1.0),
	},
}

const SHOP_LISTS: Dictionary = {
	"food_shop": ["filter_coffee", "samosa_plate", "idli_sambar", "masala_dosa", "biryani"],
	"general_shop": ["tender_coconut", "energy_drink", "first_aid", "repair_kit"],
	"gun_shop": [
		"ammo_dart",
		"wpn_arc_repeater",
		"ammo_arc",
		"wpn_sonic_shotgun",
		"ammo_sonic",
		"wpn_plasma_carbine",
		"ammo_plasma",
	],
}


static func get_shop_items(shop_kind: String) -> Array[Dictionary]:
	var ids: Array = SHOP_LISTS.get(shop_kind, SHOP_LISTS["food_shop"]) as Array
	var out: Array[Dictionary] = []
	for id_v: Variant in ids:
		var k: String = str(id_v)
		if ITEMS.has(k):
			out.append(ITEMS[k] as Dictionary)
	return out


static func get_item(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {}) as Dictionary
