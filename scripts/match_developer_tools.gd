extends RefCounted
## Local developer console and performance overlay. Session owns authority and metrics.
const HUD = preload("res://scripts/ui_theme.gd")

var session: Node
var time_buttons: Dictionary = {}
var dev_mode: bool = false
var dev_speed_row: HBoxContainer
var console_output: Callable
var console_clear: Callable
var reveal_requested: Callable
var mining_audio_requested: Callable
var music_host: Control
var music_director: RefCounted
var music_dialog: Control
var music_panel: PanelContainer
var music_status: Label
var music_sliders: Dictionary = {}
var music_simulation: CheckButton
var music_family_select: OptionButton
var diagnostic_label: Label
var info_label: Label
var info_elapsed: float = 0.0
var diagnostic_panel: VBoxContainer
var diagnostic_bars: VBoxContainer
var diagnostic_button: Button
var diagnostic_elapsed: float = 0.0
var diagnostic_last_bytes: int = -1
var diagnostic_last_full_count: int = 0
var diagnostic_last_motion_count: int = 0

func build_perf(owner: Control, parent: Container, make_button: Callable, make_label: Callable, make_icon: Callable, strip_width: float) -> void:
	diagnostic_button = make_button.call("", func() -> void: diagnostic_panel.visible = not diagnostic_panel.visible, parent)
	diagnostic_button.icon = make_icon.call('<path d="M3 25H29M5 23V16H10V23M13 23V8H18V23M21 23V12H26V23"/>', 32)
	diagnostic_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	diagnostic_button.expand_icon = true
	diagnostic_button.add_theme_constant_override("icon_max_width", 24)
	diagnostic_button.custom_minimum_size = Vector2.ONE * strip_width
	diagnostic_button.focus_mode = Control.FOCUS_NONE
	diagnostic_button.tooltip_text = "Diagnostics"
	diagnostic_panel = VBoxContainer.new()
	diagnostic_panel.z_index = 5
	diagnostic_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owner.add_child(diagnostic_panel)
	diagnostic_panel.position = Vector2(14, 70)
	diagnostic_panel.add_theme_constant_override("separation", 1)
	diagnostic_label = make_label.call("", 9)
	diagnostic_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diagnostic_panel.add_child(diagnostic_label)
	diagnostic_bars = VBoxContainer.new()
	diagnostic_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diagnostic_bars.add_theme_constant_override("separation", 0)
	diagnostic_panel.add_child(diagnostic_bars)
	diagnostic_panel.hide()
	info_label = make_label.call("", 10)
	info_label.z_index = 5
	info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	owner.add_child(info_label)
	info_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	info_label.offset_top = 70.0
	info_label.offset_left = -340.0
	info_label.offset_right = -12.0
	info_label.hide()

func _diagnostic_bar(title: String, value: float, maximum: float, unit: String) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diagnostic_bars.add_child(row)
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 9)
	name_label.custom_minimum_size.x = 92
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(88, 6)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = maxf(maximum, 0.001)
	bar.step = 0.0
	bar.value = value
	bar.add_theme_stylebox_override("background", HUD.surface(Color("#101c29"), Color("#284661"), 1, 0))
	bar.add_theme_stylebox_override("fill", HUD.surface(Color("#4a9bc8"), Color("#4a9bc8"), 1, 0))
	row.add_child(bar)
	var amount := Label.new()
	amount.text = "%.2f %s" % [value, unit]
	amount.add_theme_font_size_override("font_size", 9)
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(amount)


func _set_time_speed(speed: int) -> void:
	if not dev_mode or not OS.is_debug_build():
		return
	session.call("request_time_speed", speed)
	refresh_speed(session.get("economy"))

