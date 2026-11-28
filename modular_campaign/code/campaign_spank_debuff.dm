// ============================================================================
// CAMPAIGN MODE: "Sore Ass" debuff
//
// Refreshed by every slap from the bandit (see campaign_bandit.dm). While it
// lasts: -1 constitution, a line in the owner's status alert, and a short extra
// line in the character's examine text (code/modules/mob/living/carbon/human/examine.dm).
// ============================================================================

/datum/status_effect/debuff/sore_ass
	id = "sore_ass"
	duration = 5 MINUTES
	status_type = STATUS_EFFECT_REFRESH // every new slap resets the 5 minutes
	effectedstats = list(STATKEY_CON = -1)
	alert_type = /atom/movable/screen/alert/status_effect/debuff/sore_ass

/atom/movable/screen/alert/status_effect/debuff/sore_ass
	name = "Sore Ass"
	desc = "I was just spanked thoroughly. My ass is bright red and marked with the prints of massive hands, and it still stings with every step."
	icon_state = "debuff"

/// Extra examine text for the debuffed character. Shown only when the area is visible;
/// otherwise a milder line about how they carry themselves.
/mob/living/carbon/human/proc/get_sore_ass_examine()
	if(!has_status_effect(/datum/status_effect/debuff/sore_ass))
		return null
	if(get_location_accessible(src, BODY_ZONE_PRECISE_GROIN))
		return span_warning("[p_their(TRUE)] ass is bright red, covered in the unmistakable prints of massive hands. It looks sore.")
	return span_warning("[p_they(TRUE)] shift[p_s()] uncomfortably, wincing as if sitting down would hurt.")

// ----------------------------------------------------------------------------
// Pierced nipples: permanent mark from the bandit scene
// ----------------------------------------------------------------------------

/datum/status_effect/debuff/nipple_rings
	id = "nipple_rings"
	duration = -1 // permanent
	status_type = STATUS_EFFECT_UNIQUE
	alert_type = /atom/movable/screen/alert/status_effect/debuff/nipple_rings

/atom/movable/screen/alert/status_effect/debuff/nipple_rings
	name = "Pierced and Claimed"
	desc = "I was claimed and marked like an object... Nhh... So humiliating-... My nipples still hurt-..."
	icon_state = "debuff"

/// Bright extra line in the examine text, right after the breast/descriptor block.
/mob/living/carbon/human/proc/get_nipple_rings_examine()
	if(!has_status_effect(/datum/status_effect/debuff/nipple_rings))
		return null
	if(!get_location_accessible(src, BODY_ZONE_CHEST))
		return null
	return span_love("[p_their(TRUE)] nipples are pierced with heavy iron rings, the skin around them still red and tender.")
