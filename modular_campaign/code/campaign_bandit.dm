// ============================================================================
// CAMPAIGN MODE: bandit NPC
//
// A large male bandit (all stats 15, strength 20, legendary mace, massive
// knotted pintle) that taunts and fights like a "smart" NPC and, the moment the
// target is left open by a feint, bait or guard (she becomes vulnerable /
// exposed / feinted), runs a scripted capture sequence:
//
//   hands-free grab -> upgrade to aggressive grab -> pin on the floor
//   -> tie arms with a chain -> strip -> ERP action (roughest, fastest settings)
//   -> after climax drag her to the fire -> brand her
//
// The grab, the aggressive grab and the pin are the bandit's own special
// versions: they need no free hand and each one is a separate roll that uses
// the same maths as the game's grabs (strength, wrestling skill, restraint...).
//
// Safety gates (all must pass, otherwise he is just a fighter):
//   - the target is an adult human character
//   - the target's player has the ERP preference enabled (prefs.sexable), the
//     same flag the game's own sex actions require; it is re-checked every step
//   - the target has the anatomy the chosen action needs
//   - capture_enabled is TRUE (a GM can switch it off per NPC with VV)
// Every step re-checks the situation and aborts back to normal fighting if the
// target gets away, the bandit is incapacitated, or a roll fails repeatedly.
// ============================================================================

#define BANDIT_ADULT_AGES list(AGE_ADULT, AGE_MIDDLEAGED, AGE_OLD, AGE_IMMORTAL)

#define BANDIT_HOLD_NONE 0
#define BANDIT_HOLD_GRABBED 1
#define BANDIT_HOLD_AGGRESSIVE 2
#define BANDIT_HOLD_PINNED 3

GLOBAL_LIST_INIT(bandit_sight_lines, list(
	"Well, well... look what wandered into my garden.",
	"Come to play, little hero? I'll make it quick.",
	"You look lost, sweetheart. Let me help you find your knees.",
	"Pretty thing. Shame about what's going to happen to you.",
	"Did you really think you could walk in here and leave?",
))

GLOBAL_LIST_INIT(bandit_fight_lines, list(
	"Is that all you've got?",
	"Swing harder, I barely felt that!",
	"I've had tougher fights with a goat.",
	"Keep dancing, sweetheart. I'm just warming up.",
	"You'll be a lot more fun on your back.",
	"Come on, come on! Show me some fire!",
))

GLOBAL_LIST_INIT(bandit_strip_lines, list(
	"armor" = "Let's see what you're hiding under all that steel.",
	"body" = "Off with that rag. I want to see you.",
	"trousers" = "Pants. Off. Now.",
	"helmet" = "Even that pretty hat comes off.",
	"underwear" = "And these little things? You won't be needing them.",
))

GLOBAL_LIST_INIT(bandit_sex_lines, list(
	"Take it, you filthy little slut!",
	"That's it, scream for me!",
	"You were made for this, weren't you?",
	"Nobody's coming to save you, whore.",
	"Look at you, taking it like a good little toy.",
	"Beg me. Go on, beg!",
	"You feel so good, you little slut.",
	"Tighter... that's it, that's a good whore.",
))

GLOBAL_LIST_INIT(bandit_collar_lines, list(
	"Every good pet needs a collar.",
	"This bell means I can always find you, cow.",
	"Hold still. It suits you.",
))

GLOBAL_LIST_INIT(bandit_leash_lines, list(
	"And a leash, so you stay right where I put you.",
	"There. Now you're mine to walk.",
))

GLOBAL_LIST_INIT(bandit_ring_lines, list(
	"Now for the rings. This will sting, slut.",
	"Hold her tits steady, this won't take long.",
	"Pretty little rings for a pretty little cow.",
))

GLOBAL_LIST_INIT(bandit_brand_texts, list(
	"Matthiosite property",
	"Whore",
	"Slut",
	"Free use",
))

