// ============================================================================
// CAMPAIGN MODE: zones, spawn spots and party slots
//
// There is ONE map; hub, arenas and later boss/event rooms are zones on it.
// Each zone is described by landmarks placed in the map:
//   /obj/effect/landmark/campaign {zone_id = "hub"; kind = "player_slot"; slot = 1}
// The landmarks register their turf at map load and then delete themselves.
//
// Kinds in use:
//   player_slot  where a hero stands in a zone (hub: inside their own room)
//   return_spot  where heroes come back to in the hub (around the stand)
//   mob_spot     where monsters may spawn in an arena
//
// The party is at most CAMPAIGN_MAX_PLAYERS heroes; each gets a fixed slot (their room).
// ============================================================================

#define CAMPAIGN_MAX_PLAYERS 3

/// "zone/kind" -> list of list("slot" = n, "turf" = turf)
GLOBAL_LIST_EMPTY(campaign_spots)
/// ckey -> slot number
GLOBAL_LIST_EMPTY(campaign_slots)
/// the hero mobs of the current run
GLOBAL_LIST_EMPTY(campaign_party)

/// Zone definitions: id -> name, kind (hub / arena) and the short text shown in route previews later.
GLOBAL_LIST_INIT(campaign_zone_defs, list(
	"hub" = list("name" = "Hub", "kind" = "hub", "desc" = "The waiting camp. Rest, shop and plan the route."),
	"arena_forest" = list("name" = "Forest Clearing", "kind" = "arena", "desc" = "A sunlit clearing ringed by old trees."),
	"arena_dungeon" = list("name" = "Torchlit Crypt", "kind" = "arena", "desc" = "Cold stone halls lit by braziers."),
	"arena_ruins" = list("name" = "Broken Ruins", "kind" = "arena", "desc" = "Crumbling walls and scattered rubble."),
))

/obj/effect/landmark/campaign
	name = "campaign spot"
	var/zone_id
	var/kind
	var/slot = 0

/obj/effect/landmark/campaign/Initialize(mapload)
	. = ..()
	var/key = "[zone_id]/[kind]"
	if(!GLOB.campaign_spots[key])
		GLOB.campaign_spots[key] = list()
	GLOB.campaign_spots[key] += list(list("slot" = slot, "turf" = get_turf(src)))
	return INITIALIZE_HINT_QDEL

/// All turfs of a spot kind in a zone, ordered by slot.
/proc/campaign_spots(zone_id, kind)
	var/list/entries = GLOB.campaign_spots["[zone_id]/[kind]"]
	var/list/turfs = list()
	if(!length(entries))
		return turfs
	var/list/sorted = entries.Copy()
	for(var/i in 1 to length(sorted))
		for(var/j in i + 1 to length(sorted))
			var/list/a = sorted[i]
			var/list/b = sorted[j]
			if(b["slot"] < a["slot"])
				sorted[i] = b
				sorted[j] = a
	for(var/list/entry in sorted)
		turfs += entry["turf"]
	return turfs

/// The spot for a given slot (wraps around if the zone has fewer spots than slots).
/proc/campaign_spot(zone_id, kind, slot)
	var/list/turfs = campaign_spots(zone_id, kind)
	if(!length(turfs))
		return null
	return turfs[((max(slot, 1) - 1) % length(turfs)) + 1]

/// The free party slot for this ckey (its own, if it already has one), or 0 if the party is full.
/proc/campaign_free_slot(ckey)
	if(GLOB.campaign_slots[ckey])
		return GLOB.campaign_slots[ckey]
	var/list/used = list()
	for(var/k in GLOB.campaign_slots)
		used += GLOB.campaign_slots[k]
	for(var/i in 1 to CAMPAIGN_MAX_PLAYERS)
		if(!(i in used))
			return i
	return 0

/mob/living/carbon/human
	/// Party slot (1-3) of a hero, 0 for everyone else.
	var/campaign_slot = 0

