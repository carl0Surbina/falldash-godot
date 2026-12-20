class_name Perks
extends RefCounted

const RARITY_WEIGHTS: Dictionary = {
	"common": 52.0,
	"rare": 28.0,
	"epic": 14.0,
	"legendary": 6.0,
}

static func make_base_stats() -> Dictionary:
	return {
		"max_hearts": 1,
		"has_jump": false,
		"has_dash": true,
		"air_dashes": 1,
		"landing_boost": 1.0,
		"top_speed": 44.2,
		"accel": 1.0,
		"magnet": 3.8,
		"coin_mult": 1.0,
		"jump_power": 0.60,
		"dash_power": 1.0,
		"dash_cd_mult": 1.0,
		"ramp_boost": 1.0,
		"skim_speed": 1.0,
		"drop_cd_refund": 0.0,
		"prism_shield_max": 0,
		"double_drop_nova": false,
	}

static func all_perks() -> Array[Dictionary]:
	return [
		# --- COMMON (~52%) ---
		{
			"id": "max_heart",
			"title": "Aqua Heart",
			"rarity": "common",
			"tag": "SURVIVAL",
			"desc": "+1 Max Heart and immediately restore +1 Heart.",
			"max": 4,
		},
		{
			"id": "landing_boost",
			"title": "Slope Hunter",
			"rarity": "common",
			"tag": "MOMENTUM",
			"desc": "+25% extra speed gained on downhill slope drops.",
			"max": 4,
		},
		{
			"id": "top_speed",
			"title": "Overdrive",
			"rarity": "common",
			"tag": "SPEED",
			"desc": "+5 m/s maximum gliding speed down hills.",
			"max": 4,
		},
		{
			"id": "magnet",
			"title": "Aqua Magnet",
			"rarity": "common",
			"tag": "UTILITY",
			"desc": "+4.5m pickup attraction radius for bubbles.",
			"max": 4,
		},
		{
			"id": "coin_mult",
			"title": "Bubble Rush",
			"rarity": "common",
			"tag": "SCORE",
			"desc": "+0.5x bubble value multiplier for this run.",
			"max": 4,
		},
		{
			"id": "accel",
			"title": "Hydro Flow",
			"rarity": "common",
			"tag": "SPEED",
			"desc": "+15% downhill acceleration and quicker recovery.",
			"max": 4,
		},
		# --- RARE (~28%) ---
		{
			"id": "turbo_dash",
			"title": "Turbo Jet",
			"rarity": "rare",
			"tag": "DASH",
			"desc": "+25% stronger swipe-up dash burst and 15% faster cooldown.",
			"max": 3,
		},
		{
			"id": "ramp_master",
			"title": "Ramp Surge",
			"rarity": "rare",
			"tag": "AIR",
			"desc": "+30% launch height & speed off mossy ramp rocks and curved roots.",
			"max": 3,
		},
		{
			"id": "skim_turbo",
			"title": "Hydro Skimmer",
			"rarity": "rare",
			"tag": "RIVER",
			"desc": "+20% speed boost when skimming rivers or gliding on frozen ice.",
			"max": 3,
		},
		{
			"id": "drop_charge",
			"title": "Dive Capacitor",
			"rarity": "rare",
			"tag": "COMBO",
			"desc": "Clean downhill slope drops refund 45% of your dash cooldown.",
			"max": 2,
		},
		{
			"id": "bubble_trail",
			"title": "Dew Surge",
			"rarity": "rare",
			"tag": "UTILITY",
			"desc": "+3.5m magnet radius and +0.5x bubble multiplier.",
			"max": 3,
		},
		# --- EPIC (~14%) ---
		{
			"id": "extra_dash",
			"title": "Air Dash +1",
			"rarity": "epic",
			"tag": "DASH",
			"desc": "Store +1 extra swipe-up dash charge before touching down.",
			"max": 2,
		},
		{
			"id": "tidal_surge",
			"title": "Tidal Surge",
			"rarity": "epic",
			"tag": "MOMENTUM",
			"desc": "+45% downhill slope-drop speed burst and +4 m/s top speed.",
			"max": 2,
		},
		{
			"id": "prism_shield",
			"title": "Prism Bubble Shield",
			"rarity": "epic",
			"tag": "DEFENSE",
			"desc": "Absorb 1 obstacle crash per biome zone without losing a heart.",
			"max": 2,
		},
		{
			"id": "skyline_magnet",
			"title": "Skyline Magnet",
			"rarity": "epic",
			"tag": "UTILITY",
			"desc": "+10m bubble pull radius and +1.0x bubble value multiplier.",
			"max": 2,
		},
		# --- LEGENDARY (~6%) ---
		{
			"id": "poseidon_core",
			"title": "Poseidon Core",
			"rarity": "legendary",
			"tag": "MYTHIC",
			"desc": "+1 Max Heart, +9 m/s top speed, and +35% slope-drop boost.",
			"max": 1,
		},
		{
			"id": "golden_current",
			"title": "Golden Current",
			"rarity": "legendary",
			"tag": "MYTHIC",
			"desc": "+2.0x bubble value, +1 dash charge, and +35% river/ice glide speed.",
			"max": 1,
		},
		{
			"id": "double_drop_nova",
			"title": "Double Drop Nova",
			"rarity": "legendary",
			"tag": "MYTHIC",
			"desc": "Every clean slope drop unleashes a +55% nova boost and resets dash.",
			"max": 1,
		},
	]