/mob/living/carbon/human/species/human/northern/campaign_bandit
	name = "bandit"
	gender = MALE
	faction = list("bandit") // hostile to player characters
	aggressive = TRUE
	mode = NPC_AI_IDLE
	wander = FALSE
	ambushable = FALSE
	smart_combatant = TRUE
	possible_rmb_intents = list(/datum/rmb_intent/feint, /datum/rmb_intent/riposte, /datum/rmb_intent/guard, /datum/rmb_intent/aimed, /datum/rmb_intent/strong)
	/// GM switch: FALSE = plain fighter, never starts the capture sequence.
	var/capture_enabled = TRUE
	/// While tuning: tells the captured player (OOC) where a capture stopped and why.
	var/bandit_debug = TRUE
	/// The character currently being captured (null while just fighting).
	var/mob/living/carbon/human/capture_victim
	/// Which stage of the hands-free hold the victim is in.
	var/hold_stage = BANDIT_HOLD_NONE
	/// After a failed or finished capture he fights normally until this time.
	var/capture_cooldown_until = 0
	var/next_bark_time = 0
	/// Chain used for tying; created with the bandit, not worn.
	var/obj/item/rope/chain/bandit_chain
	var/obj/item/rogueweapon/surgery/cautery/branding/bandit_iron
	/// The weapon he dropped to free his hands.
	var/obj/item/bandit_weapon
	var/obj/item/leash/leather/bandit_leash
	/// The 'moo' test at the end of the scene.
	var/awaiting_moo = FALSE
	var/moo_heard = FALSE

/mob/living/carbon/human/species/human/northern/campaign_bandit/Initialize(mapload)
	. = ..()
	set_species(/datum/species/human/northern)
	addtimer(CALLBACK(src, PROC_REF(after_creation)), 1 SECONDS)

/mob/living/carbon/human/species/human/northern/campaign_bandit/Destroy()
	capture_victim = null
	hold_stage = BANDIT_HOLD_NONE
	QDEL_NULL(bandit_chain)
	QDEL_NULL(bandit_iron)
	bandit_weapon = null
	return ..()

/mob/living/carbon/human/species/human/northern/campaign_bandit/after_creation()
	..()
	job = "Bandit"
	gender = MALE
	real_name = "Bandit"
	name = "Bandit"
	ADD_TRAIT(src, TRAIT_NOMOOD, TRAIT_GENERIC)
	ADD_TRAIT(src, TRAIT_NOHUNGER, TRAIT_GENERIC)
	ADD_TRAIT(src, TRAIT_BIGGUY, TRAIT_GENERIC)
	ADD_TRAIT(src, TRAIT_MASSIVE_PINTLE, TRAIT_GENERIC)
	ADD_TRAIT(src, TRAIT_INFINITE_STAMINA, TRAIT_GENERIC) // the sex loop stops when stamina runs out
	equipOutfit(new /datum/outfit/job/roguetown/campaign_bandit)
	// a rough, deep voice instead of the default random one
	voice_type = VOICE_TYPE_MASC
	set_bark("asgore")
	vocal_pitch = 0.65
	vocal_speed = 3
	if(dna?.species)
		dna.species.soundpack_m = new /datum/voicepack/male/warrior()
	// stats: all 15, strength 20
	STASTR = 20
	STAPER = 15
	STAINT = 15
	STACON = 15
	STAWIL = 15
	STASPD = 15
	STALUC = 15
	adjust_skillrank_up_to(/datum/skill/combat/maces, SKILL_LEVEL_LEGENDARY, TRUE)
	adjust_skillrank_up_to(/datum/skill/combat/unarmed, SKILL_LEVEL_EXPERT, TRUE)
	adjust_skillrank_up_to(/datum/skill/combat/wrestling, SKILL_LEVEL_EXPERT, TRUE)
	// massive knotted pintle (Insert replaces whatever the species gave him; the trait makes it massive)
	var/obj/item/organ/penis/knotted/big/pintle = new
	pintle.Insert(src)
	pintle.set_massive(TRUE)
	if(!getorganslot(ORGAN_SLOT_TESTICLES)) // without testicles the game does not let him climax
		var/obj/item/organ/testicles/balls = new
		balls.Insert(src)
	// large sprite
	if(dna?.features)
		dna.features["body_size"] = BODY_SIZE_MAX
		dna.update_body_size()
	bandit_chain = new /obj/item/rope/chain(null)
	update_body()
	update_hair()
	regenerate_icons()