/// Moves every living hero to the given zone. Returns how many were moved.
/proc/campaign_send_party(zone_id, kind = "player_slot")
	var/sent = 0
	for(var/mob/living/carbon/human/M as anything in GLOB.campaign_party)
		if(QDELETED(M) || M.stat == DEAD)
			continue
		var/turf/T = campaign_spot(zone_id, kind, M.campaign_slot)
		if(!T)
			continue
		to_chat(M, span_notice("A swirl of light pulls you away..."))
		M.forceMove(T)
		sent++
	return sent

// ----------------------------------------------------------------------------
// The route stand in the middle of the hub (the route map menu comes in phase 2)
// ----------------------------------------------------------------------------

/obj/structure/fluff/statue/small/route_stand
	name = "route stand"
	desc = "A stone stand showing the available routes."

/obj/structure/fluff/statue/small/route_stand/attack_hand(mob/user)
	if(!user?.client)
		return TRUE
	var/list/choices = list()
	for(var/id in GLOB.campaign_zone_defs)
		var/list/def = GLOB.campaign_zone_defs[id]
		if(def["kind"] != "arena" || !length(campaign_spots(id, "player_slot")))
			continue
		choices[def["name"]] = id
	if(!length(choices))
		to_chat(user, span_warning("No routes are available on this map."))
		return TRUE
	var/picked = input(user, "Inspect a destination", "Route Stand") as null|anything in choices
	if(!picked || QDELETED(src) || QDELETED(user) || !user.client || !Adjacent(user))
		return TRUE
	var/zone_id = choices[picked]
	var/list/def = GLOB.campaign_zone_defs[zone_id]
	to_chat(user, span_notice("[def["name"]]: [def["desc"]]"))
	if(user.client.campaign_role != CAMPAIGN_ROLE_DM)
		return TRUE
	var/confirm = alert(user, "Send the party to [picked]?", "Route Stand", "Send", "Cancel")
	if(confirm != "Send" || QDELETED(src) || QDELETED(user) || !Adjacent(user) || user.client?.campaign_role != CAMPAIGN_ROLE_DM)
		return TRUE
	var/sent = campaign_send_party(zone_id)
	to_chat(user, span_notice("Sent [sent] hero(es) to [picked]."))
	return TRUE

// ----------------------------------------------------------------------------
// DM tools: move the party between zones, fly to a zone
// ----------------------------------------------------------------------------

/// name -> id for the zone pickers.
/proc/campaign_zone_choices()
	var/list/choices = list()
	for(var/id in GLOB.campaign_zone_defs)
		var/list/def = GLOB.campaign_zone_defs[id]
		choices[def["name"]] = id
	return choices

/client/proc/campaign_dm_send_party()
	set name = "Send Party To Zone"
	set category = "DM"
	set desc = "Teleport every hero to a zone of the map (heroes arrive at their own slot)."
	if(campaign_role != CAMPAIGN_ROLE_DM)
		return
	var/list/choices = campaign_zone_choices()
	var/picked = input(src, "Where should the party go?", "Send Party") as null|anything in choices
	if(!picked)
		return
	var/zone_id = choices[picked]
	var/list/def = GLOB.campaign_zone_defs[zone_id]
	var/kind = (def["kind"] == "hub") ? "return_spot" : "player_slot"
	var/sent = campaign_send_party(zone_id, kind)
	to_chat(src, span_notice("Sent [sent] hero(es) to [picked]."))

/client/proc/campaign_dm_goto_zone()
	set name = "Fly To Zone"
	set category = "DM"
	set desc = "Move yourself to a zone of the map."
	if(campaign_role != CAMPAIGN_ROLE_DM || !mob)
		return
	var/list/choices = campaign_zone_choices()
	var/picked = input(src, "Fly where?", "Fly To Zone") as null|anything in choices
	if(!picked)
		return
	var/zone_id = choices[picked]
	var/list/def = GLOB.campaign_zone_defs[zone_id]
	var/turf/T = campaign_spot(zone_id, (def["kind"] == "hub") ? "return_spot" : "player_slot", 1)
	if(!T)
		to_chat(src, span_warning("That zone has no spots on this map."))
		return
	mob.forceMove(T)