static func apply_perk(stats: Dictionary, owned: Dictionary, perk_id: String) -> void:
	owned[perk_id] = int(owned.get(perk_id, 0)) + 1
	match perk_id:
		"max_heart":
			stats["max_hearts"] = int(stats.get("max_hearts", 1)) + 1
		"landing_boost":
			stats["landing_boost"] = float(stats["landing_boost"]) + 0.25
		"top_speed":
			stats["top_speed"] = float(stats["top_speed"]) + 4.25
		"magnet":
			stats["magnet"] = float(stats["magnet"]) + 4.5
		"coin_mult":
			stats["coin_mult"] = float(stats["coin_mult"]) + 0.5
		"accel":
			stats["accel"] = float(stats["accel"]) + 0.15
		"turbo_dash":
			stats["dash_power"] = float(stats["dash_power"]) + 0.25
			stats["dash_cd_mult"] = maxf(0.45, float(stats.get("dash_cd_mult", 1.0)) * 0.85)
		"ramp_master":
			stats["ramp_boost"] = float(stats.get("ramp_boost", 1.0)) + 0.30
		"skim_turbo":
			stats["skim_speed"] = float(stats.get("skim_speed", 1.0)) + 0.20
		"drop_charge":
			stats["drop_cd_refund"] = minf(1.0, float(stats.get("drop_cd_refund", 0.0)) + 0.45)
		"bubble_trail":
			stats["magnet"] = float(stats["magnet"]) + 3.5
			stats["coin_mult"] = float(stats["coin_mult"]) + 0.5
		"extra_dash":
			stats["air_dashes"] = int(stats["air_dashes"]) + 1
		"tidal_surge":
			stats["landing_boost"] = float(stats["landing_boost"]) + 0.45
			stats["top_speed"] = float(stats["top_speed"]) + 3.4
		"prism_shield":
			stats["prism_shield_max"] = int(stats.get("prism_shield_max", 0)) + 1
		"skyline_magnet":
			stats["magnet"] = float(stats["magnet"]) + 10.0
			stats["coin_mult"] = float(stats["coin_mult"]) + 1.0
		"poseidon_core":
			stats["max_hearts"] = int(stats.get("max_hearts", 1)) + 1
			stats["top_speed"] = float(stats["top_speed"]) + 7.65
			stats["landing_boost"] = float(stats["landing_boost"]) + 0.35
		"golden_current":
			stats["coin_mult"] = float(stats["coin_mult"]) + 2.0
			stats["air_dashes"] = int(stats["air_dashes"]) + 1
			stats["skim_speed"] = float(stats.get("skim_speed", 1.0)) + 0.35
		"double_drop_nova":
			stats["double_drop_nova"] = true
			stats["landing_boost"] = float(stats["landing_boost"]) + 0.55

static func _roll_rarity() -> String:
	var r: float = randf() * 100.0
	if r < 52.0:
		return "common"
	elif r < 80.0:
		return "rare"
	elif r < 94.0:
		return "epic"
	return "legendary"

static func pick_choices(owned: Dictionary, count: int = 3) -> Array[Dictionary]:
	var by_rarity: Dictionary = {"common": [], "rare": [], "epic": [], "legendary": []}
	var all_avail: Array[Dictionary] = []
	for p in all_perks():
		var pid: String = str(p["id"])
		if int(owned.get(pid, 0)) >= int(p["max"]):
			continue
		if p.has("requires") and int(owned.get(str(p["requires"]), 0)) <= 0:
			continue
		var rar: String = str(p.get("rarity", "common"))
		(by_rarity[rar] as Array).append(p)
		all_avail.append(p)

	var chosen: Array[Dictionary] = []
	var used_ids: Dictionary = {}
	for _slot in range(count):
		if all_avail.is_empty():
			break
		var target_rar: String = _roll_rarity()
		var bucket: Array = []
		for cand in (by_rarity[target_rar] as Array):
			if not used_ids.has(str(cand["id"])):
				bucket.append(cand)
		if bucket.is_empty():
			for cand in all_avail:
				if not used_ids.has(str(cand["id"])):
					bucket.append(cand)
		if bucket.is_empty():
			break
		var pick: Dictionary = bucket[randi() % bucket.size()]
		used_ids[str(pick["id"])] = true
		chosen.append(pick)
	return chosen
