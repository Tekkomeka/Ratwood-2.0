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
	no_virtue = TRUE
	social_rank = SOCIAL_RANK_PEASANT
	tutorial = "You are a character in a story told by the Game Master. Your build was chosen in the character menu; clothes, gear and the road ahead are up to the GM."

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
	if(!campaign_free_slot(client.ckey))
		to_chat(src, span_boldwarning("The party is full: the hub has room for [CAMPAIGN_MAX_PLAYERS] heroes."))
		return
	AttemptLateSpawn(CAMPAIGN_JOB_TITLE)

/// Heroes appear in their own hub room (party slot 1-3). Returning TRUE tells the game we placed them.
/datum/job/roguetown/campaign_character/override_latejoin_spawn(mob/living/carbon/human/H)
	var/ckey_to_use = H.ckey || H.mind?.key
	var/slot = ckey_to_use ? campaign_free_slot(ckey_to_use) : 0
	if(!slot)
		return FALSE
	var/turf/T = campaign_spot("hub", "player_slot", slot)
	if(!T)
		return FALSE // no hub on this map: the game falls back to the latejoin landmark
	GLOB.campaign_slots[ckey_to_use] = slot
	H.campaign_slot = slot
	GLOB.campaign_party |= H
	H.forceMove(T)
	return TRUE
