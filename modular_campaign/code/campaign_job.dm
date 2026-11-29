// ============================================================================
// CAMPAIGN MODE: the blank player character
//
// Every player joins as this job. It gives no outfit, skills, stats or traits:
// the character builder (character_build.dm) applies the player's own choices,
// and the GM hands out clothes and weapons.
// ============================================================================

#define CAMPAIGN_JOB_TITLE "Campaign Character"

/datum/job/roguetown/campaign_character
	title = CAMPAIGN_JOB_TITLE
	department_flag = PEASANTS
	faction = "Station"
	total_positions = -1
	spawn_positions = -1
	outfit = null
	bypass_lastclass = TRUE
	bypass_jobban = TRUE
	can_random = FALSE
	min_pq = null
	max_pq = null
	announce_latejoin = FALSE
	show_in_credits = FALSE
	give_bank_account = FALSE
	social_rank = SOCIAL_RANK_PEASANT
	tutorial = "You are a character in a story told by the Game Master. Your build was chosen in the character menu; clothes, gear and the road ahead are up to the GM."

/// Return only the exact assigned Hub room, never a wrapped slot or a generic latejoin turf.
/proc/campaign_hub_spawn(slot)
	if(!slot || SSmapping.config?.map_name != "Hub")
		return null
	var/list/entries = GLOB.campaign_spots["hub/player_slot"]
	if(!length(entries))
		return null
	for(var/list/entry in entries)
		if(entry["slot"] != slot)
			continue
		var/turf/T = entry["turf"]
		if(istype(T, /turf/open/floor) && !T.density)
			return T
	return null

/// Entry point of the JOINLATE button in campaign mode: no class window, straight into the game.
/mob/dead/new_player/proc/campaign_join()
	if(!SSticker?.IsRoundInProgress())
		to_chat(src, span_boldwarning("The game has not started yet. Please wait."))
		return
	if(!GLOB.enter_allowed)
		to_chat(src, span_notice("There is a lock on entering the game!"))
		return
	if(client?.prefs?.is_active_migrant())
		to_chat(src, span_boldwarning("You are in the migrant queue."))
		return
	if(!client)
		return
	var/slot = campaign_free_slot(client.ckey)
	if(!slot)
		to_chat(src, span_boldwarning("The party is full: the hub has room for [CAMPAIGN_MAX_PLAYERS] heroes."))
		return
	var/turf/T = campaign_hub_spawn(slot)
	if(!T)
		var/map_name = SSmapping.config?.map_name
		log_world("CAMPAIGN: join blocked for [client.ckey]; loaded map=[map_name], missing valid hub/player_slot [slot]")
		to_chat(src, span_boldwarning("Hub spawn is unavailable. The server could not find your room. You remain in the lobby."))
		return
	log_world("CAMPAIGN: joining [client.ckey] at Hub slot [slot], turf [T.x],[T.y],[T.z]")
	AttemptLateSpawn(CAMPAIGN_JOB_TITLE, T)

/// Heroes appear in their own hub room (party slot 1-3). Returning TRUE tells the game we placed them.
/datum/job/roguetown/campaign_character/override_latejoin_spawn(mob/living/carbon/human/H)
	var/ckey_to_use = H.ckey
	if(!ckey_to_use && H.mind?.key)
		ckey_to_use = ckey(H.mind.key)
	var/slot = ckey_to_use ? campaign_free_slot(ckey_to_use) : 0
	if(!slot)
		return FALSE
	var/turf/T = campaign_hub_spawn(slot)
	if(!T)
		return FALSE
	GLOB.campaign_slots[ckey_to_use] = slot
	H.campaign_slot = slot
	GLOB.campaign_party |= H
	H.forceMove(T)
	log_world("CAMPAIGN: placed [ckey_to_use] in Hub slot [slot] at [T.x],[T.y],[T.z]")
	return TRUE
