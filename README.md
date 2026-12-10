# Solarchy - Crown of Suns

A real-time space strategy game of civilization, trade, diplomacy and conquest.

## Play

Open `project.godot` in Godot 4.7.2 and run the project (Compatibility renderer). **Single Player** opens Campaign, Skirmish, Tutorial, and Load Game. **Multiplayer** offers Host Game, Join Game, and Host Saved Game. Direct IP uses ENet on UDP 24567; LAN discovery uses UDP 24568. Steam is not required.

In skirmish setup, **Nebula density** defaults to **Lots**. **Some** keeps about half the generated clouds without resizing them, and **None** removes them. The same map seed and density reproduce the same layout.

- **Crown of the Sun:** Compete for Imperial favor, destroy the walled Imperial capital, or outlast the other factions. The capital has cannons at its perimeter and in its interior.
- **Conquest:** Destroy all rival stations. Surviving ships do not prevent elimination. No Empire or pirates.
- **Campaign:** Create or select a named run. Each run keeps its own fleet, chapter progress, and checkpoint, also available from **Load Game**. Earlier campaign saves appear as **Original campaign**. Finish Chapter 1 to unlock Chapter 2 at Ash Reach.
- **Multiplayer saves:** Save from the host's game menu while all human players are connected. To resume, use **Host Saved Game**, assign each returning or replacement guest to a saved faction, and wait for everyone to ready up. The host keeps the original host faction; AI factions stay AI. Saves are stored on the host, not in the cloud.

Harvesters and Freighters handle mining and logistics. Build Industry, Agriculture, and other modules in shared station ports, and use shipyards to build ships. Open the searchable in-game **Codex** from the menu or the question-mark button in a match for current controls and rules.

## Develop