/datum/outfit/job/roguetown/campaign_bandit/pre_equip(mob/living/carbon/human/H)
	shirt = /obj/item/clothing/suit/roguetown/shirt/tunic
	pants = /obj/item/clothing/under/roguetown/tights
	shoes = /obj/item/clothing/shoes/roguetown/boots/leather
	belt = /obj/item/storage/belt/rogue/leather/rope
	r_hand = /obj/item/rogueweapon/mace/steel

// ----------------------------------------------------------------------------
// Talking
// ----------------------------------------------------------------------------

/// Says one line from the list, at most once per cooldown, with the given chance.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_bark(list/lines, cooldown = 6 SECONDS, chance = 100)
	if(world.time < next_bark_time || stat != CONSCIOUS)
		return
	next_bark_time = world.time + cooldown
	if(prob(chance))
		say(pick(lines))

/// Spotting a player character: a mocking line.
/mob/living/carbon/human/species/human/northern/campaign_bandit/should_target(mob/living/L)
	. = ..()
	if(. && !capture_victim && ishuman(L))
		bandit_bark(GLOB.bandit_sight_lines, 40 SECONDS, 100)

// ----------------------------------------------------------------------------
// Fighting: normal smart-NPC combat until the target is left open
// ----------------------------------------------------------------------------

/// The AI is frozen while the capture runs (it must not pick the mace up, walk away or attack).
/// Also reacts when the target is left open even after his own backstep: no need to be adjacent yet.
/mob/living/carbon/human/species/human/northern/campaign_bandit/handle_combat()
	if(capture_victim)
		return TRUE
	if(capture_enabled && world.time >= capture_cooldown_until && target && ishuman(target) && get_dist(src, target) <= 4)
		if(bandit_can_capture(target) && bandit_target_open(target))
			INVOKE_ASYNC(src, PROC_REF(run_capture), target)
			return TRUE
	return ..()

/mob/living/carbon/human/species/human/northern/campaign_bandit/monkey_attack(mob/living/L)
	if(capture_victim)
		return TRUE // the capture sequence is running, do nothing else
	if(capture_enabled && ishuman(L) && bandit_can_capture(L))
		if(world.time >= capture_cooldown_until && Adjacent(L) && (bandit_target_open(L) || !(L.mobility_flags & MOBILITY_STAND)))
			INVOKE_ASYNC(src, PROC_REF(run_capture), L)
			return TRUE
		if(!(L.mobility_flags & MOBILITY_STAND))
			return TRUE // she is down: never keep beating her
	bandit_bark(GLOB.bandit_fight_lines, 15 SECONDS, 35)
	return ..()

/// A successful feint, bait or guard leaves the target in one of these states.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_target_open(mob/living/L)
	return L.has_status_effect(/datum/status_effect/debuff/vulnerable) \
		|| L.has_status_effect(/datum/status_effect/debuff/exposed) \
		|| L.has_status_effect(/datum/status_effect/debuff/feinted)

/// All the gates for starting a capture.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_can_capture(mob/living/L)
	if(!ishuman(L))
		return FALSE
	var/mob/living/carbon/human/H = L
	if(H.stat == DEAD)
		return FALSE
	if(!H.client?.prefs?.sexable) // the player has not enabled ERP: never
		return FALSE
	if(!(H.age in BANDIT_ADULT_AGES)) // adults only
		return FALSE
	if(!H.getorganslot(ORGAN_SLOT_VAGINA)) // the action needs this anatomy
		return FALSE
	if(!sexcon || !sexcon.can_use_penis())
		return FALSE
	return TRUE

// ----------------------------------------------------------------------------
// The capture sequence (one coroutine; every step re-checks and can abort)
// ----------------------------------------------------------------------------

/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/capture_ok(mob/living/carbon/human/victim)
	if(QDELETED(src) || QDELETED(victim))
		return FALSE
	if(IsDeadOrIncap() || victim.stat == DEAD)
		return FALSE
	if(victim.loc != loc && !Adjacent(victim))
		return FALSE
	if(!victim.client?.prefs?.sexable) // consent can be withdrawn at any moment
		return FALSE
	return TRUE

/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_debug_say(mob/living/carbon/human/victim, text)
	if(bandit_debug && victim)
		to_chat(victim, span_notice("(bandit debug) [text]"))

