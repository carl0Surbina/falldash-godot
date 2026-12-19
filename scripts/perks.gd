class_name Perks
extends RefCounted

static func make_base_stats() -> Dictionary:
	return {
		"max_hearts": 1,
		"has_jump": false,
		"has_dash": false,
		"air_dashes": 0,
		"landing_boost": 1.0,
		"top_speed": 52.0,
		"accel": 1.0,
		"magnet": 3.5,
		"coin_mult": 1.0,
		"jump_power": 0.60,
		"dash_power": 1.0,
	}

static func all_perks() -> Array[Dictionary]:
	return [
		{
			"id": "max_heart",
			"title": "Aqua Heart",
			"tag": "SURVIVAL",
			"desc": "+1 Max Heart and immediately restore +1 Heart.",
			"max": 4,
		},
		{
			"id": "unlock_jump",
			"title": "Droplet Hop",
			"tag": "ABILITY",
			"desc": "Unlock a crisp JUMP button for clean crest & obstacle clearance.",
			"max": 1,
		},
		{
			"id": "unlock_dash",
			"title": "Hydro Dash",
			"tag": "ABILITY",
			"desc": "Unlock a focused DASH burst (+10 m/s, 2.5s cooldown, 1 charge).",
			"max": 1,
		},
		{
			"id": "extra_dash",
			"title": "Air Dash +1",
			"tag": "EPIC",
			"desc": "Store +1 extra mid-air dash charge before touching down.",
			"max": 1,
			"requires": "unlock_dash",
		},
		{
			"id": "landing_boost",
			"title": "Slope Hunter",
			"tag": "MOMENTUM",
			"desc": "+25% extra speed gained on downhill perfect landings.",
			"max": 4,
		},
		{
			"id": "top_speed",
			"title": "Overdrive",
			"tag": "SPEED",
			"desc": "+6 m/s maximum gliding speed down hills.",
			"max": 4,
		},
		{
			"id": "magnet",
			"title": "Aqua Magnet",
			"tag": "UTILITY",
			"desc": "+4.0m pickup attraction radius for bubbles.",
			"max": 4,
		},
		{
			"id": "coin_mult",
			"title": "Bubble Rush",
			"tag": "SCORE",
			"desc": "+0.5x bubble value multiplier for the rest of the run.",
			"max": 4,
		},
		{
			"id": "spring_jump",
			"title": "Spring Crest",
			"tag": "ABILITY+",
			"desc": "+15% higher jump hop impulse.",
			"max": 2,
			"requires": "unlock_jump",
		},
		{
			"id": "turbo_dash",
			"title": "Turbo Jet",
			"tag": "ABILITY+",
			"desc": "+20% stronger forward dash velocity burst.",
			"max": 2,
			"requires": "unlock_dash",
		},
		{
			"id": "accel",
			"title": "Hydro Flow",
			"tag": "SPEED",
			"desc": "+15% ground acceleration and quicker recovery.",
			"max": 4,
		},
	]

static func apply_perk(stats: Dictionary, owned: Dictionary, perk_id: String) -> void:
	owned[perk_id] = int(owned.get(perk_id, 0)) + 1
	match perk_id:
		"max_heart":
			stats["max_hearts"] = int(stats.get("max_hearts", 1)) + 1
		"unlock_jump":
			stats["has_jump"] = true
		"unlock_dash":
			stats["has_dash"] = true
			stats["air_dashes"] = maxi(int(stats["air_dashes"]), 1)
		"extra_dash":
			stats["air_dashes"] = int(stats["air_dashes"]) + 1
		"landing_boost":
			stats["landing_boost"] = float(stats["landing_boost"]) + 0.25
		"top_speed":
			stats["top_speed"] = float(stats["top_speed"]) + 6.0
		"magnet":
			stats["magnet"] = float(stats["magnet"]) + 4.0
		"coin_mult":
			stats["coin_mult"] = float(stats["coin_mult"]) + 0.5
		"spring_jump":
			stats["jump_power"] = float(stats["jump_power"]) + 0.10
		"turbo_dash":
			stats["dash_power"] = float(stats["dash_power"]) + 0.20
		"accel":
			stats["accel"] = float(stats["accel"]) + 0.15

static func pick_choices(owned: Dictionary, count: int = 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for p in all_perks():
		var pid: String = str(p["id"])
		var cur: int = int(owned.get(pid, 0))
		if cur >= int(p["max"]):
			continue
		if p.has("requires") and int(owned.get(str(p["requires"]), 0)) <= 0:
			continue
		pool.append(p)
	pool.shuffle()
	var out: Array[Dictionary] = []
	for i in range(mini(count, pool.size())):
		out.append(pool[i])
	return out