func refresh_speed(state: Dictionary) -> void:
	var current: int = int(state.get("time_speed", 1))
	var can_change: bool = dev_mode and (bool(session.get("is_solo")) or session.multiplayer.is_server()) and str(session.get("phase")) == "match" and state.get("match_result", {}).is_empty()
	for speed in time_buttons:
		var button: Button = time_buttons[speed]
		var active: bool = int(speed) == current
		if button.disabled == can_change:
			button.disabled = not can_change
		# A rejected request can leave a locally toggled button out of sync.
		# Always reconcile actual state, even when the authority speed is unchanged.
		if button.button_pressed != active:
			button.set_pressed_no_signal(active)
		# Theme override writes invalidate layout/theme caches even on hidden
		# controls. Only change overrides when their actual values differ.
		if active:
			var pressed_style: StyleBox = button.get_theme_stylebox("pressed")
			if not button.has_theme_stylebox_override("disabled") or not is_same(button.get_theme_stylebox("disabled"), pressed_style):
				button.add_theme_stylebox_override("disabled", pressed_style)
			if not button.has_theme_color_override("font_disabled_color") or button.get_theme_color("font_disabled_color") != HUD.ACCENT:
				button.add_theme_color_override("font_disabled_color", HUD.ACCENT)
		else:
			if button.has_theme_stylebox_override("disabled"):
				button.remove_theme_stylebox_override("disabled")
			if button.has_theme_color_override("font_disabled_color"):
				button.remove_theme_color_override("font_disabled_color")

func update_perf(delta: float) -> void:
	if is_instance_valid(diagnostic_label):
		diagnostic_elapsed += delta
		if diagnostic_elapsed >= 1.0:
			var authority: bool = bool(session.get("is_solo")) or session.multiplayer.is_server()
			var bytes: int = int(session.get("diagnostic_sent_bytes" if authority else "diagnostic_received_bytes"))
			var throughput: float = float(maxi(0, bytes - diagnostic_last_bytes)) / diagnostic_elapsed / 1024.0 if diagnostic_last_bytes >= 0 else 0.0
			diagnostic_last_bytes = bytes
			if diagnostic_panel.visible:
				var timing: String = " · sim %.2f ms · encode %.2f ms" % [float(session.get("diagnostic_sim_ms")), float(session.get("diagnostic_encode_ms"))] if authority else ""
				var net: Dictionary = session.call("network_diagnostics")
				if not net.is_empty():
					timing += " · %.0f ms RTT · %.1f%% reliable loss" % [float(net["ping"]), float(net["loss"])]
				if not authority:
					var now: int = Time.get_ticks_msec()
					var last_full: int = int(session.get("diagnostic_last_full_ms"))
					var last_motion: int = int(session.get("diagnostic_last_motion_ms"))
					var full_count: int = int(session.get("diagnostic_full_received"))
					var motion_count: int = int(session.get("diagnostic_motion_received"))
					timing += " · decode %.2f ms · state %.1f Hz / %s · motion %.1f Hz / %s" % [float(session.get("diagnostic_decode_ms")), float(maxi(0, full_count - diagnostic_last_full_count)) / diagnostic_elapsed, "%d ms" % (now - last_full) if last_full >= 0 else "—", float(maxi(0, motion_count - diagnostic_last_motion_count)) / diagnostic_elapsed, "%d ms" % (now - last_motion) if last_motion >= 0 else "—"]
					diagnostic_last_full_count = full_count
					diagnostic_last_motion_count = motion_count
				var phases: Dictionary = session.get("diagnostic_sim_phases") if authority else {}
				var ranked: Array = phases.keys()
				ranked.sort_custom(func(a: String, b: String) -> bool: return int(phases[a]) > int(phases[b]))
				var summary: PackedStringArray = []
				for stage in ranked:
					summary.append("%s %.1fms" % [stage, float(phases[stage]) / 1000.0])
				diagnostic_label.text = "%d FPS\n%.1f KiB snapshot · %.1f KiB/s payload" % [Engine.get_frames_per_second(), float(session.get("diagnostic_snapshot_bytes")) / 1024.0, throughput]
				var threaded: bool = authority and bool(session.get("threaded_authority_active"))
				if threaded:
					diagnostic_label.text += "\nWorker · %d overruns" % int(session.get("diagnostic_worker_overruns"))
				for child in diagnostic_bars.get_children():
					diagnostic_bars.remove_child(child)
					child.queue_free()
				var timing_max: float = maxf(1.0, float(session.get("diagnostic_sim_ms")) if authority else float(session.get("diagnostic_decode_ms")))
				if authority:
					timing_max = maxf(timing_max, float(session.get("diagnostic_encode_ms")))
					if threaded:
						timing_max = maxf(timing_max, float(session.get("diagnostic_worker_snapshot_ms")))
					_diagnostic_bar("Simulation (worker)" if threaded else "Simulation", float(session.get("diagnostic_sim_ms")), timing_max, "ms")
					if threaded:
						_diagnostic_bar("Worker snapshot", float(session.get("diagnostic_worker_snapshot_ms")), timing_max, "ms")
					_diagnostic_bar("Encode", float(session.get("diagnostic_encode_ms")), timing_max, "ms")
				else:
					_diagnostic_bar("Decode", float(session.get("diagnostic_decode_ms")), timing_max, "ms")
				for stage in ranked:
					_diagnostic_bar(str(stage), float(phases[stage]) / 1000.0, timing_max, "ms")
				if not net.is_empty():
					_diagnostic_bar("RTT", float(net["ping"]), maxf(100.0, float(net["ping"])), "ms")
					_diagnostic_bar("Reliable loss", float(net["loss"]), 100.0, "%")
				if not authority:
					diagnostic_label.text += "\n" + timing.strip_edges()
				diagnostic_button.tooltip_text = "Diagnostics"

			diagnostic_elapsed = 0.0

