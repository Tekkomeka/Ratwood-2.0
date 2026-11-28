/*
 * Roguelike campaign foundation.
 *
 * This controller is intentionally isolated from the normal round systems.
 * Existing role selection, character preferences, combat and AI remain intact
 * until a player explicitly enters campaign mode.
 */

#define ROGUE_CAMPAIGN_MAX_PLAYERS 3
#define ROGUE_CAMPAIGN_ROOMS_PER_FLOOR 10
#define ROGUE_CAMPAIGN_MAX_FLOORS 5
#define ROGUE_CAMPAIGN_KILL_REWARD 1

#define ROGUE_CAMPAIGN_STATE_LOBBY 1
#define ROGUE_CAMPAIGN_STATE_HUB 2
#define ROGUE_CAMPAIGN_STATE_ROUTE 3
#define ROGUE_CAMPAIGN_STATE_ENCOUNTER 4
#define ROGUE_CAMPAIGN_STATE_REWARD 5
#define ROGUE_CAMPAIGN_STATE_BOSS 6
#define ROGUE_CAMPAIGN_STATE_COMPLETE 7

/datum/rogue_campaign_profile
	var/ckey
	var/currency = 0
	var/floor = 1
	var/room = 0
	var/specialization
	var/list/bonuses = list()
	var/list/artifacts = list()
	var/checkpoint_floor = 1
	var/checkpoint_room = 0

/datum/rogue_campaign_profile/New(new_ckey)
	. = ..()
	ckey = new_ckey

/datum/rogue_campaign
	var/state = ROGUE_CAMPAIGN_STATE_LOBBY
	var/floor = 1
	var/room = 0
	var/max_players = ROGUE_CAMPAIGN_MAX_PLAYERS
	var/list/players = list()
	var/list/game_masters = list()
	var/list/profiles = list()
	var/list/ready_players = list()
	var/selected_route
	var/encounter_generation = 0
	var/checkpoint_floor = 1
	var/checkpoint_room = 0
	var/list/encounter_mobs = list()
	var/encounter_sealed = FALSE
	var/encounter_registered = 0

/datum/rogue_campaign/proc/get_profile(client/C, create_if_missing = TRUE)
	if(!C || !C.ckey)
		return
	var/player_key = ckey(C.ckey)
	var/datum/rogue_campaign_profile/profile = profiles[player_key]
	if(!profile && create_if_missing)
		profile = new(player_key)
		profiles[player_key] = profile
	return profile

/datum/rogue_campaign/proc/register_player(client/C)
	if(!C || !C.mob || is_game_master(C))
		return FALSE
	if(C.ckey in players)
		players[C.ckey] = C
		return TRUE
	if(state != ROGUE_CAMPAIGN_STATE_LOBBY && state != ROGUE_CAMPAIGN_STATE_COMPLETE)
		return FALSE
	if(players.len >= max_players)
		return FALSE
	players[C.ckey] = C
	get_profile(C)
	return TRUE

/datum/rogue_campaign/proc/unregister_player(client/C)
	if(!C)
		return
	players -= C.ckey
	ready_players -= C.ckey

/datum/rogue_campaign/proc/register_game_master(client/C)
	if(!C || !C.mob)
		return FALSE
	if(is_player(C))
		return FALSE
	game_masters[C.ckey] = C
	return TRUE

/datum/rogue_campaign/proc/is_game_master(client/C)
	return !!(C && game_masters[C.ckey] == C)

/datum/rogue_campaign/proc/is_player(client/C)
	return !!(C && players[C.ckey] == C)

/datum/rogue_campaign/proc/add_currency(client/C, amount)
	if(!is_player(C) || !isnum(amount) || amount <= 0 || round(amount) != amount)
		return FALSE
	var/datum/rogue_campaign_profile/profile = get_profile(C)
	profile.currency += amount
	return profile.currency

/datum/rogue_campaign/proc/spend_currency(client/C, amount)
	if(!is_player(C) || !isnum(amount) || amount <= 0 || round(amount) != amount)
		return FALSE
	var/datum/rogue_campaign_profile/profile = get_profile(C)
	if(profile.currency < amount)
		return FALSE
	profile.currency -= amount
	return TRUE

/datum/rogue_campaign/proc/start_new_run()
	if(state != ROGUE_CAMPAIGN_STATE_LOBBY && state != ROGUE_CAMPAIGN_STATE_COMPLETE)
		return FALSE
	if(!players.len)
		return FALSE
	floor = 1
	room = 0
	checkpoint_floor = 1
	checkpoint_room = 0
	clear_encounter()
	selected_route = null
	ready_players.Cut()
	profiles.Cut()
	for(var/player_key in players)
		var/client/C = players[player_key]
		if(C)
			get_profile(C)
	encounter_generation++
	state = ROGUE_CAMPAIGN_STATE_HUB
	return TRUE

/datum/rogue_campaign/proc/enter_hub()
	if(state != ROGUE_CAMPAIGN_STATE_LOBBY || !players.len)
		return FALSE
	return start_new_run()

