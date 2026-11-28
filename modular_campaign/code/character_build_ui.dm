// ============================================================================
// CAMPAIGN MODE: character build menu
//
// A plain HTML popup (same technique as the old Class Selection window), so it
// needs no tgui frontend build. Opened from the "Character Build" link in the
// character sheet header (see preferences_menu.dm).
// ============================================================================

#define CAMPAIGN_BUILD_WINDOW "campaign_build"

/// Display names for skill levels 0-6.
GLOBAL_LIST_INIT(campaign_skill_level_names, list("None", "Novice", "Apprentice", "Journeyman", "Expert", "Master", "Legendary"))

/datum/campaign_build
	/// Trait search text (not saved).
	var/trait_filter = ""
	/// Trait category being browsed ("" = all). Not saved.
	var/trait_category = ""
	/// FALSE = only the curated trait list; TRUE = every trait in the game. Not saved.
	var/trait_show_all = FALSE
	/// Last error shown at the top of the window (not saved).
	var/last_error = ""

/datum/campaign_build/proc/build_link(label, task, list/extra, active = FALSE)
	var/href = "?_src_=prefs;preference=campaign_build;task=[task]"
	for(var/key in extra)
		href += ";[key]=[url_encode("[extra[key]]")]"
	return "<a href='[href]'[active ? " style='font-weight:bold;text-decoration:underline'" : ""]>[label]</a>"

/datum/campaign_build/proc/render_html()
	var/datum/campaign_settings/CS = GLOB.campaign_settings
	var/list/html = list("<center>")

	// ----- Header -----
	html += "<b>Character Build</b><br>"
	if(limits_off)
		html += "<font color='#ffb000'>Limits are OFF</font>"
	else
		html += "Stat points left: <b>[get_stat_points_left()]</b> / [get_stat_points_total()]"
		var/list/usage = calc_stat_usage(stat_deltas)
		html += " | Lowerings used: [usage[2]] / [CS.max_stat_lowerings]"
	if(CS.allow_limits_toggle)
		html += "<br>[build_link(limits_off ? "Turn limits back ON" : "Remove limits", "limits")]"
	if(length(last_error))
		html += "<br><font color='#ff5050'>[last_error]</font>"
	html += "</center><hr>"

	// ----- Stats -----
	html += "<b>Stats</b> (base 10)<br><table>"
	for(var/stat in get_campaign_stat_keys())
		var/delta = stat_deltas[stat]
		var/value = 10 + delta
		var/cost = CS.raise_cost_for(stat)
		html += "<tr><td width='110'>[capitalize(stat)]</td>"
		html += "<td>[build_link("&nbsp;-&nbsp;", "stat", list("stat" = stat, "step" = -1))]</td>"
		html += "<td align='center' width='40'><b>[value]</b></td>"
		html += "<td>[build_link("&nbsp;+&nbsp;", "stat", list("stat" = stat, "step" = 1))]</td>"
		html += "<td><small>raise costs [cost]</small></td></tr>"
	html += "</table><hr>"

	// ----- Skills -----
	html += "<b>Skills</b><br>"
	var/list/skill_catalog = get_campaign_skill_catalog()
	var/list/by_category = list()
	for(var/path in skill_catalog)
		var/list/info = skill_catalog[path]
		var/category = info["category"]
		if(!by_category[category])
			by_category[category] = list()
		by_category[category] += path
	for(var/category in by_category)
		html += "<i>[category]</i><table>"
		for(var/path in by_category[category])
			var/list/info = skill_catalog[path]
			var/current = skills[path] || SKILL_LEVEL_NONE
			html += "<tr><td width='140' title='[html_encode(campaign_strip_tags(info["desc"]))]'>[info["name"]]</td><td>"
			for(var/level in SKILL_LEVEL_NONE to SKILL_LEVEL_LEGENDARY)
				var/label = (level == SKILL_LEVEL_NONE) ? "0" : "[level]"
				html += build_link("[label]", "skill", list("skill" = "[path]", "level" = level), current == level)
				html += " "
			html += "<small>[GLOB.campaign_skill_level_names[current + 1]]</small></td></tr>"
		html += "</table>"
	html += "<hr>"

	// ----- Traits -----
	html += "<b>Traits</b> ([length(traits)] chosen)<br>"
	// chosen traits first, so they are easy to review and remove
	if(length(traits))
		html += "<i>Chosen:</i> "
		for(var/chosen_trait in traits)
			html += "[build_link("&#9745; [chosen_trait]", "trait", list("trait" = chosen_trait), TRUE)] &nbsp; "
		html += "<br>"
	html += "[build_link("All", "trait_category", list("category" = ""), trait_category == "")] "
	for(var/category in GLOB.campaign_trait_categories)
		html += "| [build_link(category, "trait_category", list("category" = category), trait_category == category)] "
	if(trait_show_all)
		html += "| [build_link("Other", "trait_category", list("category" = "Other"), trait_category == "Other")] "
	html += "<br>[build_link("Search", "trait_search")] "
	if(length(trait_filter))
		html += "[build_link("Clear search", "trait_clear")] (showing: [trait_filter]) "
	html += "| [build_link(trait_show_all ? "Show recommended only" : "Show ALL traits", "trait_show_all")]<br><table>"
	var/list/trait_catalog = get_campaign_trait_catalog(trait_show_all)
	var/list/names = list()
	for(var/trait in trait_catalog)
		names += trait
	names = sortList(names)
	var/shown = 0
	for(var/trait in names)
		if(length(trait_filter) && !findtext(trait, trait_filter))
			continue
		if(length(trait_category))
			var/trait_cat = get_campaign_trait_category(trait) || "Other"
			if(trait_cat != trait_category)
				continue
		var/chosen = (trait in traits)
		shown++
		html += "<tr><td valign='top' width='20'>[build_link(chosen ? "&#9745;" : "&#9744;", "trait", list("trait" = trait), chosen)]</td>"
		html += "<td valign='top'><b>[trait]</b><br><small>[campaign_strip_tags(trait_catalog[trait])]</small></td></tr>"
	if(!shown)
		html += "<tr><td><i>No traits match.</i></td></tr>"
	html += "</table><hr>"
	html += "<center>[build_link("Close", "close")]</center>"
	return html.Join("")