/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/run_capture(mob/living/carbon/human/victim)
	capture_victim = victim
	hold_stage = BANDIT_HOLD_NONE
	var/failed
	if(!bandit_close_in(victim))
		failed = "close in"
	else if(!bandit_step_grab(victim))
		failed = "grab"
	else if(!bandit_step_upgrade(victim))
		failed = "aggressive grab"
	else if(!bandit_step_pin(victim))
		failed = "pin"
	else if(!bandit_step_bind(victim))
		failed = "tie"
	else if(!bandit_step_strip(victim))
		failed = "strip"
	else if(!bandit_step_sex(victim))
		failed = "sex action"
	var/finished = !failed
	if(failed)
		bandit_debug_say(victim, "capture stopped at: [failed]")
	else
		// the second half of the scene is best effort: a failure just ends it early
		bandit_step_brand(victim) // no fire or no free zone: skip it and carry on
		if(bandit_step_collar(victim) \
			&& bandit_step_reposition(victim) \
			&& bandit_step_sex(victim) \
			&& bandit_step_rings(victim))
			bandit_step_humiliate(victim)
	bandit_end_capture(victim, finished)

/// Walks up to the victim (e.g. after his own backstep) so the sequence can start.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_close_in(mob/living/carbon/human/victim)
	for(var/i in 1 to 8)
		if(QDELETED(src) || QDELETED(victim) || IsDeadOrIncap() || victim.stat == DEAD || get_dist(src, victim) > 5)
			return FALSE
		if(Adjacent(victim))
			return TRUE
		step_to(src, victim, 1)
		sleep(2)
	return Adjacent(victim)

/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_end_capture(mob/living/carbon/human/victim, finished)
	if(sexcon?.current_action)
		sexcon.try_stop_current_action()
	capture_victim = null
	hold_stage = BANDIT_HOLD_NONE
	capture_cooldown_until = world.time + 20 SECONDS
	if(awaiting_moo && victim)
		UnregisterSignal(victim, COMSIG_MOB_SAY)
	awaiting_moo = FALSE
	QDEL_NULL(bandit_iron)
	if(bandit_weapon && !QDELETED(bandit_weapon) && bandit_weapon.loc != src && get_dist(src, bandit_weapon) <= 3)
		put_in_hands(bandit_weapon) // pick the mace back up
	bandit_weapon = null
	if(finished && victim)
		friends |= victim.name // he is done with her
		back_to_idle()

/// The same maths as the game's grab rolls (strength, wrestling skill, restraint, compliance),
/// but with the bandit's own difficulty: base is the +/- offset, divisor softens the strength gap.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_roll(mob/living/carbon/human/victim, base = 4, divisor = 2)
	var/skill_diff = SKILL_LEVEL_EXPERT // the bandit's own wrestling level (NPCs have no mind to read it from)
	if(victim.mind)
		skill_diff -= victim.get_skill_level(/datum/skill/combat/wrestling)
	var/combat_modifier = 1
	if(victim.compliance || victim.surrendering)
		combat_modifier = 2
	if(victim.restrained())
		combat_modifier += 0.25
	if(!(victim.mobility_flags & MOBILITY_STAND))
		combat_modifier += 0.05
	if(cmode && !victim.cmode)
		combat_modifier += 0.3
	else if(!cmode && victim.cmode)
		combat_modifier -= 0.3
	var/chance = clamp((((base + (((grapple_str() - victim.grapple_str()) / divisor) + skill_diff)) * 10 + rand(-5, 5)) * combat_modifier), 5, 95)
	return prob(chance)

/// Keeps the victim held for as long as the capture runs. The effects match the stage.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_hold_loop(mob/living/carbon/human/victim)
	while(capture_victim == victim && hold_stage != BANDIT_HOLD_NONE && !QDELETED(victim) && !QDELETED(src))
		victim.Immobilize(30)
		if(hold_stage >= BANDIT_HOLD_AGGRESSIVE)
			victim.Stun(20)
		if(hold_stage >= BANDIT_HOLD_PINNED)
			victim.Knockdown(30)
		sleep(10)

