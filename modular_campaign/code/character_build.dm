// ============================================================================
// CAMPAIGN MODE: character build
//
// Replaces the old class / virtue / statpack choices with one explicit build:
//   - stat point-buy (deltas from the base value of 10)
//   - skill levels (0-6)
//   - traits picked from the traits that already exist in the game
//
// Data lives in /datum/campaign_build, stored on the player's preferences and
// saved with the character slot as one JSON string. Limits come from
// GLOB.campaign_settings (see campaign_settings.dm).
// ============================================================================

/// The seven stat keys, in display order.
/proc/get_campaign_stat_keys()
	return list(STATKEY_STR, STATKEY_PER, STATKEY_INT, STATKEY_CON, STATKEY_WIL, STATKEY_SPD, STATKEY_LCK)

/// All skills a player can pick: path -> list("name", "category", "desc").
/// Abstract category types (combat, craft, ...) are excluded.
/proc/get_campaign_skill_catalog()
	var/static/list/catalog
	if(!catalog)
		catalog = list()
		for(var/datum/skill/S as anything in subtypesof(/datum/skill))
			if(initial(S.abstract_type) == S)
				continue
			var/parent_path = initial(S.parent_type)
			var/datum/skill/P = parent_path
			catalog[S] = list(
				"name" = initial(S.name),
				"category" = initial(P.name),
				"desc" = initial(S.desc),
			)
	return catalog

/// Traits a player can pick: trait string -> description (from the game's own trait list).
/// show_all = FALSE limits the result to the curated list (campaign_trait_categories.dm).
/// Validation (saving, loading, toggling) always uses show_all = TRUE so that anything the GM approved stays valid.
/proc/get_campaign_trait_catalog(show_all = TRUE)
	var/list/catalog = list()
	for(var/trait in GLOB.roguetraits)
		if(trait in GLOB.campaign_settings.hidden_traits)
			continue
		if(!show_all && !get_campaign_trait_category(trait))
			continue
		catalog[trait] = GLOB.roguetraits[trait]
	return catalog

/// Category of a curated trait, or null if the trait is not on the curated list.
/proc/get_campaign_trait_category(trait)
	var/static/list/lookup
	if(!lookup)
		lookup = list()
		for(var/category in GLOB.campaign_trait_categories)
			for(var/entry in GLOB.campaign_trait_categories[category])
				lookup[entry] = category
	return lookup[trait]

/// Removes <tags> from game text (trait/skill descriptions contain span markup).
/proc/campaign_strip_tags(text)
	var/out = "[text]"
	var/start = findtext(out, "<")
	while(start)
		var/end = findtext(out, ">", start)
		if(!end)
			break
		out = copytext(out, 1, start) + copytext(out, end + 1)
		start = findtext(out, "<")
	return out

/datum/preferences
	/// The campaign character build for the currently loaded slot.
	var/datum/campaign_build/campaign_build

/datum/campaign_build
	/// stat key -> change from the base value (10). Negative = lowered.
	var/list/stat_deltas = list()
	/// skill typepath -> level (1-6). Absent / 0 = untrained.
	var/list/skills = list()
	/// Chosen trait strings.
	var/list/traits = list()
	/// "Remove limits" button state. While TRUE no limit is checked.
	var/limits_off = FALSE

/datum/campaign_build/New()
	. = ..()
	reset_stats()

/datum/campaign_build/proc/reset_stats()
	stat_deltas = list()
	for(var/stat in get_campaign_stat_keys())
		stat_deltas[stat] = 0

// ----- Stat accounting -----------------------------------------------------

/// Returns list(points_spent, lowerings_used) for a set of deltas.
/datum/campaign_build/proc/calc_stat_usage(list/deltas)
	var/datum/campaign_settings/CS = GLOB.campaign_settings
	var/spent = 0
	var/lowerings = 0
	for(var/stat in deltas)
		var/delta = deltas[stat]
		if(delta > 0)
			spent += delta * CS.raise_cost_for(stat)
		else if(delta < 0)
			lowerings += -delta
	return list(spent, lowerings)

/// Points the build may spend in total (free points + refunds from lowering).
/datum/campaign_build/proc/get_stat_points_total()
	var/datum/campaign_settings/CS = GLOB.campaign_settings
	var/list/usage = calc_stat_usage(stat_deltas)
	return CS.free_stat_points + min(usage[2], CS.max_stat_lowerings) * CS.lowering_refund

/// Points still available to spend (can be negative if limits are off).
/datum/campaign_build/proc/get_stat_points_left()
	var/list/usage = calc_stat_usage(stat_deltas)
	return get_stat_points_total() - usage[1]

/// Returns null if the deltas are allowed, otherwise a short reason text.
/datum/campaign_build/proc/check_stat_deltas(list/deltas)
	if(limits_off)
		return null
	var/datum/campaign_settings/CS = GLOB.campaign_settings
	for(var/stat in deltas)
		if(deltas[stat] > CS.max_raise_per_stat)
			return "[stat] cannot be raised that far."
		if(deltas[stat] < -CS.max_lower_per_stat)
			return "[stat] cannot be lowered that far."
	var/list/usage = calc_stat_usage(deltas)
	if(usage[2] > CS.max_stat_lowerings)
		return "You can lower stats at most [CS.max_stat_lowerings] times."
	var/total = CS.free_stat_points + usage[2] * CS.lowering_refund
	if(usage[1] > total)
		return "Not enough stat points."
	return null

