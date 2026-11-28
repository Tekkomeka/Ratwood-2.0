// ============================================================================
// CAMPAIGN MODE: tunable settings
//
// Everything that limits the character builder lives here, so limits can be
// tightened later without touching any logic. All values are plain vars on
// one datum: change the defaults below, or edit them at runtime (VV) on
// GLOB.campaign_settings.
// ============================================================================

/// Source string used for every trait the campaign builder grants.
#define CAMPAIGN_BUILD_TRAIT "campaign_build"

GLOBAL_DATUM_INIT(campaign_settings, /datum/campaign_settings, new)

/datum/campaign_settings
	/// Master switch. TRUE = the campaign build replaces statpack/virtue; FALSE = vanilla behaviour.
	var/campaign_mode = TRUE

	/// No connect-time notices (changelog, donator level, server links, MOTD...), the round starts at once.
	var/clean_start = TRUE

	/// Fixed time of day for the whole campaign: "dawn", "day", "dusk", "night", or null for the natural cycle.
	/// Admins can change it at any time with the Debug > SetTODOverride verb.
	var/default_time_of_day = "day"

	// ----- Stats -----------------------------------------------------------
	/// Points every character can spend on raising stats.
	var/free_stat_points = 8
	/// How many times a stat may be lowered by one step to earn extra points.
	var/max_stat_lowerings = 4
	/// Extra points earned per lowering step.
	var/lowering_refund = 1
	/// Cost of raising one step, per stat key. Stats not listed use default_raise_cost.
	var/list/raise_cost = list(
		STATKEY_STR = 2,
		STATKEY_SPD = 2,
	)
	var/default_raise_cost = 1
	/// Hard bounds on how far a stat may deviate from the base value (10).
	/// Only used while limits are ON; the "remove limits" button ignores them.
	var/max_raise_per_stat = 10
	var/max_lower_per_stat = 9

	/// If TRUE a player may press the "remove limits" button themselves
	/// (trust model: the GM allows it verbally). If FALSE the button is hidden.
	var/allow_limits_toggle = TRUE

	// ----- Skills ----------------------------------------------------------
	/// null = no limit. Otherwise the max total of skill levels a character may hold.
	var/max_total_skill_levels = null
	/// Highest level a player may pick for a skill (0-6). 6 = Legendary, no cap.
	var/max_skill_level = SKILL_LEVEL_LEGENDARY

	// ----- Traits ----------------------------------------------------------
	/// null = no limit. Otherwise max number of traits a character may pick.
	var/max_traits = null
	/// Traits (the trait string, e.g. TRAIT_NOBLE) hidden from the picker.
	/// Use for internal/engine flags you never want players to choose.
	var/list/hidden_traits = list()

/// Cost of raising one step of the given stat.
/datum/campaign_settings/proc/raise_cost_for(stat)
	if(stat in raise_cost)
		return raise_cost[stat]
	return default_raise_cost