func update_info(delta: float, state: Dictionary, player: int, intensity: int, playing: int) -> void:
	if not OS.is_debug_build():
		return
	if music_dialog_open() and is_instance_valid(music_status):
		var summary: String = str(music_director.call("debug_summary"))
		if music_status.text != summary:
			music_status.text = summary
	info_elapsed += delta
	if info_elapsed < 1.0:
		return
	info_elapsed = 0.0
	session.call("report_debug_music", intensity, playing)
	if not is_instance_valid(info_label) or not info_label.visible:
		return
	var roster: Dictionary = session.get("players")
	var reports: Dictionary = session.get("debug_music_levels")
	var lines: PackedStringArray = ["DEBUG · %.1f s · %dx" % [float(state.get("elapsed", 0.0)), int(state.get("time_speed", 1))], "Music intensity / playing tier"]
	var ids: Array = roster.keys()
	ids.sort()
	for id in ids:
		if bool(roster[id].get("ai", false)):
			continue
		var report: Dictionary = reports.get(id, {})
		var fresh: bool = int(report.get("round", -1)) == int(session.get("round_id")) and Time.get_ticks_msec() - int(report.get("received", -10000)) < 4000
		var levels: String = "%d / %d" % [intensity, playing] if int(id) == player else ("%d / %d" % [int(report["level"]), int(report["playing"])] if fresh else "—")
		lines.append("%s: %s" % [str(roster[id].get("name", id)), levels])
	var ships: Array = state.get("ships", [])
	var pirates: int = 0
	var bases: int = 0
	for craft in ships:
		if int(craft["owner"]) == -1:
			if craft["kind"] == "pirate_base":
				bases += 1
			else:
				pirates += 1
	var stations: int = 0
	var pirate_stations: int = 0
	for system in state.get("planets", []):
		if not system.get("station", {}).is_empty():
			stations += 1
			pirate_stations += int(int(system["owner"]) == -1)
	lines.append("Entities %d · Stations %d · Pirates %d" % [ships.size(), stations, pirates])
	lines.append("Pirate bases %d · Pirate stations %d · Fields %d" % [bases, pirate_stations, state.get("map", {}).get("fields", []).size()])
	info_label.text = "\n".join(lines)

func build_chat_controls(parent: Container, make_button: Callable, output: Callable, clear: Callable) -> void:
	console_output = output
	console_clear = clear
	dev_speed_row = HBoxContainer.new()
	parent.add_child(dev_speed_row)
	for speed in [0, 1, 2, 5]:
		var label: String = "Ⅱ" if speed == 0 else "%d×" % speed
		var button: Button = make_button.call(label, _set_time_speed.bind(int(speed)), dev_speed_row)
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(26, 23)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		time_buttons[speed] = button
	dev_speed_row.hide()

func _dev_console_print(value: String) -> void:
	console_output.call(value)

