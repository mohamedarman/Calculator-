class_name WeaponData
extends RefCounted
## Definitions for Marudham's fictional non-gore combat equipment.

const LIST: Array[Dictionary] = [
	{
		"id": "wrench",
		"slot": 1,
		"name": "Pulse Wrench",
		"kind": "melee",
		"damage": 35.0,
		"fire_rate": 0.42,
		"range": 3.4,
		"mag_size": 0,
		"start_reserve": 0,
		"reload_time": 0.0,
		"auto": false,
		"color": Color(0.95, 0.72, 0.18, 1.0),
		"sfx": "baton_swing",
		"unlocked_default": true,
	},
	{
		"id": "dart_pistol",
		"slot": 2,
		"name": "Dart Pistol",
		"kind": "ranged",
		"damage": 28.0,
		"fire_rate": 0.24,
		"range": 58.0,
		"mag_size": 12,
		"start_reserve": 60,
		"reload_time": 1.05,
		"auto": false,
		"color": Color(0.28, 0.88, 1.0, 1.0),
		"sfx": "dart_fire",
		"unlocked_default": true,
	},
	{
		"id": "arc_repeater",
		"slot": 3,
		"name": "Arc Repeater",
		"kind": "ranged",
		"damage": 20.0,
		"fire_rate": 0.11,
		"range": 78.0,
		"mag_size": 28,
		"start_reserve": 112,
		"reload_time": 1.55,
		"auto": true,
		"color": Color(1.0, 0.46, 0.20, 1.0),
		"sfx": "arc_fire",
		"unlocked_default": false, # Unlockable via glowing world pickup near Bus Stand
	},
]
