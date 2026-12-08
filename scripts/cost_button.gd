extends Button
## Construction costs and shared information-panel content.
const HUD = preload("res://scripts/ui_theme.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")

var recipe: Dictionary = {}
var missing: Array[String] = []
var unmet_requirements: Array[String] = []
var crew_icon: Texture2D
var effect_resource: String = ""

func set_recipe(cost: Dictionary, crew: float, population_icon: Texture2D, available: Dictionary, kind: String = "") -> void:
	recipe = cost.duplicate()
	if not cost.is_empty():
		recipe["GC"] = ECONOMY.construction_credit_cost(cost, kind)
	missing.clear()
	unmet_requirements.clear()
	if crew > 0.0:
		recipe["Population"] = crew
		crew_icon = population_icon
	if not available.is_empty():
		for resource in recipe:
			if float(available.get(resource, 0.0)) + ECONOMY.EPS < float(recipe[resource]):
				missing.append(resource)

# Command cards use this renderer exclusively; no native custom tooltip.
static func fill_info(label: RichTextLabel, description: String, costs_by_resource: Dictionary, shortages: Array[String], population_icon: Texture2D, yield_resource: String, unmet: Array[String] = []) -> void:
	label.clear()
	var lines: PackedStringArray = description.split("\n", false)
	if lines.is_empty():
		return
	# Put the shortcut beside the heading instead of wasting a row.
	var heading: String = lines[0]
	for index in range(lines.size() - 1, 0, -1):
		var line: String = lines[index]
		if line.begins_with("[") and line.ends_with("]"):
			heading += "  " + line
			lines.remove_at(index)
			break
	label.push_color(HUD.ACCENT)
	HUD.add_resource_text(label, heading)
	label.pop()
	if not costs_by_resource.is_empty():
		label.newline()
		var count: int = 0
		for resource in costs_by_resource:
			if count > 0:
				label.add_text("   ")
			var symbol: Texture2D = population_icon if resource == "Population" else HUD.resource_icon(resource, 24)
			if symbol != null:
				label.add_image(symbol, 20, 20)
				label.add_text(" ")
			var amount_color: Color = Color("#ff7777") if shortages.has(resource) else HUD.TEXT
			label.push_color(amount_color)
			label.push_font_size(16)
			label.add_text("%.0f%s" % [float(costs_by_resource[resource]), "" if resource in ["GC", "Population"] else "t"])
			label.pop()
			label.pop()
			count += 1
	# Put blockers first so long ship stats cannot clip the actual reason.
	for reason in unmet:
		label.newline()
		label.push_color(Color("#ff7777"))
		label.add_text(reason)
		label.pop()
	for index in range(1, lines.size()):
		var detail: String = lines[index]
		if unmet.has(detail):
			continue
		label.newline()
		var output_resource: String = yield_resource
		for resource in ECONOMY.RESOURCES:
			if detail.begins_with(HUD.resource_name(str(resource)) + ": ") or detail.begins_with(str(resource) + ": "):
				output_resource = str(resource)
				break
		var display_name: String = HUD.resource_name(output_resource)
		if not output_resource.is_empty() and (detail.begins_with("Yield: ") or detail.begins_with(output_resource + ": ") or detail.begins_with(display_name + ": ")):
			label.add_image(HUD.resource_icon(output_resource, 24), 16, 16)
			label.add_text(" ")
			label.push_color(Color("#9fe3b5"))
			label.add_text(display_name + ": " + detail.trim_prefix("Yield: ").trim_prefix(output_resource + ": ").trim_prefix(display_name + ": "))
			label.pop()
		elif detail == "Insufficient local population" or unmet.has(detail):
			label.push_color(Color("#ff7777"))
			label.add_text(detail)
			label.pop()
		elif detail.begins_with("Reference: "):
			label.push_color(HUD.MUTED)
			label.add_text(detail.trim_prefix("Reference: "))
			label.pop()
		else:
			HUD.add_resource_text(label, detail)

# Queue tiles still use native hover timing, but render currency inline.
func _make_custom_tooltip(for_text: String) -> Object:
	if not for_text.contains(HUD.CREDIT_MARKER):
		return null
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HUD.surface(Color("#101b29"), Color("#6385a4"), 7, 3))
	var label: RichTextLabel = HUD.currency_label(13)
	label.custom_minimum_size.x = 270.0
	panel.add_child(label)
	HUD.add_credit_text(label, for_text, 13)
	return panel