/// Try to move one stat by `step` (+1 / -1). Returns null on success, else the reason.
/datum/campaign_build/proc/try_step_stat(stat, step)
	if(!(stat in stat_deltas))
		return "Unknown stat."
	var/list/test = stat_deltas.Copy()
	test[stat] += step
	var/error = check_stat_deltas(test)
	if(error)
		return error
	stat_deltas = test
	return null

// ----- Skills & traits -----------------------------------------------------

/// Set a skill level. Returns null on success, else the reason.
/datum/campaign_build/proc/try_set_skill(skill_path, level)
	if(!(skill_path in get_campaign_skill_catalog()))
		return "Unknown skill."
	level = clamp(round(level), SKILL_LEVEL_NONE, SKILL_LEVEL_LEGENDARY)
	var/datum/campaign_settings/CS = GLOB.campaign_settings
	if(!limits_off)
		if(level > CS.max_skill_level)
			return "Skill level too high."
		if(!isnull(CS.max_total_skill_levels))
			var/total = level
			for(var/other in skills)
				if(other != skill_path)
					total += skills[other]
			if(total > CS.max_total_skill_levels)
				return "Too many total skill levels."
	if(level <= SKILL_LEVEL_NONE)
		skills -= skill_path
	else
		skills[skill_path] = level
	return null

/// Add or remove a trait. Returns null on success, else the reason.
/datum/campaign_build/proc/try_toggle_trait(trait)
	if(trait in traits)
		traits -= trait
		return null
	if(!(trait in get_campaign_trait_catalog()))
		return "Unknown trait."
	var/datum/campaign_settings/CS = GLOB.campaign_settings
	if(!limits_off && !isnull(CS.max_traits) && length(traits) >= CS.max_traits)
		return "Too many traits."
	traits += trait
	return null

/// Flip the "remove limits" button. Turning limits back on re-checks the stats
/// and resets them if they no longer fit.
/datum/campaign_build/proc/set_limits_off(new_state)
	if(new_state && !GLOB.campaign_settings.allow_limits_toggle)
		return "Removing limits is disabled."
	limits_off = new_state ? TRUE : FALSE
	if(!limits_off && check_stat_deltas(stat_deltas))
		reset_stats()
	return null

// ----- Save / load ---------------------------------------------------------

/datum/campaign_build/proc/to_json()
	var/list/skill_out = list()
	for(var/path in skills)
		skill_out["[path]"] = skills[path]
	return json_encode(list(
		"stats" = stat_deltas,
		"skills" = skill_out,
		"traits" = traits,
		"limits_off" = limits_off,
	))

/// Load from a saved JSON string. Anything unknown or invalid is dropped silently.
/datum/campaign_build/proc/load_json(json_text)
	if(!istext(json_text) || !length(json_text))
		return
	var/list/data = json_decode(json_text)
	if(!islist(data))
		return

	limits_off = data["limits_off"] ? TRUE : FALSE

	var/list/in_stats = data["stats"]
	if(islist(in_stats))
		for(var/stat in get_campaign_stat_keys())
			var/value = in_stats[stat]
			if(isnum(value))
				stat_deltas[stat] = round(value)
	if(check_stat_deltas(stat_deltas))
		reset_stats() // saved data no longer fits the limits

	var/list/in_skills = data["skills"]
	if(islist(in_skills))
		var/list/skill_catalog = get_campaign_skill_catalog()
		for(var/key in in_skills)
			var/path = text2path(key)
			var/level = in_skills[key]
			if(!path || !isnum(level) || !(path in skill_catalog))
				continue
			level = clamp(round(level), SKILL_LEVEL_NONE, SKILL_LEVEL_LEGENDARY)
			if(level > SKILL_LEVEL_NONE)
				skills[path] = level

	var/list/in_traits = data["traits"]
	if(islist(in_traits))
		var/list/trait_catalog = get_campaign_trait_catalog()
		for(var/trait in in_traits)
			if((trait in trait_catalog) && !(trait in traits))
				traits += trait

// ----- Applying to a character --------------------------------------------

/// Apply the build to a spawned human. Stats are applied as deltas on top of
/// whatever roll_stats() produced (base 10, race bonus, age).
/datum/campaign_build/proc/apply_to_human(mob/living/carbon/human/H)
	if(!H)
		return
	if(check_stat_deltas(stat_deltas))
		to_chat(H, span_warning("Your stat allocation was invalid and was ignored."))
	else
		for(var/stat in stat_deltas)
			if(stat_deltas[stat])
				H.change_stat(stat, stat_deltas[stat])
	for(var/path in skills)
		H.adjust_skillrank_up_to(path, skills[path], TRUE)
	for(var/trait in traits)
		ADD_TRAIT(H, trait, CAMPAIGN_BUILD_TRAIT)

/// Called from apply_character_post_equipment() (code/_globalvars/special_traits.dm).
/proc/apply_prefs_campaign_build(mob/living/carbon/human/character, client/player)
	if(!GLOB.campaign_settings.campaign_mode)
		return
	if(!player)
		player = character.client
	if(!player?.prefs?.campaign_build)
		return
	player.prefs.campaign_build.apply_to_human(character)

/datum/preferences/proc/_load_campaign_build(S)
	var/json_text
	S["campaign_build"] >> json_text
	campaign_build = new /datum/campaign_build()
	campaign_build.load_json(json_text)