func submit_command(raw: String) -> void:
	var words: PackedStringArray = raw.strip_edges().split(" ", false)
	if words.is_empty() or not raw.begins_with("/") or not OS.is_debug_build() or not console_output.is_valid():
		return
	if words[0].to_lower() != "/clear":
		_dev_console_print("> " + raw)
	match words[0].to_lower():
		"/devmode":
			dev_mode = not dev_mode
			dev_speed_row.visible = dev_mode
			refresh_speed(session.get("economy"))
			_dev_console_print("Developer controls enabled." if dev_mode else "Developer controls hidden.")
		"/reveal":
			if reveal_requested.is_valid():
				reveal_requested.call()
				_dev_console_print("Entire map revealed locally for this match.")
		"/miningaudio", "/testmining":
			if mining_audio_requested.is_valid():
				_dev_console_print(str(mining_audio_requested.call(words[0].to_lower() == "/testmining")))
		"/music":
			_show_music.call_deferred()
		"/info":
			if is_instance_valid(info_label):
				info_label.visible = not info_label.visible
				info_elapsed = 1.0
		"/help":
			_dev_console_print("/help · /clear · /status · /info · /devmode · /reveal · /miningaudio · /testmining · /music" + (" · /speed <0|1|2|5> (host/solo)" if dev_mode else ""))
		"/clear":
			console_clear.call()
		"/status":
			var state: Dictionary = session.get("economy")
			_dev_console_print("Ships: %d | Speed: %dx | Elapsed seconds: %.1f" % [state.get("ships", []).size(), int(state.get("time_speed", 1)), float(state.get("elapsed", 0.0))])
		"/speed":
			if not dev_mode:
				_dev_console_print("Enable /devmode first.")
			elif not bool(session.get("is_solo")) and not session.multiplayer.is_server():
				_dev_console_print("Only the host can change simulation speed here.")
			elif words.size() != 2 or not words[1].is_valid_int() or int(words[1]) not in [0, 1, 2, 5]:
				_dev_console_print("Usage: /speed <0|1|2|5>")
			else:
				session.call("request_time_speed", int(words[1]))
				_dev_console_print("Speed request: %sx" % words[1])
		_:
			_dev_console_print("Unknown command. Type /help.")

# Local-only music test bench. Never changes the simulation or sends commands.
func music_dialog_open() -> bool:
	return is_instance_valid(music_dialog) and music_dialog.visible

func _show_music() -> void:
	if not OS.is_debug_build() or not is_instance_valid(music_host) or not is_instance_valid(music_director):
		return
	if not is_instance_valid(music_dialog):
		_build_music_dialog()
	_refresh_music_controls()
	_layout_music_panel()
	music_dialog.show()

func close_music_dialog() -> void:
	if music_dialog_open():
		music_dialog.hide()

func _layout_music_panel() -> void:
	if not is_instance_valid(music_panel):
		return
	var bounds: Vector2 = music_dialog.size
	var panel_width: float = minf(560.0, maxf(0.0, bounds.x - 32.0))
	var panel_height: float = minf(640.0, maxf(0.0, bounds.y - 32.0))
	music_panel.offset_left = -panel_width * 0.5
	music_panel.offset_right = panel_width * 0.5
	music_panel.offset_top = -panel_height * 0.5
	music_panel.offset_bottom = panel_height * 0.5

