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
	var/list/route_options = list()
	var/list/reward_claimed = list()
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
	route_options.Cut()
	if(room == ROGUE_CAMPAIGN_ROOMS_PER_FLOOR - 1)
		route_options += "Boss"
	else
		route_options = list("Left", "Center", "Right")
	ready_players.Cut()
	state = ROGUE_CAMPAIGN_STATE_ROUTE
	return TRUE

/datum/rogue_campaign/proc/finish_reward()
	if(state != ROGUE_CAMPAIGN_STATE_REWARD)
		return FALSE
	for(var/player_key in players)
		if(!(player_key in reward_claimed))
			return FALSE
	reward_claimed.Cut()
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
	if(state != ROGUE_CAMPAIGN_STATE_ROUTE || !(route_id in route_options) || !players.len || ready_players.len < players.len)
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
	reward_claimed.Cut()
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

/datum/rogue_campaign/proc/choose_specialization(client/C, choice)
	if(!is_player(C) || state != ROGUE_CAMPAIGN_STATE_HUB || room || floor != 1)
		return FALSE
	if(!(choice in list("Healer", "Tank", "DPS")))
		return FALSE
	var/datum/rogue_campaign_profile/P = get_profile(C)
	P.specialization = choice
	return TRUE

/datum/rogue_campaign/proc/claim_reward(client/C, choice)
	if(!is_player(C) || state != ROGUE_CAMPAIGN_STATE_REWARD || (C.ckey in reward_claimed))
		return FALSE
	var/datum/rogue_campaign_profile/P = get_profile(C)
	if(!P.specialization || choice != P.specialization)
		return FALSE
	P.bonuses += choice
	reward_claimed |= C.ckey
	finish_reward()
	return TRUE

/datum/rogue_campaign/proc/unregister_game_master(client/C)
	if(!is_game_master(C))
		return FALSE
	game_masters -= C.ckey
	return TRUE

/datum/rogue_campaign/proc/state_name()
	switch(state)
		if(ROGUE_CAMPAIGN_STATE_LOBBY)
			return "Lobby"
		if(ROGUE_CAMPAIGN_STATE_HUB)
			return "Hub"
		if(ROGUE_CAMPAIGN_STATE_ROUTE)
			return "Route"
		if(ROGUE_CAMPAIGN_STATE_ENCOUNTER)
			return "Encounter"
		if(ROGUE_CAMPAIGN_STATE_REWARD)
			return "Reward"
		if(ROGUE_CAMPAIGN_STATE_BOSS)
			return "Boss"
		if(ROGUE_CAMPAIGN_STATE_COMPLETE)
			return "Complete"
	return "Unknown"

/client/verb/rogue_campaign_menu()
	set name = "Campaign"
	set category = "Campaign"
	var/datum/rogue_campaign/C = GLOB.rogue_campaign
	if(!C)
		return
	var/list/actions = list("Status")
	if(C.is_player(src))
		actions += "Leave"
		if(C.state == ROGUE_CAMPAIGN_STATE_HUB && C.floor == 1 && !C.room)
			actions += "Specialization"
		if(C.state == ROGUE_CAMPAIGN_STATE_ROUTE)
			actions += list("Ready", "Not ready")
		if(C.state == ROGUE_CAMPAIGN_STATE_REWARD)
			actions += "Claim reward"
	else if(C.is_game_master(src))
		actions += "Leave GM"
		if(C.state == ROGUE_CAMPAIGN_STATE_LOBBY || C.state == ROGUE_CAMPAIGN_STATE_COMPLETE)
			actions += "Start run"
		if(C.state == ROGUE_CAMPAIGN_STATE_HUB)
			actions += "Open route"
		if(C.state == ROGUE_CAMPAIGN_STATE_ROUTE)
			actions += "Start encounter"
		if(C.is_encounter())
			actions += list("Resolve encounter", "Return to checkpoint")
	else
		actions += list("Join player", "Join GM")
	var/action = input(src, "Campaign action (diagnostic build 2)", "Campaign") as null|anything in actions
	world.log << "CAMPAIGN MENU: [ckey] action=[action]"
	if(!action)
		return
	to_chat(src, "Campaign selected: [action]")
	switch(action)
		if("Status")
			to_chat(src, "Campaign: [C.state_name()] | Floor [C.floor]/[ROGUE_CAMPAIGN_MAX_FLOORS] | Cleared rooms [C.room]/[ROGUE_CAMPAIGN_ROOMS_PER_FLOOR] | Players [C.players.len]/[C.max_players] | Ready [C.ready_players.len]")
			if(C.is_player(src))
				var/datum/rogue_campaign_profile/P = C.get_profile(src)
				to_chat(src, "Currency: [P.currency] | Specialization: [P.specialization] | Bonuses: [P.bonuses.len]")
		if("Join player")
			if(C.register_player(src))
				to_chat(src, span_notice("Campaign: joined as Player."))
			else
				to_chat(src, span_warning("Campaign: unable to join as Player. Check party capacity, role and run state."))
		if("Join GM")
			if(C.register_game_master(src))
				to_chat(src, span_notice("Campaign: joined as GM."))
			else
				to_chat(src, span_warning("Campaign: unable to join as GM."))
		if("Leave")
			if(C.is_player(src))
				C.unregister_player(src)
		if("Leave GM")
			C.unregister_game_master(src)
		if("Specialization")
			var/choice = input(src, "Choose specialization", "Campaign") as null|anything in list("Healer", "Tank", "DPS")
			C.choose_specialization(src, choice)
		if("Ready")
			C.mark_ready(src)
		if("Not ready")
			C.mark_ready(src, FALSE)
		if("Claim reward")
			var/datum/rogue_campaign_profile/P = C.get_profile(src, FALSE)
			if(P)
				C.claim_reward(src, P.specialization)
		if("Start run")
			if(C.is_game_master(src))
				C.start_new_run()
		if("Open route")
			if(C.is_game_master(src))
				C.open_route()
		if("Start encounter")
			var/route = input(src, "Choose route", "Campaign") as null|anything in C.route_options
			if(C.is_game_master(src))
				C.start_encounter(route)
		if("Resolve encounter")
			if(C.is_game_master(src))
				if(C.state == ROGUE_CAMPAIGN_STATE_BOSS)
					C.finish_boss()
				else
					C.complete_room()
		if("Return to checkpoint")
			if(C.is_game_master(src))
				C.return_to_checkpoint()

	if(action != "Status")
		world.log << "CAMPAIGN MENU: [ckey] completed [action]"
		spawn(1)
			if(src)
				rogue_campaign_menu()

GLOBAL_DATUM_INIT(rogue_campaign, /datum/rogue_campaign, new)
