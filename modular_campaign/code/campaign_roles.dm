// ============================================================================
// CAMPAIGN MODE: connection flow and roles
//
// On connect a player sees only a small menu: JOIN AS DM / JOIN AS PLAYER.
//   - Player: sent to the usual character creation sheet (its footer has JOIN GAME).
//     Admin rights are dropped quietly, so no admin tabs, even for admins.
//   - DM: only for admins. Becomes an invisible flying observer with the admin
//     menus. The "Toggle DM Mode" verb switches between DM-admin (admin menus)
//     and DM-player (no admin menus).
// ============================================================================

#define CAMPAIGN_ROLE_NONE 0
#define CAMPAIGN_ROLE_PLAYER 1
#define CAMPAIGN_ROLE_DM 2

/client
	/// Which role this client chose in the connection menu.
	var/campaign_role = CAMPAIGN_ROLE_NONE

/// True for anybody who is an admin, even while their admin datum is switched off.
/client/proc/campaign_is_admin()
	return !!(holder || GLOB.deadmins[ckey])

/// Drops admin rights without announcements and without handing out the readmin verb.
/client/proc/campaign_quiet_deadmin()
	if(!holder)
		return
	if(has_antag_hud())
		toggle_combo_hud()
	holder.deactivate()
	verbs -= /client/proc/readmin
	update_ooc_verb_visibility()

/// Gives admin rights back, quietly. Returns TRUE if the client is an admin afterwards.
/client/proc/campaign_quiet_readmin()
	if(holder)
		return TRUE
	var/datum/admins/A = GLOB.deadmins[ckey]
	if(!A)
		A = GLOB.admin_datums[ckey]
	if(!A)
		return FALSE
	A.associate(src)
	verbs -= /client/proc/readmin
	update_ooc_verb_visibility()
	return !!holder

/// The DM's switch between the admin menus and the plain player view.
/client/proc/campaign_toggle_dm_mode()
	set name = "Toggle DM Mode"
	set category = "OOC"
	set desc = "Switch between DM-admin mode (admin menus) and DM-player mode."
	if(campaign_role != CAMPAIGN_ROLE_DM)
		return
	if(holder)
		campaign_quiet_deadmin()
		to_chat(src, span_notice("DM-player mode: admin menus are hidden."))
	else if(campaign_quiet_readmin())
		to_chat(src, span_notice("DM-admin mode: admin menus are back."))

/// The two-button menu shown right after connecting.
/mob/dead/new_player/proc/campaign_show_role_menu()
	if(!client)
		return
	var/list/html = list("<center><br>")
	html += "<a href='byond://?src=[REF(src)];campaign_role=dm'><b>JOIN AS DM</b></a><br><br>"
	html += "<a href='byond://?src=[REF(src)];campaign_role=player'><b>JOIN AS PLAYER</b></a>"
	html += "</center>"
	var/datum/browser/popup = new(src, "campaign_roles", "<div align='center'>CHOOSE YOUR ROLE</div>", 300, 200)
	popup.set_window_options("can_close=0")
	popup.set_content(html.Join())
	popup.open(FALSE)

/mob/dead/new_player/proc/campaign_choose_role(role)
	if(!client)
		return
	switch(role)
		if("player")
			client.campaign_role = CAMPAIGN_ROLE_PLAYER
			client.campaign_quiet_deadmin() // no admin tabs for a player, even an admin
			src << browse(null, "window=campaign_roles")
			client.prefs.ShowChoices(src, 4) // the usual character creation menu
		if("dm")
			if(!client.campaign_is_admin())
				to_chat(src, span_warning("Only admins can join as DM."))
				return
			client.campaign_role = CAMPAIGN_ROLE_DM
			if(!client.campaign_quiet_readmin())
				client.campaign_role = CAMPAIGN_ROLE_NONE
				to_chat(src, span_warning("Could not restore your admin rights."))
				return
			client.verbs -= /client/proc/campaign_toggle_dm_mode
			client.verbs += /client/proc/campaign_toggle_dm_mode
			client.verbs += /client/proc/campaign_dm_send_party
			client.verbs += /client/proc/campaign_dm_goto_zone
			src << browse(null, "window=campaign_roles")
			src << browse(null, "window=preferences_browser")
			src << browse(null, "window=preferencess_window")
			make_me_an_observer(TRUE) // an invisible flying observer, no confirmation question