func _build_music_dialog() -> void:
	# Same-viewport modal: the match owns Escape and all command gating.
	# A fixed header and footer remain outside the scrolling controls.
	music_dialog = Control.new()
	music_dialog.hide()
	music_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	music_dialog.z_index = 100
	music_dialog.theme = HUD.create(true)
	music_host.add_child(music_dialog)
	music_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	music_dialog.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	music_panel = PanelContainer.new()
	music_dialog.add_child(music_panel)
	music_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	music_dialog.resized.connect(_layout_music_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	music_panel.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	var heading := Label.new()
	heading.text = "Adaptive music"
	heading.add_theme_font_size_override("font_size", 18)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close := Button.new()
	close.text = "Close (Esc)"
	header.add_child(close)
	HUD.action(close)
	close.pressed.connect(close_music_dialog)
	music_status = Label.new()
	music_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(music_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.follow_focus = true
	content.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5)
	scroll.add_child(rows)
	var family_row := HBoxContainer.new()
	rows.add_child(family_row)
	var family_label := Label.new()
	family_label.text = "Musical family"
	family_row.add_child(family_label)
	music_family_select = OptionButton.new()
	music_family_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	family_row.add_child(music_family_select)
	music_family_select.item_selected.connect(func(index: int) -> void:
		music_director.call("set_debug_family", str(music_family_select.get_item_metadata(index)))
	)
	_music_slider(rows, "Manual intensity (-1 = auto)", "override", "level", -1, 5, 1)
	music_simulation = CheckButton.new()
	music_simulation.text = "Simulate signals (auto intensity)"
	rows.add_child(music_simulation)
	music_simulation.toggled.connect(func(enabled: bool) -> void: music_director.set("debug_simulate", enabled))
	for spec in [
		["Visible hostile contacts", "threats", 0, 20, 1],
		["Engaged units", "engagements", 0, 20, 1],
		["Recent losses", "losses", 0, 10, 1],
		["Station hit", "station_hit", 0, 1, 1],
		["Station threatened", "station_threat", 0, 1, 1],
		["War bonus", "war", 0, 2, 1],
		["Scenario floor", "scenario", 0, 5, 1],
	]:
		_music_slider(rows, str(spec[0]), "signals", str(spec[1]), float(spec[2]), float(spec[3]), float(spec[4]))
	var section := Label.new()
	section.text = "Timing and thresholds"
	rows.add_child(section)
	for spec in [
		["Sample interval (s)", "sample", 0.1, 5.0, 0.1],
		["Rise confirmation (s)", "rise", 0, 60, 1],
		["Fall confirmation (s)", "fall", 0, 180, 1],
		["Combat hold (s)", "combat_hold", 0, 120, 1],
		["Crisis hold (s)", "crisis_hold", 0, 180, 1],
		["Crossfade (s)", "fade", 0.25, 15, 0.25],
		["Minimum track dwell (s)", "dwell", 0, 180, 1],
		["Station threat radius", "radius", 100, 5000, 100],
		["Combat engagements", "combat_engagements", 1, 20, 1],
		["Crisis engagements", "crisis_engagements", 1, 20, 1],
		["Crisis losses", "crisis_losses", 1, 10, 1],
		["Rotate families (0 = off)", "rotate_families", 0, 1, 1],
		["Rotate during combat", "rotate_in_combat", 0, 1, 1],
		["Minimum family time (s)", "family_dwell", 0, 600, 5],
		["Natural ending fade (s)", "ending_fade", 0.25, 15, 0.25],
	]:
		_music_slider(rows, str(spec[0]), "tuning", str(spec[1]), float(spec[2]), float(spec[3]), float(spec[4]))
	var reset := Button.new()
	reset.text = "Reset to automatic defaults"
	content.add_child(reset)
	HUD.action(reset)
	reset.pressed.connect(func() -> void:
		music_director.call("reset_debug_tuning")
		_refresh_music_controls()
	)

func _music_slider(parent: Container, title: String, group: String, key: String, minimum: float, maximum: float, step_size: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 200
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step_size
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.x = 90
	row.add_child(slider)
	var amount := Label.new()
	amount.custom_minimum_size.x = 52
	row.add_child(amount)
	music_sliders[group + ":" + key] = {"slider": slider, "label": amount, "group": group, "key": key}
	slider.value_changed.connect(func(value: float) -> void:
		amount.text = _music_value_text(group, value)
		match group:
			"override": music_director.set("debug_override", int(value))
			"signals":
				var signals: Dictionary = music_director.get("debug_signals")
				signals[key] = int(value)
			"tuning":
				var tuning_values: Dictionary = music_director.get("tuning")
				tuning_values[key] = value
	)

func _refresh_music_controls() -> void:
	music_family_select.clear()
	music_family_select.add_item("Automatic rotation")
	music_family_select.set_item_metadata(0, "")
	var selected_family: String = str(music_director.get("debug_family"))
	var available: Array = music_director.call("available_families")
	var selected_index: int = 0
	for family in available:
		music_family_select.add_item(str(family))
		var index: int = music_family_select.item_count - 1
		music_family_select.set_item_metadata(index, str(family))
		if str(family) == selected_family:
			selected_index = index
	music_family_select.select(selected_index)
	music_family_select.disabled = available.is_empty()
	music_simulation.set_pressed_no_signal(bool(music_director.get("debug_simulate")))
	music_status.text = str(music_director.call("debug_summary"))
	for entry in music_sliders.values():
		var group: String = entry["group"]
		var key: String = entry["key"]
		var value: float = float(music_director.get("debug_override"))
		if group == "signals":
			value = float(music_director.get("debug_signals")[key])
		elif group == "tuning":
			value = float(music_director.get("tuning")[key])
		entry["slider"].set_value_no_signal(value)
		entry["label"].text = _music_value_text(group, value)

func _music_value_text(group: String, value: float) -> String:
	if group == "override" and value < 0.0:
		return "Auto"
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return String.num(value, 2)