/// Step 1: the bandit's own hands-free grab (one roll per attempt).
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_grab(mob/living/carbon/human/victim)
	for(var/attempt in 1 to 4)
		if(!capture_ok(victim))
			return FALSE
		face_atom(victim)
		if(bandit_roll(victim, 4, 2))
			hold_stage = BANDIT_HOLD_GRABBED
			INVOKE_ASYNC(src, PROC_REF(bandit_hold_loop), victim)
			say("Got you!")
			visible_message(span_danger("[src] grabs [victim] in a crushing grip!"))
			return TRUE
		visible_message(span_warning("[victim] wrenches free of [src]'s grasp!"))
		sleep(8)
	return FALSE

/// Step 2: upgrade to an aggressive grab (a separate roll, a little harder).
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_upgrade(mob/living/carbon/human/victim)
	for(var/attempt in 1 to 4)
		if(!capture_ok(victim))
			return FALSE
		if(bandit_roll(victim, 3, 4))
			hold_stage = BANDIT_HOLD_AGGRESSIVE
			visible_message(span_danger("[src] tightens [src.p_their()] hold on [victim] into an iron grip!"))
			return TRUE
		visible_message(span_warning("[victim] strains against [src]'s grip!"))
		sleep(8)
	return FALSE

/// Step 3: throw her down, get on top and pin her (a separate roll).
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_pin(mob/living/carbon/human/victim)
	for(var/attempt in 1 to 4)
		if(!capture_ok(victim))
			return FALSE
		if(bandit_roll(victim, 4, 2))
			victim.Knockdown(30)
			var/turf/T = get_turf(victim)
			if(loc != T && !Move(T))
				forceMove(T)
			if(loc != victim.loc)
				return FALSE
			hold_stage = BANDIT_HOLD_PINNED
			say("Stay down!")
			visible_message(span_danger("[src] slams [victim] to the ground and pins [victim.p_them()] down!"))
			return TRUE
		visible_message(span_warning("[victim] twists, almost breaking free of [src]!"))
		sleep(8)
	return FALSE

/// Step 4: tie her arms with the chain (needs his hands, so the mace is dropped for now).
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_bind(mob/living/carbon/human/victim)
	if(victim.handcuffed)
		return TRUE
	if(!bandit_chain || QDELETED(bandit_chain))
		return FALSE
	for(var/i in 1 to 2)
		var/obj/item/held = get_active_held_item()
		if(held && held != bandit_chain)
			bandit_weapon = held
			dropItemToGround(held, TRUE)
		swap_hand()
	if(bandit_chain.loc != src)
		if(!put_in_hands(bandit_chain))
			return FALSE
	if(get_active_held_item() != bandit_chain)
		swap_hand()
	if(get_active_held_item() != bandit_chain)
		return FALSE
	say("Hold still, I'm not done with you.")
	for(var/attempt in 1 to 3)
		if(!capture_ok(victim))
			return FALSE
		if(victim.handcuffed)
			return TRUE
		face_atom(victim)
		bandit_chain.try_cuff_arms(victim, src) // the chain's own tie procedure, never a weapon swing
		sleep(5)
	if(!victim.handcuffed)
		bandit_chain.apply_cuffs(victim, src) // do not let a failed progress bar stop the scene
	return !!victim.handcuffed

/// Step 5: take her clothes off one piece at a time: armor, body, trousers, helmet, underwear.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_strip(mob/living/carbon/human/victim)
	for(var/stage in list("armor", "body", "trousers", "helmet", "underwear"))
		if(!capture_ok(victim))
			return FALSE
		var/obj/item/piece
		switch(stage)
			if("armor")
				piece = victim.cloak || victim.wear_armor
			if("body")
				piece = victim.wear_shirt
			if("trousers")
				piece = victim.wear_pants
			if("helmet")
				piece = victim.head
			if("underwear")
				piece = victim.underwear
		if(!piece)
			continue
		say(GLOB.bandit_strip_lines[stage])
		visible_message(span_warning("[src] tears [victim]'s [piece.name] away!"))
		sleep(rand(15, 25))
		if(!capture_ok(victim))
			return FALSE
		if(stage == "underwear")
			var/obj/item/undies/undies = victim.underwear
			var/obj/item/bodypart/chest = victim.get_bodypart(BODY_ZONE_CHEST)
			victim.underwear = null
			if(chest && undies?.undies_feature)
				chest.remove_bodypart_feature(undies.undies_feature)
			undies?.forceMove(get_turf(victim))
		else
			if(stage == "armor" && victim.cloak) // the cloak comes off first, the armor on the next pass
				victim.dropItemToGround(victim.cloak, TRUE)
				sleep(10)
				piece = victim.wear_armor
			if(piece)
				victim.dropItemToGround(piece, TRUE)
		sleep(10)
	return TRUE