/datum/preferences/proc/open_campaign_build(mob/user)
	if(!user?.client)
		return
	if(!campaign_build)
		campaign_build = new /datum/campaign_build()
	var/datum/browser/popup = new(user, CAMPAIGN_BUILD_WINDOW, "<div align='center'>Character Build</div>", 520, 760)
	popup.set_content(campaign_build.render_html())
	popup.open(FALSE)

/// Handles every link of the campaign build window. Called from process_link().
/datum/preferences/proc/campaign_build_topic(mob/user, list/href_list)
	if(!user?.client)
		return
	if(!campaign_build)
		campaign_build = new /datum/campaign_build()
	var/datum/campaign_build/B = campaign_build
	B.last_error = ""
	switch(href_list["task"])
		if("close")
			user << browse(null, "window=[CAMPAIGN_BUILD_WINDOW]")
			return
		if("stat")
			var/step = text2num(href_list["step"])
			if(step == 1 || step == -1)
				B.last_error = B.try_step_stat(href_list["stat"], step) || ""
		if("skill")
			var/path = text2path(href_list["skill"])
			var/level = text2num(href_list["level"])
			if(path && !isnull(level))
				B.last_error = B.try_set_skill(path, level) || ""
		if("trait")
			B.last_error = B.try_toggle_trait(href_list["trait"]) || ""
		if("trait_search")
			var/text = tgui_input_text(user, "Part of a trait name:", "Search traits", B.trait_filter, 40)
			B.trait_filter = isnull(text) ? B.trait_filter : text
		if("trait_clear")
			B.trait_filter = ""
		if("trait_category")
			B.trait_category = href_list["category"] || ""
		if("trait_show_all")
			B.trait_show_all = !B.trait_show_all
			if(!B.trait_show_all && B.trait_category == "Other")
				B.trait_category = ""
		if("limits")
			B.last_error = B.set_limits_off(!B.limits_off) || ""
	open_campaign_build(user)
