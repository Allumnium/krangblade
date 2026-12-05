extends SceneTree
const CAMPAIGN = preload("res://scripts/campaign_preview.gd")
const ECON = preload("res://scripts/economy_rules.gd")

func _initialize() -> void:
	assert(CAMPAIGN.COUNT == 8)
	assert(CAMPAIGN.STANZAS.size() == 7)
	assert(CAMPAIGN.TITLES.size() == 8)
	assert(CAMPAIGN.CREDIT == "A poem by OpenAI GPT6.2, Earth year 2026")
	assert(CAMPAIGN.poem(8) == "\n\n".join(PackedStringArray(CAMPAIGN.STANZAS)))
	assert(CAMPAIGN.poem(0).is_empty() and CAMPAIGN.beats(9, true).is_empty())
	for chapter in range(1, 9):
		if chapter < 8:
			assert(CAMPAIGN.poem(chapter) == CAMPAIGN.STANZAS[chapter - 1])
		assert(not CAMPAIGN.beats(chapter, false).is_empty())
		assert(not CAMPAIGN.beats(chapter, true).is_empty())
		var state: Dictionary = {"map": {"campaign_preview_chapter": chapter}, "teams": {1: 1}, "elapsed": 4.9, "match_result": {}, "time_speed": 1}
		assert(not ECON.update_match_outcome(state))
		assert(state["match_result"].is_empty())
		state["elapsed"] = 5.0
		assert(ECON.update_match_outcome(state))
		assert(state["match_result"]["winner"] == 1 and state["match_result"]["reason"] == "campaign_preview")
		assert(state["time_speed"] == 0)
		assert(not ECON.update_match_outcome(state))
	print("Campaign preview content and authority outcome passed.")
	quit()