/// Why would the action not start? Prints every precondition to the captured player (debug only).
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_sex_report(mob/living/carbon/human/victim)
	var/datum/sex_action/action = SEX_ACTION(/datum/sex_action/vaginal_sex)
	bandit_debug_say(victim, "sex check: target=[sexcon.target == victim] penis=[sexcon.can_use_penis()] limp=[sexcon.considered_limp()] incapacitated=[incapacitated()] stat=[stat] user_parts=[action.user_parts_are_accessible(src, victim)] target_parts=[action.target_parts_are_accessible(src, victim)] can_perform=[sexcon.can_perform_action(/datum/sex_action/vaginal_sex, incapacitated())] action_running=[!!sexcon.current_action]")

/// A slap: sound, message, and the refreshed "Sore Ass" debuff.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_spank(mob/living/carbon/human/victim)
	playsound(get_turf(victim), pick('sound/foley/slap.ogg', 'sound/foley/smackspecial.ogg'), 70, TRUE, -1)
	visible_message(span_boldwarning("[src] slaps [victim]'s ass hard, leaving a red handprint!"))
	victim.apply_status_effect(/datum/status_effect/debuff/sore_ass)

/// Step 6: the game's own sex action through the sex controller, at the roughest and fastest
/// settings, with talk and slaps. Returns TRUE only if he climaxed.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_sex(mob/living/carbon/human/victim)
	if(!capture_ok(victim))
		return FALSE
	sexcon.bottom_exposed = TRUE
	if(sexcon.charge < CHARGE_FOR_CLIMAX)
		sexcon.charge = SEX_MAX_CHARGE // he must be able to finish
	sexcon.set_target(victim)
	sexcon.set_arousal(AROUSAL_HARD_ON_THRESHOLD + 30)
	sexcon.speed = SEX_SPEED_LUDICROUS
	sexcon.force = SEX_FORCE_LUDICROUS
	var/started = world.time
	for(var/attempt in 1 to 10)
		if(!capture_ok(victim))
			return FALSE
		// the game caches which body zones are accessible and refreshes it when the sex menu opens;
		// we never open the menu, so refresh it ourselves (bottom_exposed and the stripped clothes)
		sexcon.update_all_accessible_body_zones()
		victim.sexcon?.update_all_accessible_body_zones()
		sexcon.try_start_action(/datum/sex_action/vaginal_sex)
		sleep(10)
		if(sexcon.current_action)
			break
		if(attempt == 3 || attempt == 10)
			bandit_sex_report(victim) // two reports: early and last
	if(!sexcon.current_action)
		return FALSE
	// let the action run until he climaxes or the situation breaks; talk and slap meanwhile
	var/next_talk = world.time + 8 SECONDS
	var/next_flip = world.time + 3 SECONDS
	var/flip = FALSE
	var/forced_arousal = FALSE
	sexcon.bottom_exposed = TRUE
	sexcon.update_exposure() // redraw him with the pintle out
	while(sexcon.current_action && capture_ok(victim) && sexcon.last_ejaculation_time < started)
		// the game prints the act's chat line only when speed/force change, so alternate between
		// the two roughest settings; this also keeps the pintle exposed on every redraw
		if(world.time >= next_flip)
			next_flip = world.time + 4 SECONDS
			flip = !flip
			sexcon.force = flip ? SEX_FORCE_EXTREME : SEX_FORCE_LUDICROUS
			sexcon.speed = flip ? SEX_SPEED_EXTREME : SEX_SPEED_LUDICROUS
			sexcon.bottom_exposed = TRUE
		if(world.time >= next_talk && prob(70))
			next_talk = world.time + rand(14 SECONDS, 22 SECONDS)
			say(pick(GLOB.bandit_sex_lines))
		if(prob(35))
			bandit_spank(victim)
		// safety net: if he has not finished after a long while, push the arousal to the limit
		if(!forced_arousal && world.time - started > 45 SECONDS)
			forced_arousal = TRUE
			sexcon.set_arousal(MAX_AROUSAL)
		sleep(20)
	var/climaxed = (sexcon.last_ejaculation_time >= started)
	if(!climaxed)
		bandit_sex_report(victim)
	if(sexcon.current_action)
		sexcon.try_stop_current_action()
	return climaxed