- [AGENTS.md](AGENTS.md) — contribution and validation rules.
- [ARCHITECTURE.md](ARCHITECTURE.md) — responsibility boundaries and test entry points.
- [TODO.md](TODO.md) — [release roadmap](TODO.md#release-sequence-and-multiplayer-architecture-agreed-direction-v01853) and outstanding work.
- [COMPLETED.md](COMPLETED.md) and [THOUGHTS_ARCHIVE.md](THOUGHTS_ARCHIVE.md#early-readme-and-prototype-history) — verified work and prototype history.
- [Campaign production notes](CAMPAIGN_CH01_PRODUCTION.md) — casting and archived audiobook/expedition material, not current mission instructions.

## Source ownership map

Update this map when responsibility moves. Use the named functions as search anchors rather than line numbers.

| File | Owns / where to look |
| --- | --- |
| `project.godot`, `scenes/main.tscn`, `scenes/match.tscn` | Application config/version, GameSession autoload and scene entry points. |
| `scripts/economy_rules.gd` | Authoritative simulation and canonical dictionaries: faction research (`research_state_for`, `individual_research[owner]`, `authority_select_research_for`, Laboratory Crystal consumption and technology adoption); `create_match`, `step` (stages `_step_economy`, `_step_ai`, `_step_combat`, `_step_formations`, per-hull `_step_hull`, `_step_settle_movement`); resource/population rules, recipes and queues (`building_cost`, `_work_station_queue`, `_work_planet`); cargo/mining and service (`_work_ship`, `_work_miner`, `_choose_delivery`); Control (`authority_direct_input_for`, `_work_direct_control`, `_direct_ray`) uses the active unit order and expiring authority input; navigation (`_manual_travel`, `patrol_node` for free-space exact orders; `_military_paths` compatibility adapter for direct fleet deployments; `_path`, `_mining_path` for direct civilian endpoint validation); commands and orders; diplomacy (`diplomatic_relation`, `diplomacy_*`); combat and repair (`_combat` orchestrating `_build_combat_frame`, `_combat_hull`, station/PDS fire and `_resolve_combat_damage`; `_prepare_withdrawals`); AI (`_ai_turn` via `_ai_census`, `_ai_station_goal`, `_ai_pursue_station_goal`; `_ai_diplomacy_turn`); objectives/rewards (`_update_objectives`, `_assign_category_objectives`). |
| `scripts/authority_worker.gd` | Default dedicated authority thread for solo/host (synchronous fallback), isolated rule caches, value-job mailbox and detached snapshot results. GameSession owns queue, peer validation, revisions and lifecycle; no scene/RPC access on worker. |
| `scripts/combat_kernels.gd`, `native/` | Pure ordered targeting and simultaneous damage accumulation; optional C++ laser/missile, packed contact, soft-separation and ordered steering blocker backend with explicit opt-in, reference GDScript retained. See [native build notes](native/README.md). No state mutation. |
| `scripts/combat_frame.gd` | Per-pass combat buffers (positions, teams, hull slots, fine target and cloud-witness cells, damage, killers) shared by the `_combat` stages in EconomyRules. |
| `scripts/step_frame.gd` | Per-substep working set (routing caches, mining dispatch scratch, salvage/handoff indices, formation and service lookups, circle-guard sweep and intercept intents, movement settlement inputs) shared by the `step` stages in EconomyRules; also defines the timestamp-bucket DeadlineCalendar and reusable packed ContactBatch, SeparationBatch and AvoidanceBatch used by EconomyRules for expiry scheduling and ordered movement geometry. Never serialized. Circle-guard route and progress live on the active authority unit order and are replaced with it. |
| `scripts/campaign_mission.gd` | Scene-free objective runner and radio triggers for Chapter 1's rescue and relic fighter and Chapter 2's Narrows escort and recovery. EconomyRules owns authored hulls, cargo and outcomes; the HUD reads the mission snapshot. |
| `scripts/campaign_dialogue.gd`, `CAMPAIGN_ACT_I_SCRIPT.md` | Authored campaign briefing, radio/record text and stable event IDs; only explicitly live events are used by CampaignMission. Planned trigger descriptions are not simulation rules. |
| `scripts/campaign_preview.gd` | Local Act I chapter data, poem, preview story beats and temporary art; main menu owns presentation, GameSession owns solo preview lifecycle, EconomyRules owns match result. |
| `scripts/local_saves.gd`, `scripts/save_browser.gd` | Versioned solo and host snapshots, campaign progression and save metadata; browser owns selection and overwrite confirmation. GameSession alone captures/restores authority and advances campaign progress. |
| `scripts/game_session.gd` | Persistent lobby and match lifecycle, authority and ENet. Saved lobbies bind connections to unchanged faction IDs; replication ACKs remain transport-keyed. `request_*` → `_rpc_*`/authority dispatch → simulation rules; `_economy_tick`, `_encode_replica`, `_rpc_economy` and motion roster handle timing and transport. Keep RPC endpoints on this persistent node. |
| `scripts/arena.gd`, `scripts/arena_lighting.gd` | Standalone arena client presentation, single follow-camera projection, isolated lit world canvas and unlit HUD, pooled 2D lights, shadow occluders and marine shield overlays (`shaders/marine_shield.gdshader`). ArenaRules/GameSession retain authority. |
| `scripts/match.gd` | Client match controller; `_build_ui` orchestrates named map, header, dialog, deck, inspector and Trade builders; `_refresh`, command cards/inspectors, input and selection, camera/projection, rendering (`_draw_map`, ship/station draw helpers), fog/territory, tactical alert presentation (`_sync_tactical_alerts` delegates to tracker), Empire/diplomacy and conquest UI orchestration. Never the owner of simulation mutations. |
| `scripts/ui_text.gd` | Shared display naming, numeric formatting, weapon/ship summaries and read-only economy building previews; used by match and Codex. |
| `scripts/command_card_ui.gd` | Shared command-card grids, reserved slots, button faces, bevel-following highlights, upgrade badges, hints and a single anchored instant command-information panel; owns per-match command icon cache. Match retains card-specific actions, layout decisions, hotkey registrations and selection. |
| `scripts/camera_view.gd` | Client camera state, zoom limits/steps, pan, world/screen projection and selection framing math. Match validates portrait follow targets and resolves their current rendered positions; panning clears the local follow target. |
| `scripts/system_geometry.gd` | Pure deterministic body generation, orbital position and system radius queries; economy_rules retains facade and balance constants. |
| `scripts/sector_geometry.gd` | Immutable bounded Voronoi cells, shared borders, conservative packed nearest-region candidate grid and exact segment permission tests. Economy owns cached geometry for hidden navigation and influence. |
| `scripts/territory_view.gd` | Cached building-only radial ownership fields, GPU smooth territory contours, matching minimap and setup preview samples, last-observed infrastructure and separate legacy friendly warning destinations. Match supplies camera geometry, fog binding and player colors. |
| `scripts/fog_of_war.gd` | Per-client exact live/explored vision row intervals and changed-span mask deltas, last-observed system/field snapshots and timestamps, revision checks, mask texture and map fog rendering. Match and minimap share the read-only observations; authoritative commands still use live rules. |
| `scripts/hull_art.gd` | Authored hull geometry and client-only sprite extents (including `STATION_RADIUS`), cargo bay positions, hull/portrait SVG generation, cached sprite-alpha shield distance masks and per-match texture caches; map drawing and picking consume the same art geometry, separate from authority targeting. |
| `scripts/command_hotkeys.gd` | Shared command metadata/defaults, optional live-button registration, key scope/conflicts, persisted override loading, hotkey badges and dispatch; match_settings owns editor dialog and settings save. |
| `scripts/match_settings.gd` | Local config persistence, audio/camera preferences and hotkey editor shared by main menu and match. Callers retain dialog lifecycle and input and supply the `queueAdd` cue for saved changes; a slider drag confirms only on release. |
| `scripts/construction_queue_view.gd` | Construction queue flow layout, tile reconciliation, progress/blocker styling and job names; match supplies row caches, icons and cancellation callback. |
| `scripts/cost_button.gd` | CostButton widget: recipe/shortfall state and compact graphical information-panel content; no native custom tooltip. Match supplies costs, crew icon and hotkey hints. |
| `scripts/tactical_alerts.gd` | Client-only alert detection, lifetime/cooldown, previous durability/positions and sequence tracking; `sync`/`reset`. Match controller owns visibility/projection callbacks, friendly sector inputs, drawing and click-to-camera behavior. |
| `scripts/regional_view.gd` | Shared client-only nebula map fills, regional boundaries, gateway icons, links, charge and hit tests for setup, world and minimap. Gate names and status details belong in the match inspector. |
| `scripts/nebula_view.gd`, `assets/shaders/nebula_gas.gdshader` | Shared gas meshes and edge masks render dense storm clouds behind hulls and sparse wisps above them at a fixed world-space texture scale in matches. A render-only fringe extends past the authoritative polygons, which govern sight, sensor occlusion and the ship speed cap. |
| `scripts/regional_transit.gd` | Stateless authority transit rules; per-match `regional_gate_deadlines` and per-hull `regional_jump_sequence`, temporary per-step intents erased after settlement. Shared manual travel integrates gate assembly, simultaneous jumps and source-disk clipping. Ship motion view snaps across regions; existing snapshots carry deadlines. |
| `scripts/regional_topology.gd` | Pure seeded regional geography and star-cluster names, stable paired gate endpoints and link names, region containment and shortest-hop gate routing for opt-in Hub and Ring maps. Names travel with the generated map; campaign setup authors its own cluster names. |
| `scripts/planet_map.gd` | Deterministic map generation, world-space Perlin nebula outlines and membership, Chapter 1 geography, staged tutorial topology, layouts and graph paths. Unnamed clouds can form between stars; narrow sections are pruned after carving clear approaches to starts, stars and gates. Sight and concealment live in EconomyRules. |
| `scripts/main.gd`, `scripts/lobby_rules.gd` | Menu/lobby/setup presentation; shared lobby mode, roster, ready, color and start rules respectively. Previews mark starting locations without faction assignments; Unexplored hides all other terrain. Changing Map Knowledge rerolls the seed in either direction. |
| `scripts/arena_facility.gd` | Fixed facility layout, shared wall and door segments, geometric movement/ray queries, spawn station positions and cached deterministic waypoint graph. Authority controls door state. |
| `scripts/arena_rules.gd`, `scripts/arena.gd`, `scenes/arena.tscn` | Standalone Shield Contest rule state, combat/capture/AI/evacuation, shared octagonal arena geometry, staged destructible cover HP and authoritative moving positions, recharge pad rules, marine/cover collision and ray queries, round statistics, bounded impact history and client sprite rendering, observed-motion gait cycles, shield-hit effects, follow-camera projection, client-only movement smoothing, aim/reticle, spectator follow, objective markers, results and procedural stadium art, input and audio respectively. GameSession owns arena authority tick, round-scoped RPCs, lifecycle and snapshots; no RTS worker involvement. |
| `scripts/ui_theme.gd`, `assets/ui/`, `assets/fonts/` | Shared menu, dialog and HUD styling. Quantico handles text and gameplay controls; Jersey 20 handles menu buttons, including the HUD Menu button. Star Next is reserved for title branding. Nine-slice textures keep corners intact. A thin, artwork-shaped menu outline appears on arrow-key navigation; pointer hover retains its glint. The same shader repeatedly sweeps the upper and right edges of the title and subtitle glyphs, with a one-second pause before each pass. Red confirmation panels have an opaque fill and translucent outer glow. |
| `scripts/space_background.gd`, `assets/ui/starfield.gdshader`, `scripts/menu_flybys.gd` | Starfield, title-only flybys and occasional dogfights. The title scene samples a decorative cloud using the shared gas renderer; its feathered footprint covers at most 30% of the screen. It also reuses match locomotion limits, blaster profiles, paired tracers and spatial cues without a live match. Hits determine casualties; surviving ships fly out before the 4–20 second gap starts. |
| `scripts/arena_motion_view.gd` | Client-only arrival-timed position buffer and bounded unacknowledged held-input visual replay; GameSession sequences and validates input, ArenaRules records applied input acknowledgement in marine snapshots. |
| `scripts/marine_art.gd` | Client-only eight-pose, eight-direction marine texture registry and screen-space direction selection and distance-driven walk/run pose cycles; arena view owns action selection and local travel samples. |
| `scripts/codex.gd`, `scripts/match_sfx.gd` | Concise player guide derived from rules where possible; client-only recorded and synthesized cues, spatial gain, voice limits and ordered arena announcer/crowd playback. Menu cues use Effects volume/mute. Ordinary shield hits are visual only. |
| `scripts/music_director.gd` | Client-only music intensity, local threat sampling, complete three-arrangement adaptive families and natural-ending rotation, legacy numeric-suffix playlists and two-player crossfades on the Music bus. Match supplies current replica, player and fog for adaptive music; arena selects one intensity-5 track at scene entry and loops it without adaptive updates. No authority or transport state. |
| `scripts/match_audio_tracker.gd` | Per-match snapshot audio history, accepted queue additions, newly commissioned local hulls, objective cues and combat/service sound edges. Match handles voice cadence and supplies local player, spatial context, visibility callback and mixer; no gameplay mutations. |
| `scripts/match_developer_tools.gd` | Local Perf overlay, sampling history, local slash command dispatch, debug-only `/music` intensity/signal/timing controls, developer mode and speed buttons embedded in shared chat. Match supplies session and widget factories, retains modal/input routing and deck geometry. Session validates speed changes and owns replicated metrics. |
| `scripts/match_notice_ui.gd` | Local chat/notification history, scroll panel, deduplication, fade and warning hit rectangles. Match supplies map/minimap geometry, player and alert inputs, camera jump callback and routes chat/keyboard. Includes authority-published campaign dialogue in local match chat history at local playback release. |
| `scripts/match_conquest_ui.gd` | Discovery/Empire objectives, Imperial favor, faction Research tab and top-bar project status, and diplomacy choice alerts. Match supplies overlay, layout and player/color queries. Simulation owns project progress, favor and Getting Started completion. Legacy filename retained for compatibility. |
| `scripts/match_empire_ui.gd` | Local Empire window with Favor, Research, Diplomacy and Trade tabs, and war confirmation. It shows assigned Freighter routes and their payouts; Match submits Freighter orders and GameSession dispatches them to EconomyRules for validation. |
| `scripts/match_resource_hud.gd` | Resource/year/population/credit header, storage strips, resource delta formatting and local/global hover details. Match supplies selection widgets and snapshot/player/system-name queries; uses the same delta helpers for the inspector. No authority mutations. |
| `scripts/ship_motion_view.gd` | Client interpolation samples, velocity-derived cruise exhaust, acceleration flares, heading smoothing and shared per-frame world pose cache. Match supplies session, visibility and projection, drives cache invalidation and draws hulls/minimap/effects. No authority or transport mutations. |
| `scripts/world_render_batches.gd` | Per-view GPU MultiMesh nodes, instance queues, shaders, texture/extent caches, buffer packing and capacity growth for hulls, beams, projectiles, exhaust, cargo, health and selection rings. The detail camera disables `selection_rings_enabled`; all entity kinds share that gate. Match supplies projected geometry and preserves reset and flush order. |
| `assets/shaders/world_hull_lighting.gdshader` | Dynamic hull lighting from Laigter’s diffuse (`_d`), normal (`_n`), depth (`_p`), occlusion (`_o`) and specular (`_s`) exports. Depth refines surface normals without shifting the sprite; occlusion reduces ambient fill on authored hulls. The `_v` image is a baked preview, not a runtime texture. |
| `scripts/celestial_view.gd` | Per-match system body and spacing cache, planet fades, predicted orbital clock, star/body textures, orbit/PDS art and asteroid mesh generation/lifetime. Tactical asteroids use one lighting shader at every zoom, with a minimum sprite size and faint surface emission. Match supplies projection and draw context; retains visibility, picking, system draw order and production delivery choreography. |
| `scripts/world_effects.gd` | Per-match destruction event history, shared menu/ship explosion flash, seeded hull fragments/sparks, laser and blaster drawing, cargo transfer animation history. Match supplies projection, public visual queries, target/bay resolution, timing and GPU submission context; authority state and draw order unchanged. |
| `scripts/planet_traffic_view.gd` | Visual-only planetary production and upgrade-delivery cargo pods; shared read-only production source/rate queries. Match supplies projection, station radius, job icons and draw order. |
| `scripts/structure_view.gd` | Station hub, visual port positions (`port_visual_position`), rotating overview markers (`station_port_marker_center`), rim connectors, job icons/progress, drydock/shipyard art, construction and colony conversion animation. Match shares marker centers for picking and detailed port positions for camera framing; authoritative docking and targeting keep the physical ports. |
| `scripts/order_view.gd` | Client dashed order routes, shared group intent, target rings, numbered queued command chains above fog, hull ghosts and drag formation previews. Match supplies projection, geometry, selection and current sensor points (attack endpoints only), and dispatches authored drag orders. Simulation assigns distinct destinations to fighters sharing a move point. |
| `scripts/minimap_view.gd` | Minimap coordinate conversion, pointer drag tracking, entity/field/salvage hit hints and drawing of presence, fog, ships, camera bounds and scenario-supplied objective zones (`objective_zone_geometry`, `_draw_objective_zones`). Match owns widget layout, modal gates, command dispatch and camera updates; shares existing fog, territory and motion caches. |
| `scripts/logistics_view.gd` | Bounded local Ship trails traffic history with territory masking. Match supplies widget factories and projection; existing simulation routing and visibility predicates unchanged. |
| `scripts/control_group_manager.gd` | Local control group storage, membership pruning, additive assignment and button presentation. Match retains selection application and recall timing/layout. |
| `scripts/selection_inspector.gd` | Selected entity portrait, health/shield labels, weapon readouts, multi-ship tile grid/cache and detail viewport with its own starfield. Match retains selection/focus, detailed entity panels and authority commands. |
| `scripts/match_session.gd` | Small roster holder; not configured as the current autoload. Check remaining references before changing/removing it. |
| `tests/economy_rules_test.gd`, `tests/lobby_rules_test.gd` | Rule regressions, seeded maps and semantic fixtures. |
| `tests/solo_smoke.gd`, `tests/network_smoke.gd`, `tests/network_restore_test.gd` | Real match lifecycle, authority, state replication, and restored factions under new ENet connections. |
| `tests/fleet_benchmark.gd`, `tests/contested_benchmark.gd`, `PERFORMANCE.md` | Fleet-scale and contested simulation measurement. |
| `tests/determinism_probe.gd` | Seeded state-hash checkpoints proving refactors preserve simulation behavior. |
| `tools/check_gdscript.py` | Discover and parse every tracked `.gd` file; run locally after `godot --headless --path . --import` using `python3 tools/check_gdscript.py` (optional `--godot /path/to/godot`). |
| `.github/workflows/godot-validation.yml` | Version, indentation, import/metadata, parse, core and peer checks on PRs to main, main pushes and manual dispatch. |

### Authored sprite scale

Source texel pitch is the rendered world span divided by source pixels, before camera projection. Scale lives in HullArt; do not alter authoritative combat radii or orbital port positions to resize artwork. Atlas variants retain identical pitch despite different silhouettes.

Procedural star surfaces remain opaque at every zoom. Their antialiased rim and corona use the baked texture's alpha.

Industry and Agriculture use sprite-local lights: the furnace follows the station's observed Metals stock (`> 0`), and the dome stays lit. Use `--module-lighting-test` with the native `tests/solo_smoke.gd` runner to check emission and stellar direction.

Port art is spaced outside the large station ring. Authored modules sit slightly farther out than shipyards and vector modules so their larger sprites clear the ring. Connectors and cargo endpoints attach to the solid rim, not the transparent center. Existing port positions and docking geometry are unchanged.

The station command card builds modules at the first free port, or at a specific port selected with `+`. Newly founded colonies have four empty ports; a home station's starting Small shipyard occupies one. Completed expansion raises the total to six and unlocks new Habitation and Laboratory construction.

| Art | Source cell | World units / source texel |
| --- | --- | --- |
| Scout | 64x64 (16 variants) | 0.586 |
| Fighter | 64x64 (16 variants) | 0.703 |
| Harvester | 64x64 (16 variants) | 0.469 |
| Freighter | 64x64 (16 variants) | 0.750 |
| Disruptor | 64x64 | 0.844 |
| Station | 512x512 | 0.756 |
| Industry, Agriculture, Warehouse | 256x256 | 0.756 |
| Pirate Outpost | 256x256 (former station hull) | 0.469 |
| Shipyard I / II / III | 256x192, padded to 256x256 | 0.563 / 0.675 / 0.810 |

Mobile spans use `2 * texture_half_size * visual_scale * CameraView.SHIP_WORLD_SCALE`; stations use `2 * HullArt.STATION_RADIUS * HullArt.STATION_TEXTURE_EXTENT`. The 256x256 module sprites use half the station's world span. Shipyards retain 1.2x scale per class. Procedurally shaded stars/planets and vector hulls have no equivalent authored texel pitch; their sizes are unchanged. Detail framing remains independent of main-map zoom.

### Intended dependency direction

- Commands: main / match UI → GameSession → validated simulation dispatch.
- Snapshots: GameSession → main / match UI (read-only).
- Rule queries: main / match UI → simulation (read-only costs, eligibility, relationships).
- Simulation → map / domain rules.

Do not make the simulation depend on UI or network transport. UI and AI must not reimplement authoritative eligibility or costs. Replicas and visual caches are derived; canonical gameplay state is mutated only by host/solo authority. Keep simulation step ordering, seeded randomness and cache lifetimes explicit.

### Where to add a feature

Search the existing owner and callers first. For a new gameplay command, extend the authoritative rule, session request/validation, and UI dispatch, then add focused rule/peer coverage and update Codex. For a change to a recipe or relationship, modify its canonical rule and reuse it in UI/AI. For a visual-only change, keep it within the client. See the [refactoring backlog](TODO.md#code-organization-and-maintainability) for proposed boundaries.

### Adaptive music families

Place one MP3 per intensity in `assets/music/` as `Family — Peace.mp3`, `Family — Mobilization.mp3`, and `Family — Combat.mp3`. A family activates only when all three imported resources exist. v0.248.2 retains Interstellar Civilisation after a Suno source-duration audit; seven rejected adaptive families and their import metadata are removed. Five new qualifying families (The Sleeping Foundry, Black Sun, Luminous Expanse, The Silent Architects and Home Among the Stars) are also installed, for six complete families and 18 adaptive tracks. For future uploads, select covers within two seconds of the shared source duration. Frontier Echoes and Fleet Command March remain separate legacy/arena cues; menu and result music are unchanged.

RTS matches select a random family on startup and keep it through intensity changes (0–1 Peace, 2 Mobilization, 3–5 Combat). The existing rise/fall and track dwell apply. Natural endings use the actual playback position and duration with a four-second crossfade; after at least 180 seconds in a family, a natural ending can rotate to another family in shuffle order, never during combat by default. Short tracks can repeat before the rotation threshold. Each arrangement is a full mix; incoming tracks start at the beginning rather than assuming beat or phrase alignment. During sustained zero-intensity peace, after one or two peaceful track endings, the local music players fade to silence over 8–15 seconds for 30–90 seconds, then return over seven seconds. The musical timeline continues underneath; a visible threat or other nonzero intensity interrupts silence with a two-second return and bypasses ordinary rise/dwell for that interruption. Manual intensity previews suppress scheduled silence. No shared bus or SFX changes; family rotation is suppressed while silent. If no complete family is usable, the legacy playlist and zero-intensity silence remain available.

In an editor/debug match, Enter then `/music` opens the local panel. Close or Escape dismisses it. Select a family to lock it and immediately preview it at the current intensity, or choose automatic rotation. The manual intensity slider uses -1 for automatic or 0–5 for direct preview. Rotation, combat rotation, minimum family time and natural-ending fade are tunable alongside existing signal and timing controls. Reset restores automatic defaults. All settings are local to the current match; no simulation or multiplayer state changes.