/datum/rogue_campaign/proc/open_route()
	if(state != ROGUE_CAMPAIGN_STATE_HUB || !players.len || room >= ROGUE_CAMPAIGN_ROOMS_PER_FLOOR)
		return FALSE
	selected_route = null
	ready_players.Cut()
	state = ROGUE_CAMPAIGN_STATE_ROUTE
	return TRUE

/datum/rogue_campaign/proc/finish_reward()
	if(state != ROGUE_CAMPAIGN_STATE_REWARD)
		return FALSE
	state = ROGUE_CAMPAIGN_STATE_HUB
	return TRUE

/datum/rogue_campaign/proc/mark_ready(client/C, ready = TRUE)
	if(!is_player(C) || state != ROGUE_CAMPAIGN_STATE_ROUTE)
		return FALSE
	if(ready)
		ready_players |= C.ckey
	else
		ready_players -= C.ckey
	return ready_players.len >= players.len

/datum/rogue_campaign/proc/start_encounter(route_id)
	if(state != ROGUE_CAMPAIGN_STATE_ROUTE || !route_id || !players.len || ready_players.len < players.len)
		return FALSE
	clear_encounter()
	selected_route = route_id
	state = (room == ROGUE_CAMPAIGN_ROOMS_PER_FLOOR - 1) ? ROGUE_CAMPAIGN_STATE_BOSS : ROGUE_CAMPAIGN_STATE_ENCOUNTER
	encounter_generation++
	return TRUE

/datum/rogue_campaign/proc/is_encounter()
	return state == ROGUE_CAMPAIGN_STATE_ENCOUNTER || state == ROGUE_CAMPAIGN_STATE_BOSS

/datum/rogue_campaign/proc/clear_encounter()
	encounter_mobs.Cut()
	encounter_registered = 0
	encounter_sealed = FALSE

/datum/rogue_campaign/proc/register_encounter_mob(mob/living/M, generation)
	if(!is_encounter() || encounter_sealed || generation != encounter_generation || !M || M.stat == DEAD || (M in encounter_mobs))
		return FALSE
	encounter_mobs[M] = FALSE
	encounter_registered++
	return TRUE

/datum/rogue_campaign/proc/seal_encounter(generation)
	if(!is_encounter() || generation != encounter_generation || encounter_sealed || !encounter_registered)
		return FALSE
	encounter_sealed = TRUE
	return TRUE

/datum/rogue_campaign/proc/award_kill(mob/living/killed)
	if(!is_encounter() || !killed || killed.stat != DEAD || !(killed in encounter_mobs) || encounter_mobs[killed])
		return FALSE
	encounter_mobs[killed] = TRUE
	for(var/player_key in players)
		var/datum/rogue_campaign_profile/profile = profiles[player_key]
		if(profile)
			profile.currency += ROGUE_CAMPAIGN_KILL_REWARD
	return TRUE

/datum/rogue_campaign/proc/encounter_cleared()
	if(!is_encounter() || !encounter_sealed || !encounter_registered || encounter_mobs.len != encounter_registered)
		return FALSE
	for(var/mob/living/M in encounter_mobs)
		if(!encounter_mobs[M])
			return FALSE
	return TRUE

/datum/rogue_campaign/proc/save_checkpoint()
	checkpoint_floor = floor
	checkpoint_room = room
	for(var/player_key in players)
		var/datum/rogue_campaign_profile/profile = profiles[player_key]
		if(profile)
			profile.floor = floor
			profile.room = room
			profile.checkpoint_floor = floor
			profile.checkpoint_room = room

/datum/rogue_campaign/proc/complete_room()
	if(state != ROGUE_CAMPAIGN_STATE_ENCOUNTER || !encounter_cleared())
		return FALSE
	room++
	save_checkpoint()
	clear_encounter()
	ready_players.Cut()
	state = (room % 3 == 0) ? ROGUE_CAMPAIGN_STATE_REWARD : ROGUE_CAMPAIGN_STATE_HUB
	return TRUE

/datum/rogue_campaign/proc/finish_boss()
	if(state != ROGUE_CAMPAIGN_STATE_BOSS || room != ROGUE_CAMPAIGN_ROOMS_PER_FLOOR - 1 || !encounter_cleared())
		return FALSE
	room++
	clear_encounter()
	ready_players.Cut()
	if(floor >= ROGUE_CAMPAIGN_MAX_FLOORS)
		save_checkpoint()
		state = ROGUE_CAMPAIGN_STATE_COMPLETE
		return TRUE
	floor++
	room = 0
	save_checkpoint()
	state = ROGUE_CAMPAIGN_STATE_HUB
	return TRUE

/datum/rogue_campaign/proc/return_to_checkpoint()
	if(!is_encounter())
		return FALSE
	encounter_generation++
	clear_encounter()
	floor = checkpoint_floor
	room = checkpoint_room
	selected_route = null
	ready_players.Cut()
	state = ROGUE_CAMPAIGN_STATE_HUB
	return TRUE

GLOBAL_DATUM_INIT(rogue_campaign, /datum/rogue_campaign, new)