// ----------------------------------------------------------------------------
// After the climax: drag her to the fire and brand her
// ----------------------------------------------------------------------------

/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_find_fire()
	var/obj/machinery/light/rogue/best
	for(var/obj/machinery/light/rogue/F in view(14, src))
		if(!F.on || !F.density)
			continue
		if(!best || get_dist(src, F) < get_dist(src, best))
			best = F
	return best

/// Drags the victim one step behind him to the destination.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_drag_to(mob/living/carbon/human/victim, turf/dest)
	var/stuck = 0
	for(var/i in 1 to 60)
		if(!capture_ok(victim))
			return FALSE
		if(loc == dest)
			return TRUE
		var/turf/prev = loc
		step_to(src, dest, 0)
		if(loc == prev)
			if(++stuck >= 6)
				return FALSE
		else
			stuck = 0
			victim.forceMove(prev)
		sleep(3)
	return loc == dest

/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_brand(mob/living/carbon/human/victim)
	var/obj/machinery/light/rogue/fire = bandit_find_fire()
	if(!fire)
		return FALSE
	say("Up. We're not done yet.")
	// the pin ends, the hold stays so she cannot walk away while being dragged
	hold_stage = BANDIT_HOLD_PINNED
	var/turf/spot
	for(var/turf/T in orange(1, fire))
		if(T.density || T.is_blocked_turf(TRUE))
			continue
		if(!spot || get_dist(src, T) < get_dist(src, spot))
			spot = T
	if(!spot || !bandit_drag_to(victim, spot))
		return FALSE
	// take the branding iron and heat it in the fire
	bandit_iron = new /obj/item/rogueweapon/surgery/cautery/branding(src)
	if(!put_in_hands(bandit_iron))
		return FALSE
	face_atom(fire)
	visible_message(span_warning("[src] holds a branding iron in the fire."))
	bandit_iron.fire_act(20)
	sleep(20)
	say("Time to mark you properly, slut.")
	sleep(15)
	for(var/round in 1 to 2)
		if(!capture_ok(victim))
			return FALSE
		face_atom(victim)
		var/zone = (round == 1) ? "Hind" : pick("Hind", "Vagina")
		var/obj/item/bodypart/chest = victim.get_bodypart(BODY_ZONE_CHEST)
		var/obj/item/organ/vagina/vag = victim.getorganslot(ORGAN_SLOT_VAGINA)
		var/list/target_data = bandit_iron.get_brand_target_data(zone, chest, null, vag, null, null)
		if(!length(target_data))
			continue
		var/brand_text = pick(GLOB.bandit_brand_texts)
		visible_message(span_danger("[src] presses the glowing iron against [victim]!"))
		if(bandit_iron.apply_brand_to_target_data(src, target_data, brand_text, FALSE))
			victim.apply_damage(bandit_iron.branding_damage, BURN, BODY_ZONE_CHEST)
			victim.emote("scream")
			say("Now everyone will know whose property you are.")
		sleep(25)
		if(round == 1)
			// heat it again for the second mark
			face_atom(fire)
			bandit_iron.fire_act(20)
			sleep(15)
	return TRUE

// ----------------------------------------------------------------------------
// The second half of the scene: collar and leash, another round, rings, "moo"
// ----------------------------------------------------------------------------

/// Cowbell collar, then the leash (the game's own leash, attached with its own procedure).
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_collar(mob/living/carbon/human/victim)
	if(!capture_ok(victim))
		return FALSE
	QDEL_NULL(bandit_iron) // the branding iron is done with
	say(pick(GLOB.bandit_collar_lines))
	sleep(15)
	var/obj/item/old_neck = victim.get_item_by_slot(SLOT_NECK)
	if(old_neck)
		victim.dropItemToGround(old_neck, TRUE)
	var/obj/item/clothing/neck/roguetown/collar/cowbell/collar = new(get_turf(victim))
	visible_message(span_warning("[src] buckles a cowbell collar around [victim]'s neck."))
	if(!victim.equip_to_slot_if_possible(collar, SLOT_NECK, TRUE, TRUE))
		return FALSE
	sleep(10)
	say(pick(GLOB.bandit_leash_lines))
	bandit_leash = new /obj/item/leash/leather(src)
	if(put_in_hands(bandit_leash))
		face_atom(victim)
		bandit_leash.attack(victim, src) // the leash's own procedure; she is tied, so it is quick
	sleep(10)
	return TRUE

/// Back on top of her for the second round.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_reposition(mob/living/carbon/human/victim)
	if(!capture_ok(victim))
		return FALSE
	hold_stage = BANDIT_HOLD_PINNED // the hold loop from the grab is still running
	victim.Knockdown(30)
	var/turf/T = get_turf(victim)
	if(loc != T && !Move(T))
		forceMove(T)
	if(loc != victim.loc)
		return FALSE
	say("We're not done, cow.")
	sleep(10)
	return capture_ok(victim)

/// Pierces her nipples with rings: a permanent mark (status effect + examine line).
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_rings(mob/living/carbon/human/victim)
	if(!capture_ok(victim))
		return FALSE
	say(pick(GLOB.bandit_ring_lines))
	sleep(20)
	if(!capture_ok(victim))
		return FALSE
	visible_message(span_danger("[src] pierces [victim]'s nipples with heavy iron rings!"))
	victim.emote("scream")
	victim.apply_damage(5, BRUTE, BODY_ZONE_CHEST)
	victim.apply_status_effect(/datum/status_effect/debuff/nipple_rings)
	sleep(20)
	say("Now you're looking properly, you stupid cow.")
	sleep(25)
	return TRUE

/// Her answer to the "moo" order is read from her own speech.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_victim_said(datum/source, list/speech_args)
	if(!awaiting_moo || !length(speech_args))
		return
	var/spoken = lowertext("[speech_args[1]]")
	if(findtext(spoken, "moo") || findtext(spoken, "mooo"))
		moo_heard = TRUE

/// "Moo for me": five seconds to answer. A kick if she does not, praise and a slap if she does.
/mob/living/carbon/human/species/human/northern/campaign_bandit/proc/bandit_step_humiliate(mob/living/carbon/human/victim)
	if(!capture_ok(victim))
		return FALSE
	// she must be able to answer: release the stun part of the hold
	hold_stage = BANDIT_HOLD_GRABBED
	moo_heard = FALSE
	awaiting_moo = TRUE
	RegisterSignal(victim, COMSIG_MOB_SAY, PROC_REF(bandit_victim_said))
	say("Moo for me, bitch.")
	to_chat(victim, span_notice("(Say \"Moo!\" within 5 seconds.)"))
	for(var/i in 1 to 50)
		if(moo_heard || QDELETED(victim))
			break
		sleep(1)
	awaiting_moo = FALSE
	UnregisterSignal(victim, COMSIG_MOB_SAY)
	if(QDELETED(victim))
		return FALSE
	if(moo_heard)
		say("That's a good bitch.")
		step_to(src, victim, 1)
		sleep(10)
		playsound(get_turf(victim), pick('sound/foley/slap.ogg', 'sound/foley/smackspecial.ogg'), 70, TRUE, -1)
		visible_message(span_boldwarning("[src] slaps [victim]'s breasts hard, setting the bell jingling!"))
		sleep(10)
		say("That's my fat tiddied cow!")
	else
		say("I said MOO!")
		playsound(get_turf(victim), 'sound/foley/smackspecial.ogg', 80, TRUE, -1)
		visible_message(span_danger("[src] kicks [victim] hard in the ribs!"))
		victim.apply_damage(rand(6, 10), BRUTE, BODY_ZONE_CHEST)
		victim.emote("scream")
	sleep(15)
	return TRUE
