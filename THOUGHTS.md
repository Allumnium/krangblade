# Solarchy — active thoughts

- v0.252.7: User simplified normal gateways to permanently open; optional campaign reactor work deferred. Default authority now uses physical hyperspace settlement and center approach. Existing reactor fixture opt-in retained. Public discovery on transit rather than passive open state. Codex/README/TODO updated; legacy timing fixtures and strategic routing still need migration and CI/playtest acceptance. Do not claim full feature acceptance yet.

- v0.252.6: Migration path now publishes durable active-gateway discovery, normalized charge/open rendering and anonymous trail geometry in world/minimap. Client pose visibility hides non-owned travelers even under shared vision or disabled fog; existing region snap is bypassed during continuous transit. Legacy UI remains compatible while switch is off. Remaining: inspect all presentation consumers and snapshot privacy, migrate routing/tests and default activation. No claim of wire-level secrecy (existing full snapshots), or runtime validation yet.

- v0.252.5: Connect reactor lifecycle and physical transit to actual authority steps via temporary internal `_regional_reactor_migration` state switch, default false. Center approach replaces assembly-edge stop only in migration path; existing travelers advance before new entrants, with no salvage sweep across void. Additional AI/scout/pirate/formation/repair guards; integrated authority fixture exercises actual E.step. Previous v0.252.4 run 48726693672 passed all five focused gateway fixtures and 18 ENet jobs; core aggregate still fails on fog wall relocation, fleet upkeep and crystal fallback. Next migrate public readers, routing and legacy fixtures then remove switch. No permanent Armada dependency introduced.

- v0.252.4: Deferred ordinary hyperspace commands are validated at a destination-position proxy and revalidated on arrival. Replacement commands supersede pending deferred orders; append preserves order. Immediate abilities/direct control remain rejected during transit pending separate semantics. No persistent Armada dependency for gateway work; preserve shared-command formations. Existing Armada cleanup remains separately outstanding (live AI convoy/task-force dependencies). Legacy gateway settlement still active; next wire migration and UI/readers. Tests added, CI pending.

- v0.252.3: Add hyperspace guards in combat frame, damage, cloak detection, vision/sensors, service refs, repair withdrawal, tactical order progression, movement settling, salvage/handoffs and threat snapshots. Compact combat packed buffers to actual eligible slots. Focused fixture verifies target exclusion, owner visibility, final damage guard and service restoration. Still inactive pending remaining AI/Armada/order admission and live migration; do not claim complete isolation. v0.252.1 CI run 48719554690 passed lifecycle fixture but aggregate failed on prior core assertions; no regression fix yet.

- v0.252.2: Physical hyperspace kernel uses per-hull regional_hyperspace record, stable maximum conventional cruise speed ×10, center-only intent admission, distance accumulation, exact exit center and shared legacy arrival bookkeeping. Reactor census excludes travelers; traveler counts maintain shared links. New focused fixture covers entry, pause, midpoint, arrival and preservation of orders/cargo/HP. Not wired into live simulation yet: must exclude travelers from combat, vision, services, formations and movement caches, validate/defer commands, and migrate legacy readers together. CI pending; prior lifecycle run 48719554690 was still running when checked.

- v0.252.1: REG-1P shared pair lifecycle added: independent endpoint race, shared opening, idle presence/traveler maintenance and 10s closure/reset. Stored per-match records are reserved for migration; legacy deadline settlement remains live. v0.252.0 push CI run 48717752281 passed reactor and regional fixtures and all ENet jobs; aggregate failed on fog wall relocation, fleet upkeep and crystal fallback assertions outside the new kernel. Investigate baseline and fix without weakening coverage. Next integrate hyperspace and switch settlement/readers together.

- v0.252.0: REG-1P reactor kernel and independent endpoint census added in regional_transit.gd. Current hull roster explicitly mapped (ship = Freighter, miner = Harvester); static structures contribute zero. Dynamic progress, grace and linear decay fixture added. Legacy settlement remains active until shared-open migration to avoid inconsistent deadlines, campaign behavior and UI. No runtime validation locally; CI pending. Future hyperspace state must explicitly exclude travelers from census even if crossing another endpoint.

- v0.248.2: User requested removal of adaptive families lacking all three covers within two seconds of the shared source. Interstellar Civilisation is the only qualifying installed family; delete 21 rejected MP3s and 21 import sidecars, keep standalone legacy/menu/arena/result music. Five additional qualifying families were uploaded concurrently and are retained, for six complete families. Preserve the existing automatic discovery and playback policy. Core passed v0.248.1; the 2-player individual ENet test timed out, so aggregate validation failed (run 48485773886).

- v0.248.1: Preserve the user's follow-up replacement of deleted place/upgrade recordings with queueAdd.mp3; bump version to restore validation. Fix shuffle-cycle exclusion (no skipped families at cycle boundary), isolate actual-duration fade window and extend semantic smoke coverage to all 24 playback starts and shuffle/short-track timing. No new tracks or balance changes. Prior v0.248.0 run was cancelled after the user's push; latest unversioned push failed the version gate.

- v0.248.0: Eight complete adaptive families (24 uploaded MP3s with tracked sidecars) activate through the shared director. Randomized startup, shuffle rotation only at natural endings after 180s and outside combat by default, four-second actual-duration ending fades, family lock and rotation controls in /music. Frontier Echoes has no complete new family; Fleet Command March is a standalone level-5 legacy/arena cue. No assumed phase alignment. User confirmed prior horizontal transitions worked well; new rotation and listening checks pending.

- v0.251.1: Analysis 48498801410 succeeded, synthetic tests passed, cold cache 21 feature/21 pair misses. Installed all 21 measured local pair profiles; two-second mean directional availability P-M/P-C/M-C: Meridian 72.9/67.8/67.5%, Interstellar 67.7/61.8/48.8%, Black Sun 76.7/45.7/54.5%, Luminous 56.5/36.6/37.0%, Home 84.5/11.0/11.7%, Sleeping Foundry 50.2/3.3/9.6%, Silent Architects 43.9/2.8/0.9%. No culling; conventional fallback remains. Added Meridian accepted affine fallback and real-profile forward/reverse assertions. Cache verification and listening pending. Six-second windows limit midpoint to three seconds even with four-second de-escalation setting.
- v0.251.0: User prefers predictive local crossfades to continuous synchronized streams; no further generation/deletion pending reevaluation. Six-second local windows scored every second, independent half-window drift check, two-player midpoint alignment, persistent content-addressed cache. Meridian R2 analysis 48497562154: Peace/Mobilization passes, Mobilization/Combat median/p95/max 131.5/274.1/418.1ms; Peace/Combat 92.2/407.7/3636.6ms. Global affine no longer gates local fades. Profiles and audition pending.
- v0.250.3: Replace Meridian Signal Combat with approved R2 upload, retaining canonical import UID and path; remove redundant revision path/import. R2 generated with audio influence 100%, style 60%, weirdness 0, variety off; selected instrumental 190s take over vocal 192s take. R1 analysis run 48496526151 accepted Peace/Mobilization only. R2 alignment pending.
- v0.250.2: Mobilization-first pilot Meridian Signal: v6 master requested 80 BPM/4-4/64 bars/D minor/192s, actual 136 BPM/D minor/192s (alternate 191.48s). Both covers from selected master with audio influence .98, style .75, weirdness .05, variety 0, actual 136 BPM in prompt. Peace candidates 191.96/192.32s, 68.3/68 BPM; Combat 191.96/191.96s, 137.8/137.3 BPM. All duration deviations <=0.32s; second Combat tagged vocals and excluded, second Peace selected on nominal half-time and synth tags but energetic/epic warrants listening. Suno analysis exposes beats and section metadata without downloads; downbeat counts inconsistent, not adequate for affine acceptance. Review playlist created with one per tier, no download credits consumed. Master/selected IDs and playlist in TODO; full waveform validation remains pending.
- v0.250.1: Successful affine analysis run 48494442788: Black Sun Peace→Mobilization offset +0.087241s, rate 0.99999091, median/p95/max 2.9/20.2/167ms; The Sleeping Foundry +1.867057s, 0.99016801, 8.9/28.7/50.7ms. All other pairs fail, including every Combat pair; zero complete families. Install only accepted pair corrections for horizontal seeks, retain assets as fallback, no invented full profiles or relaxed gates. Synthetic analyzer checks passed; audio audition and Godot validation pending. Prior main v0.250.0 ENet 2-player individual failed, cause unverified.
- v0.250.0: First analysis passed synthetic checks but no pair met 0.70 DTW confidence (18 pairs); user prioritizes consistent timing and approves three continuously playing full mixes only for compatible families, retiring bad covers. Added independent local-window affine fit and cycle gate; mixer is inactive until accepted measured profiles are installed. Common-clock offset/rate, equal-power gain transitions, silence envelope and runtime drift fallback; actual decoder timing, listening and browser cost unverified.
- v0.249.2: Alignment workflow failed before analysis because FFmpeg was absent (exit 127); Python dependencies installed successfully. Explicitly install FFmpeg and verify its version. Analysis results remain pending; no runtime changes.
- v0.249.1: Same-family intensity transitions now seek to corresponding proportional or measured positions instead of restarting. Alignment maps are optional and gated by confidence and duration; no measured offsets claimed until analyzer results are inspected. Offline chroma/novelty constrained alignment and synthetic tests added. Audible timing and map accuracy still need actual listening.
- v0.249.0: Implement client-local peaceful silence as a gain envelope over existing full-mix crossfades. Keep the timeline running, suppress rotation while silent, interrupt on nonzero raw/confirmed intensity, and preserve legacy/arena/result isolation. Provisional timings from approved AGENTS.md design; perceived silence frequency and audio transitions need listening validation.
- Adaptive music experiment: Related Suno covers retain musical identity by ear (user confirmed), but source and covers have differing durations. Do not treat them as synchronized layers. Test horizontal crossfades at musical phrase boundaries after measuring beat maps; only introduce independently rendered or verified synchronized vertical stems. All three approved MP3s are uploaded; v0.247.1 matches the actual em-dash filenames and adds import sidecars and real-resource switching assertions. Audible transitions remain unverified. v0.247.2 addresses the reported clipped music dialog, Escape failure and literal %g values; visual interaction still needs a playtest. v0.247.1 core/import tests passed but 3-player normal and 2-player individual ENet checks timed out; aggregate failed (run 48477006352), cause not established.

Observations and proposals are not approved work; agreed tasks belong in [TODO.md](TODO.md). [THOUGHTS_ARCHIVE.md](THOUGHTS_ARCHIVE.md) preserves resolved observations, superseded designs and consolidated version history. Older notes below can still contain useful open questions; their historical version and validation status do not describe current main.

- Nebula density: Some retains half of the clouds generated for its own layout. Small regional maps may still have clear regions; watch whether the preset provides enough terrain for flanking in play.

- Solo teardown: isolated Linux solo smoke still logs Godot resource leaks on exit despite passing its gameplay assertions. Investigate separately from the resolved CI failures.

- Commanded trade playtest: compare net GC over travel time against Freighter upkeep, check whether several empires favor the same safe partner, and tune Imperial favor independently. See [trade balance](TODO.md#commanded-trade-routes-agreed-2026-12-09).

- Fog fixture diagnostics: unchanged v0.244.2 also fails the wall relocation assertion in `tests/fog_coverage_cache_test.gd`. The opening-terrain case passes; investigate the wall fixture separately from setup preview fog.

- Found Station playtest: check whether the single home star and unchanged belts make deep-space Agriculture and logistics good opening tradeoffs. Watch AI site choices near gates and nebulae, and whether the existing station threat radius gives enough warning around isolated sites. Terrain changes are deferred.

- Terrain proposals (not approved): Solar trade winds could create one-way shortcuts without blocking movement. Consider exposed stellar coronae (shield recovery), ionized shelves (shield cover), or gravity shallows (slower heavy hulls) as distinct alternatives to nebula concealment. Prototype only one rule at a time and compare large-fleet costs against clear space.

- Agriculture balance: playtest how quickly shipyards replace lost crew at one and two Agriculture levels. Raising growth changes recovery without raising mature tax income; tune it separately from habitation capacity.

- Skirmish diagnostics: Godot's local debugger reproduced 110 warnings in the regional fixture, dropping to 97 after the screenshot fixes. Remaining diagnostics include name shadowing and incompatible ternary branches; review those in focused batches rather than disabling warnings globally.
- Overview fleet icons: Small groups keep the tighter radius; larger groups widen it progressively. Counts stay legible over station markers in the native overlap check. In live battles, watch for count labels jumping as moving groups cross the merge boundary or the camera zooms.

- Save timestamps use the viewing client's current offset. Historical daylight-saving offsets can differ; keep UTC on disk so a future date-aware formatter can correct that without migrating saves.
- Audio mix: reserve `queueAdd` for confirmed changes, not pointer activity. Evaluate other uses case by case. Compare title flyby engines and rare skirmish cues against the menu score and listen for launch chatter during dense battles before changing levels or cadence.
- Star-centered station trial: compare the station silhouette and port markers against the sun at different zoom levels. Mining and docking distances changed; compare opening logistics in play before deciding whether to keep the trial.
- Asteroid overview: tiny rocks now use the lit atlas mesh instead of flat markers. The native lighting check covered one field; sample frame time in a dense multi-field view if overview performance regresses.
- Title splash: the native resize check showed the text flat despite its initial tilt setting. If restoring the tilt, keep the animated transform separate from the container layout and recheck subtitle clearance on long lines.
- Title dogfights sit behind the right-hand submenu. If encounters are hard to see while a mode menu is expanded, move the encounter lane rather than drawing ships over controls.
- Nebula routes: check whether charted clouds help players plan flanks and whether the 600-unit interior sight cap creates useful ambushes. The latest 400-hull edge vision p95 was 45 ms versus 4.4 ms for the matched clear-space control. New 3,000-unit exterior stamps dominate the remaining spikes; do not trade away complete stamp reuse to skip overlapping rows. Dense combat has a separate authority-side cloud witness scan. See [fleet profiles](PERFORMANCE.md).
- 2026-12-09 — Dense battles still exceed the 100 ms batch budget at 400 hulls after fine combat cells reduced stance and mount candidate visits by 88%. Profile the remaining work before changing authority cadence, including spread fleets and longer-range mixed fleets. See [fleet benchmarks](PERFORMANCE.md).
- Station portrait: leaner render preparation helped median frames, but the stopped 400-hull p95 barely moved. Investigate client fog spikes next rather than reducing portrait refresh or visual quality.
- Pause menu at 1024×680: the panel leaves a large gap between its action list and Resume Game. Consider sizing the panel to its contents in a separate layout pass.
- Menu glint: the sweep still uses the control rectangle rather than the artwork silhouette. Check for spill across the bevels if the sweep gets brighter or wider in a later pass.
- Imperial capital siege: Check whether the perimeter guns reward choosing an approach without subjecting ships to unavoidable fire as they exit the gateway. Placement and replication are verified; siege balance is not.
- Constrained command card: The text-only Confirm Disband face fits at 1024x680. The normal icon-and-caption face can still clip when assigned to the last row; check the deck's reserved height before changing slots.
- Chapter 1 first-play pacing: The gate evacuation through alternate-gate victory takes about 254 simulation seconds on the scripted route. In timed first plays, watch whether players assemble the escort before moving the transport, notice both Vesper escape routes, and follow the post-rescue bearing without a hint.
- Chapter 1 blockade pacing: The verified standoff route uses all three missiles before rearming at Meridian. In first-play testing, check whether mixing blasters and missiles feels more rewarding than waiting outside pirate range and whether the station run feels worthwhile.
- Chapter 2 first-play pacing: Start from Chapter 1 victory without outside hints. Check whether players use Nadi's briefing to preposition escorts, keep cover on the working freighter, and recognize the wide return. The prepositioned scripted breakthrough takes about 78 simulation seconds, not a human first-play measurement. Add distinct tactical work rather than lengthening existing flights.
- Campaign fleet balance (CAM-5e): Test the same fight with a depleted and a healthy chapter-end roster. Both carry forward without optional deployment or reserves. If a legal victory can make the next chapter unwinnable, change the scenario or write a specific story beat rather than silently filling losses.
- Nebula presentation (v0.232.2): Both Vesper escape paths remain legible without the border. At full overview Vesper is only a few pixels on the minimap, so keep its flat silhouette rather than carrying over the gas texture.
- Campaign checkpoint pacing: Retry starts at the last completed required objective, not where a ship was lost. In first-time playthroughs, measure how much travel players repeat after losing the rescue or blockade. Measure save size and write time on long skirmishes before setting Steam Cloud quotas.
- The [v0.231.0 core job](https://github.com/Allumnium/krangblade/actions/runs/47777782360/job/146489189753) failed the Shield Contest facility equipment fixture (`_test_facility_equipment`); the network job passed, but aggregate validation failed. Triage separately from campaign and RTS menu work.
- The [v0.232.2 core job](https://github.com/Allumnium/krangblade/actions/runs/47873040401/job/146817658842) still fails the peaceful-combat `guard_circle_contact` fixture, as did [v0.230.6](https://github.com/Allumnium/krangblade/actions/runs/47774858418/job/146479686608). Network passed. The [v0.230.4 core job](https://github.com/Allumnium/krangblade/actions/runs/47772120792/job/146470936899) logged separate failures in the destroyer railgun and reusable laser fixtures.
- The [v0.233.0 validation run](https://github.com/Allumnium/krangblade/actions/runs/47875164200) confirms `guard_circle_contact` still fails in core and the two-player individual client still times out. These predate Chapter 2.
- The [v0.234.1 validation run](https://github.com/Allumnium/krangblade/actions/runs/47971040779) still fails aggregate validation on the existing `guard_circle_contact` fixture; all ENet jobs passed.
- Solo smoke stance fixture: `_test_stance_acquisition` passes a state without `map` to the target selector, causing a script error on both v0.234.3 and the next-mission change despite the later PASS line. Repair the fixture separately.
- Two legacy station fixtures fail the same assertions on v0.230.6 and v0.230.7: the supposedly unfunded repeat queue is not empty, and the Reinforced Plating order is rejected. Keep these separate from module-port validation.

- Food-limited population: The header shows Food's effect on growth; exact reserve and capacity are in Trade. During long-match playtesting, watch crew supply and resident tax income at mature stations before changing any Food or Habitation values.

- Structure selection (v0.230.3): A direct request to select shipyard index zero can be rejected while that system's station is selected because both use the same selection key. Check whether the shipyard attack-notice shortcut exhibits this; normal map picking clears the previous selection first.

- Circle guards (v0.230.2): Small defended circles can compress large formations. Playtest mixed fleets guarding tight areas near regional edges before changing the circle size rules.

- Fighter spacing (v0.230.1): Shared move destinations no longer collapse into one point. Playtest large groups through gateway approaches and under fire; the move slots do not constrain tactical pursuit or gateway assembly.

- Crown pacing (v0.230.0): Research is now independent of favor. Compare favor victories and capital assaults across several Crown seeds before changing favor sources or thresholds.

- Validation baseline: The [v0.229.21 core job](https://github.com/Allumnium/krangblade/actions/runs/47764109768/job/146445289819) passed mining, pirate and wage checks. The construction and Galactic Credits failures now pass focused local checks in v0.229.22; favor, trade and other core failures remain. The repair and civilian activity cases immediately after the last logged marker passed in isolation; the cause of the 90-second timeout remains unverified. The [two-peer Individual job](https://github.com/Allumnium/krangblade/actions/runs/47764109768/job/146445289267) timed out after the host passed its Laboratory checks; the cause is not yet verified. Some Godot processes still report ObjectDB warnings at exit.

- Mining pacing (v0.229.5): Shallower deposits and barren rocks may increase how often Harvesters spend time traveling between deposits. Check time spent mining versus in transit and whether nearby belts still support the intended opening before adjusting logistics.

- Crystal supply follow-up: The Imperial capital now has a free fourth port at the start. If it stays free, the capital can add an Incubator after the relevant research. Playtest whether expansion costs and competing modules delay first research or affect late-game Crystal supply.

- Cleanup follow-up: Shield Contest is hidden from player setup but still has a real ENet fixture. Review standalone test coverage and the shelved RTS transition separately before considering any removal.

- Art reference (v0.229.7): The 512x512 station draws at double its former extent with unchanged ports; the former 256x256 station hull is the pirate Outpost. Keep cosmetic station scale separate from targeting geometry. See [authored sprite scale](README.md#authored-sprite-scale).

- Module art workflow: "Orthographic" alone also describes isometric art. Guide replacements with a 90-degree overhead roof plan or an existing overhead sprite, and reject results with visible exterior walls before generating lighting maps.

- Ring geometry (v0.229.13): Shipyards and vector modules keep the 256-world-unit visual port radius; the larger authored modules use 310. Rendering, picking and detail framing use the same center for each hull. The rim anchor for connectors and cargo samples an opaque annulus across 720 bearings of the station diffuse; recheck the annulus and module clearance if the station art changes.

- Colony pacing (v0.229.12): Newly founded stations now need paid local shipyards. AI already has a no-shipyard build path; check how the extra build affects expansion tempo before changing prices or priorities.

- Overview ports (v0.229.11): The station row uses observed attachments and command glyphs, distinguishing Crystal Incubation from Metals production. Keep remembered rows read-only, and keep build button centers shared with exact-port picking.

- Module lighting (v0.229.8–v0.229.10): Keep furnace and dome pools in sprite UV space. They stay aligned at all port rotations and do not compete with nearby stars for world-light slots. The furnace follows the same fog-observed station stock as its hull; it does not read live stock through fog. Warehouse has an authored normal map and stellar lighting, but no local emitter.

- Rendered lighting validation: On Windows/NVIDIA, the small Probe has too few sampled pixels in some directions on both v0.229.6 and v0.229.7. Station and Outpost passed all 64 cases each. Diagnose Probe coverage separately without weakening the directional criterion.

CAM-5b (superseded in v0.211.0; retained for future cinematic work): illustration-first was the production decision, not a fallback. Prior full-motion shot budgets and reunion-video vertical slice are optional exploratory ideas, not campaign prerequisites. First test the same emotional reunion using still artwork, written text and voiced dialogue; defer animation selection until later.

CAM-5/CAM-6: Act I rescue and EVA origin treatment now approved; earlier gateway-hegemony-only arc and EVA-as-preexisting-companion proposal are superseded. Preserve the twenty-year scene as a proposed flash-forward while deciding Act II chronology. The next act tests Elias's peace-through-violence contradiction and EVA's independent identity against direct Imperial and machine faction pressure. No further-act plot or implementation authorized.

CAM-4 follow-up: use scarcity-driven institutional adaptation and EVA's ordinary autonomy to make coexistence personal. Potential gateway hegemony/coalition conflict, recurring cast and home-system finale remain exploratory; revisit mission objectives and exact character arcs separately.

Campaign/gateway follow-up: REG-1P and CAM-1/2 in TODO.md capture the agreed direction. Keep unknown lore unknown; playtest group-power incentives and isolation without turning power into an unrelated economy system. Campaign implementation remains deferred.

- v0.202.0: REG-1 foundation adds deterministic opt-in Hub/Ring geography, four systems per region, paired neutral gate metadata, region lookup and shortest-hop gate routing. Normal matches remain unchanged until authoritative navigation and visibility are ready. Local Godot import and regional topology/map-pipeline tests passed. Solo smoke fails at line 225 on both original and changed source (shipyard recipe assertion); gate transit, UI and ENet pending. Hub and Ring are provisional topology choices; the initial four-system region size and gate placement require playtesting.

- v0.201.18: All 20 follow-up high-level design defaults approved (in addition to prior 15), with one override: NPC Empire always Commercial, not a separate faction archetype. REG-1–7 updated in place: home/neutral regions, permanent generated gates, no inter-region free flight or arrival protection; seven attachment types, station-owned population and planetless stations, III/V caps, Disruptor retains Hack; Random faction, current reduced individual RP baseline and no research favor; flagship combat/economic XP and upgrade points; auto-pack siege, basic siege for all and superior Militaristic variant; replace old layouts, defer new modes and full tutorial redesign. Numerical balance and concrete faction designs remain open. Documentation only; implementation not yet performed.

- v0.201.17: All 15 roadmap questions resolved; exceptions to suggested defaults: planets supply sector modifiers only, station base food, research exclusively at Lab attachments rather than science vessels, no siege friendly fire, discovered faction identity shown in diplomacy UI, remove Shared research from all modes including Crown, defer Nomadic faction. Remaining work: numeric station economy, gate placement/timing, faction definitions, flagship XP/abilities/rebuild, former Lab ship Hack role, siege timings/damage, UI visibility and implementation validation. REG-1–7 updated; no gameplay changes in this commit.

- v0.201.16: Strategic identity redesign discussed. Permanent secret factions, universal disconnected regions and 20-second staggered gate assembly, visible three-slot attachments, faction flagships, deployable ground-target siege and public identity/social signals are recorded in TODO REG-1–7. Gate traffic rules, shared-mode faction research, replacement of planetary upgrades, flagship progression/loss, Nomadic population and economy, siege friendly fire and exact balance remain open; this is a planning-only change, not implementation authorization.

- v0.201.15: Use existing planetary_engineering ID for Miniaturization; retain 500 RP (250 individual) and Planetary Enrichment exclusion, no extra research branch. Interpret all building types as repeatable station economy upgrades, not shipyard classes or one-off structures. Runtime/ENet pending.

- v0.201.14: Interpret 'an even 5' as a fivefold effect multiplier across the previous economy upgrade rebalance, not a new cost or tier cap. Fix unequal housing capacity weighting on yard loss; preserve automatic yard capacity. Validation pending.

- v0.201.13: Interpret half levels as rounding odd finite caps up (3→2), research Housing 8→4 and reducing AI/Imperial tier targets, not imposing new limits on previously uncapped upgrades. Shipyard progression and one-off specialized upgrades remain separate. Preserve automatic yard Eco-Housing and base growth/capacity; paid orbital modules receive 4x capacity and food. Balance/runtime/ENet unverified.

- v0.201.12: Objective HUD text only; retain heading and existing layout/visibility. User reaffirmed immediate commits for approved changes. No gameplay or Codex changes.

- v0.201.11: User requested a future localization plan. Proposed Godot gettext, client-local locale, semantic system events, pseudo-expansion and font QA; text-first, pilot language and optional localized EVA/unit audio later. Candidate languages and budgets remain discussion-only. Roadmap L10N-1–7 in TODO; no runtime changes or implementation approval inferred.

- v0.201.10: Interpret half Destroyer cost as half of all three base recipe components. Results use historical Empire presence/collapse rather than nonzero favor or current owner alone; Conquest has no Favor tab. Other summary categories unchanged. Runtime and visual validation pending.

- v0.201.9: Destroyer price reduced to 2,500 GC and 300 Crystals, retaining Metals. Railgun Ship remains expensive pending user direction. Shared inspector color helper previously applied red/orange thresholds to shield labels before returning blue; fixed. Portraits already use only actual hull HP, not shield HP. Runtime and visual verification pending.

- v0.201.8: User confirmed removal of cannon station command means neither AI nor human may construct cannons. Actual station card had reserved slots, while AI and legacy authority still accepted cannon construction. Retire placement/upgrade paths; keep existing Imperial defenses and other spatial structures unchanged. Runtime and ENet pending.

- v0.201.7: Cruiser GC rose from 900 to 3,600 when v0.196.1 multiplied crystal recipes tenfold; fixed base GC now 1,000 and crystals 100, retaining 200 Metals. Destroyer 13,200 GC remains unchanged pending user direction. Verify balance and queue behavior.

- v0.201.6: User requested genuine quiet gameplay. Raw peaceful baseline and initial intensity become zero; declared war alone now raises the level to one (all opponents at war: two), while existing threat/combat/crisis tiers and timing remain. Silence is a client-only playback state, not an asset. Check balance and audible transition in playtest.

- v0.201.5: User requests combat pressure to interrupt territory repair; damage resolution now owns a per-entity timestamp, erases displayed regeneration immediately, and gates territorial regeneration and withdrawal fallback. Blasters buffed fivefold per shot; monitor tutorial and early fighter combat balance. Existing passive non-territorial regeneration and active repair ships retained. Runtime/ENet pending.

- v0.201.4: Reported Lab group hack wasting cooldowns confirmed in authority loop. Nearest eligible Lab now casts, target reserved across manual and opt-in auto casts. Removed obsolete collection card/hotkey, not underlying legacy collection. Truce notification adds match-long directional Always Decline; manual outgoing peace remains possible. Replaced obsolete probe test with hack behavior and extended peer diplomacy fixture; validation pending.

- v0.201.3: Conquest playtest reports passive AI. Verified Crown-only scout activation, highly restrictive generic war decision (visible station within 8,000 world units and fleet advantage >1.35), and potential crystal-dependent capital production stall. Conquest now has distinct scouting, fleet and diplomatic priorities with neutral starts and no new resource bonuses. No actual match pacing evidence yet; balance after playtesting.

- v0.201.2: Conquest playtest found maps without crystal deposits and grouped station cards using the primary station instead of the cheapest tier. Verified generator suppresses all orbital crystal and only guaranteed a patch when one existed; neutral belt fallback preserves progression without adding ore or changing geometry. Frontier-only rule is relaxed only if no standalone ordinary patches fit. Group cards now derive previews from an applicable low-tier selected station; commands still apply individually to selected stations. Runtime and visual acceptance pending.

- v0.201.1: Conquest playtest reported a duplicate Housing queue blocker, verified in authoritative habitation availability. Queue counts now include paid and delivering tiers; existing faction cap and cancellation pricing apply. Scramble selected by default when entering Conquest. Manual playtest and real ENet pending.

- Conquest playtest: with station elimination replacing the territory timer in v0.244.8, watch whether remote deep-space stations prolong an already decided match. Fog behavior is unchanged; no opponent station counts are exposed in the HUD.
- Solo smoke observation (v0.244.8): the stance acquisition fixture omits the map now read by nebula detection; the broader smoke also hit its Imperial patrol-start distance assertion. Focused solo Conquest startup, headless EVA playback, and two-peer Conquest founding passed separately.
- v0.201.0: Conquest research uses equal voting weight without Imperial favor. Ribbon splits the four-way junction to preserve the three-port cap. Rectangular bounds still encompass the T/plus topology; nonrectangular playable clipping and AI balance remain open.

- v0.200.1: Individual research network smoke checks run as separate CI scenarios for two and three peers; existing Shared checks are not weakened. Local completion audio reads the local faction's research record. CI and visual verification pending.

- v0.200.0: Individual research uses `individual_research[owner]` in EconomyRules, initialized from the map preset and extended to the Imperial faction at bootstrap; shared state remains unchanged. Existing vote RPC selects a project directly in Individual. Faction-specific escort unlock provisionally reuses the bounded escort mechanic for owned Freighters. Test semantic fixture added; Godot/ENet and visual validation pending. Shared-without-Empire support remains part of the future game-mode bootstrap.

- v0.199.5: All 14 roadmap questions answered. Individual research needs per-faction exclusion enforcement and saved progress for inactive projects; apply half base RP only in Individual. Keep Shared global even in hostile matches and decouple it from Empire presence. Conquest and King of the Star use individual standings despite alliances; Ribbon topology must support T/plus map silhouettes, fair starts and deterministic previews. Remaining implementation details: exact King of the Star control-zone geometry and simultaneous allied occupation scoring without pooling. No gameplay changes yet; see TODO.

- v0.199.4: Research currently uses global Council state and owner-independent unlock checks in economy_rules.gd; the lobby preset dictionary and existing authenticated research command provide integration points. Individual research must isolate progress, completed technologies, effects and AI decisions, including worker/snapshot paths; no implementation yet. Conquest and King of the Star follow; Pirate Lords requires design discussion. See prioritized TODO.

- v0.199.3: User reports trade victories too easy; halve trade favor globally, without changing prices, trade income or other favor sources. Balance/playtest pending.

- v0.199.2: Discovery objectives shelved per user; no replacement implemented. Retain tutorial-only milestone credits to avoid changing guided scenario economy. Normal match opening loses 1500 GC in former one-time rewards; watch pacing.

- v0.199.1: Discovery currently displays three introductory objectives for 250/500/750 GC; retain existing objectives pending discussion. Yard upgrades use existing explicit GC recipe, reservation and refund path; no change to new yard construction, timing or staffing. Codex remains accurate without adding incidental costs.

- v0.199.0: Guard circle reuses existing guard order with optional radius and per-hull phase; center-to-edge drag, minimum radius 40, 600 world-unit near margin, clockwise polygonal approximation, no shift queue for circle itself. Keep Codex overview minimal; favor spending remains in contextual UI. Runtime and balance unverified.

- v0.198.1: Remove transition countdown panel entirely rather than leaving blank UI; restore panel when presenting next lesson. Three seconds per user request. Contextual construction and repair instructions retained.

- v0.198.0: Hack uses existing Scan command key/transport for compatibility; target remains mobile, cooldown starts on activation, cancellation on range/hostility loss. Voice recording not generated; suggested line Initiating hostile takeover. Collect Antimatter unchanged in this slice. Runtime and balance pending.

- v0.197.7: Static inspection found release-to-authority snapshot gap overwriting local trade handles. Optimistic per-resource policy overlay avoids rollback until ack, five-second rejection fallback; no RPC change. Green buy/orange sell chosen for distinction. Funding uses same simulation clock as favor purchases. Reported flicker not reproduced in actual multiplayer. Lab Hack/Antimatter work remains outstanding.

- v0.197.6: Static inspection found Imperial local trade checkbox false, OR-based permissions inconsistent with tutorial, normal Imperial imports disabled and tutorial metal capacity can fill during research. Provisional administrative consumption above 50% storage at production plus capacity/60 per simulation unit; preserve physical docking, stock and credit settlement. Reported stall not reproduced. Pending user-approved Lab Hack and removal of Collect Antimatter remain separate implementation work.

- v0.197.5: Presentation-only real-time delay; no authority gating or simulation pause. Current lesson changes during delay do not restart the clock; latest applicable lesson is shown after expiry. Contextual wait/repair/yard-preparation prompts share lesson keys. EVA asset publication confirmed v0.197.4.

- v0.197.3: Western strip is at least one sector width or 10000 units to leave room beyond initial Scout vision. Existing tutorial indices and eastward activation preserved. Harvester introduction shares Industry lesson and Fighter introduction shares construction lesson; no extra gates. Bounded nine-recording workflow uses exact saved Eva voice and existing secret.

- v0.197.2: User-reported match.gd:3364 parse error was a sibling-branch local variable reference; use state["planets"] directly, no gameplay change.

- v0.197.1: Pickup placeholder uses existing SFX synthesizer and replaceable resource_pickup.wav/mp3 cue; only local owner hears nearby pickups, 180ms batch gap. Counter is replicated with existing hull dictionaries; no new RPC. Audio audition pending.

- v0.197.0: Tutorial Scout uses starting fleet launch and existing authority autocast; lesson completes on accepted Explore activation rather than requiring a fog discovery in the compact opening map. Preserve probe and structure sight and military rank sensor modifiers. Audio generation and runtime pending.

- v0.196.1: Repeat waits for funds and cooldown; disables when ineligible, only non-hostile factions can buy Imperial favor. Existing production modifiers preserved; x10 crystal materials only, not research consumption. Static structure recipes included. Music mix gain 0.15→0.075 preserves user slider.

- v0.196.0: Interpret player inventory as shared warehouse ledger (allows zero-cargo combat hulls), 36 world-unit swept pickup radius provisional, ordinary resources only; preserve special Antimatter physical handling. Legacy salvage data keys and explicit cargo unloading retained. Generic military_attack catalog uses Roderich (pirate voice); same-role fallback avoids wrong speaker. Visual and audio unverified.

- v0.195.4: User observed repeated delivery/seeking transitions near station. Static inspection found positive-but-tiny storage sufficient to start trips, stale delivery destinations after storage fills, and salvage fallback to full warehouses. Provisional 3t threshold on new automatic mining/delivery searches only; retain ongoing extraction/transfer and manual commands. Actual root cause and pacing unverified.

- v0.195.3: Remove bell affordance rather than shared notification storage; existing latest-alert navigation and expiry depend on those records. Dormant contest remains reachable via Research if activated by a development fixture.

- v0.195.2: Static inspection identified pirate hunting bypassing local defense, defenders holding the star rather than pursuing raiders, and Harvester escape requiring precise docking after quiet expiry. Automatic repair chase could also starve mining. Prioritize visible local enemy military hulls and expire escape regardless of docking; preserve mining policy/storage limits. Exact user-reported idle case remains unverified.

- v0.195.1: Reuse replicated research proposal deadline rather than a client timer. Explicit normal match bootstrap opt-in preserves scripted tutorial and low-level fixtures; verify real match startup separately.

- v0.195.0: War remains subject to visible target, strength and opening gates; reduce Normal/Hard veto and prioritize leading rivals, preserve Imperial trade and near-win peace preference. Larger funded Lab/Freighter targets are provisional; measure actual favor throughput before further tuning. Compact setup dedicates a third column to the map; check narrow screens and full roster. No RPC changes.

- v0.192.0: Reserve gold for Empire; six player colors. Retain AI/static simulation construction and existing RPCs, remove only station card commands. Tutorial hides generic victory objectives; favor trade column is highlighted in final lesson.

- v0.191.2: Preserve 21 EVA notification/welcome recordings; generate descriptive tutorial clips only, share construction-wait clip. Player import defaults off; explicit AI policy calls retained. Locate glow acknowledgment is client-only. No new RPC.

- v0.191.0: EVA clean unfiltered recordings, 85% default, tutorial priority above tactical notices above crew. Lower-priority simultaneous alerts may be dropped. Generation uses exact saved Eva name; no runtime API.

- v0.190.3: Reuse artifact 46986867619 to preserve exact A/B/C choices. Standalone imageio-ffmpeg 0.6.0 wheel cached via pip; validate restored MP3s before paid requests. Prior 403 cause not established.

- v0.190.2: Cast from available default/professional voices and saved Roderich, not new voice designs; metadata-ranked candidates may recur between roles, but selections should be unique. Identical script and filter within each role. No game changes or automatic voice saves.

- v0.190.0: Voice confirmations use existing read-only order validator prior to dispatch, not server acknowledgment; a race may reject a locally valid order. No simulation change. Radio filter baked into pilot clips for consistent offline audition. Default Voices 70%, player gain -8 dB provisional.

- v0.189.3: Install FFmpeg explicitly before generating and preserve original as separate artifact before radio conversion. No runtime changes. Prior generated audio was lost when post-processing failed; avoid repeated retries without diagnosing failures.

- v0.189.2: Voice preview is intentionally development-only; model v4 and 0.50/0.75 settings provisional based on sample filenames. Exact saved voice names must resolve or fail closed. Radio preview is an audition only; runtime filter and voice playback follow after approval/validation.

- v0.189.1: Tutorial visibility was toggled every frame, interrupting button release. Derive target/exit state then apply once. Frontier goal above fog and camera bounds uses reusable point/radius/label markers; chosen pulsing gold ring and diamond, zone radius 22% of tutorial sector width. Ship focus increases zoom to at least tactical framing. Visual validation pending.

- v0.189.0: Player wants map declutter without persistent Armadas. Screen-proximity clusters are same-faction, anchored to a bounded pixel radius and do not alter orders; clicking selects current members only. AI internal formations remain deliberately separate. Test jitter at merge boundary, selection/zoom, same-owner mixed types and fog. Tutorial target is a stationary weak real pirate, no new combat engine. Check combat pacing, camera cue and station range avoidance. Imperial static cannon replacement may change defense balance. AI cannon rule requires established economy and fleet plus three times the recipe in stock (provisional reserve); no automatic human rebuilding. Queue displays only next eight spatial tiles to bound UI. CI baseline roster mismatches corrected but full validation pending.

- v0.188.0: Station-placed static sites can queue unfunded. The station shares a FIFO with ordinary infrastructure; the fixed Imperial-style perimeter may queue up to 192 parts, so initial cost/duration may be high. Test pacing, visibility of pending work, cancellation dependencies, territory overlap, existing Imperial PDS and legacy constructor fixtures. Provisional 10 t/s; no new transport schema or art. Runtime and ENet unverified. Previous v0.187.0 main CI failed explicit_production_test.gd:7 (opening roster) and normal ENet Imperial military patrol roster assertion; do not interpret new changes as resolving these baseline issues.

- Tutorial completion policy: teach the normal victory threshold without making a first-time player grind an entire match. Completion requires actual settlement with Neighbor and Empire, a fighter order, vote and local research contribution; normal match may continue afterward. Neighbor remains a non-expanding peaceful trading partner until completion and follows the player's Council ballot. No scripted combat/loss exercise yet; patrol and alert explanation only. Check trade thresholds/travel duration, science supply, action cues across modal windows and player ability to recover from early resource shortages in full playtest.

- Tutorial playtest feedback: move instructions below top bar in center; opening world too large; all actionable targets should pulse/glow, including physical units and station shortcut to yard. Implemented a presentation-only layered glow rather than tinting permanent entity art. Sector dimensions are derived from orbital field extent plus margin (minimum half-width 3500); reserved future positions lie outside the current map. Check glow visibility at extreme zoom, panel collisions at narrow resolutions, pacing and frontier camera framing in visual validation.

- Tutorial topology uses stable reserved star slots because structure target IDs and field graph nodes depend on total system count. Inactive slots have neutral stationless placeholders and no connecting edges/fields; discovery gates hide them even under debug reveal. The actual rectangular map bounds remain fixed; camera/free-coordinate movement limits, colony affordability/pacing, and later AI/Empire activation require playtest/review. Previous v0.186.0 Godot validation workflow was cancelled, not a successful validation.

- User approved manual construction only and removal of Fleet Targets; retain ship work automation (mining, logistics, trade, research, repair, salvage) and AI economy. Tutorial first slice uses existing map generation restricted to the home and one orbital field; seed 827 provisional. The neutral sector, AI and Empire must be activated later using stable identities and a scenario lifecycle, not hidden running factions or a fresh match. Current home guidance is completion-driven, not yet control-highlighted or a full tutorial.

- Friend feedback (2026-12-02): unclear trade and Fleet Targets, ignored research, missed opponent's impending favor victory and loss of a cargo ship. Verified favor default collapsed and destruction routed through off-camera attack cooldown; addressed in first pass. User wants a Tutorial main-menu entry and fully guided solo scene with initially local home system, then activated neutral sector, AI and Empire as topics advance. Avoid a normal skirmish masquerading as training. Remove recurring construction UI; decide whether bounded Fleet Targets should be removed entirely or retained as explicit advanced replacement policy; preserve autonomous mining/trade/research and AI production. Tutorial gameplay and broader UI simplification still pending.

- First-time-player report (2026-12-02): friend found how to play unintuitive. Verified current Codex has a concise overview, first-step priorities and topic links, and Getting Started is a replicated objective/reward tracker; the review did not identify an interactive tutorial. Actual points of confusion have not been observed. Hypotheses: autonomous ship roles vs manual RTS expectations, unclear next actions, command discovery, stock/cargo/upkeep, favor vs conquest, and colonization prerequisites. Prefer affordance fixes before explanatory text, contextual action-based guidance, and short solo lessons shared with a possible campaign. Treat this as a release gate; confirm detailed design before broad UI changes. See TODO first-time player comprehension milestone.

- Multiplayer field report (2026-12-02): a completed friend match was functional but the friend's ships moved erratically. Suspected arrival-gap-driven interpolation, stale corrections, bandwidth pressure or worker/main-thread backlog; root cause unconfirmed. Current protocol already carries motion revisions and compact 32-byte records; retain buffered samples locally before expanding the wire format. Dedicated hosting can remove host rendering contention and residential uplink constraints but cannot repair jitter/replication defects alone. See agreed release sequence in TODO.md. A small campaign may serve as an onboarding/narrative finish using existing mechanics; scope is deliberately undecided.

- Future setup settings for discussion only: galaxy density, resource abundance, habitable-world frequency, Empire strength, and starting economy. Avoid extra presets without a clear match-loop purpose.

- v0.174.2: Five deterministic cosmetic HP damage regions, cached per art variant and ten-percent damage step; green/orange/red detail portraits and grouped tiles, severity-colored numeric HP/shield readouts, shield first. No part damage mechanics. RTS hull/station shield alpha and width reduced, brief authority shield-hit flash through existing instancing channel; arena unchanged. Restore independent +/- favor sidebar toggle and rank by favor, retain top-bar Favor modal. Missile damage 12→8, railgun stays 48. Fix stale duplicate seed and obsolete cruise-reset test parser blockers; normal ENet smoke still has pre-existing progression timeouts to investigate. Segment order and thresholds are cosmetic tuning; use fixed region order rather than inventing localized damage. Visual inspection pending.

- v0.174.1: Automatic PR validation is working. Missing four pre-existing resource UID sidecars stopped the metadata gate after import; add unique UIDs, preserve all checks. Additional three-player support/withdrawal fixture; no balance or presentation changes.

- v0.174.0: Discovery objectives in fixed display order (250/500/750 GC), paid once at actual completion; no filler in empty categories; Empire victory objectives. Per-project research costs, half of living competitors must support the same proposal; no Imperial ballot, no automatic start, losing quorum pauses without losing work; retain favor weights among qualifying projects. AI votes before activation, Imperial science still contributes. Research bell opens ballot, remains visible with one pending badge until a local vote; compact research UI. Godot/visual/ENet pending. Rewards and costs provisional; discovery completions are independent, ordered on the HUD. AI chooses the first proposal when there is no active project or prior eligible ballot; ties prefer the current qualifying project, then stable ID. Retain a scroll fallback for unusually short windows.

- v0.173.2: User simplifies Imperial collapse: the faction that destroys the capital wins, not a subsequent conquest race. Reuse lethal-damage attribution; individual winner even when allies assist. Capital loss wins over simultaneous favor threshold; a noncompeting/uncredited killer produces a draw rather than an arbitrary player victory. These edge-case policies are implementation conventions; validate the authority result, paused speed and actual guest replicas.

- v0.173.1: Last accessible manual validation run #46313223707 failed core and all ENet cases at the import-sidecar gate, not a proven gameplay failure. Missing paths confirmed on v0.173.0; renamed music metadata reconstructed from existing options and source-path hashes, new tracks/script assigned fresh UIDs. Clean Godot import still needed. Existing deterministic AI probe lacked Imperial/pirate bootstrap; opt-in pacing scenario now follows live setup and terminal outcome, reports actual favor deltas without changing default replay cases. A 45-minute diagnostic horizon is a sampling choice, not a balance decision.

- v0.173.0: User wants to finish existing game, not prohibit all new mechanics. Core identity is competing factions within a shared Empire. Shelve Shield Contest without deleting its code; no new arena work. Favor victory reuses the existing +100 cap and rates; no arbitrary match-length or balance changes before playtest. Individual first crossing wins, with deterministic authority event order for same-substep crossings; ordinary conquest remains fallback; v0.173.2 supersedes the post-collapse fallback. Public breakdown totals reflect actual clamped gains/losses, not hypothetical awards. Validate pace and identify only necessary changes from complete matches.

- v0.172.1: Provisional 120-second aggression ramp after 120-second grace. Fixed faction ID threshold prevents flickering and preserves group commitment; players may attack all pirates once grace ends. Existing pirate movement/recruitment/territory mechanics retained. Measure actual raid timing and faction spread in playtest.

- v0.172.0: Use bell as reusable player-initiated Imperial event entry point; pending rather than unread count keeps invitation visible until response. Preserve existing tournament timing and approval threshold rather than changing vote policy in presentation-only patch. No automatic announcer or modal; verify responsive header and actual ENet launch.

- v0.171.2: Doubling mobile sight increases isolated disk area approximately fourfold; benchmark actual fog span union/cache and broad acquisition with dense fleets. Probe and structure ranges unchanged; science cloak detection inherits new sight as before. Research-locked Empire target rows hidden, ordinary unlocked existing targets retained when a yard is lost so users can clear them. Existing target refill skips locked technologies.

- v0.171.1: Preserve existing size-class rows and left-pack researched hulls within each. Unavailable technologies must not appear as disabled build choices; temporary resource/crew/queue blockers still show. Existing authority construction gate is also used for autobuild enablement. Visual confirmation pending.

- v0.171.0: Provisional Council slate follows catalog order, exclusive pairs first, stable until completion; clear votes after completion. Evaluate AI support of current research and possible future randomized order. Actual HUD layout and network validation pending.

- v0.170.0: Fixed facility provisional 800 apothem, 16 automatic offset doors, 64-unit protected own-station radius, 38-unit recharge pad. Active marines only recharge at own station after existing delay, defeated recover on arrival. Killed evacuees enter recovery at spawn to preserve unlimited respawns. Basic facility AI uses visible enemies, waypoint patrol/retreat/capture and existing lapse rate; tune combat behavior and path cache. Client visibility still full snapshot, not approved final fog. Independent numeric graph check found 57/57 nodes connected and 8/8 spawn routes; actual GDScript execution not run. Need playtest door proximity, nav overlap escapes and spawn camping outside safe radius; equipment and full multiplayer filtering next.

- v0.169.2: RTS shield mask uses bounded 96px source plus 12px padding, two chamfer distance passes cached per hull variant, one strength-aware MultiMesh shader. Alpha threshold and thickness are provisional; verify pixel-art gaps, station ordering and actual GL orientation. User also proposes recharge stations only at arena spawn locations; replace scattered pads during facility overhaul.

- v0.169.1: 5% chance per staggered 0.75s AI decision interval is a provisional interpretation of occasional mistakes; avoids frame-rate dependence and deliberate foul shots. Hesitation is a missed action rather than aim spread; tune interval or add distinct error types only if needed after playtest. Reprimands are offender-local; public foul status and sanctions remain unchanged.

- v0.169.0: Shield shell samples actual sprite alpha with padded quad to avoid clipped contours; emissive overlay independent of stadium shadows. Provisional 1.35–5.4 source-pixel thickness, soft outer halo and 320ms break expansion/fade. Twelve-spoke dilation can reveal pixel-art discontinuities; evaluate GL shader compatibility, overlapping marines and frame cost. Exact hit direction comes from projectile contact; fallback damage uses whole-shell flash. No new art required.

- v0.168.4: Escalating respawn delay should make late objective fights more decisive without a shrinking map. Provisional timing convention locks delay at bay arrival using completed active-play minutes (not defeat count or wall-clock time); evaluate total walk-back plus recovery downtime in the larger facility. No live rule changes.

- v0.168.3: Approved unlimited stacking and one random upgrade dropped per ordinary defeat. Test snowballing, repeated stacks (especially cooldown and charge modifiers), pickup stock/respawn cadence and camping; use mathematically valid stat formulas and finite map pickup supply rather than an unapproved upgrade cap. Provisional implementation choices: deterministic authority RNG, drop physical pickup at defeat location, choose uniformly across equipped instances, recover in protected faction bay. Exact pickup values/cadence, bay protection and death during evacuation remain to resolve. Design-only.

- v0.168.0: World-only CanvasModulate and pooled 2D lights/occluders keep HUD and capture logic independent. Four shadowed floodlights and eight transient non-shadowing combat lights cap cost; contact shadows are stylized, marine blocker uses a simple circular footprint rather than alpha silhouette. Check self-shadowing, dark armor, Compatibility renderer limits and maximum-player performance; lighting is cosmetic and must not obscure targets.

- v0.167.0: Bounded AI time-of-flight lead (80 units/0.5s) uses actual authority displacement; no aim assist or hitscan. Evacuees pass through active contestants to prevent griefing, cover remains physical; alternate door after 1.2s stalled. Empty arena ends in draw instead of waiting 90s. Solo-only quick rematch; multiplayer still asks ready-up in lobby. Design choices resolved in v0.167.1; provisional weapon tuning remains subject to playtest. Asset requests in v0.166.0 notes.

- v0.166.0: New SFX use synthesized placeholders unless named WAV assets supplied (arena_charge, arena_charge_ready, arena_charged_shot, arena_overheat, arena_weapon_ready, arena_door, arena_near_miss). Crowd reuses gentle/loud cheers; request distinct boos, rising anticipation, crowd gasp, final ring and capture interruption announcer lines. Rules card and ceremonial lights are cosmetic; evaluate readability and cue density. No additional hazards/loadouts or RTS award changes.

- v0.165.0: AI has no omniscient damage bonuses, uses stable cover preference and staggered peek timing, seeks 175 distance and avoids center until an opportunity. Retreat hysteresis and heat pause reduce reckless exchanges. Provisional heuristics; no global pathfinder, no velocity lead yet, risk of camping or cover-goal oscillation to evaluate with actual matches.

- v0.164.0: Face-centered fixed doors replace moving gaps. Evacuation starts on shield break or disqualification, follows current wall position and existing obstacle steering, remains vulnerable until exit. Camera follows evacuation then surviving player automatically; Tab only after exit/death. Evaluate congestion and path stalls.

- v0.163.0: Identical unlimited-ammo plasma rifle, release-to-fire, tap 20 / full 50, heat 22–52 and 3s forced cooldown, no auto-fire at full charge. Reliable trigger edge queue bounded to eight per peer; movement remains unreliable ordered. Audio uses louder existing blaster for charged shots; bespoke charge/overheat cues requested. Evaluate network timing and whether charge vs taps feels balanced.

- v0.162.0: Provisional roster at upper left, cyan shield and green/amber/red HP, local row first; compact rows shrink at small windows (result details may be omitted when space is limited). Existing authority state drives all meters. AI ranks visible targets by distance, capture and vulnerability; imminent capture overrides low-shield retreat at half progress. No velocity prediction, new damage mechanics or soundtrack changes; evaluate target switching and readability in actual play.

- v0.161.0: Provisional inner rotation 0.10 rad/s starts after 8s; entire surviving ring pauses if a post would contact a marine, avoiding crush hazards. Outer cover remains fixed. Eight radius-24 pads at distance 275 provide 30 shield/sec instead of 12 after 4s damage delay, shut down at half-width 320. No pickups, health restoration or extra loadout. AI considers pads only in existing low-shield retreat. Check whether stalling cover is exploitable or pads encourage excessive retreat.

- v0.160.0: Cover destructibility adds player-driven battlefield change; weaker outer ring (60 HP), stronger inner ring (120 HP). Same plasma damage, no splash damage or equipment advantage. Broken posts become nonblocking debris; existing wall retraction still removes intact cover. Client synth SFX placeholder, step cadence 48 world units, recharge cue once per uninterrupted increase. Preserve fixed level-5 soundtrack. AI sees destroyed cover through shared collision; no dedicated cover destruction strategy yet.

- v0.159.0: Provisional smaller outer posts (radius 19 at radial distance ~310) create additional protected approaches without altering identical rifles or capture victory. Outer ring retracts at 330, inner at 245. Results show legitimate shield damage, downs, hit ratio, rolls and best uninterrupted capture; foul damage not counted as shield damage. Spectate only after elimination, still uses the single follow camera. No new hazards, pickups or unequal abilities.

- v0.158.2: User explicitly rejected adaptive arena soundtrack: choose one intensity-5 song locally per scene entry and loop it throughout the round. No non-5 fallback, no dynamic updates; RTS retains adaptive playback. Existing global music gain unchanged.

- v0.158.1: Music silence report after merged v0.158.0. No confirmed root cause without runtime logs. Harden directory discovery with shipped filenames, immediate load retry and arena-only menu music fallback; begin before arena snapshot and log selection/bus state. Preserve user volume and 30% global mix.

- v0.158.0: Octagon retains 480 initial and 100 final center-to-face dimensions (not circumradius); eight cover posts between spawn lanes, 245 retraction threshold. Existing soundtrack uses intensity 3 prepare/countdown, 4 combat, 5 late/last two/near capture and 2 results; normal shared crossfades. Reuse existing blaster MP3, sequence counts avoid cooldown-edge misses. No new music files or reload mechanics. Spectating and richer SFX work interrupted before commit and remain pending.

- v0.157.0: Arena input acknowledgements and 100 ms arrival-clock pose buffer improve client correction. Held-input protocol intentionally remains latest-state, so replay is a bounded approximation (140 ms / 32 world units), not exact deterministic input-tick replay; measure responsiveness before redesigning transport. All pending samples and sequence counters are round-local.

- v0.156.0: Provisional four diagonal round cover pillars at (+/-145,+/-145), all retract at wall half-width 205. Symmetric and outside center capture; physical posts stop movement and plasma, no cover during final arena contraction. AI retreat threshold 40% shield and opportunistic projectile dodge; test whether this becomes too defensive. Collision uses ordered substeps/axis slide, allows separating initial overlaps and leaves scripted evacuation unobstructed; no full rigid body solver. Impact history is authoritative and bounded, client particles cosmetic.

- v0.155.0: User confirmed only marine-follow camera (no full-arena option), approved core Alien Swarm-inspired direction and deferred reload entirely for now. Placeholder stands/floor/walls/module rendered procedurally, no copied assets. Provisional camera height 560 world units, width 850 max-fit basis and look-ahead 65 units; local remote-client visual lead limited to 32 units. This is presentation smoothing, not full input replay or server lag compensation. Unlimited ammunition keeps identical rifles and existing fire cadence. Continue core passes before new missions; timed reload later optional.

- v0.154.3: Alien Swarm (Valve, 2010) reference review, proposals only. Sources: https://store.steampowered.com/app/630/Alien_Swarm/ ; https://strategywiki.org/wiki/Alien_Swarm/Controls ; https://www.gamespot.com/articles/spotlight-on-alien-swarm/1100-6270518/ ; https://strategywiki.org/wiki/Alien_Swarm/Weapon_one_and_Weapon_two ; https://store.steampowered.com/oldnews/5314 . Prioritize immediate local input, authoritative reconciliation and remote interpolation; keep movement and aim independent, use optional slow walk and aim-facing sprites, meaningful reticle and muzzle-origin obstruction-clipped laser. Consider camera follow and bounded aim look-ahead for missions; arena needs equitable full-map visibility or consistent view limits. Near-marine ammo/reload/dodge feedback, distinct shield and weapon sounds, symmetric cover and solid geometry, clear objective interaction state. Optional timed fast reload is a later experiment; avoid progression advantages, auto-aim and loadout asymmetry in competitive Shield Contest. Cooperative missions can use complementary roles, terminal defense, door interactions and objective-driven enemy pacing. User permits original placeholder art; no need to wait for final assets (floor, stands, barriers, doors, central module, effects). Do not copy Alien Swarm art/code; design references only. No new mechanics approved by this review.

- v0.154.2: Initial directional gait cadence uses actual travel, 26 world units per walk frame and 18 per run frame; shield flash 220 ms, break pulse 320 ms. Evaluate readability and cadence in solo and replicated play. Full sprite animation sets may eventually replace the reused static poses.
- Shield Contest wishlist (proposals, not approved work): better arena art and audience stands, telegraphed wall movement/doors, center module capture/contest progress, shield break/recharge and warning/foul feedback, spectator camera after defeat, results and quick rematch, crowd excitement/approval and more SFX, AI that uses cover/dodge/recharge intelligently; keep equal competitive loadouts and objective capture as win condition. Later integrate approved RTS research event after standalone playtest.
- Reusable top-down marine system wishlist (proposals): responsive client prediction/interpolation/reconciliation; collision and cover/line of sight; readable muzzle flash/projectile trails/impact and directional shield ripples; footstep and reload audio, aim/reticle and clear reload/dodge indicators; independent movement/aim and future full locomotion/aim animation sets; optional weapons, equipment, enemies, interaction and cooperative PvE missions only after core combat and multiplayer are solid. Avoid unnecessary RPG stats or scope growth in Shield Contest.

- v0.154.1: All uploaded marine art is directional static poses, no animation frames. 48-world-unit canvas and faction-colored ground rings preserve white armor; evaluate sprite scale, pose alignment, movement/aim divergence and readability in actual play. No new sprint mechanic or gameplay changes.

- v0.154.0: Standalone test mode implemented with square shrinking walls, vector marines, provisional combat constants and simple objective-seeking AI. No client prediction/interpolation yet; evaluate remote movement feel, wall/door readability, downed warning cadence, capture contention and announcer priority. No RTS event or favor consequences enabled.

- v0.153.0: Arena audio clips are present, but arena simulation and event publishing are not implemented yet. Keep countdown timing authoritative (measure the combined recording before setting phase duration); shield break and down are the same transition, so alternate the two announcements instead of speaking over one another. Initial voice/crowd gains are provisional; only cheer assets supplied in latest upload, no boo cue bound.

- v0.152.1: Shield Contest is objective capture, not deathmatch. Reuse marine simulation for future missions and standalone host-selected game mode. At 240 RP delay the shield award, freeze shield research during 30-second invitation, then pause RTS for all competitors if approved. No Emperor marine, AI research leaders decline; recorded tied research leaders are fallback. Warning for minor damage to kneeling/evacuating marine, foul below half HP, very foul on death. Favor amounts approved in v0.167.1; RTS integration remains pending.

- v0.152.0: Provisional conservative AI research target of one vessel after basic defense; no bonus research or free supplies. AI supports the current unfinished project because shield is the only approved catalog entry; revisit voting preferences when multiple technologies exist.

- v0.151.0: Existing colonization rejects owner-zero systems with a surviving station. Collapse therefore decommissions remaining orbital stations through the existing teardown, preserving planet-side upgrades; no new neutral station capture mechanic. Fixed installations are removed rather than creating neutral firing structures. Research history and player grants retained, favor frozen. Resolve collapse after station damage batch.

- v0.150.0: Expose the single approved shield project via existing Council overlay and authenticated request dispatch; no speculative extra technologies. Research progress is replicated, no local gameplay mutation.

- v0.149.0: Reuse legacy shield damage/recharge and presentation, but shared tech eligibility comes from installed ship IDs and station faction entitlement. Single live shield project only. No-vote selection is seed-stable and retained until positive support changes it; remaining tied IDs sorted for deterministic fallback. No extra gameplay currency.

- v0.148.0: User distinguishes scientific work (1 RP/s) from operating supply (0.2 Crystals/s). Shield project requires 300 RP, no Crystal-denominated project cost. Empire collapse leaves independent mobile hulls eligible for pirate recruitment and unclaimed stations; collective research/voting cease. Preserve earned technology entitlements.

- v0.147.2: User approved one shield technology, all civilian and military mobile hulls plus stations, existing capacity and recharge rates. No separate purchase cost; distinguish research duration from previously agreed science vessel Crystal consumption, which needs clarification. Continuous Council votes retain progress, active project wins ties then Emperor preference, random available project when no votes. Early winners remain eligible. Empire collapse replaces succession; remaining asset/Council behavior unresolved. Shield tournament triggered by game state, includes AI and disarmed defeated marines; no general periodic schedule.

- v0.147.1: Pirate hull art remains grey by design. The visible Armada branch previously used hull tint instead of the red marker tint used by sensor-only contacts. Share overview color selection across marker paths; preserve existing visibility and aggregation rules.

- v0.145.1: Static review found paused traffic toggles could retain stale texture, per-health tile texture cache could grow continuously, and picking compared two different orbital clocks. Keep traffic sampling independent of GPU upload cadence; reuse tintable white icons and avoid redundant regeneration writes. These changes reduce work by construction, not measured frame-time improvements. No runtime available in current environment.

- v0.145.0: Deterministic client art assignment from map seed and stable starting roster avoids adding replicated cosmetic state; variant materials allocated on first use and shared between faction colors. Four existing 4x4 atlases, other ships only have single or vector art. Sprite attachment points are not yet variant-specific; validate visually. Planet angular velocity scaled at canonical body generation with no RNG change.

- v0.144.0: Interpret friendly territory using the visible building-claim kernel (rather than ship-based travel influence). Replace ordinary passive regeneration only inside friendly claims and avoid adding docking repair there. Idle damaged hulls may rest at friendly stations; deliberate tasks/Armadas stay higher priority unless existing emergency retreat applies. Pheromones are local observed moving-hull history, not omniscient telemetry; no decay, capped counts and faint mixed faction colors are provisional. Sample cadence/resolution and performance require playtesting; no benchmark result yet.

- v0.143.2: Remove the Wander control, not underlying autonomous idle movement. Overview icons use shared picking before tiny hulls; an Armada targets its existing stable visible representative, not a new group-target RPC. Owned Armada selection still expands via existing rules. No sensor-only contact targeting. All three four-entry queue limits become five. Runtime/ENet pending.

- v0.143.1: Canonical Food key replaces legacy resource naming consistently, rather than translating at the HUD. Rename Farm command IDs and icon path, retain default bindings and historical notes. No compatibility migration or balance change; verify runtime and peer parity.

- v0.143.0: Intro objectives use a separate canonical per-player completion ledger, not the retired CP objective state. Count upgrades when applied (planetary pod lands), across owned stations; no credit from starting assets or capturing an upgraded system. Keep completion visible, no rewards until specified. If a pod lands after station loss and owner is neutral it cannot grant credit; consider launch attribution if desired. Validate HUD space with full standings and small screens.

- v0.142.6: Full internal rebrand approved. Remove fallback to the old profile; avoid mixing old and new LAN clients, and rebuild native libraries with the renamed descriptor and ABI. Untracked generated native descriptors from earlier local builds may need removal. No gameplay changes. Runtime validation pending.

- v0.142.5: Solarchy - Crown of Suns is the approved official name; Praise the Sun! is the menu splash. Preserve Empire/Emperor/Imperial Council terminology; initial internal compatibility preservation superseded by v0.142.6. Review branding availability before commercial release; no trademark clearance performed.

- v0.142.4: Imperial Council naming approved. The Council is the binding political institution, distinct from the central Empire faction and Emperor. Reuse its existing favor standings HUD for naming; future voting interface remains pending. No faction or internal schema rename.

- v0.142.3: User approved no negative voting and fixed Emperor weight 50; interpret normalization as linear 0–100 (neutral 50). Constitutional empire with a weighted Imperial Council naming subsequently approved in v0.142.4. Tie/no-vote behavior and switching retention still need approval.

- v0.142.2: Store ballots independently of favor to allow continuous weight changes without recasting. Raw positive/negative/signed totals plus separate Emperor ballot avoid inventing a binding weight or tie rule; progress switching exposes explicit retention/discard rather than selecting either. No live proposal or vote caller yet. Remaining design gates: zero/negative vote policy, Emperor weight, ties, progress retention and catalog/costs.

- v0.142.1: Adopt completed IDs rather than reviving player-specific conquest rewards. Interpret own territory as exclusive full-strength faction influence using existing travel threshold, not allied permission. This conservative rule can delay retrofit when allied hulls enter a home cell; review if too restrictive. New launches inherit and station queries are global; actual catalog/effects still require decisions. Pirate/neutral acquisition is not defined. Influence scan runs only while a faction hull lacks a completed project; benchmark when live projects arrive.

- v0.142.0: Research accounting uses canonical root state and the existing physical science service dispatch. No live project activation until catalog and vote policy are settled. Completion records a shared ID but does not confer a technology; the adoption and station effect lifecycle needs a separate stage. Imperial science hulls opt into research by default; ordinary hulls retain manual opt-in. Runtime/ENet pending.

- v0.141.3: Both ore modes default on, strict metal priority when selecting a new reachable deliverable rock; explicit orders/filters win. Current owned warehouse room less same-resource load caps asteroid extraction, no automatic jettison or global reservation. Existing cargo preserved. Salvage and manual cargo independent. Colony vertices mirrored vertically in shared UV basis.

- v0.141.2: Keep station names in a top world-label layer (z=3 after sensor flags, below z=4 HUD), centered above the existing icon, with a dark text outline for readability. Remove combat/science starting grants for all ordinary players and AI, not the Imperial capital guard. Legacy funded test scenarios retain explicit old fixture hulls while actual opening asserts the new roster; ENet normal test seeds separate command fighters after opening check. Runtime pending.

- v0.141.1: Use existing authoritative discovery rather than omniscient station list for foreign trade; owned sectors are known. Pickup hold is refreshed by actual opportunistic transfers, not mere proximity; three-second inactivity grace and full/unsafe/explicit-order exit. Existing station and construction loading workers retain their own logic. Preserve trade route if valid; cargo recovery/replanning otherwise. Validate actual movement and convoy behavior.

- v0.141.0: Interpret team as roster team rather than all diplomatic allies (Empire is allied to all yet must remain a paid trading partner). Keep both freighter modes default on and preserve manual cargo/Auto-Salvage independence. Foreign Armada route remains coordinated; logistics-only freighters use existing individual routine, not a new shared domestic route controller. Verify balance and multiplayer.

- v0.140.0: Disband uses the same physical rogue conversion as wage defection, without falsely emitting an unpaid wage notice. Shared hull/structure local illumination reduced 10% to retain matching appearance; existing repair cue now uses supplied MP3, retains spatial attenuation and voice cap. Button intentionally has no hotkey to avoid accidental release. Runtime, visual/audio and ENet verification pending.

- v0.139.8: Correct reported duplicate quote in Auto-Explore list, no gameplay change. Codex unchanged; runtime validation pending.

- v0.139.7: Auto-Research is opt-in and currently prepares cargo only; actual research must wait for project state and agreed voting edge cases. Nearby physical supply uses spatial receiver index and existing throughput/cooldown, station resupply consumes actual local stock. Armada formation and explicit orders take priority; further AI research and project integration needed. Godot validation pending.

- v0.139.6: Freighter load/unload oscillation addressed using two opposite-direction deadlines refreshed only on actual transfer. Same-direction throughput unaffected. Guards precede cargo/payment mutations and wait at existing jobs. User asked freighter cooldown; other hull types unchanged. Existing automatic trade fixture now advances simulation time before unloading. Runtime/ENet validation pending.

- v0.139.5: Repeated role orientation corrections came from mixed conventions in one flag shader: common Y inversion plus a separate wrench 180° inversion. Normalize all glyphs to centered UV; preserve previously approved geometry and rotate Colony flag as requested. This is a source-level finding, not a verified GPU/driver issue. Verify actual on-screen orientation and use asymmetric previews for future glyphs.

- v0.139.4: Science Vessel cargo now physically receives up to 10 Crystals, or holds one Antimatter exclusively. Keep actual item count separate from occupied capacity; manual deposits retain normal ownership, range and transfer rules. No automatic science supply/resupply or research consumption until separate implementation. Need playtest around supplying moving vessels, emptying Crystal holds before collecting Antimatter and UI display. Runtime/ENet pending.

- v0.139.3: Approved combat favor integrated at actual destruction, with original war initiator stored in diplomacy and station/PDS lethal-hit attribution using existing frozen health and damage kernel. Avoid double-counting yards lost indirectly with station; unspecified asset types unscored. Need runtime/ENet and combat attribution validation. Succession, exact victory rules and signed vote/zero tie cases remain design gates; do not infer answers from general implementation go-ahead.

- v0.139.2: Implement Imperial trade quote and settled favor rewards. User approved capital-triggered succession, inherited assets, binding votes and favor reset; victory mechanics and next capital remain unresolved. Continuous research voting uses literal favor, but zero-start ties, negative weights and Emperor weight require clarification; preserve decision in TODO. Approved research autocast, nearby supply, automatic station resupply, 0.2 Crystals/s and own-territory adoption. Combat values approved; lethal attribution and aggressor persistence require separate coherent change. No invented succession/vote rules. Godot validation pending.

- v0.139.1: Record approved Imperial succession, fixed destruction favor values with higher civilian/reduced defender penalties, trade only with Empire, personalized trade prices, route escorts, public favor-weighted research votes, stationary crystal-funded research and friendly-territory technology adoption. Implement only neutral favor drift and bounded authoritative adjustment until scoring amounts and succession/vote rules are agreed. Combat currently has separate hull and structure destruction paths; direct station/yard damage attribution needs audit before favor/succession. Science Vessel cargo currently treats Antimatter as one physical item, with crystal transfer explicitly blocked; changing the capacity constant alone would violate exclusive occupancy and not enable loading. TODO captures these dependencies. Godot validation pending.

- v0.139.0: User confirmed CP retirement, public neutral favor, collaborative crystal-funded research and player voting, Discovery/Empire/Other missions with automatic rewards, and a 50% tournament participation threshold with RTS pause. Live CP generation and authority commands retired; old isolated reward calculations remain candidates for global research review, not enabled gameplay. No favor effects, missions or new research yet. Test and playtest pending. Open balance choices in TODO.

- Galactic politics design direction (2026-11-29): user wants CP retired, objective HUD reused, favor meter/table, missions (anomalies, derelicts, immigrant ships, pirate bounties), growing pirate holds, laws voted on by players, galaxy-wide research and events (including alien invasion), Imperial racing and top-down marine arena tournaments. Unit veterancy rejected. TODO tracks approved direction and unresolved rules. Current CP rewards are deeply tied to shield, production and other stat calculations; decide migration/baselines before removal rather than silently changing balance. No gameplay changes in this planning pass.

- Armada design approved: initial membership and command implementation in v0.136.0; remaining regrouping, zoom flag and convoy integration tracked above.

## Approved design — ship locomotion (2026-11-29)

Status: user approved implementation in four independently versioned stages; v0.128.43 integrates all four stages in source, with directional presentation and high-rate replicated motion; runtime/performance/ENet validation remains pending. Existing docking means proximity-based cargo/service berths at moving station points, not physical attachment; do not add a docking gameplay system.

- Keep existing graph routes, sector rules, wall/rock sweeps, collision/avoidance, spatial indices and shared fleet planning. Add deterministic local locomotion underneath; no rigid-body nodes or per-hull path searches.
- Authoritative state: position p, world velocity v, facing theta, angular velocity omega. Fixed-step integration: v_next = v + a*dt; p_next = p + v_next*dt; omega_next = omega + alpha*dt; theta_next = theta + omega_next*dt. Use bounded acceleration, signed shortest angular error, braking distances v²/(2*a_brake) and omega²/(2*alpha_brake); project blocked velocity onto legal movement and avoid overshoot. Preserve existing nominal forward speeds and use a combined directional speed envelope.
- Approved weapon arcs (total widths): blaster 90°, capital laser 180°, railgun 30°, missile 360°, mining laser 90°, station/PDS 360°. Fixed mount-relative traverse, no separate aiming speed. Individual mounts and independent targets; explicit target preferred when feasible. Most hull mounts face forward; cruiser/destroyer may have outward side mounts. Hull orientation maximizes available weapon damage. Exact mount directions for capital hulls to be tuned against their art.
- Preferred range = minimum of maximum mounted combat weapon ranges (currently blaster/laser 180, missile 1200, railgun 2400). Maintain small numerical inside-range tolerance/hysteresis. Fire longer-range weapons during approach. Kite when outranging the enemy; strafe/circle when outranged. Equal range: maintain preferred range without needless orbiting. Retreat turns and uses forward cruise; unarmed hulls avoid combat. Defensive pursuit leash and return override tactical movement. Hold permits rotation and fire but not voluntary translation. Normal Move faces travel direction except short strafing translations; Attack Move permits tactical facing.
- Approved class defaults (Small/Medium/Large): reverse 50/35/25%; strafe 60/40/25%; maximum turn 180/90/45 deg/s; angular acceleration 360/120/30 deg/s²; tactical acceleration time 0.5/1/2 s; braking acceleration 150% of forward acceleration. Automatically counterthrust; stationary rotation allowed. Keep existing forward-only 5× cruise and decelerate predictively before sharp turns; reverse and strafe limits relative to normal tactical forward speed. Per-hull customization permitted.
- Formations travel at slowest member pace. Guarded ship slows for escorts except retreat; escort and ordinary fleet formations can break in combat, then reform. Escort orientation matches leader outside combat; in combat orient for weapons. Mining tracks orbital rock velocity and faces emitters. Service approaches match moving berth velocity, no physical docking feature. Exploring scouts anticipate hostile motion; lateral obstacle avoidance and braking retain existing collision/sector constraints.
- Visuals: directional main, reverse, lateral and rotational thrust particles; audio follows actual thrust rather than speed. Codex and construction details show forward/reverse/strafe speeds, acceleration, angular limits and arcs. Optional subtle weapon-arc/range lens, off by default, comfortable to leave on.
- Approved implementation sequence: (1) independent authoritative heading/velocity and compatible snapshot/presentation; (2) bounded linear/angular controller, collision/arrival and cruise integration; (3) mount arcs, independent targeting, tactical range and combat movement; (4) civilian/formation movement, UI and effects. Separate versioned commits/PRs. Do not mark stages complete until their implementation exists.
- Acceptance: deterministic authority, no boundary tunneling, correct stopping/facing, legal work ranges and orders, smooth client interpolation, replicated orientation/velocity, solo + real ENet peer tests and fleet-scale benchmarks at normal/accelerated speed. Compare optimized/reference paths and monitor snapshot bandwidth. Manual-only CI remains in effect; report all unrun checks.

## Imperial core and frontier redesign (2026-11-27; historical plan)

- Confirmed: radial-only maps, increased stellar spacing, established AI Empire at exact map center with a fully walled system and fleets; symmetric equally spaced ordinary-player starts on one ring; neutral expansion stars concentrated inward toward the Empire; outer space primarily empty with asteroid fields, pirate bases and reserved room for future content.
- The Imperial wall must enclose the entire asteroid belt. The Empire starts allied with every ordinary player and with open borders. Independent bilateral alliances must not implicitly ally otherwise hostile players. Keep the Empire distinct from the ordinary player roster/victory competition; exact victory and replenishment policy to confirm.
- Initial pirate factions grow slowly through independent reinforcements, roam, avoid settled systems, attack favorable targets and can be defeated. Unpaid defectors clear their former orders, leave their system and travel to the nearest surviving pirate base to join its faction. Pirate bases are small destructible installations located in the frontier, not colonizable star systems or full stations. Base destruction/remaining-fleet lifecycle, reinforcement interval/cap and fallback if no base survives remain tuning/design choices. Proposed: base destruction stops reinforcements, survivors remain active; no automatic base respawn.
- Implementation sequence: (1) deterministic radial geometry and seed parity, preserving ordinary home indices; (2) central Empire system, economy, fleet and scalable enclosing wall; (3) independent bilateral alliance/open-border rules and victory exclusions; (4) small frontier pirate installations, faction membership and reinforcement; (5) physical defector recruitment and opportunistic combat. Validate lobby/solo preview, fog seed reconstruction, compact map codec and real peers together; current callers regenerate from seed, player count and layout, so do not add authority-only geometry.

- Preserve future design space for Empire anti-pirate patrols/rewards, majority-opt-in tournament minigames, favor and rebellion; do not implement those yet.
- Implementation considerations: existing pirate AI groups rogue hulls under PIRATE_OWNER=-1 and uses bounded target sampling/strength estimates; reuse behavior while tracking base/faction membership explicitly. Existing map assumes home indices first and player count 1–8; preserve or migrate these contracts deliberately. An outer-belt Imperial wall at existing segment length requires hundreds of segments; assess geometry, navigation, targeting, snapshots and rendering costs without changing ordinary player wall rules. Keep deterministic seed, fair starting resources, host authority and compact replication. Absolute travel spacing, frontier size, starting strength and balance remain provisional.

- v0.102.0: Science Vessel targeted Scan (Q) launches free cloaked 80-HP zero-crew autonomous probe, using existing validated unit-order transport; physical travel at Scout speed, normal 850 sight, 30-year lifetime after arrival and 30-year per-vessel cooldown. Probe cannot receive orders, enter production, pay wages or prevent elimination. Existing unused Science load slot hosts Scan, distinct probe silhouette, inspector/Codex, semantic regression added. Godot parser, movement/visual and real ENet execution pending. Confirm obstacle travel/arrival, detectability, cloak fog, zero crew/cargo, lifespan through pause/speed changes and selection in live play. Scan is immediate and does not cancel existing repair or collect order.

- v0.101.0: Science Vessels reuse explicit and auto repair orders, existing repair slots, green repair effect, authoritative shared target index and movement priority; provisional 20 HP/yr (Harvesters remain 10), allied hulls/structures, no self-repair. Science Vessels and Space Stations reveal cloak across normal sight range, retain ordinary 250-range detection. Added focused semantic tests and Codex; no new command slots, Godot/ENet/visual runtime pending. Probe is separate pending slice. Verify Science repair with no Harvesters (separate repair-reader flag), manual collection priority, mixed selection and warp construction coexist in card. Cloak detector scan expands only for cloaked targets; profile if mass probes become common.

- v0.100.0: Add directional Open Borders diplomatic grant (own walls always pass; allied default open, neutral/truce default closed, war always closed). Existing authority RPC/worker action and replicated bilateral dictionary carry the preference; no movement/hostility/vision/trade/repair changes before walls exist. Empire dialog exposes toggle for non-war relationships and incoming permission; new alliance/war/peace transitions reset to relation defaults, alliance offer preserves existing neutral grants. Added permission regression assertions and Codex text; runtime and real ENet pending. Wall movement and interception must consume separate open_borders and hostile/allied predicates; a neutral wall blocks fire without accepting damage or declaring war. Do not allow indirect splash damage through neutral walls.

- v0.99.0: Add cheaper Large Railgun Ship (2100 Metals, 60 Organics, 120 base Crystals; 4000 crew, 1400 HP, 60 GC/yr, 120 nominal work; provisional). One railgun only, no cargo, military command/formation/AI/production paths; dedicated standoff uses current hostile target even during cooldown; preserve Hold and explicit move priority. Third Large shipyard slot uses an existing spacer, G hotkey, distinct rail silhouette and Codex/stats. Added focused recipe/armament/target tests; parser, runtime, actual ENet and visual validation pending. Long-range target search for dedicated siege hulls runs during cooldown to maintain distance; profile real fleet workloads if needed. One Large and one Small production slot remain at full upgrade, Medium has one spare only after upgrade. Verify attack and formation precedence, no artificial new command slots.

- v0.98.0: Destroyers gain one independent single-target railgun (2× base missile range, 4× damage, 1.25× cooldown), using the frozen hostile target frame and simultaneous damage, with focused orders, peaceful cooldown, pirate fire, snapshot effect endpoints and updated inspector/Codex. Focused semantic test added; Godot, visual, native and ENet execution pending (local executable/checkout unavailable). No shipyard layout change. Dedicated Railgun Ship, Science support, physical construction and Open Borders remain approved follow-up tasks. Shipyard audit: four slots per row, three existing Small, three Medium and two Large production buttons at full upgrade; one Small and two Large production slots free, without relocating the four bottom actions. Confirm live layout before adding each hull. Avoid introducing new submenus/rearrangements without user approval if card fills. Future siege hull must actually stand off rather than inherit short-range fighter pursuit. Walls need shared indexed line sweeps for movement and weapons; Open Borders is movement-only, never an implicit attack or war permission.

- v0.97.96: Shared formation work now eliminates per-member formatted keys, redundant slot reconstruction, separate metadata stamp pass and repeated lane projections. Formation-heavy 2k total median improves 3.7%, ordinary swarm flat; no performance acceptance claim. The remaining native and authoritative packed-store migrations should not be replaced by endless small slices. Need a current checkout and pinned native build dependencies to validate a broad canonical field migration. ObjectDB warnings on solo and both ENet processes persist.

- v0.97.95: Share the empty-rock-cell proof independently of the isolated direct-motion guard, and avoid duplicate accepted rock sweeps. Exact local parity and two short dense swarm samples support a modest whole-batch improvement, not a dispersed or FPS gain. Continue OPT-3 movement/formation and OPT-2 canonical typed storage; native build dependency and exact latest-main integrated testing still blocked by the older supplied checkout/network. Avoid repeating small query optimizations as substitutes for structural work.

- v0.97.94: OPT-3 now avoids combat geometry for provably peaceful phases, retaining exact timers and the same threat-only geometry for civilians. This is a whole-phase activity proof, not a persistent active-set or rate change. It conservatively falls back if any participating groups are hostile, or a cloak, pirate, explicit order, retained target or blocked pursuit needs the full path. Short isolated combat median gains 33–40%; overall medians 3.4–9.1% better, active battle median nearly flat and all total tails worse. Avoid selling microbenchmarks as FPS. Next measure real movement/formations and dense opposing work, finish authoritative packed state/native; current-main integrated benchmark and native dependencies remain unresolved. Isolated two-peer threaded ENet passed, host logged two ObjectDB leaks at exit.

- v0.97.93: OPT-2 advances the private worker's live ID index and order tokens. The measured isolated preparation and small-query improvements are not a frame or full simulation speedup. Retained scope assumes exclusive roster mutation via canonical launch/removal helpers; public mutable fixture paths still rebuild. Roster identity/count fallback is not a general same-count mutation detector. Canonical typed slots/hot fields remain next; native compilation still blocked (godot-cpp, SCons, download DNS). No new gameplay mechanics.

- v0.97.92: Optimization backlog reconciliation approved; use OPT-1–7 and OPT-V1–2 in TODO.md as the active source of work. Archived versioned notes are evidence/history, not independent assignments. Current native build dependency and latest-main correctness/scale acceptance remain unresolved; no new measurements in this documentation-only pass. Avoid repeating completed slices or assuming any optimization phase is fully accepted.

- v0.97.91: Voronoi region lookup now scans 14–18 candidates rather than roughly 300–370 sites in tested eight-player maps. Conservative exact-query bounds preserve ties and out-of-map behavior; the grid has a one-time ~14 ms construction cost on Grid. Full 2,000-ship influence median 44→9.7 ms in isolated local fixture; verify representative live host/client publication before FPS claims. Current upload is v0.97.86, so later movement changes are not covered by the isolated patch validation.

- v0.97.90: Grouped vision rows show a significant isolated dense-mask speedup, little sparse benefit, and stationary ship-mask reuse. These are not measured frame or simulation throughput results. Local upload is v0.97.86; tests of this isolated patch do not cover the integrated v0.97.89 movement migrations. Native dependency still unavailable; ObjectDB exit warning remains. Consider an exact spatial candidate index for Voronoi region queries in warning/influence paths, but profile and preserve ties.

- v0.97.89: Packed avoidance completes the three frozen movement geometry buffers (steering, soft separation, contacts), removing nested steering entries from production. Swarm improves 494→470 ms; dispersed median worsens 903→938 ms while p95 improves 1318→1030 ms. No reliable across-workload improvement or acceptance claim. Next migrate whole movement workloads into native code; Godot-cpp checkout and SCons are absent and local download DNS fails. Do not mistake the three derived batches for canonical packed unit storage.

- v0.97.88: Swarm headless median falls to 494 ms on local Linux vs 649 ms at v0.97.86, but all samples miss the batch deadline. Dispersed 5x tail variance prevents reliable isolated speedup claims. Packed separation uses frozen slots, not canonical positions. Next high-impact step is native contact/separation/avoidance with threaded parity; local pinned godot-cpp and SCons/build dependency absent. Continue toward single authoritative hot-field storage rather than adding redundant permanent writable copies.

- v0.97.87: Packed contact staging is a useful kernel boundary but does not change canonical hull dictionaries. Next investigate packed soft separation and the dominant movement/formation costs; do not add a second writable ship state. Local Godot works from user-provided Linux executable and matching checkout. Native compilation requires godot-cpp; graphical measurements on this container are not comparable to the Windows GPU baseline. Investigate existing ObjectDB exit warnings separately.

- v0.97.83: Combined live-threaded dense-fighter captures fail both budgets: 2,000 at 1x measures frame p95 176.752 ms and 3.036 completed batches/s; 1,000 at 5x measures 79.562 ms and 1.672 batches/s. Both retain every synthetic hull and avoid unpaid behavior; worker overruns show simulation slowing instead of accumulating unlimited queued ticks. No AI, opposing combat or ENet is included. Isolate CPU rendering versus GPU/minimap work before choosing the next render change.

- v0.97.82: Mining depot choice and candidate scores use the field center, not the access anchor. Scoring once at the first reachable anchor preserves tie order. The new 1,000-ship logistics runs measure 1x p95 126.916 ms (49/100 misses) and 5x p95 823.579 ms (100/100 misses). All phases measured lower than the prior session, so the whole-run improvement cannot be attributed solely to anchor deduplication. Miner selection still takes 1,013 ms in a short detailed startup profile.

- v0.97.80: A real match-scene render capture measures 100 ships at 9.166 ms p95 and 2,000 ships at 92.407 ms p95 (300 frames, zoom 5, simulation stopped). At 2,000 ships, lowering zoom to 0.1 still measured 86.553 ms p95, so detailed hull rendering/overdraw alone does not explain the cost; the remaining per-ship render path needs profiling. These are isolated graphics samples, not combined gameplay acceptance.

- 2026-12-09 — The 400-hull logistics opening batch still takes 176–181 ms after miner field selection fell to 48 ms in a separate detailed run. Steady batches stayed below 100 ms in both repeats. See [fleet benchmarks](PERFORMANCE.md#v02462--ordered-miner-dispatch-2026-12-09).

- v0.97.75: The project-level 120 FPS cap and VSync-off settings are present; actual display FPS still requires a combined live-render measurement. The isolated 2,000-ship capture remains far below the 60 FPS target.

- v0.97.70: The optional Windows x86_64 targeting extension builds against Godot 4.7.2 and the pinned godot-cpp revision; clean import and native targeting parity pass. Same-machine target-scale samples show no meaningful native speedup, so it remains opt-in. Graphical frame-time measurements remain open.

- 2026-11-24 / v0.97.46 — Large-fleet architecture refinement: approved predictive movement, activity-based exact fast paths, shared fleet computations and deterministic independent scheduling. See TODO.md large-fleet program. Risk: naive sleeping or changed phase/cadence can alter combat, service or RNG outcomes; retain full-path fallback and prove parity before enabling each fast path. No gameplay changes made.

- v0.97.30: Behavior-preserving splits of command_miners, _valid_unit_order, territory_claims, _ai_station_goal and _work_resource_stage into focused helpers. Parser clean, determinism identical, economy suite 0 failures, solo and ENet two-peer smoke pass.

- v0.97.29: Behavior-preserving splits of _build_combat_frame, _fire_hull_lasers, _resolve_ship_contacts, create and _finish into focused helpers. Determinism probe identical; economy suite 0 failures; parser clean. Runtime/ENet not rerun.

- v0.97.28: Behavior-preserving splits in economy_rules.gd: pirate decisions (group gathering, retreat, patrol, assignment), AI diplomacy choice (peace scoring, third-party pressure), local rock route planning (grid, start, goal, compaction), mining field choice (assignment validation, chunk search, target assignment) and continuous repeat refill (queue state, cycle refresh, station repeat). Economy suite 0 failures, determinism probe identical; no gameplay change.

- v0.97.27: Fix Follow never arriving at large map coordinates (pre-existing since v0.51.2): float32 position rounding left followers stalled exactly at standoff reach, so follow_arrived and queued successors never triggered. Follow arrival now accepts a 0.5-unit tolerance. Regression sweeps 32 approach angles at far coordinates (8 stalls before, 0 after). Economy suite 0 failures, determinism probe identical, solo/ENet smoke pass.

- Observation (unverified in play, found while repairing ENet smoke): a held Freighter still accepts opportunistic miner handoffs but never delivers while held, so cargo can sit aboard indefinitely. Possible remedy: skip handoffs to held receivers. Also: some asteroid field anchors sit inside rock disks after v0.96.4 radius growth; verify anchor-based targeting/staging is unaffected.

- v0.97.26: Repair stale solo and ENet smoke fixtures: freeze objective clock in pause check, Medium yard for Colony, distance-derived colonization/AI budgets; ENet stages station jobs within the 4-entry queue, finishes at 5x so sequential construction completes, retires removed territory_last overlay assertion, checks only fog-visible ships, records rogue/pirate observation once, refreshes a Military objective (v0.78.4 rejects refresh with unspent CP), and checks tax income rather than spendable balance. Solo and two-peer ENet smoke pass (6 consecutive ENet runs); three-peer not run.

- v0.97.25: Fix pulsar home clearance regression from v0.93.0: pulsar placement margin used the old 48-unit radius after fields doubled to 96, so some seeds (e.g. Grid seed 31, 6 players) placed a pulsar edge closer than the agreed 700 pre-normalization units to a home system. Placement now uses the shared ANTIMATTER_RADIUS. Affected seeds generate different maps; all economy tests pass (98), determinism probe identical.

- v0.97.24: Repair remaining stale economy fixtures: isolate PDS fire from station lasers/missiles and assert dock-berth approach; derive doubled fighter crew (v0.82.0) and Crystal Incubator population gate (v0.89.46); direct civilian paths validate endpoints only (v0.94.0). Opening pacing smoke becomes a regression guard at current provisional balance (~200-215 yr first colony, 3 worlds, 6 fighters by year 360; identical on v0.97.2) versus original 180 yr/4 worlds/8 fighters targets: AI opening pacing needs playtest review. map_layouts still fails on a real generator bug (next).

- v0.97.23: Empty miners finishing a delivery lane no longer spend a second movement budget in the same tick (moved up to 2x speed on arrival; verified pre-existing on v0.97.2). Repaired civilian-waiting, depleted-field and wide-patrol fixtures: hull max HP for freighters (avoids miner auto-repair parking), Auto-Trade off to isolate the waiting miner, field-to-field adjacency, and the 15% contact-correction budget. Runtime/ENet validation pending.

- v0.97.22: Withdrawing armed hulls now steer to their repair station when an earlier direct order (patrol, remote position) already left dest at that station with no route; previously they froze in place until fully regenerated (verified pre-existing on v0.97.2). Repaired sector-entry, local-position and tactical-order fixtures for contact correction, regen-before-withdrawal, free-space attack retargeting and same-sector patrol. Runtime/ENet validation pending.

- v0.97.21: Repair economy helper fixtures under current rules: Colony cargo, starting-fleet hull index, isolated station weapons/missiles, military dest at their node, capital savings with 4kt Metals storage, explicit warp traveler, passing fire, contact budget, Colony food delivery, follow standoff wait, float32 step tolerance. Verified bug (pre-existing on v0.97.2): generated asteroid anchors can lie inside a rock disk; non-miner sector/route orders to such a field never arrive (_move/_move_formation require exact node point). Fixture isolates rocks; fix needs agreed arrival rule (e.g. nearest clear berth). Remaining failing helpers: sector entry, local position, tactical, civilian waiting, depleted routes, wide patrol and later.

- v0.97.20: Economy test main body completes. Fixture updates for current rules: fighter speed, station weapons isolated via _disarm_structures, Crystal station baseline, passive regen, funded crew recipes, crew-reserved staffing, one-hold long mining and Organics-only residents. Generated-map AI startup window 36 to 60 years (measured first Colony year 41, Fighter 47 on all four seeds: possible slow AI opening, playtest). 22 helper scenarios and two script errors remain.

- v0.97.19: Repair stale economy test fixtures (yard classes, crew reservation, refunds, mining rate/hold, gradual dropoff, delivery pods, shipyard repeat, direct navigation routes, freighter kind). Root cause of the reported econ-test hang: a failed assert aborts _initialize so quit() never runs. Test-only; no gameplay change. Remaining failures continue from line ~2739.

- v0.97.18: Split enqueue into _enqueue_admissible, _resolve_enqueue and _enqueue_yard_port; public signature and rejection order unchanged. Parser, determinism probe and economy failure signatures unchanged.

- v0.97.17: Split _work_planet into _produce_planet_resources, _retain_yard_jobs and _next_yard_job. No behavior change; parser, determinism probe and economy failure signatures unchanged.

- v0.97.16: Split _ai_military_orders into _ai_reference_hull, _ai_scan_hostiles, _ai_attack_goal and _ai_assign_military. No behavior change; parser, determinism probe and economy failure signatures unchanged. Note: economy_rules_test hangs (not merely slow) after the tenfold asteroid fixture even with a 900 s timeout; pre-existing.

- v0.97.15: Split _work_salvage into _salvage_pickup, _next_wreck_salvage, _salvage_delivery, _salvage_depot and _unload_salvage. No behavior change; parser, determinism probe and economy failure signatures unchanged.

- v0.97.14: Restore original Follow order reset: Follow keeps existing tactical order (v0.97.13 helper also cleared it). Pre-existing on v0.97.2 baseline: solo_smoke fails at original line 146; two-peer ENet smoke times out missing station_plating, station_port_three, miner_deposited and objective checks; persistent_follow is timing-flaky. Parser and determinism probe pass.

- v0.97.13: Split _execute_unit_order: follow, sector entry, transform and position orders move into _order_* helpers; the repeated salvage/tactical/hold/work reset sequence becomes _reset_unit_for_order (six call sites, same call order). Determinism probe identical, economy failure set unchanged. No gameplay change; runtime/ENet pending.

- v0.97.12: Split the 124-line _work_opportunistic_salvage into _salvage_nearby_cells, _nearest_salvage (ID tie-break unchanged), _approach_salvage and _finish_salvage_pickup. Claim order, threat computation and return values unchanged. Determinism probe identical, economy failure set unchanged. No gameplay change; runtime/ENet pending.

- v0.97.11: Split freighter resource staging: _choose_resource_stage delegates to _stage_census, _best_mining_stage and _best_salvage_stage (salvage scan skipped when mining_only; pure, same result); _work_resource_stage delegates to _resource_stage_safe, _abandon_resource_stage, _salvage_site_available, _survey_mining_stage and _leave_loaded_stage. Strict-less scoring order unchanged. Determinism probe identical (helpers exercised in ai_match), economy failure set unchanged. No gameplay change; runtime/ENet pending.

- v0.97.10: Split the 134-line _work_miner into per-mode handlers: _miner_evacuated (hostile return/evacuation), _miner_idle, _miner_delivery, _miner_outbound, _miner_extract and _miner_return. Field/anchor/service-point setup and call order unchanged. Determinism probe identical, economy failure set unchanged. No gameplay change; runtime/ENet pending.

- v0.97.9: Split the 120-line _separate_ships into _separation_cells (spatial bucketing), _separation_exempt (order/state exemptions), _separation_force (neighbour push accumulation) and _clip_to_sector. Iteration order, budgets and clipping unchanged. Determinism probe identical, economy failure set unchanged, fleet benchmark within noise. No gameplay change; runtime/ENet pending.

- v0.97.8: Split the 149-line _sync_operations into _group_operations (owner/role/objective grouping), _reserve_operation_ids (persistent wave and same-key IDs), _match_operation_id (greatest-overlap inheritance), _assign_formation_slots and _classify_operation_members. Iteration order, ID allocation and slot assignment unchanged. Determinism probe identical, economy failure set unchanged. No gameplay change; runtime/ENet pending.

- v0.97.7: Restore project.godot after an open Godot editor rewrote it in canonical form during v0.97.6, dropping the [display] window/stretch/hidpi settings and gui snap_controls_to_pixels. File content identical to v0.97.5 apart from the version. No gameplay change.

- Verified (v0.97.7): saving project settings from the Godot 4.7 editor can silently rewrite project.godot, removing hand-written [display] and gui entries. Review project.godot diffs before every commit; consider confirming the intended display settings are reapplied in-editor so future editor saves keep them.

- v0.97.6: Split the 193-line _ai_turn into _ai_resettle (homeless colony recovery), _ai_census (hull/queue counts, reserved targets, useful fields, thresholds), _ai_station_goal (ordered goal selection) and _ai_pursue_station_goal (prerequisite substitution, funding and enqueue). Shared counts dictionary keeps per-station enqueue visibility; drop an unused team local. Determinism probe identical, economy failure set unchanged. No gameplay change; runtime/ENet pending.

- v0.97.5: Split the 339-line step into ordered stages sharing a per-substep step_frame.gd: _step_economy, _step_ai, _step_combat (+ _step_resource_handoffs), _step_formations, per-hull _step_hull (_step_hull_overrides, _step_hull_services, _step_hull_routine, _step_military_motion) and _step_settle_movement. Loop continue became return true so wander eligibility is unchanged. Determinism probe identical, economy failure set unchanged, battle tick p50 within 0.5%. No gameplay change; runtime/ENet pending.

- v0.97.4: Split the 469-line _combat into frame-based stages: _build_combat_frame, _combat_hull (missiles, focused attack, lasers, structure fire), _fire_station_weapons, _fire_planetary_defenses and _resolve_combat_damage/_resolve_shipyard_damage. Per-step buffers live in a new combat_frame.gd data holder. Bodies, iteration and mutation order are unchanged; determinism probe (AI match and battle) is identical, economy test failure set unchanged, battle benchmark within noise. No gameplay change; runtime/ENet pending.

- v0.97.3: Restore test baseline for refactoring. Fix duplicate loop variables that kept economy_rules_test.gd from parsing since v0.94.11; commit missing combat_kernels.gd.uid. Add tests/determinism_probe.gd: seeded AI match and two-empire battle print per-key state hashes at checkpoints; extractions must reproduce them exactly. economy_rules_test still has 24 failed assertions, 2 test-side script errors and a stall after line ~2214 (pending triage). No gameplay change.

- Verified (v0.97.3): economy_rules_test.gd was unparseable from v0.94.11 to v0.97.2, so roughly 30 versions of rule changes ran untested. Once parsing, 24 assertions fail (warp gates 1467, bilateral transit 5681, station defense 683, AI capital fleets 609, miner orders 435, repair/wander 339, mining lasers 309, sector entry 4088, handoff 3882, follow 3768, conquest evacuation 4976, recovery 5537, opening pacing 5565, neutral occupation 3603, idle formations 3626, local orders 4207, tactical 4260, civilian waiting 4665, depleted routes 4730, wide patrol 4760, map layouts 5251, eco regrowth 5342, inline demographics 2214) plus script errors in _test_hull_index:22 and twice in EconomyRules._grow_colony_cargo:1002 (missing 'cargo' key). The run then stops progressing during the 400 one-year steps after line 2214, so later inline sections never execute. Hypothesis: most are stale expectations after intentional balance/rule changes (e.g. 30k production gate), some may be real regressions. Remedy: triage each failure, fix stale tests, report genuine bugs; restore automated CI afterwards.

- v0.97.2: Extract ordered combat target block construction, laser/missile nearest-target kernels and simultaneous damage accumulation into combat_kernels.gd behind the existing EconomyRules facade. Preserve packed arrays, bounds, tie order, EPS, mutation order and all network contracts. No gameplay change; runtime/ENet and benchmark validation pending. Next: repair spatial queries and combat phase orchestration.

- v0.97.1: All voluntary construction cancellations, including queued and active ship builds, return actual prepaid materials immediately to the originating station (allow temporary overflow), retain full GC and existing crew refunds, and create no salvage. Irreversible colony morphs and combat destruction unchanged. Queue hints, Codex and core assertions updated; Godot/ENet validation pending.

- v0.97.0: Rebalance major conquest multipliers, increase storage/housing/damage ranks, and add 17 repeatable economic/military/tech upgrades (extraction, loading, building speed, tax, upkeep, colony assembly, hull assembly, missiles, station repair/HP, sensor range, antimatter, staffing, delivery, orbital food, crystal/Dyson costs). Initial tuning. Independent unpaid hulls clear orders and escape conservative building claim/weapon envelopes while neutral; transform in place to a non-empire pirate owner, grey unmarked, no economy or diplomacy. Host pirate strategic decisions every three simulation years, local groups capped at 12, full-map sampled targets, strength ratio 1.5, retreat from danger, focused standard weapons and pirate-friendly combat buckets. No artificial spawning. Defer remaining brainstormed speed, cargo size, weapon/tractor range and incoming missile reduction pending cross-system refactor. Verify Godot parser, actual escape, group coordination, rewards/HUD, performance and ENet; runtime pending.

- v0.96.8: Non-Harvesters use earlier 240-unit lookahead, 26-unit preferred clearance and 12-unit swept physical clearance, cached bounded local AStarGrid2D detours for nearby clusters, compact swept waypoints, two-sided angular fallback and per-step planning budget (12 ships, at most two bounded searches each). Hull contact correction also respects rocks; miners retain existing access. Increase seeded rotation for roughly 30% of rocks, detail-only with cached rates. Codex and multi-rock regression fixture updated; runtime parser, blocked goals/tight pockets, high fleet counts, FPS and multiplayer validation pending.

- v0.96.7: Every empire opens with Economic: Upgrade a shipyard to Medium (one completed level-2 yard upgrade, not a queued job) and Military: Build 7 fighters (existing lifetime fighter counter). Both opening objectives can be rerolled via existing independent 60-second cooldown. Subsequent objectives use the normal eligible random draw after CP is spent; remove forced colony-chain successor but retain colony goals and their prerequisites. Codex and authority regression fixtures updated; runtime and ENet validation pending.

- v0.96.6: Soften territory visuals only: world fill opacity 9.5% → 4.5%, rim 38% → 19%, white rim highlight 24% → 12%; minimap/setup baked alpha 45/95 → 28/65 (retain legibility at small scale). Claim geometry, colors, fog/visibility, influence, navigation and warning destinations unchanged. Visual verification pending.

- v0.96.5: Cloaking Field requires three previously purchased military-category rewards (repeatable military ranks count; general/economic/tech do not). Existing unique claim, Scout effect and cost unchanged; eligibility checked by draft and authority purchase. Add subtle GPU parallax to existing three starfield layers, with depth factors 1.5%, 4.5%, 8.5% of screen-space camera travel plus slight logarithmic zoom. Cache camera uniforms; menu backdrop, haze, gameplay entities and networking unchanged. Codex and authority fixtures updated. Godot runtime, visual/FPS and multiplayer validation pending.

- v0.96.4: Multiply ordinary asteroid radii by four while preserving seeded size variation, rock count, RNG sequence and ore amounts; choose existing placement samples using edge clearance, cache rock extent for culling/picking; collision and mining use actual radius. Pulsars unchanged. Base (level 0) station Metals storage 4,000 t; other base resources remain 2,000 t and upgraded tiers/starting holdings unchanged. Resource-specific capacity drives production, thresholds, empire totals, cargo bays, HUD and AI. Attach compact MM:SS simulation clock above the minimap, reserve notice/chat clearance; no network change. Verify large rock gaps and map bounds, storage/thresholds, timer layout and FPS, solo and ENet; runtime pending.

- v0.96.3: Limit station infrastructure, each shipyard and unit command chains to four entries including active jobs/orders (pending planetary delivery still counts). Authority enqueue rejects full queues before payment; repeats remain armed and wait for space, shipyard shared unassigned pool retains aggregate capacity. Build hints and station count use the common cap; Codex and rule fixtures updated. Asteroid detailed meshes use cached seeded clockwise/counterclockwise spin at 0.003–0.008 rad per simulation year; rotate with one basis per visible rock, no distant/fog animation or new simulation/network state. Godot parser, visual, solo/ENet and FPS verification pending.

- v0.96.2: Add Shipyards (Z) to the station Build submenu's bottom-left slot; share the primary card's selection action, completed-yard count, disabled state and hint for single or grouped stations. Keep Return bottom right and construction Shipyard (X) unchanged. Codex updated; visual/runtime verification pending.

- v0.96.1: Mining Freighters prioritize worker readiness and pickup travel time, account for depot distance and competing haulers, track returning workers, and compare further pickup time or another mining pool against a bounded distance/load-dependent idle window (8–40 yr). Front receivers accept physical handoffs during approach. Loaded Harvesters compare cooperative rendezvous ETA with depot ETA, using a per-owner spatial index of eligible front berths within 1,600 units and per-step full-load capacity commitments; existing physical transfer, autonomy, safety, and fallback delivery rules remain. No new RPC or order type. Provisional thresholds; benchmark worker searches, route churn, throughput, full and partial cargo, empty/unsafe sites, queue ranks and ENet. Runtime pending.

- v0.96.0: Replace ordinary field footprints and group selection with individual rock rendering, selection and inspection across setup, fog and minimap. Maintain seeded initial rock memory and per-rock last-seen depletion; existing field discovery still gates mining orders. Keep invisible pools for generation, AI, mining policy and logistics. Non-Harvesters avoid individual conservative rock disks using a depletion-invalidated spatial grid, nearby tangent steering and swept step clipping; Harvesters retain mining access. Freighter berth and queue checks use local rocks. Pulsar exclusion unchanged. Slow visual rotation at detail zoom only; defer translational drift and asteroid-to-asteroid physics until performance is measured. Core fixture updated; verify parser, gap traversal, picking, fog, freighter delivery, large fleet benchmarks and ENet.

- v0.95.3: Remove setup preview legend; draw immutable asteroid outlines rather than enclosing radius circles in setup, minimap and unexplored fog. Unexplored ordinary terrain is visible without revealing current ore, discovery or mining commands; pulsar discovery unchanged. Vary belt length (1–13 lobes), width and curvature, use 16–26 rocks per lobe and seeded best-of-six spaced samples, variable rock sizes and silhouettes. Dark gray/brown stones with embedded pink crystal flecks; existing ore amounts per rock and crystal share cap preserved. Lower rock count also lowers total ore on average. Verify seed diversity, preview, fog/selection, zoom, generation time and ENet; Godot runtime pending.

- v0.95.2: Colonize travels to the near radial point on the existing station orbit from the actual hull position, updating approach after obstacles; order visualization uses the same endpoint. At irreversible assembly start persist orbital phase in authority-created colonize order; completion copies to station dictionary so orbit stays continuous. Existing stations and legacy fixtures retain default phase. Shipyard footer replaces unused second slot with Build (B), selects primary parent station and opens its existing Build submenu after selection refresh. Codex updated; economy and ENet fixture assertions expanded, runtime/visual/peer validation pending.

- v0.95.1: Starter military construction objective counts seven completed Fighters via existing fighters_built metric; subsequent objectives unchanged. Triple all eight paid hull upkeep rates, zero-upkeep structures unchanged. Small yard row Scout, Fighter, Harvester; other rows already cost ascending. Right-click known asteroid hit assigns its chunk ID across full belt extent; empty field space uses existing exact move (Shift queues), minimap clicks move except pulsar collection. Use remembered rock data, depletion-scaled hit radius and existing authority validation. Codex and economy/peer fixtures updated; visual/runtime/ENet pending.

- v0.95.0: Grow ordinary asteroid deposits into seeded open chains of 2–10 overlapping lobes (36 rocks per lobe), with irregular union outlines, protected star corridors, nonadjacent and inter-belt separation, and open perimeter. Retain original anchors, graph ports, resource policy and special pulsars. Non-miners route along padded belt outlines; miners enter, freighter staging exits along return rays. Belts persist until depleted. Fix trailing empty line in structure_view.gd. Verify generated density, connected free space, multi-obstacle routes, queue staging, picking, render/load scale, parser, solo and ENet; runtime pending.

- v0.94.20: Draw incoming planetary production pods after their station and shipyards so they remain visible over the opaque station hull and storage circles. Preserve original live-fog gate, detail fade, offscreen culling, destinations, upgrade-delivery ordering and simulation. Codex remains accurate. Verify close-zoom arrival layering and fog; visual/runtime/ENet pending.

- v0.94.19: Command info prioritizes red blockers above effects; show exact missing planet/deposit, completed cap, pending job, staffing, yard size and full queue reasons. Permanently unsuitable station cards receive a subtle red background/icon tint; only if all selected stations are unsuitable for group commands. Resource and GC shortage styling, repeat toggles, construction and authority unchanged. Codex updated. Verify single/group selection, short panels and disabled/armed hover in Godot; visual/runtime/ENet pending.

- v0.94.18: Residents consume Organics only; remove metal upkeep, reserve-production workaround, Material Efficiency research and Crystalline Synthesis civilian metal penalty. Keep food/growth, construction costs, taxes and ship wages. AI saving uses mineral output without civilian demand, and food net output. Metal/crystal hover omits demand; Colonize (C) replaces Send Colony on the neutral system card, existing dispatch and hotkey overrides retained. Verify consumption/stock conservation, reward draws, AI, neutral/fog targeting, shortcut and ENet; runtime pending.

- v0.94.17: Allocate mining Freighters by active Harvester throughput and estimated depot round trip, including outstanding resource hauls. Empty idle freighters prioritize bounded mining coverage, excess ships seek trade (penalize already assigned routes) and salvage. Mining arrivals form a stable FIFO line tangent to a shared field-edge berth with 80-unit spacing; only the front receives there, loaded ships depart toward storage. Detailed Freighter cargo and hull draw together to avoid cross-hull layer bleed. Provisional throughput and spacing require playtesting; verify multi-site demand, moving/depleted workers, partial cargo, safe queue points, trade balance, render performance and ENet.

- v0.94.16: Station Build repeat uses one authority eligibility policy independent of current requirements; production and PDS may be armed while planetary prerequisites are missing, and orbital housing repeats one prepaid job at a time. Manual construction remains gated, capped upgrades stop at completion, right-click toggles remain available while blocked. Verify low population, stock/GC shortages, unsuitable planets, mixed selections and ENet; runtime pending.

- v0.94.15: Once Colony assembly begins, morphing is irreversible: reject replacement/queued orders, direct dispatch and autocast on authority, drop pending orders, prevent AI redirection and wage defection during assembly, reserve the site for the first morph and keep the hull vulnerable. Follow the orbit continuously until completion; display noncancelable progress bar and blank command card. Mixed fleet orders exclude morphing hulls. Single shipyard inspector reuses local station stock, production and population breakdown (including hover), alongside yard queue. Verify competing colonies, attempted cancellation/RPCs, progress and shipyard layout; runtime/ENet pending.

- v0.94.14: Shared command-card construction cost numbers use the standard white text when affordable and red for shortages, including GC. Preserve gold credit icon, treasury HUD color, upkeep, actual costs and validation. Codex remains accurate; visual/runtime checks pending.

- v0.94.13: Fix repeated station storage polygon triangulation errors. Cull offscreen storage rings, approximate invisible quarter-pixel fill/empty caps with empty/full circles, use screen-size-dependent circular segment tessellation and validate triangulation before drawing. Preserve bay centers, counts, colors, stock and bottom-up fill. Codex already accurate. Check tiny/near-full fill across zoom levels, error log and FPS; Godot/visual/ENet pending.

- Latest user profile (2026-11-22, 7 FPS): simulation 35.55 ms; combat/repair 17.88 ms, other movement 8.24 ms, formations/orders 3.18 ms, economy 2.65 ms, civilian logistics 2.00 ms, conquest/exploration 1.28 ms, AI/routing 0.07 ms, match outcome 0.05 ms; encode/payload zero. Prioritize P1 combat/repair substage instrumentation and movement detour/contact/idle work profiling; compare seeded 1x/5x and fleet counts before choosing changes. Screenshot is an observation, not controlled benchmark; speed and hull count unspecified.

- v0.94.12: Colony settlement (Send Colony, queued colonize and Transform) flies directly to the normal station orbital position, then transforms over 30 simulation seconds at that orbit. The live ship owns progress until completion, when crew/cargo transfer once and the station/founding yard become operational. Interrupted/invalid orders clear progress; contested target remains neutral until completion. Draw expanding station ring and founding yard with fading colony hull; remove prior star-to-orbit slide. Verify 1×/5×, cancellation, competition, population conservation, peers and visual continuity; runtime pending.

- v0.94.11: Station Build right-click repeat applies to all selected owned eligible stations, including Habitation, PDS and Shipyard. PDS and Shipyard repeat enqueue at most one job of each type at a time, retry funding, and stop at existing limits. Orbital housing remains manual (uncapped). Mixed repeat toggle enables all eligible if any off, otherwise disables all. Shipyards selects every completed yard of selected owned stations. Trade edits apply the displayed resource's complete percentage/toggle policy to all selected owned stations; other resources unchanged. Existing validated per-station RPCs retained; regression, visual/runtime/ENet pending.

- v0.94.10: Tighten regular asteroid navigation disks to the surviving rock extents plus clearance, cached per map/rock count; preserve pulsar exclusion and generated topology. Freighter mining stages require actual owned working or nearby returning Harvesters. Use their actual rock-to-useful-depot direction, projecting a reachable berth beyond the exclusion boundary when necessary; refresh on staggered searches, abandon inactive sites, retain physical handoff range, safety, trade priority and partial/full delivery rules. Verify deep-rock exits, depletion, multiple miners and peers; runtime/visual/ENet pending.

- v0.94.9: Remove the legacy home-system-only Freighter construction gate from manual/group building, station repeat/maintain, shipyard autobuild and empire fleet refill/availability. AI may use suitable non-home yards while retaining its home investment strategy. Preserve ownership, Medium/Large yard fit, staffing, prepaid materials/credits, crew reservation and queue limits. Remove obsolete command-card requirement and update Codex. Regression covers non-home orders and automated admission; runtime/visual/ENet pending.

- v0.94.8: Consecutive Shift-queued patrol orders form a persistent closed circuit from the original start through every waypoint and back. Preserve the single-leg arrival and combat/repair rules; a queued non-patrol successor exits after the last forward waypoint (or the current return endpoint). Keep all waypoints within the 30-order budget, render the entire selected circuit and replicate through existing ship dictionaries. Verify repeated cycles, queue interruption, invalid targets, formation/repair and real peers; runtime/visual pending.

- v0.94.7: Resource HUD bars include one blue fleet-cargo segment alongside existing station stock segments; total fill uses station storage capacity plus actual onboard cargo, while net trend remains storage-relative. Hover lists total, station stock/storage capacity and ship cargo. Scout base construction doubles to 120 Metals, 4 Organics, 244 GC and 200 crew; existing reward modifiers and discounts apply, work and upkeep unchanged. Verify empty/full/cargo-only bars, transfers, crew reservation, pricing and solo/ENet; runtime/visual pending.

- v0.94.6: Station storage bays use circular resource-colored outlines and proportional bottom-up circular fill, preserving bay positions, counts, colors and stock rules. Verify empty, partial and full bays at detail zoom; runtime/visual/ENet pending.

- v0.94.5: All conquest reward effects use concise player-facing descriptions, HUD resource/population and command icons, separate green benefit and red cost rows, and Select buttons. Research effects reflect base additive bonuses or approximate marginal reductions for divisor-based ranks. Preserve actual costs, rewards, rarity and authority. Verify card wrapping at narrow resolutions and live reward availability; visual/runtime pending.

- v0.94.4: All construction remains prepaid for local materials and GC. Hull admission atomically reserves the full crew via existing population_cost minus population_allocated; available crew excludes other reservations and preserves eligible shipyard staffing. Reserved residents still pay taxes, produce and consume at 0% progress; first positive work transfers the full crew out of resident population, counted once in construction crew. Preserve 50k colony origin resident gate, cancellation material policy, credits and crew refunds. Manual, group, repeat, per-yard and empire autoqueue share authority admission; command info reflects unreserved population. Actual resident losses after reservation can postpone embarkation without enabling overbooking. Update core regression assertions; Godot and ENet validation pending.

- v0.94.3: Right-click known neutral star with selected Colony issues existing automatic colonize order; Shift appends, explicit Move/Alt preserves movement. Use fog memory and actual star hit (including minimap); host revalidates unclaimed target on issue and execution. Active selected Colony shows dotted command line and star-sized white ring. Multi-selection retains per-hull contextual commands. Core and peer fixtures extended; runtime/UI/ENet pending.

- v0.94.2: Command info tracks unmet requirement lines separately from resource shortages; colony origin population line uses authoritative threshold for single and group shipyards, and production/warehouse/yard upgrade population gates are colored red independently of cost affordability. Tooltip signature includes gate state so color refreshes as population grows. Visual/runtime validation pending.

- v0.94.1: Start with explored (not live) space at three times the initial visible territory radius; seed authoritative star/field discovery and reconstruct opening fog memories once. The only ship-activity exclusion for Send Colony is an active colonization assignment; dispatch cancels retreat and ignores previous sector ownership. Neutral-star selection rings hug the drawn star. Visual, runtime and ENet validation pending.

- v0.94.0: Direct civilian navigation migration. Normal freighter, colony, miner delivery, evacuation and salvage routes retain destination only; miners fly from their actual position to a rock and back to a useful owned warehouse without field access-star stops. Resource staging and AI colony targeting use physical distance; scouts choose direct system objectives rather than lane neighbors. Retain endpoint permissions, dock range, cargo checks, integer route format and legacy map geometry for non-navigation consumers. Command line displays final intended destination (not obstacle detour). Verify direct travel, hostile exposure, docking, mining, old route fixtures, large fleets, asteroid detours and real peers; runtime pending. Remaining graph dependencies: discovery surveys, field access eligibility, tactical/sector proximity, territory geometry, and map generation. Review these separately; do not confuse them with physical steering.

- v0.91.9: Double the visual building territory kernel radius; halve map and minimap fill and contour opacity. Preserve cached fields, fog memory and simulation rules. Profile rebuild cost and verify overlapping claims visually; runtime/ENet pending. Larger kernels may touch up to four times as many texels per source during rebuilds; unchanged per-frame shader cost.

- v0.91.8: Stop pauses normal movement/automation for the existing arrival cooldown even if a behavior normally has zero cooldown; new orders or enabling automation override the pause. Emergency withdrawal remains higher priority. Wander uses per-hull idle-position anchors and nearby spatial groups rather than sector/star centers; held ships return directly to their captured coordinates. Remove Last seen labels while keeping remembered fog data. Remaining civilian/Explore routes still use legacy sectors. Host ship fields stop_until and wander_anchor are replicated with existing dictionaries and reset on orders; regression fixtures updated, runtime/ENet pending.

- v0.91.7: Discovered systems and fields remain selectable and render dimmed last-observed infrastructure, orbital positions and asteroid inventories when outside live vision; inspectors use cached data without additional labels. No hidden ship ghosts or live production/weapon effects; remembered neutral systems expose Send Colony using last-known eligibility and existing authoritative dispatch. Cache is client-only, clears on map/viewer change, no wire fields. Validate scout reveal/loss, hidden construction/mining/depletion, neutral colonize, re-reveal, selection, fog/minimap and peer rendering. Runtime and visual checks pending.

- v0.91.6: Colony ships recruit 25k crew and require 50k originating residents to enqueue and begin recruitment. Started construction can continue below 50k with sufficient remaining crew and yard operating reserve. Applies to player, AI, repeat orders and UI. Settlement transfers actual crew exactly, including planetless systems, with no free extra residents at founding. Regression fixtures updated; runtime and ENet pending.

- v0.91.2: Fix the reported _launch_to_rally Array-to-Array[int] runtime error from v0.91.1: _rally_path constructs one explicitly typed integer array on every return branch. Extend existing shipyard rally semantic fixture for same-system, remote and invalid endpoints, plus direct remote launch travel. Runtime/ENet validation pending.


- v0.90.1: Extract deterministic body generation, orbital position and system radius queries into system_geometry.gd; preserve EconomyRules facade, RNG order and canonical constants. Runtime/peer validation pending. Codex rules unchanged.

- v0.90.0 (visual presentation superseded by v0.90.2): Continuous bounded Voronoi influence map: stable system/field/highway-midpoint sites, cached polygons and shared borders, actual polygon adjacency spillover, matching minimap. Keep existing local tactical disks, point-order targeting and highway graph separate for this stage; broader selection/local combat/automated logistics migration pending; manual shortcuts require full-strength exclusively friendly/allied influence over the whole segment. No new replication fields. Validate map coverage, visuals/fog, boundary ties, route fallback on influence loss, combat/AI, solo/ENet and fleet performance. Runtime and visual checks pending.

- v0.89.66: Extract chat widgets, notice history/dedup, fade drawing, hit rectangles and scroll lifecycle into match_notice_ui.gd. Match retains keyboard/modal gating, camera jump, authority chat dispatch and tactical tracker. Preserve existing layout, cap, timings, color and command behavior. Codex unchanged; runtime/peer validation pending.

- v0.89.65: Extract local saved audio/camera preferences, config persistence and hotkey editor into match_settings.gd; preserve settings file, callbacks, widget creation order, conflicts and input gating. Match reads camera settings and retains menu lifecycle, key dispatch and music ownership. Codex verified unchanged; runtime/peer validation pending.

- v0.89.64: Right-align objective and lifetime CP headings with collapse controls on their left. Move combined personal notices, tactical warnings and all-chat above minimap, newest at bottom, ten-second fade when closed. Enter opens a translucent scrollable local history (250 messages); Enter sends chat, Esc closes, slash commands stay local. Debug-only /devmode, /help, /status, /speed and /clear share the panel; speed remains host/solo-only. Preserve clickable warning locations, no new RPC. Verify scrolling/focus, resize, fading/history dedup, alert navigation, debug/release and ENet. Runtime and visual checks pending.

- v0.89.63: Every completed objective grants exactly 1 CP in its category, regardless of completion order or ties. Keep first-finisher metadata solely for existing presentation/audio. Category headers show names only; Upgrade hover and lifetime scoreboard remain. Verify first/tied/later payouts, no repeat award, spending and ENet synchronization. Runtime/peer validation pending.

- v0.89.57: Extract construction queue flow, tile reconciliation, progress/blocker styling and job labels into construction_queue_view.gd. Match retains queue dictionaries, job icon callback, selection and cancellation dispatch. Runtime/peer validation pending.

- v0.89.51: F1–F4 shortcuts in a horizontal strip immediately right of control groups, 44px square rather than 60px, bottom aligned; unchanged actions and hotkeys. Visual/runtime validation pending.

- v0.89.49: Allow direct manual navigation within enclosed three-sector junctions using cached Delaunay faces of mutually overlapping sector disks; retain existing region boundaries, discovery restrictions and open-space rejection. General multi-region smoothing and autonomous miner anchor detours remain follow-ups. Runtime checks pending.

- v0.89.47: Diagnostics below Menu, horizontal common-scale simulation phase bars with exact values, separate network metrics; resident tax halved to 0.5% per year. Upkeep unchanged. Verify overlay fit and economy/peer checks. Runtime pending.

- v0.89.46: Raise first production-building upgrade gate to 30,000 local residents; retain quadratic target-level scaling (30k, 120k, 270k, 480k). Costs unchanged. Opening growth/food bootstrap and AI pacing require playtesting. Threshold assertions and affected fixtures adjusted; Codex derives the base dynamically. Runtime pending.

- v0.89.45: Production building population gates scale quadratically with target level: 5k, 20k, 45k, 80k, 125k. Supersedes v0.89.44 linear gates; costs unchanged. Updated threshold regression and Codex; runtime pending.

- v0.89.44: Diagnostics icon below logistics lens, remove legacy Perf toolbar; production building thresholds 5,000 local residents per target level (was 500). Show local population and precise queued/population blockers. Deposit availability unchanged; Codex derives thresholds from rules. Runtime validation pending.

- v0.89.43: Extract local control group storage, pruning, additive assignment and button refresh into control_group_manager.gd; match retains selection application, recall timing and layout. Runtime validation pending. No gameplay or Codex changes.

- v0.89.42: Menu and Codex at top left, year immediately after Codex, resource/credit/population tiles at top right. Control groups centered immediately above the middle selection panel. Center and right command panel backgrounds remain visible and block map input even when selection/actions are absent; contextual content remains conditional. Visual, parser and runtime checks pending.

- v0.89.41: Default Total Conquest Points to collapsed; place both compact +/− toggles directly after header text. Underline OBJECTIVES; keep it expanded by default and collapse independently, hiding category actions and moving scoreboard up. Client-local only. Visual and runtime checks pending.

- v0.89.40 extracts planet production and upgrade-delivery cargo pod rendering plus shared read-only production source/rate queries into planet_traffic_view.gd; match retains system draw ordering and inspector presentation. Preserve resource colors, stock bay geometry, animation timing and inspector query behavior. Runtime/import/peer checks pending; no gameplay or Codex changes.

- v0.89.39: Normalize Credits import UID and match script EOF to reported Godot editor output. Preserve import settings and gameplay; editor reopen verification pending. Avoid hand-authored noncanonical import UIDs and excess EOF blank lines.

- v0.89.38: Extract selected entity portrait, health/shield and weapon readouts, multi-ship grid/cache and shared selection tile styling into selection_inspector.gd. Preserve creation order, responsive grid dimensions, label reparenting, tile selection callbacks and shared health queries. Match retains selection state, focus and detail panels. Static source parity checked; Godot import/parser, visual and peer checks pending. No gameplay or Codex changes.

- v0.89.37: Extract logistics lens widget, toggle state, stock/population overlays, specialization badges and shipment arrows into logistics_view.gd. Preserve refresh/toggle order, existing team/discovery filters, route queries and shared celestial projection. The overlay still performs shipment route queries per redraw; benchmark before revising that path later. Static reverse-substitution parity checked; Godot import/parser, visual, peer and fleet validation pending. No gameplay or Codex changes.

- v0.89.36: Extract minimap geometry, pointer drag state, target hints and rendering into minimap_view.gd. Preserve coordinate clamping, hit priority, modal gating, command dispatch, follow cancellation and fog/territory/motion cache sharing. Match owns widget layout and recenter/redraw order. Static source parity checked; no player-facing or Codex changes. Godot import/parser, visual, peer and performance validation pending.

- v0.89.35: Extract formation preview, destination ghosts, target rings, command paths and shared intent drawing into order_view.gd. Preserve selection checks, authority query usage, draw order and route/target geometry; match retains drag state, order generation and dispatch. Existing private simulation query dependencies remain for later rules-interface cleanup. Static reverse-substitution parity checked; Godot import/parse, visual and peers pending. No gameplay or Codex changes.

- v0.89.34: Group station navigation in bottom-row columns 1–3: Select Shipyards, Build, Trade. Preserve 4×4 fixed grid, upgrade positions, hotkeys and disabled state; verify in play with and without Dyson unlock. Codex updated; runtime validation pending.

- v0.89.33: Extract station and shipyard geometry/art, construction, upgrade indicators, storage bays and colony conversion visual rendering into structure_view.gd. Station bay geometry stays single-source for production and cargo transfers. Preserve selection, visibility, detail thresholds, draw order and damage/shield display via existing callbacks. Reverse-substitution static parity checked (explicit default shield argument for Callable); no gameplay/Codex changes. Godot import, parse, visual, peers and fleet benchmarks pending.

- v0.89.32: Extract combat laser/blaster drawing, seeded destruction effects and cargo transfer animation history into world_effects.gd. Keep target/anchor queries, clocks and draw/flush order in match; preserve existing effect caps, seed reset, lazy scale queries after early exits and pose-direction update for miners. Static source parity checked; Godot import/parser, visual, peers and fleet benchmarks pending. No gameplay or Codex changes.

- v0.89.31: Extract celestial geometry/spacing and surface caches, planet detail fades, predicted orbital clock, star/planet/PDS art and asteroid mesh building into celestial_view.gd. Preserve seed invalidation, frame mesh retention, shared geometry for targeting/picking, projection formulas and draw order; match retains field/system visibility, overlays and production delivery choreography. Reverse-substitution static parity checked; no simulation/Codex changes. Godot unavailable locally; import, parse, visual, fleet benchmarks and peers pending.

- v0.89.30: Extract GPU MultiMesh instance queues/nodes, shader creation, texture and extent caches, capacity growth and buffer packing into world_render_batches.gd. Preserve node creation order, z-indices, per-frame reset, world flush before cargo transfers/formation and indicator flush afterward. Original method bodies and shader strings checked by reverse substitution; unchanged game rules/Codex. Godot import, parse, visuals, fleet benchmarks and peers pending; do not claim a performance improvement from extraction alone.

- v0.89.29: Extract ship interpolation, heading smoothing, thrust decay and pose cache into ship_motion_view.gd. Preserve revision/time-speed checks, frame-cache copy and reprojection, per-match lifetime, fallback and draw/update order. Network smoke still asserts render targets against authoritative snapshots/motion samples via a read-only position query. Callable projection/visibility overhead should be measured in fleet benchmarks; no intended simulation/transport/Codex changes. Static reverse-substitution parity checked; Godot import, parse, benchmark, visual and peer validation pending.

- v0.89.28: Extract resource/year/credit/population tiles, storage strips and local/global hover presentation into match_resource_hud.gd. Preserve shared delta helpers for the station inspector, widget factories and selection context, display formulas and snapshot access. Static reverse-substitution parity checked (explicit Callable return typing added); no gameplay or Codex changes. Godot import/parser, visual hover and peer checks pending.

- v0.89.27: Extract Empire fleet window, slider previews, diplomacy rows and war confirmation into match_empire_ui.gd, with explicit player/color/portrait/label dependencies. Keep widget parentage, dialog close/focus behavior and authority request signatures; match retains attack intent and handles modal input. Source parity and field references reviewed, no gameplay or Codex behavior change. Godot unavailable locally; import, parse, visual and multiplayer checks pending.

- v0.89.26: Extract conquest header/counter drawing, collapsed scoreboard state, reward dialog/cards and button layout/pulse into match_conquest_ui.gd. Match supplies explicit player/color/icon/viewport queries and retains overlay and chat/tactical notice rendering. Existing economy queries and request signatures retained; Codex unchanged. Reverse-substitution static parity and references checked; Godot import, parser, visual and peer validation pending.

- v0.89.25: Extract developer console, speed button state and Perf sampling/presentation into a per-match RefCounted module. Preserve widget factories, parent nodes, input/modal checks in match, debug/host restrictions, session metrics and refresh cadence; no simulation or Codex changes. Source parity checked after reversing dependency substitutions; verify Godot parsing/import, toggle input, host/guest diagnostics and release behavior in runtime.

- v0.89.24: Extract seven per-match audio history fields and snapshot-driven construction, objective, destruction, combat and service cue detection into match_audio_tracker.gd. Match supplies player, camera context, visibility and mixer; retains UI cues, lifecycle and existing invocation order. Reverse-transformation source parity checked; no simulation, network or Codex behavior changes. Godot import, parse, audible playback and peer validation pending.

- v0.89.21: Add shared Galactic Credits icon and color, use in HUD and cost/upkeep rows, retain plain GC units where no icon is appropriate. Review Codex economy, infrastructure, fleet, defense and controls against current rules; clarify net income, actual versus reference yield, local materials/empire credits, Dyson fee reduction and F1–F4. No authority changes. New SVG import metadata based on existing resource icon settings; Godot import, parse, visual and peer checks pending.

- v0.89.20: Simplify all shared production-building yield labels to the signed incremental t/yr value, omitting the 'now (X local)' suffix. Keep the reference rate, precision, resource icons and local-population calculation. Codex explanation remains accurate. Static review only; visual validation pending.

- v0.89.19: Repeated user screenshot shows whitespace-only changes to the README dependency diagram on project load. Committed file uses LF and space-aligned lines; replace diagram with equivalent unindented Markdown relationships. Likely editor indentation normalization; exact local cause and recurrence not independently verified. No runtime changes.

- v0.89.18: Move camera world center, zoom/follow state, pan, logarithmic zoom, projection and bounds-fitting math into camera_view.gd. Match supplies map/playfield geometry and retains selection tracking, input and redraw ordering. Shared scale constants have one owner. Preserve formulas and camera behavior; no Codex changes required. Godot, visual, performance and peer validation pending.

- v0.89.17: User reported wide hover panel and confusing crystal increments (28.4K empire population vs 17.9K Cyris). Confirmed rate already scales by local station population (farms by planetary labor); two-decimal display hides small increments. Use exact wing width, actual incremental rate/local population first and muted 10k reference second; preserve additional decimals below 0.1. No underlying balance changes. Godot/visual/peer validation pending.

- v0.89.16: Extract territory layer/shader, site/lane/influence textures and cache ownership, including friendly warning destinations, into territory_view.gd. Verify shader string byte-for-byte; preserve render ordering, graph/influence calls, fog binding and geometry formula. Match supplies camera, roster/colors and local player. No authoritative changes or Codex changes needed. Static review only; import, Godot parse, visual, benchmark and peer validation pending.

- v0.89.15: Extract live/explored cells, revision and fog image ownership plus map exterior fog drawing into fog_of_war.gd. Match retains camera transforms, territory shader binding and ship visibility query; minimap reads the same mask. Preserve revision components, colors, cell size, update semantics and per-match lifetime. No authority or network changes, Codex unchanged. Static review only; Godot/visual/performance/peer tests pending.

- v0.89.14: User screenshot confirmed full-height detail panel and duplicate cost popup. Replace content-sized PanelContainer with fixed Panel and non-fitting RichTextLabel; 55% deck height, 65% maximum, explicitly positioned flush above command wing and clipped. Inline hotkey, graphical costs/yields, compact adaptive font. All actual recipe-bearing buttons are command cards; remove native custom tooltip callback and obsolete fast-tooltip flag entirely. Correct live Trade threshold refresh that wrote native tooltip_text. Static review only; check narrow-window text overflow, visual anchoring and peer tests in Godot.

- v0.89.13: Extract authored hull outlines/panels, vertex conversions, freighter bay positions and four texture caches into hull_art.gd; match continues drawing and batching using the same geometry. Preserve per-match lifetime, cache keys, SVGs, scale values and shield classification. Static source/reference/indentation review; Godot parse, import, visual and peer checks pending. No Codex changes needed.

- v0.89.12: Extract hotkey registry, override loading, scope conflicts, button badges and dispatch. Match retains settings persistence, hotkey editor and keyboard routing; new module receives settings and card UI explicitly. Preserve registered IDs, scope order and visible/enabled dispatch checks. No player-facing change; Godot/visual/peer validation pending.

- v0.89.11: Extract nested TradeRange control into its own script with the same implementation, fields and committed signal. All match callers keep the existing typed preload alias; policy and authority dispatch remain unchanged. No Codex changes needed. Static source parity/indentation only; Godot import, parse, visual and peer checks pending.

- v0.89.10: Partition match initialization into 13 named builders; verify concatenated original statement bodies match baseline exactly, keeping callback wiring, child order and layout unchanged. Controller still owns widgets; later extract cohesive panels. No player-facing changes; Codex remains accurate. Godot/visual/peer validation pending.

- v0.89.9: Replace command hover timers and native popups with one mouse-transparent, right-wing-aligned information panel driven by hovered control and live hint/cost signature. Preserve separate non-command tooltips; add useful manual/auto order and navigation descriptions, positive cooldowns only, trade control hints. Review edge cases at narrow viewport and disabled buttons in Godot; runtime/visual/peer checks pending.

- v0.89.8: Extract ten shared command-card presentation methods (grid, slot, fill, face, level badge, hints, fast hover and icon texture/cache) into per-match command_card_ui.gd. Preserve exact layout, icon SVGs, mouse handling, native construction tooltip and existing hotkey registration/dispatch. No simulation or Codex rule change. Static indentation and reference checks only; Godot, import, visual and peer validation pending.

- v0.89.7: Move native construction cost tooltip widget and recipe/shortfall setup into cost_button.gd, and formatting plus read-only production/ship previews into ui_text.gd. Codex uses shared ship naming instead of its own mapping. Keep button hints, fast ordinary-command popup and selection dispatch unchanged. No rule changes. Static indentation/reference review only; actual Godot parsing, import stability, visual and peers pending.

- v0.89.6: Extract tactical notification tracking to a per-client RefCounted module; match retains hit rectangles, territory-derived friendly sectors, projection and navigation. Existing warning texts, ordering, cooldowns, sequence handling and visibility predicates retained. Split scan, wage/damage and rogue detection into separate functions. No simulation, RPC or Codex rule changes. Static review only; Godot, visual and ENet pending. New script UID assigned and tracked; import stability pending.

- v0.89.5: Replace ten hard-coded CI parser targets with tracked `.gd` discovery; local/CI share `tools/check_gdscript.py`, each script checked independently, nonzero exits, script diagnostics and timeouts fail validation. Preserve import, startup, core, real ENet checks and manual-only triggers. Godot and repo checkout unavailable locally; actual baseline remains pending.

- v0.89.4 code audit (v0.89.3 baseline): 11 production GDScript files, ~22.8k lines; match.gd 9,450 and economy_rules.gd 9,338 (~82%). Top-level functions: 386/449 respectively; no repeated top-level name in individual production files (not a scope/parser check). Largest spans: match _build_ui 476, _draw_map 396, economy _combat 442, step 287. Match calls 19 underscore-prefixed rule methods at 70 sites; 10 static economy cache/index variables warrant explicit lifecycle ownership. Economy tests _initialize spans ~1,732 lines. Repeated UI helper names differ in implementation and are candidates for review, not confirmed duplicates. Current CI has explicit parse targets and is manual-only. Source map and workflow now documented; staged extraction and parser baseline in TODO. No runtime changes or validation claims; checkout/Godot executable unavailable in this session.

- v0.89.3: Reported parser error in tactical alerts: rogue notification local collided with destruction event iterator. Rename only the rogue local; no gameplay or Codex changes. Godot parse and runtime validation pending.

- v0.89.2: Replace verbose economy previews with one resource-icon yield line per 10k residents (farm reference at 10k because labor is nonlinear) and current incremental yield; preserve farm food-capacity effect. Compact warehouse/housing/yard/PDS/upgrade effects; construction cards use only native custom tooltip rather than parallel timer pipeline. Production tiers require 500 residents × target level; warehouse tier requirements and yard staffing unchanged, no new gate on recovery housing. Remove old 100 t/yr planetary mineral cap and obsolete AI cap check, keep separate asteroid throughput limits and storage. Potential high-population economic acceleration and native tooltip delay need playtesting. Added threshold and uncapped-rate regression cases; runtime/peer/visual pending.

- v0.89.1: User reports Explore waits and Perf text under fog. Explore inherited the shared autocast deadline; give it duration zero and explicitly bypass shared deadlines for zero-duration modes. Preserve explicit orders and queued commands. Swap Wander with Repair/Trade slot so Explore sits directly left of Wander. Raise diagnostic label to z=5. Added tests for immediate dispatch and subsequent sector selection with pending cooldowns; real peer fixture checks Explore RPC/dispatch. Manual in-game validation pending.

- v0.89.0: Prolonged unpaid mobile hulls defect after 60 simulation years, deterministic 0.5% per global 10-year check. Convert in place to owner 0, clear orders/auto-service and inherited empire tech, retain position/ID/hull/cargo/crew/lifetime stats. Independent ships hold position and do not fight, claim territory, provide vision or count toward former empire; no faction or war added. Group notices by former owner with cumulative count and last position; click centers on last known position. Passive neutral hulls remain in world; no recovery or rogue faction AI yet. Monitor intermittent pay resets, neutral accumulation and AI auto-replacement loops before expanding. Legacy non-diplomacy tests do not generate rogues. Added isolated neutral hull and notice replication to real-peer fixture; execution pending.

- v0.88.1: Screenshot confirms expanding name label and autowrapping relation label leave status only a few pixels wide. Use nonwrapping status with intrinsic minimum width, clipped expanding name, flow action row and correctly placed section heading. No diplomacy logic or Codex rule changes. Visual validation pending.

- v0.88.0: Annual upkeep GC/hull: Scout 1, Harvester 3, Fighter 5, Freighter 8, Colony 10, Science 10 (provisional), Cruiser 15, Destroyer 35. Carrier not implemented. Stations and Warp Gates exempt; queued hulls not charged. Opening fleet 27 GC/year. Taxes precede maintenance, then construction. Civilian hulls first, stable fleet order within category, skip hulls whose full current-step wages cannot be paid. No debt or back-pay; first fully paid substep resets continuous arrears; consider intermittent-payment exploits before adding defection. Timestamp only present on unpaid ships, existing snapshots carry it. HUD net recurring income excludes construction and uses full scheduled upkeep even when unpaid; aggregate warning targets longest-unpaid own ship. No defection, market or trade changes. Linear fleet work; profile 10k hulls and test runtime/peer/UI.

- v0.87.0: Credit construction fee = ceil(0.5 × fixed reference value of effective recipe), minimum 1 GC; examples fighter 275, miner 550, colony 1,215. Fee paid at queue acceptance, not on completion. Material stock/cargo remains unchanged as a data model. Full electronic refund on voluntary cancellation, including ship salvage cancellations; compaction refunds difference; destruction forfeits fees. Prepay station conversion with colony ship to preserve stranded-colony recovery. Warp gate flat 1,000 GC instead of taxing antimatter's enormous market valuation. AI and automatic orders share enqueue guard; AI waits for funds rather than adding unnecessary extraction for a GC-only shortage. Pricing provisional; no upkeep or market. Legacy material fixtures explicitly funded; new tests use true treasury. Existing network infrastructure-cancel assertion updated to reflect direct material refund already implemented in v0.70.3. Runtime pending.

- v0.86.1: Screenshot confirms fog obscures the control group strip (default z=0 below fog z=2 and territory z=3). Assign HUD z=4; render static generated system names in a passive z=3 overlay, without revealing field types, stock, stations, ships or ownership. Remove duplicate original names/unknown-system question marks; preserve discovery logic. Validate readability, extreme zoom and peer rendering manually.

- v0.86.0: Implemented credit foundation only. Authority accrues 1% of start-of-substep resident population per simulated year in a single system pass (no fleet scan); 5,000 GC each at match initialization. Fractional balances carry through existing full/compact snapshots; no special currency RPCs. Current snapshots contain all empire balances, HUD shows local only; decide economy privacy before trade. No upkeep, market or rogue mechanics yet; construction fees added in v0.87.0. Tax depends on current resident ownership; no borrowing. Added regression cases; runtime and HUD validation pending.

- v0.85.3: User screenshot confirms parser error at `match.gd:3790`: removing `my_team` in v0.85.0 left the following `for` one tab too deep. Restore loop indentation without changing relationship semantics. Static indentation/delimiter scan of the eight recently modified GDScript files found no other malformed blocks; not a Godot parser pass. Runtime startup and peer validation pending. Codex unaffected.

- Currency and upkeep (v0.85.2 design discussion): user specified 5,000 initial GC and proposed annual tax of 1% of population plus mainly ship upkeep and a small chance of prolonged-unpaid ships going rogue with an explanatory notification. Recommend taxing residents only (15k starting residents = 150 GC/yr; 1 yr = 1 s at 1x), so credit fees and upkeep must absorb substantial recurring income. Provisional starting upkeep GC/yr: scout 1, miner 3, fighter 5, freighter 8, colony 10, cruiser 15, destroyer 35, carrier 60 (if available); ordinary structures initially exempt. Proposal: auto-pay essential civilian hulls first, track consecutive unpaid time per hull, warn at arrears, 60-year grace then 0.5% chance per unpaid hull per 10 simulation years; reset arrears on restored wages. A zero treasury alone is not delinquency if wages are covered by income. Use deterministic host-authoritative scheduling and clickable owner notifications; group floods at 10k hulls. Consider independent neutral rogue hulls, not forced transfer to rivals or automatic war; ownership, routing, fog, existing cargo, victory and recovery rules remain unresolved. Prevent deliberate debt exploits and AI replacement loops; tax, fee and upkeep numbers require playtesting. Currency foundation now implemented in v0.86.0; upkeep and construction pricing remain proposals.

- v0.85.1: AI diplomacy uses a bounded deterministic utility heuristic (not a solved equilibrium): 24 simulation-year cadence, 60-year opening before proactive declarations, up to two allies and two active wars for proactive expansion, power estimates from observed combat hulls/defenses with uncertainty floors, relative burden, nearby opportunities, common enemies and discounted potential ally intervention. Peace and alliance remain reciprocal, truce blocks declarations; no automatic alliance breakup. Estimates intentionally respect live fog/cloak; no long-term intelligence memory or opponent personality yet. Immediate host publication on treaty changes; schedule omitted from public snapshots. Strategic constants and AI-v-AI stalemates need playtesting; verify future forced Revelation disables strategic diplomacy. Runtime and ENet validation pending.

- v0.85.0: Activate bilateral diplomacy for every new session, irrespective of retained legacy team metadata. Lobby no longer offers fixed teams; old team request ignored. AI obeys wars and alliance permissions; strategic decisions added in v0.85.1. Territory suppression uses hostility; neutral approach no enemy warning; selection remains owned. Provisional conquest fallback: last surviving empire wins, no assumed alliance-wide victory; alternate/future Revelation outcomes unresolved. Network smoke starts neutral, explicitly sets fixture wars for existing combat checks, resets those fixture wars while paused for separate diplomatic lifecycle. Runtime and manual validation pending. Trade preference is saved but compensated settlement/gifts not implemented; Codex notes this.

- v0.84.3: Opt-in diplomacy UI reuses bounded Empire scroll. Only explicit attack targeting a neutral contact prompts war; contextual movement and autonomous weapons do not. Confirmed attack is immediate even if Shift held (queued variant remains open). Per-alliance buttons show local preference and tooltip effective consent; no trade settlement yet. Tests now extend real-peer legacy smoke with paused experimental alliance, permission, war, peace and truce stage. Cache includes opt-in mode so empty bilateral state cannot reuse legacy routes. No normal match activation or player-facing Codex change. Verify GUI dialog focus, remote rejection/ack, neutral transit and all remaining team assumptions before enabling.

- v0.84.2: Bilateral-mode civilian transit separates route access from station ownership; neutral/allied/truce nodes transit without free resource transfer. Automatic routes reject hostile waypoints and route cache compares authoritative diplomacy state. Confirmed attack authority validates stale target owner, visible contact and selected armed hulls before declaration; no implicit declaration through existing RPCs. Initial confirmed attack executes immediately; queued confirmation UX, in-flight colony return paths and peer/UI validation remain follow-up. No active-match rule change or Codex edit.

- v0.84.1: Migrate service authorization independently of alliance trade: no manual uncompensated cross-owner deposits in bilateral mode; internal logistics group IDs are owner IDs; direct alliance vision (including strategic discovery and detectable cloak), miner repair and repair-site eligibility use consent. Combat threat cache now groups by empire in bilateral mode and queries active hostility, not inequality. Legacy fixed-team matches unchanged; neutral transit routing and other team-based consumers still require migration. Runtime/ENet validation pending. No current Codex change because opt-in mode not activated.

- v0.84.0: First implementation slice uses opt-in `initialize_diplomacy`, unordered pair keys, legacy-compatible combat groups and reciprocal offers. Permissions require both allies' consent, repair is mandatory; breaking an alliance returns neutrality (provisional). Combat buckets, focus fire and pursuit recheck hostility; AI hostile target and blockade checks migrated. Existing matches deliberately retain legacy team logic until remaining route/threat/repair/fog/victory/lobby/UI/RPC consumers migrate. Verify real peers and 10k-fleet profiling; do not activate independently of trade authorization. No player-facing Codex change yet, existing match rules unchanged.

- Alliance logistics (v0.83.3): confirmed per-alliance vision and trade permissions default on, individually configurable; repair always on. No shared resource pools; fair compensated exchange except explicit gifts specifying amount, delivered physically by autonomous logistics from export-enabled stations. Existing `_choose_delivery` uses equal-team source/destination scans and `_civilian_route_cache` depends on team topology. Separate internal transfers, inter-empire paid shipments and explicit gift contracts; use direct relationship predicates, existing export reserves and import/storage constraints, outstanding quantity and in-transit reservations to avoid duplicate dispatch at scale. Confirmed: Galactic Credits with passive population-based taxes and a credit cost on all construction; Antimatter valuation about 50,000 GC/t (other reference values 1/2/8 for Organics/Metals/Crystals provisional). Confirmed: automatically fluctuating resource prices. Proposed single galactic reference market: periodically aggregate genuine exportable surplus and eligible unmet import demand per resource, smooth bounded price adjustments around the reference values, and drift to baseline with no activity. Consider a starting range of 0.5x–3x reference, a resource-specific minimum activity scale to avoid division by zero (especially Antimatter), and authoritative cached aggregates rather than per-freighter scans. Avoid using private stockpiles directly in public prices, counting gifts as paid demand or allowing canceled/fake reservations to manipulate prices. Proposal: lock price at shipment commitment, reserve buyer credits and settle per ton actually delivered, no credits for destroyed cargo, fixed construction labor fee or fraction of ordinary material value, initial treasury sufficient for opening build. Avoid market inflation/free-credit exploits and opening credit deadlock; choose tax rate, fees, refunds, pricing parameters, gift cancellation and whether neutral trade/gifts or gifts with allied trade disabled are allowed. Antimatter valuation should not blindly drive construction fees if used in a recipe. Treat toggles as bilateral consent, with neither ally able to force sharing. No implementation yet.

- Bilateral diplomacy (v0.83.2): user rejected fixed teams in favor of flexible mutual relationships and multi-sided wars. Model unordered empire pairs, not a transitive team union. Suggested four pair states (neutral, allied, war, truce), each with its own expiry/offers as needed; default neutrality. Proposal pending review: no automatic entry into an ally's war, mutual acceptance for alliance, allow either to leave, independent peace/truce; decide military aid and victory rules; see confirmed alliance permissions below. Migrate hostility, service, route safety, vision, territory, AI, lobby and conquest logic from team equality to explicit relationship predicates; preserve distinct per-player ownership and avoid treating an ally's ally as friendly by inference. Imposters clears alliances and forces war on every pair. No gameplay implementation yet.

- Diplomacy clarification (v0.83.1): Confirm deliberate attacks against neutral entities before declaring war. Ordinary movement and autonomous weapons never start war. `_command_at` currently turns contextual clicks on hostile entities into attack orders; `_hostile_hull` and `command_attack` currently use team hostility. Neutral entity targeting needs a separate explicit-attack confirmation path, with atomic authority validation and no declaration on ordinary movement or automatic fire. Revalidate target, owner, armed selection and current treaty before accepting; reject stale/queued attacks that would break a truce. Superseded by bilateral alliance/war design below; AI declaration policy remains open.

- v0.83.0: Conquest no longer deletes ships upon station loss. Every surviving owned ship or station keeps its empire viable; eliminated only when no such assets remain. Debug-build match console is now shared with chat (v0.89.64), supports /help, /clear, /status, /speed; no arbitrary evaluation or new RPC. Scenario command deferred until authoritative Revelation exists. Verify debug/release input, last-hull defeat and real multiplayer. Stationless AI behavior beyond existing recovery remains a potential design question.

- Revelation brainstorming (2026-11-20; proposals, not approved mechanics): 20 candidates — Ascension (empowered champion), Imposters (now agreed concept; queen survival, see below), Galactic Throne (election), Mirror War (alternate empires), Great Schism (competing patrons), Devourer (swarm), Custodians (machine nodes), Long Night (stellar evacuation), Sleeper (rift sealing), Great Impact (arcade interception), Labyrinth (changing routes), Temporal Fracture (sector time), Seed of Creation (shared world), Xenolinguists (first contact), Last Light (expedition), Arena (tournament), Great Hunt (roaming bosses), Black Market (syndicate), Replicator Plague (containment), Architects (civilization trials). Shared anomaly motifs should have multiple plausible interpretations; preserve actual consequences and prior investment regardless of eventual outcome. Suggested private discovery logs, intermittent public galactic news, branching expeditions and optional brief arcade challenges. Risks: scenario scope, deliberate escalation griefing, early elimination, role consent, neutral combat/treaty loopholes, hidden state in full snapshots and performance with 10k ships. Design/test each scenario before approving implementation.

- Imposters (Revelation 01): Proposed additional ambiguous clues include duplicate registrations, unscheduled colonists, unusually efficient crews, missing people returning, unexplained repairs, excess passengers, familiar distress signals and regenerative tissue. GNN may report population surveys or disappearances without explaining the outcome; shared clues also occur in other Revelations. Confirmed: each player gets one queen, all teams dissolve into free-for-all AI empire war, map fully revealed, no special AI behavior toward queens and no new docking mechanic. Confirmed further: 30-second choice with full vision, any existing own ship; only observable behavior identifies rival queens. Players may suggest a station attack through Empire, AI retains command. Confirmed further: additive +10% of base damage globally each minute (AI/queens/defenses), auto-assign an eligible own hull at selection timeout, global queen death announcements without location or killer. Proposed: visible common escalation timer, one advisory target per empire with normal AI defense priorities and no queue/control bypass; maintain ordinary automation to support camouflage. Still open: clock semantics, target preference and expiry, choice-period combat, normal abilities including cloak/carrier production, unarmed ships, AI rivals, simultaneous deaths, spectators and disconnects. Filter queen flags and control metadata from other peers even with global map visibility. The last queen's humorous monster transformation and universal asset transfer are user-defined; optional sandbox epilogue is a proposal. Keep scenario secret until reveal; validate atomic host-authoritative handoff, rejection of stale empire orders, exactly one winner and conservation of resources/assets during ownership transfer.

- Imposters readiness review (v0.82.6): economy_rules.gd `_hostile_hull`, `_ai_military_orders` and many routing/targeting checks currently use team inequality; centralize diplomacy and invalidate caches on relationship changes. `_ai_turn` and its scheduler already support empire takeover via `ai_players`, but must exclude queen from AI-directed orders without changing ordinary combat/service behavior. `update_match_outcome` currently eliminates stationless players, removes surviving hulls and pauses on conquest; scenario-specific outcome must override it while queens live. game_session.gd `_unit_orders_for` and other RPC handlers must gate direct commands by queen controller rather than ownership alone; keep private queen/scenario identifiers out of `_public_reward_snapshot`, full/delta/pose/recovery packets, inspector indicators and guest metadata. `_ship_hit` and defense/structure damage paths need a common escalation multiplier without mutating normal stats. match.gd `_update_fog` and Empire modal can be reused for full vision and station advice. Use a tilde development console for forced scenario commands once implemented; no standalone debug button. Shipless players skip queen selection. Risks to test: queued stale orders, loss of empire with queen alive, ship-transform abilities, AI/performance at full war, packet leaks, conservation on universal ownership transfer and simultaneous deaths. No runtime implementation yet.

- v0.82.2: Hidden Dyson button previously collapsed a GridContainer cell; reserve its slot with a visible wrapper. Visual verification pending.

- v0.82.1: Scout exploration and wandering are independent controls but mutually exclusive when enabled. Both may be off; switching to Wander cancels automatic exploration without clearing manual orders.

- v0.82.0: Explore uses adjacent graph destinations, recency and allied sector occupancy as a cheap separation heuristic; no all-pairs distance scans. Colony crew doubled to 80k, so starting economy/housing and AI expansion need playtesting.

- v0.81.0: Dyson costs and late Tech prerequisite provisional; use station storage expansion, one sphere per sector, no retroactive refunds or crew/work discounts. PDS remains defensive until core loss. Playtest siege strength and megastructure affordability.

- v0.80.4: Direct-flight migration allowed gaps between sectors; restore graph waypoints for manual travel and patrol fallback. Existing avoidance and autonomous pursuit require further boundary testing. Track cumulative category CP separately from spendable balances.

- v0.80.3: Reuse territory shader contours above fog with neutral tint in concealed cells; avoid a duplicate geometry pass. Scout sight increased 50%; logistics data restricted to friendly teams. Check rendering order and fog edge transitions.

- v0.80.2: User screenshot shows fog ending outside map and coarse edges. Cover viewport exterior explicitly, halve cell width and use linear filtering. Finer grid raises stamping work; profile before further resolution increases.

- v0.80.1: User reports shield glow obscures team colors; halve all shield stroke widths and soften core opacity. Visual validation pending.

- v0.80.0: Shared team sight cached as coarse raster; group hull sources by cell to avoid per-enemy scans. Client culling can reduce draw cost but authority still simulates and transmits full state. Strategic discovery separated to avoid breaking routing. Last-known structures, authority and packet filtering required for competitive fog.

- v0.79.3: User reports excessive Crystal scarcity. Raise station income 25%, Incubator base 50% from tiny baseline, and cut Crystal costs 20%; preserve differentiation and asteroid yields. Reassess pacing in play.

- v0.79.1: User reports inaudible menu synthesis. Low PCM amplitude compounded by -12 dB player gain and possible saved mute/zero volume; normalize samples, increase gain and expose shared Music toggle (removed in v0.79.2 at user request). Actual cause not confirmed by playback.

- v0.79.0: Synthesized audio now has layered transient/body/tail textures, deterministic variants and a cached original 40 s stereo menu ambient loop. Existing match music stays unchanged. Audition balance and measure first-open generation cost before further toolchain investment.

- v0.78.6: Structure hull durability halved, including reinforcement; existing station shield percentages unchanged on smaller hulls. Yards do not currently have their own shields. Reduce global shield recharge from 20% to 5%/s to make disengagement meaningful; playtest siege pacing.

- v0.78.5: Preserve fine low-count control using evenly spaced existing nonlinear milestones with piecewise interpolation. Label each milestone and allow all integer targets through 500. Verify label fit and high-count mouse precision in play.

- v0.78.4: Verified CP accumulation caused by timed objective replacement and draws with already-satisfied thresholds. Keep completed goal until CP reaches zero; skip satisfied tiers without credit, retain first-place two-point award. Check pacing when lifetime metrics rise faster than goal allocation. Combat-first drag boxes preserve existing Shift selections.

- v0.78.3: Public CP scoreboard replaces other-player conquest popups and sounds (including unique unlocks); now shows lifetime earned CP (v0.80.4). Stable color order and aligned numbers keep rows readable. Existing snapshots carry the totals; no extra traffic. v0.89.23 adds an inline collapse toggle to reduce visual clutter. Verify overlap, header alignment and row restoration at small resolutions and with eight players.

- v0.78.2: User reports oversized first Empire opening but normal second opening. Likely deferred minimum-size negotiation of freshly populated AcceptDialog; switch to an explicit bounded Window with an internal scrolling list and fixed header/footer. Verify first-open behavior in Godot; no simulation changes.

- v0.78.0–0.78.1: Finite conquest lists replaced with rankable research and deterministic repeat-tier IDs. Outputs/storage stack linearly, cost/armor efficiencies use positive diminishing-cost/damage denominators. Lifetime production measures actual stored or consumed output, not theoretical output or transfers; military investment counts base Metals of completed hulls. Arithmetic target increments are provisional; tune variety and pacing after playtests. Repeat ranks reuse the existing replicated reward array; consider compact counts if exceptionally long games warrant it.

- v0.77.3: Objective reward sounds should feel distinct from construction and alerts; short resolving bell arpeggios, layered longer first-place fanfare and silence for other-player events (v0.78.3). Coalesce same-snapshot rewards to strongest cue rather than stacking fanfares; audition and tune against music in-game.

- v0.77.2: Tactical warnings are client-side sampled from snapshots, use friendly-majority sector sites plus owned/allied station sites, and count moving visible combat hulls once per scan. Lane-only territory is not a separate warning destination. Real-time rate limits and spatial grouping suppress floods. Hull-shaped glow uses cached per-kind SVG batches; tiny overview dots remain unoutlined. Verify warnings and art with live play.

- v0.77.1: Screenshot confirmed six malformed Crystal recipe dictionaries from v0.76.0. Removed surplus braces without changing prices. Add delimiter balance checks to static review of scripted replacements; real Godot parsing still required. Notifications use one fixed left edge and sender color from authority; verify contrast and narrow layouts in-game.

- v0.77.0: Original procedural PCM fallback samples are intentionally temporary. World audio is snapshot-sampled, density-limited and centered on camera; quiet distant fights, reserved UI voices and explosion priority prevent overwhelming playback. Short one-shots use gain at emission; evaluate stereo panning, longer loops and exact weapon timing only if needed after playtesting. Replacement audio TODO added.

- v0.76.0: Fivefold Crystal cost increase is provisional; Laser Matrix is 4kt and third yard 3kt, requiring expanded capacity to fund. Station baseline remains under planetary blockade; Incubators contribute only 0.04 t/yr base. Check AI sourcing and late-game pacing. Public chat uses existing reliable authority RPC, separated round history and local receipt clock; verify long text and concurrent notices.

- v0.75.3: User observed empty Harvesters continuing beyond a freighter. Existing completed-handoff skip delayed work; remove skip for empty deliveries and clear stale autonomous idle routing, preserving manual movement and partial transfer budget. Stronger enabled Upgrade pulse and independent damaged-only bars reduce visual clutter. Verify actual reassignment and pulse in play.

- v0.75.2: Starter population reduced from 200k to 80k; smoother later tiers. Metals raised from 1kt (already below initial stock) to 3kt, requiring expansion/storage or enough cargo. Colony ship crews are 40k each, so the early population goal is similar in total people required. Food production and military goals retain existing thresholds; scout-only construction may substantially shorten the military goal. Compare real completion times before further tuning.

- v0.75.1: Shrink objective header controls to the text line height; compact square refresh and Upgrade label, balance next to category. Verify actual Godot minimum sizes in all states and arrow glyph legibility at native UI scale.

- v0.75.0: Objectives consolidated; initial military build five hulls and later kill/build thresholds provisional. Rerolls preserve lifetime metrics, exclude completed goals and require preceding tiers; Tech unlock after three Economic goals or first antimatter. Only ship-attributed enemy hull kills count (not station battery kills). Notifications use authority real-time clock, capped history and final two-second fade; verify narrower HUD and multiplayer cooldown timing.

- v0.74.0: Screenshot confirmed duplicate `background` declaration in `_build_ui`; rename conquest-specific locals. Unique claims are permanent for the match, even after elimination. Four selected unique rewards; Crystalline Synthesis is the additional economic exclusive. Tech may offer fewer than three cards after Warp Gates is claimed; expand pool later. Verify concurrent claims and confirmed zero-CP closure on live peers.

- v0.73.0: Scout cloak is exclusive and reuses the combat spatial index for detection. Verify detection transitions, enemy target loss, UI selection pruning, AI/influence effects and multiplayer. Full hull data still replicates; cloak is UI/gameplay concealment, not packet-level secrecy. Private CP draft payloads ride the existing snapshot RPC; verify compact/full recovery and packet visibility.

- v0.72.0: Warp Gates use stable combat IDs with immobile gate records; provisional one-per-owned-system placement, 10k HP, 180 approach range and 10 s per-ship cooldown. Verify remote motion interpolation/snap, target destruction and gate links, narrow command card, group behavior and AI. Runtime pending.

- v0.71.0: Screenshot showed excessively tall conquest dialog. Use explicit compact Window and scrolling content. Category points and reward pools split; Tech appears with science objective/balance. Shield and armor values provisional; validate costs, combat, health presentation and performance. Warp gates/cloak/carrier remain pending. Existing shared snapshot still contains other players' drafts; isolate private offers without multiplying large fleet snapshot encoding.

- v0.70.6: Screenshot showed single-selection shipyard portrait stuck at the top of a tall inspector. Center the shared portrait/HP group vertically; verify short and tall consoles manually.

- v0.70.4: User observed 2M and 200k population objectives simultaneously; advanced pool now excludes metrics with unfinished fixed tracks. Metals uses current holdings, not mining history; crew included in totals without changing food demand. Initial stock can immediately complete early Metals tiers; review thresholds if needed.

- v0.70.3: Infrastructure cancellations return prepaid resources directly, even during delivery; ship cancellations retain salvage. Verify refunds including storage overflow and shipyard compaction.

- v0.70.2: Empire target steps capped at 500 per type; no change to actual hull limits or scalability goals.

- v0.70.1: Grouped station build buttons now consider all selected stations rather than primary affordability/unlock; housing resolves per station. Existing authority validates each order. Runtime pending.

- v0.70.0: Empire targets now authority-owned. Periodic refill counts all live and queued hulls; paid orders remain on lowering target. Validate modal fit and interaction with manual/autobuild orders.

- v0.69.1: User clarified drawbacks are optional, not universal. Industry, agriculture, population and storage are pure benefits; Crystalline Synthesis retains +15% Metals demand provisionally. Verify balance and card text.

- v0.69.0: Advanced pool includes two antimatter, 20k Metals, 2M population and 12 sites; map size may make some milestones impossible. Science collection counts as processing. Pool exhaustion retains last completed advanced card; validate pacing and multiplayer.

- v0.68.0: Fixed objective tiers and authority clock for ten-second replacement; thresholds provisional. Final tiers remain until random advanced pool implemented. Antimatter collection already exists; processing semantics and gate transit unresolved. Runtime pending.

- v0.67.0: Five economic cards implemented as first playable pool; offers currently replicated in normal snapshots, AI picks first. Pros/cons use additive upkeep, not yet construction surcharges. Need private offers, public announcements, remaining rewards, runtime and ENet tests. v0.70.5 redraws on spend and handles pool exhaustion; with five rewards, repeat unowned cards are sometimes unavoidable. Verify narrow HUD fit and card layout manually.

- v0.66.4: Incubator base rate reduced 90%; asteroid extraction unchanged. Verify advanced construction pacing and AI economy.

- v0.66.3 superseded by v0.70.0–0.70.2: Empire targets are authoritative autoqueue settings capped at 500. Verify hotkey, modal focus and pulse readability.

- v0.66.2: Objective rows use inline right-aligned counters; Military replaces Conquest category. Upgrade modal now shows framed cards and current balance; verify visual fit and input.

- v0.66.1: User reports miners from Nyxaxis detouring through Nyxyra toward an asteroid field. Prefer viable current-system access per field before scoring remote alternatives; verify screenshot topology and runtime regression.

- v0.66.0: Competitive first-place CP bonus superseded by v0.89.63; every completion grants one point. Same-step ties share first-place presentation only. Public latest three achievements remain visible; check HUD clipping and match pacing. Population column uses sustainable capacity; verify readability. Reward drafting effects pending.

- v0.65.0: Objectives track distinct new colony sites, cumulative actual Metals extraction (planetary and asteroid), peak resident population; one point per personal completion pending competitive payout and reward drafting design. Validate multiplayer, public notification design, and default lens readability/performance. Grades use inherent resource factors (<0.5, <0.9, >=1.1, >=1.5); planetless marked poor for local planetary output.

- v0.64.63: Base habitation reduced from 5M to 500k; crowding penalty changed from 1-(1-f)^3 to f^3. Demographic target and HUD use the lower of farm support and habitation plus orbital capacity for aggregate display. Balance is provisional; verify crew supply and food-limited growth. Tests adjusted but runtime pending.

- v0.64.62: Global selection strip uses command-card icons and hotkey badges; F1/F3 select all owned stations/yards, F2 retains military selection and double-press focus. Verify small-window placement and runtime.

- v0.64.61: Mixed building types retain inactive groups while Tab switches command focus; grouped stations expose the card and ordinary station operations fan out. Active group drives existing highlights/control groups and primary station drives availability/trade; complete aggregate behavior and visual/runtime verification remain pending.

- v0.64.60: Box selection filters by local team, including prior selections on Shift-drag. Individual enemy inspection unchanged; manual verification pending.

- v0.64.59: User reports mixed fleet movement only moves focused hull type and selection rings cover HUD. Move/contextual orders and move formations now use all owned selected hulls; HUD panels sit above positive-Z GPU batches. Runtime and visual confirmation pending.

- v0.64.58: Frozen combat hull health uses packed float64 slots, with structure health and sparse damage dictionaries retained. Lethal-shot attribution reads the same starting HP; runtime and profiling pending.

- v0.64.57: Ordered target blocks hold packed IDs and positions for nearest-target loops, retaining exact bounds and traversal. Additional block storage trades memory for fewer hot dictionary reads; runtime and dense-fleet benchmark pending.

- v0.64.56: Attacker loop reads packed frozen positions, teams, sectors and prior targets through a single slot. Existing target dictionaries remain compatibility data, so this transitional stage adds position/team storage; measure before claiming performance gains. Runtime pending.

- v0.64.55: Combat previous target and sector fields now share frozen ID-to-slot indexing and typed arrays. Position and HP dictionaries remain authoritative for the combat pass; runtime and benchmark pending.

- v0.64.54: Operation sync reuses the live hull index; combat shallow-copies it to preserve frozen membership through simultaneous casualties. Dictionary copy cost versus insertion savings requires profiling; no packed authority migration yet. Runtime pending.

- v0.64.53: Operation dispatch reuses the live step hull index and indexes deployed membership once per group. No dispatch order or cohort changes. Runtime and profiling pending.

- v0.64.52: Single-hull order authorization uses the step index, queued follow validation builds only its target. Added regression for live positions, ownership and removal; not executed. Multi-hull order traversal unchanged.

- v0.64.51: Step-scoped stable-ID hull references accelerate single-target service queries without duplicating serialized state. Combat deaths, colony conversion and elimination erase indexed references; outside the step use live scans. Cross-step persistence, regression and measurement pending.

- v0.64.50: Single-target command validation and order destination queries avoid constructing the entire service reference dictionary. Still scans IDs without a persistent lifecycle index; live positions/ownership and full phase snapshots retained. Runtime and benchmark pending.

- v0.64.49: Reuse aligned combat cell coordinates during threat insertion and compare frozen routing signatures in place. Separate bucket lists remain; verify negative-coordinate boundaries and runtime before claiming savings.

- v0.64.48: Frozen salvage threat cells lazily cache hostile slots per querying team, eliminating repeated allied filtering in mixed cells. Extra cache memory scales with occupied queried cells and teams; benchmark net cost, runtime and parity pending.

- v0.64.47: Operation synchronization uses step-local membership sets for waves, deployed members and prior-group overlap. Avoids quadratic membership scans without changing identity or formation assignment; full incremental lifecycle and measured validation remain open.

- v0.64.46: Skip homogeneous friendly-only packed threat cells via lazy per-snapshot team classification; retain exact mixed-cell checks. Runtime and profiler pending.

- v0.64.45: Filter missile and pursuit candidates in one ordered pass, with distinct positive-team cache; preserve neutral targeting rules. Runtime and benchmark pending.

- v0.64.44: Use the same packed threat layout for survivor rebuilds, including casualty ticks; retain legacy-query fixture compatibility. Runtime and benchmark pending.

- v0.64.43: Combat-produced threat snapshot now uses packed position/team/ID arrays with slot-indexed cells. Legacy survivor rebuild remains supported. No authoritative state migration yet; runtime and net allocation/time benefit require measurement.

- v0.64.42: Combat shares a frozen ID-to-team lookup across hulls, structures and salvage threat construction, removing repeated nested owner/team lookups in hostile filtering. Not yet a packed array or unified grid. Runtime and benchmark pending.

- v0.64.41: Combat builds the frozen salvage threat snapshot alongside its own index. Post-combat reuse requires matching survivor count and exact team/routing/position signatures; fallback rebuild preserves safety. Still two bucket resolutions and a validation scan; profile total cost before claiming improvement. Runtime pending.

- v0.64.40: User explicitly deprioritized debugger errors and approved P1. Combat exports physical sector hints for armed hulls; salvage validates exact routing/position inputs after combat and ignores destroyed hulls. Separate threat cells remain; measure whether signature overhead offsets saved geometry queries. Runtime pending.

- v0.64.39: User reports approximately 5 FPS in an eight-player match at 5× as frame time rises. Self-time profiler highlights _salvage_threats, _combat, _hostile_bucket, _sync_operations, separation, service_targets and map/minimap/station drawing. Debugger shows 62 errors; details and causality unknown (earlier 61-error observation remains unresolved). Prioritize error triage, reproducible baseline, unified phase-aware world index and incremental packed state before further isolated tweaks. No measured speedup claimed.

- v0.64.38: Exact containment queries share a step-scoped cache on the immutable combat graph. Moved positions and different nodes use distinct keys; other graphs bypass the cache. Cache overhead versus geometry savings needs profiling.

- v0.64.37: Sector containment accepts points inside a conservative precomputed inner disk, accounting for maximum corner rounding. Exact boundary checks remain unchanged. Runtime parity and profiler pending.

- v0.64.36: Production loop reuses warehouse capacity, next-tier recipe and per-resource stock rather than repeated storage helper lookups. Population/rate calculations remain live and queue processing unchanged. Runtime and measured improvement pending.

- v0.64.35: Latest profiler highlights _work_planet, sector_limit, _sync_operations and combat. Yard selection no longer recounts the queue for every unpinned candidate or repeats eligibility calculations. Preserve per-yard live stock and crew checks; runtime and self-time benchmark pending. Screenshot timings were truncated.

- v0.64.34: Strategic AI uses per-player deadlines with eight stable phase slots. First turns remain immediate; the first repeat can occur sooner than four years before steady cadence. Strategy unchanged, timing and match balance require runtime verification.

- v0.64.33: Physical contact correction caches occupied cell bounds and skips distant neighbor buckets conservatively. Original pair order and exact checks retained. Overlapping occupied bounds still incur quadratic work; runtime and benchmark pending.

- v0.64.32: Separation and contact correction reject distant pairs before square roots; contact accumulators use packed vectors and touched flags with original first-touch order. No intentional cadence or movement changes; floating-point boundary parity and dense-swarm benchmark pending. Dense coincident pairs remain quadratic.

- v0.64.31: Active laser hull acquisition reuses valid in-range targets between staggered refreshes. A closer enemy may wait until the next refresh; explicit attack, guard and pursuit bypass reuse. Damage accounting unchanged. Runtime and dense-battle benchmark pending.

- v0.64.30: Idle combat acquisition retries at staggered 0.2-year intervals. Active engagements and explicit attacks bypass the timer; missile acquisition and damage/cooldown accounting unchanged. New contacts may wait one or two simulation steps. Runtime and benchmark pending.

- v0.64.29: Throttle only unsuccessful automatic Harvester repair searches; successful searches and explicit orders remain per-step. New damage may wait up to half a simulation year for idle repair acquisition. Runtime and benchmark pending.

- v0.64.28: Existing logistics retry periods now use five stable hull-ID phase slots. First retries may occur sooner within the original period; initial and reset searches remain immediate. Active movement and transfer unchanged. Runtime and synchronized-spike measurements pending.

- v0.64.27: Sector pursuit reuses ordered bounding blocks per team and sector within the combat snapshot. Existing guards, range and chase transitions are unchanged; worst-case overlapping blocks remain expensive. Runtime and benchmark pending.

- v0.64.26: Missile search uses cached ordered bounding blocks, retaining structure targets, positive-team hostility and focus-fire filters. Worst-case overlapping blocks remain expensive; runtime and benchmark pending.

- v0.64.25: Laser hull acquisition prunes contiguous 16-candidate blocks by bounding box while preserving original traversal and approximate ties. Benefit depends on spatial coherence of fleet order; worst-case overlap remains quadratic. Test parity and benchmark before wider adoption.

- v0.64.24: Shared hostile candidate buckets skip allied hulls in repeated laser, missile, defense and pursuit scans. Exact weapon checks and ordering retained. Dense opposing fleets still require nearest-target acceleration; runtime pending.

- v0.64.23: Automatic Harvester repairs query nearby damaged target buckets rather than all damaged entities. Preserve snapshot coordinates, actual PDS repair positions, tie order and live damage checks. Runtime and dense repair benchmark pending.

- v0.64.22: Withdrawal planning reuses owner/site safety results within each pass, avoiding repeated full-fleet hostile scans for wounded hulls. Live movement-time checks retained; runtime and mass-retreat profile pending.

- v0.64.21: User refocused scalability on simulation architecture. Miner handoffs query nearby same-owner freighter buckets rather than all owned freighters. Original order preserved by sorting local candidates; exact range and safety unchanged. Runtime and dense-hub benchmark pending.

- v0.64.20: User profiler highlights salvage center safety and 61 debugger errors (details unavailable). Cache center membership and local two-hop reachability; retain live eligibility checks. Profile before pursuing further changes; investigate debugger errors separately.

- v0.64.19: Combat and salvage grids share ordered bucket insertion, but retain separate snapshots and cell widths because their sampling phases differ. Idle pursuit now skips friendly-only sectors entirely. Dense enemy sectors still require exact nearest search; benchmark pending. No gameplay changes.

- v0.64.18: Local territory refresh caches unchanged hull position-to-region results by stable ID and graph identity; rebuild live totals, ownership, visibility and spillover every refresh. Moving hulls still resolve exactly. Full incremental aggregation and benchmark pending.

- v0.64.17: Asteroid field batching preserves unique silhouettes using cached triangulation and combined colored triangle meshes rather than per-rock textures. Mesh rebuilt on redraw; thin edges approximate old antialiasing. Benchmark CPU upload and visual quality before claiming improvement. No gameplay changes.

- v0.64.16: Health rectangles and procedural dashed selection rings use shared GPU batches. Full-health suppression and selection semantics unchanged; ring shader uses projected model scale, with GL compatibility and layering requiring visual validation. No Codex rule changes.

- v0.64.15: Territory shader inner sector clipping now reads static near-neighbor rows rather than rescanning all sites per pixel. Conservative cutoff and original order retained; floating-point boundary parity, deep zoom and shader runtime pending. Outer site/lane scans and influence recomputation remain.

- v0.64.14: Destruction sparks and detached outlines now share existing combat instance batches, with per-primitive viewport rejection. CPU retains drift/spin calculations. Visual layering and mass-destruction performance pending verification.

- v0.64.13: Cargo fill/background and halo batches preserve fractional fills, with detailed cargo hulls instanced except science. Reuse world interpolation within a frame/revision and reproject after camera movement; isolate mutable draw poses. GPU motion interpolation deferred until shared transforms can preserve picking, beams and cargo alignment. Runtime/visual/benchmark pending.

- v0.64.12: Combat effect geometry submitted as two GPU quad batches; exact existing times and endpoints retained, offscreen bounds rejected. Beam edges simplified, layering and GL buffer/shader behavior require runtime review. No simulation or Codex rule changes.

- v0.64.11: GPU canvas shader replaces per-hull exhaust polygons and CPU spark loops with one MultiMesh batch; retain acceleration-driven thrust, pause and zoom gating. Detailed cargo-free hulls now batch too. Exhaust visual approximation and layer ordering require manual review; GL shader compilation/runtime and performance unverified. No simulation changes.

- v0.64.10: Distant hulls use texture-grouped GPU instancing rather than separate canvas draw commands. Batches are children of the map canvas, so hulls may overlay some existing map effects/selection rectangle; verify visual layering and correct if necessary. Detailed cargo and science overlays retain existing path. No compute shaders or renderer switch. Runtime and draw-call measurements pending.

- v0.64.9: Reuse salvage sector-center threat results per team within the existing frozen threat snapshot. Ownership and discovery are deliberately not memoized (colony conversion can occur during movement). Arbitrary wreck/ship positions remain exact; benchmark and runtime pending.

- v0.64.8: User 5× profile reports unusually high idle predicate self-time. Introduce derived activity enum and reuse idle/engaged decisions in separation; no duplicated authoritative state or wire changes. Verify timing independently, avoid caching across job/combat mutations. Target 5× scaling as well as 1×; runtime measurements pending.

- v0.64.7: Camera follows arithmetic mean of surviving selected ship poses rather than bounds midpoint; an isolated ship has 1/N influence. Extremely distant stragglers can still shift the mean; monitor before considering robust trimming. No zoom change.

- v0.64.6: Combat already uses weapon-range cells but move-only ships redundantly scan every ship in their sector for hostile presence; compact sector/team presence removes that hot O(N²) path in crowded sectors. Remaining nearest-hostile whole-sector pursuit can still be quadratic under dense battles; profile before altering tactical priorities. Runtime and peer tests pending.

- v0.64.5: Static sector AABB grid avoids scanning all sectors for point membership and influence core lookup. Exact rounded containment, preferred-node and discovery filters remain; highway lookup unchanged. Compare grid and linear fixtures, measure profiler and headless workloads. Runtime pending.

- v0.64.4: Avoid rebuilding field topology signatures for the same map object; retain structural comparison for replacement snapshots. Same-object topology is assumed immutable during a match; future topology edits need explicit invalidation. Cache squared neighbor lengths and reject points outside the sector disk before radial clipping. Exact formula retained; runtime and profiler comparison pending.

- v0.64.3: User profiler Self view highlights sector_limit, combat and field-position reconstruction. Prioritize static sector/field geometry caching; compare identical workloads. Missing upgrade badge metadata was read before initialization; guard access explicitly. Runtime verification pending.

- v0.64.2: Mixed fleet command focus is client-local and cycles owned hull types without dropping selection. Commands including contextual movement apply to the active type; inspect usability and Tab focus handling in play.

- v0.64.1: Synthetic fleet stress harness reports timing distributions, deadline misses, phase costs and live hull counts. Dense battle casualties change workload over time; compare counts and identical seed/options. No measured baseline yet; graphical and ENet workloads remain separate.

- v0.63.1: Screenshot showed dangling/disconnected corridor lines. Previous union rim was masked by independent core/near-lane tests; replacement draws shared fill/rim contours for individual assigned regions. Additional lane overlap checks may increase GPU cost in corridor pixels; measure and carry into cached territory geometry roadmap. In-game appearance unverified.

- v0.63.0: Spillover uses uncapped direct totals (500 contributes 25 at 5%), never received influence. Check color readability at hubs with many strong neighbors; connected region adjacency does not jump over highway sections.

- v0.62.3: Fixed four-row shipyard deck uses blank slots for locked classes; mixed-level selections retain applicable upgrade buttons after unlocked ships. Check hotkeys and refresh on upgrade completion.

- v0.62.2: Long highways split into equal influence sections using center-to-center length (conservative cap; exposed sections can be shorter near sector cores). The cached layout leaves navigation untouched; verify seams and fog filtering visually.

- v0.62.0: Raw influence is normalized above 50; opposing player colors may blend toward gray even at full intensity. Check contested readability and performance on large fleets. Derived from snapshots; static geometry textures remain cached.

- v0.61.3: Formation ghosts reuse replicated order data without new state or per-hull route drawing. Check overlapping queued destinations and dense fleet readability.

- v0.61.2: Corridor junction smoothing is visual-only and slightly rounds the silhouette near intersections. Check whether the subtle visual margin affects edge clicks; minimap retains compact topology markers.

- v0.61.1: Removing star-hit exceptions makes overlapping objects selectable based on their actual art. Check dense layouts and minimap overlap at overview scale.

- v0.61.0: Lane outlines now follow real connections. Check corridor width/overlap at busy junctions and field access; route anchors remain metadata, not a physical midpoint boundary.

- v0.60.1: Scouts now join military fleets and pursue targets; observe whether their higher speed causes separation from attack waves.

- v0.60.0: Extended gap outlines evaluate nearest POI boundaries across the map; benchmark shader cost. Retreat is now opt-in even for armed Harvesters and AI; observe combat survival.

- v0.59.1: Higher HP with unchanged damage/repair rates lengthens engagements and repairs, especially station assaults. Neutral territory outlines expand shader coverage; profile large maps.

- v0.59.0: Fighter sustained damage falls from 18 to ~5.33 HP/s at 1×; watch combat pacing, AI waves and station assault balance. Blaster projectiles are cosmetic tracers of authoritative immediate damage, avoiding per-projectile replication.

- v0.58.10: Larger capital art preserves existing physical avoidance and combat ranges; observe visual overlap and consider size-aware formation spacing separately if needed.

- v0.58.9: AI capital investments favor home yards; monitor crystal imports and early defense pacing. Remote salvage uses safe two-hop waypoints and a sparse cell search; profile large wreck fields and watch for detours through gap space.

- v0.58.8: Explicit holds are immovable obstacles rather than repelling each other; verify close formation and post-repair return. Resource planet palettes retain subtle variation without masking dominant color.

- v0.58.7: Colony dispatch uses route distance and excludes held/busy ships; queued Hold/Stop act at their turn and later queued orders can supersede them. Inspect discoverability and queue display in playtests.

- v0.58.6: Exhaust derives from local motion revisions rather than adding replication fields; tune acceleration dead zone, fade and plume length in visual playtests, particularly for arrival corrections and guest packet loss.

- v0.58.5: Consolidated station shipyard controls use grouped selection and automatic free-port allocation. Check readability and group behavior as yards complete or are destroyed.

- v0.58.4: Idle repaired hulls remain stationary while beams operate; wander is deferred until all repairs resolve. Check crowded repair formations and balance with doubled throughput; passive regeneration unchanged.

- v0.58.3: Precise off-sector moves retain a routing anchor, not sector membership. Check gap combat, subsequent autonomous work, hold and repair detours during playtesting.

- v0.58.2: Harvesters with both modes enabled search a wider sector-local salvage radius; monitor travel time versus asteroid throughput and contention with freighters. Safety, cargo return and explicit orders retain precedence.

- v0.58.0: Three-year planetary upgrade deliveries use the existing queue and are not independently targetable; inspect pacing, arrival legibility and cancellation salvage position. Station remains free to fabricate the next job.

- v0.57.1: Cached per-kind/color hull textures and early viewport culling reduce draw work; benchmark before changing simulation. Dynamic cargo and effects remain separate.

- v0.57.0: Missile damage is resolved at launch; projectile trail is cosmetic. Playtest 1200 range, 12-second cooldown and capital costs; Destroyer needs upgraded warehouse.

- v0.56.12: Population bar now uses habitation ceiling rather than food equilibrium; food shortage may halt growth before the bar fills.

- v0.57.2: Planetary cargo capsules are quarter-size visual transfers, not combat hulls; check resource-color legibility at distant zoom.

- v0.56.10: Planet details share particle source allocation; absent matching colors use first-body fallback, and matching bodies divide output equally.

- v0.56.8: Separate command hint text from native tooltip_text; keep descendants mouse-transparent to avoid recursive hover popups. Verify in editor.

- v0.56.7: Planetary particle streams represent aggregate production, distributed over matching bodies (fallback first body). Watch raiding balance and visual clutter.

- v0.58.1: Group line is a direct intent indicator, not a navigable path. Individual route legs and queued connectors remain single-selection-only; inspect group line legibility with distant or split fleets.

- v0.56.5: Observe moving freighter handoffs and repeated depot replanning if receiver fills or leaves range.

- v0.56.4: Check yard upgrade icon legibility at tactical zoom, especially with concurrent yard and station jobs.

- v0.56.3: Previous new hull art did not match typed dictionary declaration. Explicit vector shapes and panel layers now present; inspect visual scale and large-hull overlap.

- v0.56.2: Compact star hit radius is bounded in screen pixels; check accessibility at extreme zoom and overlapping field outlines.

- v0.56.1: Verify faster tooltips do not obscure neighboring command cards; check long Roman numerals on repeated economy buildings.

- v0.56.0: Cruiser and Destroyer use stronger single-volley weapons and slower speeds as provisional balance. Assess capital ship pacing and Scout utility.

- v0.55.11: Baseline station defenses make expansions harder to rush; assess four-emitter upgraded station balance during contested matches.

- v0.55.10: Inactivity timer replaces first-load timer; monitor sparse miner arrivals and partial shipments. Manual unload remains available.

- v0.55.8: Twin repair beams represent existing per-hull repair throughput; monitor visual clutter and crowded station standoff. No shared repair capacity added.

- v0.55.7: Class-grouped yard card keeps unavailable hulls and upgrades visible to explain progression; verify captions at reduced UI scales.

- v0.55.6: Station hub shows one icon/bar per active production lane. At mid zoom, multiple concurrent jobs may be small; verify legibility. Stop cancels lane travel without teleporting; check subsequent autonomous routing from between sectors.

- v0.55.5: Cargo handled is pickup plus dropoff, not unique tonnes; farm production tracked separately and antimatter units excluded. Kill credit uses deterministic lethal-shot ordering for simultaneous fire. Larger transfer range may affect crowded docking and logistics throughput.

- v0.55.3: Escort uses existing follow protocol with guard intent; verify tether and pursuit behavior during fast target travel. Passive hull healing may change prolonged low-damage combat; check balance. Active Attack and Attack Move share the existing command button.

- v0.55.1: Recent same-link/resource records use the midpoint bay of transferred quantity; large transfers spanning multiple bays show a representative stream. Bounded 192-link history may omit effects in busy hubs. Profile snapshot overhead.

- v0.55.0: Medium-yard prerequisite may delay AI expansion; verify upgrade funding and colony timing.

- v0.54.3: Local avoidance examines at most 24 hulls per nearby grid cell and steers around the closest forward blocker. Dense swarms and shared endpoints can still overlap; profile at eight players and look for oscillation or traffic congestion. Fast unloading is limited by tick size, cargo and storage space.

- v0.54.2: Berth scoring favors clearance over shortest approach; very crowded stations may not have enough space for all hulls. Check jitter and throughput. Guard is a fighter-only sector defense with a chosen return point; verify edge pursuit and emergency repair behavior.

- v0.54.0: Collect Antimatter uses a dual-purpose icon (left target, right toggle); verify tooltip discoverability and mixed-fleet slot placement. Science holds remain non-unloadable pending antimatter usage design.

- v0.53.7: Passive handoff uses pre-movement positions; very fast opposing ships could cross transfer range between simulation ticks. Monitor logistics throughput and whether staged or moving receivers compete fairly.

- v0.53.6: Freighter 6 t/yr unloading follows its 3 t/yr salvage pickup rate; review throughput with 100 t holds and instantaneous warehouse loading. Sector pursuit can tie up fighters longer than the old three-year chase. Test dense fleet costs and boundary transitions.

- v0.53.5: Mild overlap is intentional; check contact jitter at mining/docking endpoints. Depot-facing staging leaves a 20% handoff margin; monitor miners on dispersed rocks and whether depot selection should account for multiple resources.

- v0.53.4: Local orbit prediction is capped at 0.6 real seconds to prevent drift on stalled snapshots; verify catch-up on lossy connections. Exhaust acceleration is estimated from received positions, so contact corrections and irregular sample timing may affect its intensity.

- v0.53.3: Exact station arrival and contact correction can conflict. Docking radius preserves physical delivery and avoids chasing a shared point; monitor very crowded docks and repeated export/redeposit when demand changes.

- v0.53.2: Larger distant ship markers improve readability but may obscure densely packed fleets; verify map click selection without changing world separation or station art.

- v0.53.1: Construction cancellation salvage is persistent to guarantee 100% recoverability. Monitor debris accumulation and salvage competition near busy yards; later-yard repricing still returns only the price difference directly.

- v0.53.0: Colony ship farming rate provisionally 5 t/yr (20 years per hold); watch food balance and idle fleet logistics. Auto-delivery pauses production while unloading; colonization transfers carried Organics.

- v0.52.0: Science vessels retain a full containment chamber at the Pulsar. Existing finite reservoir preserved; prototype price 900 Metals, 30 Organics, 2,000 crew, 15 years at level one. Review whether unlimited source, different costs or auto-collection controls are desired later.

- v0.51.10: Previous soft steering skipped many occupied endpoints; bounded post-movement spatial correction covers these. Watch crowded dock jitter, extreme-density residual overlaps, contact displacement versus speed budget, and high-speed interpolation.

- v0.51.9: New 10:1 hauling ratio supports on-site collectors. Monitor whether the unchanged five-year minimum mining stay and eight-year partial freight dispatch cause underfilled or inefficient trips with these capacities before retuning.

- v0.51.8: PDS service references previously placed repair at the star. Separate actual repair position from established combat range; use authoritative elapsed for planet rendering so repair aligns on all peers. Check snapshot-driven orbital smoothness and overview markers.

- v0.51.7: Three trade resources no longer need the former tall trade wing. Size it to actual content with a small expansion cap; check 100% checkbox text width, scroll and Return accessibility at minimum viewport.

- v0.51.6: Higher default import/export thresholds retain more local stock and may reduce trade opportunities until warehouses accumulate resources. Monitor early fleet utilization and existing AI-specific trade policies.

- v0.51.5: Loaded freighters should dock while blocked on storage. Check station congestion and retry behavior when all warehouses are full; single-unit order lines should remain readable at different zooms.

- v0.51.4: Shorten mining/salvage delays and eliminate repair cooldown; existing order/arrival timestamps are shared but durations vary by mode. Monitor automatic repair precedence after movement and early civilian job resumption.

- v0.51.3: Starter logistics ship supports the new resource-hauling loop immediately; monitor opening mineral throughput and AI production pacing before changing costs or fleet ratios.

- v0.51.2: Persist follow by hull ID rather than a sampled world point. Monitor spacing of large escort groups and tracking of moving targets through fields/lanes; same-speed ships may require time to catch up if they start well behind. Follow uses ordinary manual navigation and does not force a new movement speed.

- v0.51.1: Use cached soft local resource halos rather than global bloom; watch dense cargo bay readability and overdraw in large debris fields. Move field mining rules from checkbox section to stable bottom command-card row, keeping the existing authority and per-player policy.

- v0.51.0: Logistics idle resource staging turns miners into collectors and freighters into haulers. Existing 30 t logistics capacity is smaller than 60 t miner capacity; tune fleet ratios, 8-year partial dispatch, site selection and safety in play before adjusting capacity or adding more controls. Larger salvage sites use spatial-cell aggregation, so debris straddling a cell boundary can be missed.

- v0.50.3: Explicit Wander enable should skip its remaining cooldown rather than force the player to wait. Preserve other cooldowns and active orders. Four bottom slots suffice per hull; mixed miner/logistics selections require a fifth control just above.

- v0.50.2: Layered star circles looked diagrammatic; bounded shared textures provide granulation and soft coronal detail with inexpensive zoom-gated sparks. Check extreme zoom texture softness and first texture-generation cost. Fixed stale per-frame repair autocast border lookup left by v0.50.0 (manual Repair no longer owns an auto border).

- v0.50.1: At galaxy zoom, ships/structures benefit from up to 4× visual-only enlargement. Keep star selection precedence when orbital centers overlap; monitor fleet clutter and low-zoom detail cost in eight-player games. Station minimum radius remains 5 px to avoid multiplying an existing artificial floor.

- v0.50.0: Expose autonomous ship behavior via independent enabled borders and radial cooldowns rather than hidden wandering. Default modes preserve low-micro play; monitor manual mining completion, cargo retention and mixed selections. No change to defensive combat or emergency withdrawal.

- v0.49.2: Star targets should read as sector objectives rather than individual destination silhouettes. New authority-computed entry point is one world unit inside the incoming boundary; observe overlapping fleets and rounded shared boundaries. Keep free-space formations and explicit contextual actions unchanged.

- v0.49.1: User reported immediate post-move wandering prevents issuing Hold in time. Use a 20-year authoritative arrival deadline, not persistent hold or wall-clock time. Watch overlapping single-point arrivals during the grace period and civilian delay in resuming profitable jobs; explicit orders remain immediate. Verify guest poses/status and AI movement pacing.

- v0.49.0: Screenshot confirms Codex version label wrapping one character per line and stretching Close vertically. Use nonwrapping header labels and a centered compact button. Check actual header and scroll bounds; confirm hotkey editor stays bounded, and local preferences persist without sending network commands.

- v0.48.0: Standard SC2 action keys map to existing Solarchy button callbacks, with mnemonic bindings for unmatched production/structure actions. Check badge/icon overlap at minimum slot size, Escape priority and input isolation. F1 idle-worker selection, camera location shortcuts and further control-group variants are not implemented in this pass.

- v0.47.1: Compact command icons previously mixed thin line strokes, raw resource glyphs and ship portraits. Use solid silhouettes, deliberate negative space and secondary semantic accents; distinguish construction facility art from stock icons. Verify readability at minimum slot heights and against disabled/selected states before further stylization.

- v0.47.0: Edge scrolling uses a 12-pixel margin and pauses while mouse buttons are held to avoid inadvertent camera motion during selections, formations and UI drags. Check windowed focus transitions and bottom-console edge behavior in live play.

- v0.46.2: User screenshots showed the Codex extending beyond the screen and passive cells resembling buttons. Replace the content-sized AcceptDialog with a bounded exclusive Window and explicitly anchored layout; use a fixed article viewport and always-visible scrollbar. Verify in-game at 1152×648 and larger, including long population article and short-window navigation. Runtime/visual verification pending.

- v0.46.0: The Codex provides an in-match reference for otherwise hidden economy and control rules. Derive numeric examples directly from shared simulation constants; verify legibility and avoid stale prose when mechanics change. Opening the local guide should never pause a shared match.

- v0.45.3: Slower population and the new fixed food reserve reward local farming and delivered imports, but empty colonies with low farm output may take longer to replenish crews. Monitor colony timing, the existing 40k settler cost, AI expansion, food export settings, dependence on installed orbital populations and whether a 200 t target feels appropriate. Do not rebalance unrelated costs before playtesting.

- v0.45.2: Follow-up to v0.45.1: Return was placed in the shipyard action grid's second row, not at the bottom of the command card like the Build submenu. Move it into a separate bottom-aligned footer beneath the two-row action grid; preserve all action positions and selection-only behavior. Manual interaction verification remains pending.

- v0.45.0: The three-resource economy removes duplicate industrial bottlenecks. Basic hull construction is independent of crystal acquisition, while PDS, additional shipyards and Laser Matrix need Crystals. Removing costs without redistributing them preserves existing metal/crew/time gates but may accelerate production or change AI pacing. Metal Refinery now costs Organics, so food-poor colonies may need imports. Validate balance, exact seeded map differences, local recovery and actual multiplayer before marking complete.

A running log of potential issues, UX improvements and gameplay ideas noticed during development. These are observations and proposals, not approved tasks. Use stable identifiers; label verified issues versus hypotheses, and keep entries concise. Update or deduplicate existing entries. Once an idea is resolved, move the full entry into THOUGHTS_ARCHIVE.md with its outcome and evidence. Approved work belongs in TODO.md.

## Playtest and design observations

- Laigter preview color is baked from its preview lamps, not an emissive mask. If a hull needs permanent colored lamps independent of star direction, author a separate emission map rather than reusing `_v`.

- Rendered lighting fixture: the procedural probe falls below the usable-pixel threshold at some bearings. The same eight probe groups failed on v0.229.0 and the freighter art update; all other groups passed. Review probe sampling separately from hull material changes.

- REG-2 cutover follow-up: the Imperial capital now starts with one Large Shipyard, Agriculture and a Warehouse. Check crystal supply, market behavior and military reinforcement pacing across regional and nonregional maps before retiring remaining legacy resource paths.

- REG-2 module presentation to verify graphically: check status marker legibility against fog memory on dense maps and that a recalled module centers without changing map zoom.

- ENet verification after the Imperial opening expectation was corrected: the threaded and host-disconnect scenarios reached their intended checks and passed locally. The legacy normal scenario advanced into gameplay and still has several older command expectations, including station plating. Preserve scenario coverage while migrating its fixtures onto current operations.

- REG-2 station demographics: 750 base Pop leaves room to reach the 500-Pop Colony requirement. Test that 0.25 Food/s and +250 capacity per Habitation level make Agriculture and Habitation worthwhile on different station layouts. Watch whether established Imperial settlements remain above capacity too long while legacy production is still live.

- REG-2 balance to playtest: compare spending 2,500 Galactic Credits on Station Expansion with fleet investment. Check whether five-port stations make stacked Fortifications or Laboratories too strong; verify Fortification coverage against mobile enemies.

- v0.44.2 / T-014 follow-up: Repeated seeded planetary attributes now share an initial template, with per-snapshot full planet fallback on unexpected changes. Host AI wave scheduling and operation allocator counters are not consumed by guest UI; keep operations, AI roster, movement, and dynamic economy data. Half-float heading components reduce pose records from 24 to 20 bytes without reducing position or ID precision. Added exact planet reconstruction/fallback, compressed-size, heading error and live peer compact receipt checks. Godot runtime and bandwidth measurement pending.

- v0.44.1 / T-014 follow-up: Static map generation is immutable after creation except rock remaining inventory and removal on depletion. Send the authoritative initial template once, then encode ore differences against it (not chained deltas); full live map fallback for changed topology. Skip identical ship poses between periodic 1 Hz refreshes, preserving periodic reliable state and independent motion revisions. Added exact codec round-trip and real-peer compact-state checks. Measure payload/encode cost with dense fleets and late depletion; no gameplay or simulation time changes. Runtime validation pending.

- v0.44.0 / T-014 follow-up: User reports noticeable guest lag; screenshot shows 35 FPS, 25.42 ms simulation, 4.17 ms encoding and 30.2 KiB compressed state. Verified full reliable state was ACK-gated at 5 Hz, with fixed 200 ms render interpolation. Separate small revisioned 10 Hz unreliable pose batches from 2 Hz reliable state plus urgent command updates; retain authority and lifecycle snapshots. Adaptive render blending is an initial mitigation, not a timestamped jitter buffer. Measure real loss/jitter, bandwidth scaling, pause and dense combat before reducing state further; dynamic asteroid inventory is part of map state and cannot be treated as immutable geometry without splitting it.

- v0.43.8: Larger queue tiles improve recognition; small middle panels will need scrolling sooner when multiple rows wrap.

- v0.43.7: Large center panels no longer separate resource names from their figures across the entire panel; keep the compact width readable as stock values grow.

- v0.43.6: Center queue tile blocks within the remaining detail area; check long wrapped queues on small windows and maintain access by scrolling if needed.

- v0.43.5: Removing fighter holds simplifies combat and prevents salvage distraction; check that miners prefer nearby safe debris without monopolizing mining time. Tons are now displayed consistently without changing authoritative resource values; check large stockpile text at small resolutions before any balance rescaling.

- v0.43.4: Sequential station construction prevents buying parallel build time with a large stockpile. Check build-order pacing (including AI), repeat queue ordering and whether twice-range PDS makes nearby approaches overly costly. The shorter Trade wing may require scrolling at smaller resolutions.

- v0.43.3: Planetary defense combat references intentionally retain sector-star simulation positions; movement clicks now use rendered orbital coordinates. Review whether a future shared authoritative orbital model should also move combat/repair range origins to individual bodies. Camera focus now has a world-space source of truth; check apparent centering against the usable viewport (not the central star when a separate shipyard is selected).

- v0.43.2: Population-starved pinned jobs previously occupied active shipyard slots. Releasing them preserves queued investment and lets eligible work proceed; review prolonged colony-ship wait times with continuous cheap-hull production. Single-ship facing preview reuses the existing authority-validated arrival heading; ordinary idle flight may turn again after arrival.

- v0.43.1: Larger ore deposits extend useful mining lifetimes without increasing throughput; crystal scarcity is now a cap on initial tonnage, not on the number of rocks. Watch bootstrap crystal availability and prolonged salvage clutter. The Trade wing extends independently of the console footprint, preserving the existing camera and other HUD panels.

- v0.43.0: Civilian salvage search is conservative around hostile sectors/armed patrols, and idle collectors now finish gathering before normal logistics resumes. Check pickup versus mining/freight priority and crowded neutral lanes; minimap marker hit radius may warrant tuning in dense systems.

- v0.42.2: Removed fractional viewport stretch and saved UI scale, both possible sources of fuzzy tooltips. Pixel-aligned controls/font glyphs and native-size resource textures retain antialiasing without scaling the world camera. Check native-resolution HUD capacity on the smallest supported windows; OS/display compositor scaling remains external to the game.

- v0.42.1: The reported station screenshots place the hub at the center of the reserved map viewport, rather than the entire window; fallback to the rendered station position and preserve projection precision at extreme zoom. Recheck camera feel with the stepped console and tooltip readability near screen edges during play.

- v0.42.0: Removed AI's instant orbital housing bypass and timed previously quick warehouse/habitation jobs. Review construction pacing with limited colony materials; preserve prepaid refunds. Target rings deduplicate shared targets and follow interpolated ship/structure poses; check dense overlapping hulls and planet-detail transitions during play.

- v0.41.0: Stable physical shipyard ports are independent of compact production indices and price tiers; rebuilding a lost numbered port retains existing count-based prices. Station plating and matrix require larger warehouse capacity than the starter 2,000 t; review affordability, construction duration and defense strength during contested play. Old selection references still invalidate on shipyard-count changes for safety.

- v0.39.0: Exact rally convergence combined with persistent Hold Position caused crowding; release nearby hulls into idle formation flight or autonomous work. Check rally points at sector edges and very large fleets, and verify that empty console panels expose both map rendering and map input. Shared multiplayer speed changes are last-authoritative-request wins; assess player coordination during live matches.

- v0.36.3: Armed movement commands use the same gesture handler for either mouse button; the initiating button owns its release to avoid accidental orders during a two-button gesture. Check cancellation when releasing over the console (TODO phase 1).

- v0.36.2: Single-selection portraits reuse hull silhouette and panel geometry. The opening camera uses clipped sector extents rather than a fixed galaxy zoom. Check portrait width and camera framing on dense layouts and high UI scaling (TODO phase 1).

- v0.36.1: Shipyard command placement now preserves fixed spatial muscle memory across widths. Recheck compact caption legibility and command highlight/crosshair feedback in playtests (TODO phase 1).

### T-041 — Curved formation feedback and docking routes
- **Type:** UX/playtest risk.
- **Observation:** v0.36.0 places slots by arc length along the player's stroke; closely overlapping loops can place ships near each other, and station navigation offsets final lane endpoints from stars. Check dense curves and the visible station approach at multiple zooms.
- **Consider:** Review actual input feel before imposing additional spacing or simplifying the player's stroke.

### T-001 — Long routes may conflict with short matches
- **Type:** Gameplay/pacing hypothesis.
- **Observation:** The prototype's longest direct lane takes 100 game years at baseline speed; multileg journeys may consume a substantial portion of a 10–30 minute match at 1×.
- **Consider:** Measure time to first meaningful contact and reinforcement before changing speeds or map geometry. See TODO phase 7.

### T-002 — Make autonomous decisions legible
- **Type:** UX proposal.
- **Observation:** Direct fleet orders and autonomous repairs may leave players unsure why an operation diverts.
- **Consider:** Compact fleet state indicators and tooltips for rallying, travel, retreat, repair, and supply/resource bottlenecks. Avoid extra panel text. See TODO phases 1–2.

### T-003 — Retreat and formation feedback loops
- **Type:** Technical/gameplay risk, not a verified bug.
- **Observation:** Future moving combat and retreat behaviors could produce repeated disengagement/re-engagement or formation reshuffling.
- **Consider:** Stable membership/slot assignment and distinct withdrawal/rejoin conditions, with speed-bound and replicated-position tests. See TODO phase 1.

### T-004 — Early antimatter monopoly
- **Type:** Balance hypothesis.
- **Observation:** Concentrated antimatter deposits could give the first arrival an irreversible advantage if other economic strategies cannot contest production.
- **Consider:** Test whether processing investment, raids and later opportunities provide counterplay. Do not pick a solution before the victory loop is defined. See TODO phase 4.

### T-005 — Treaty loopholes
- **Type:** Design/authority risk.
- **Observation:** Future promissory notes may become unenforceable if direct commands bypass obligations.
- **Consider:** Authority-level restrictions on behavior across every relevant direct command path, including clear treatment of ongoing operations. See TODO phase 6.

### T-006 — Operation identity and retargeting
- **Type:** Technical/design risk.
- **Observation:** v0.10.0 preserves operation IDs on retargeting if an old group disappears and its members transfer to a new objective; splits and merges retain exact surviving groups first. Stable formation slots across these changes still need design and validation.
- **Consider:** Test complex splits/merges and membership churn before committing to formation-slot geometry. See TODO phase 1.

### T-008 — Orbiting combat and concentrated fleets
- **Type:** Gameplay/visual hypothesis.
- **Observation:** v0.10.1 uses a common orbit direction and a provisional preferred separation of 60% of laser range; dense fleets may overlap or repeatedly lose contacts when chasing fast targets.
- **Consider:** Inspect real battles before adding separation, target persistence or a turn-rate model; integrate stable formation slots with combat maneuvers without sacrificing speed bounds.

### T-011 — Population and industrial bottlenecks
- **Type:** Gameplay/balance hypothesis.
- **Observation:** Multi-resource ship costs make local Plastics, Textiles, Organics and Tech stock actual constraints. Baseline industrial outputs and population gates may make new colonies slow to develop, while Organics also supports residents. The former 200k Tech gate has been removed; building costs and reserve-production recovery remain provisional.
- **Consider:** Measure time to replenish twelve mixed hulls, evaluate trade throughput and whether AI needs more deliberate industrial investment. Preserve local logistics; do not silently grant free resources to colonies.
### T-009 — Pursuit speed and disengagement
- **Type:** Gameplay/balance hypothesis.
- **Observation:** Fighters and civilian hulls currently share the same maximum flight speed. A straight-line chase can maintain contact but cannot reliably catch a ship already pulling away. The three-year cap limits detours; targets still in range at expiry cannot immediately restart the same chase.
- **Consider:** Playtest escapes and interception before altering relative ship speeds or introducing retreat-specific movement; inspect pursuit and re-engagement near fleet objectives.

### T-012 — Full warehouses and construction refunds
- **Type:** Gameplay/UX balancing risk.
- **Observation:** Production and deliveries respect storage space; miners wait with undelivered cargo. Full refunds may temporarily place stock above capacity to avoid resource loss. No positive growth occurs in that state.
- **Consider:** Playtest warehouse prices and cargo bottlenecks; consider reserved refund capacity or a separate overflow mechanism if temporary refund overflow proves confusing.
- Integration note: v0.11.2 restored the pursuit duration constant omitted in the v0.11.1 economy integration. CI caught the parse failure.
### T-013 — Industrial labor ceiling
- **Type:** Balance hypothesis.
- **Observation:** Installed industrial capacity now supports 100k productive residents per level, while linear demand continues increasing. At level one, Tech/Textiles output reaches 5 units/year and demand catches up at 200k population (before economic bonuses).
- **Consider:** Playtest whether industry upgrades are timely and accessible, particularly for AI and colonies. Adjust provisional rates if stockouts routinely stall construction.

### T-014 — Snapshot pressure during lobby return
- **Type:** Verified eight-peer lobby-return timeouts; queue pressure is a hypothesis.
- **Observation:** Full reliable snapshots were broadcast after each order, including bursts from seven guests. v0.11.4 batches remote state at the fixed cadence and allows one unacknowledged snapshot per guest. Local authority UI remains immediate. Test guests explicitly leave after the lobby scene loads; headless peers are capped at 60 FPS to avoid CPU starvation on shared runners.
- **Consider:** Validate under eight real peers and future internet latency; inspect bandwidth and queue age on large fleets.

- v0.11.5 uses the Node-level rpc_id method to obtain send errors; the callable RPC shorthand returns void in Godot 4.7.2 (caught by CI).

### T-015 — Formation pacing and visual density
- **Type:** Prototype limitation.
- **Observation:** v0.12.0 assigns stable disk slots and steers each hull toward offset waypoints; shared lane pace and explicit cohesive travel anchors are not yet implemented. Route metadata advances at offset waypoints. Large groups compress spacing to stay within rally radius.
- **Consider:** Verify visual fleet silhouettes and actual cohesion on long routes and after combat; introduce shared pace only after measuring lagging/rejoining hull behavior. See TODO phase 1.

### T-016 — Withdrawal balance and safety
- **Type:** Provisional design / playtesting risk.
- **Observation:** Individual withdrawal at 46 HP and free repair at 10 HP/year at a safe owned shipyard. Hostile fighters within two laser ranges prevent repair. No new withdrawal without a safe reachable site. Retreating fighters remain vulnerable and can be pursued.
- **Consider:** Evaluate whether retreat reliably saves ships with equal opponent speed, and whether repair costs or fleet-wide withdrawal are needed. Verify recovered human and AI deployment in real battles.

### T-017 — More expensive hulls and shipyards
- **Type:** Balance hypothesis.
- **Observation:** Triple hull costs with unchanged home stocks reduce the opening budget to about four mixed hulls. Second and third shipyards require Crystals; third costs 6k Metals, requiring sustained construction draws or larger storage. First shipyard retains its inexpensive colony-entry recipe.
- **Consider:** Assess AI expansion and recovery, early player choices, and resource replenishment before changing starting inventory. v0.12.3 adds 3× per-level upgrade pricing; the higher repeat tiers can exceed warehouse inventory but gradual construction remains possible. Instant warehouse purchases fit their previous-tier capacity. One-time building prices triple independently, so purchase order does not affect them.

### T-018 — Shipyard construction order (superseded in v0.43.4)
- **Type:** Gameplay/UX hypothesis.
- **Observation:** v0.12.4 permits concurrent infrastructure construction; a later shipyard can reach full progress before an earlier one and waits for the preceding slot to complete. Cancelling an earlier slot retains the later job’s percentage at the cheaper recipe and refunds the difference.
- **Consider:** Concurrent station construction was removed in v0.43.4. Check retained queue progress and cancellation refunds when later jobs are shifted down a slot.

- v0.12.5 fixes a duplicate local variable name in the new regression fixture, caught by the mandatory parse check.

### T-019 — Crew and demographic pacing
- **Type:** Balance hypothesis.
- **Observation:** Ship construction consumes local population proportionally (fighter 10, logistics 20, miner 30, colony 1,000). Cancelled construction returns allocated population. A colony hull delivers its settlers. At least one resident remains to avoid irreversible zero-population growth.
- **Consider:** Measure expansion and repeated ship construction on small colonies. Crew values are provisional; no crew upkeep, transfer or automatic demobilization has been added.

### T-020 — Empire color readability and blocked construction
- **Type:** UX hypothesis.
- **Observation:** Empire colors are assigned independently of teams. The fixed eight-color palette prevents duplicates; allied territories can now have distinct color boundaries while combat still uses teams. Amber progress signals material or population starvation, including zero-progress hull orders.
- **Consider:** Playtest palette distinguishability and constrained layout at eight peers. If all eight colors are occupied, free-color changes are unavailable until another color becomes free; no swap mechanism yet. The v0.12.6 UI fixture failed after prior purchases and colony construction; v0.12.7 explicitly funds the later fighter scenario rather than weakening its assertions.

- v0.12.8 corrects the idle-progress typed array initialization and updates ENet territory checks to compare replicated owner palette indices instead of team numbers. These validation issues were caught in the v0.12.7 run.

### T-021 — Planetary defense strength and starting fleet pacing
- **Type:** Balance and visual hypothesis.
- **Observation:** All players start with three miners, two fighters and (v0.51.3) one logistics ship without reducing stocks or resident population. PDS installations each fire 36 damage once per year at basic fighter range; each successive planetary installation costs three times the preceding recipe. Build one at a time per system. The shared authoritative system waypoint is the range origin; at close zoom the beam originates at the corresponding decorative planet.
- **Consider:** Playtest attack waves against multiple defenses. PDS installations are not independently targetable or destructible yet; decide that along with conquest design. Check starter miners' resource throughput and PDS pacing.

- v0.13.1 corrects a duplicate fixture variable found during static review of the PDS test.

- v0.13.2 corrects the starter fleet test's shadowed home index, caught by Godot parsing.

### T-022 — Starter mining and shipyard staffing
- **Type:** Verified code restriction; balance hypothesis.
- **Observation:** Mining required owned field anchors, so starter miners could idle on generated maps. Neutral/friendly access and owned depot delivery added; slots require 500/5k/20k residents to operate.
- **Consider:** Playtest mining throughput, full warehouses, and colony staffing. Values provisional.

- v0.13.4 adds offline construction feedback and waiting-miner status, preserves disabled cancel controls even for empty shipyard slots, and avoids redundant per-chunk route calculations. Existing routes are not revalidated on territorial change; revisit once conquest is implemented. Fixed an outdated UI label assertion.

- v0.13.5: Both eight-peer runs timed out after entering the match; all other v0.13.4 checks passed. Cache neutral mining routes within each tick and limit idle search retries to twice/year. Added host-side progress diagnostics to identify any remaining verification stall without reducing assertions or changing timeouts. Performance cause is a hypothesis, not yet confirmed.

- v0.13.6: Eight-peer test still timed out. Replace dense mining route searches with sparse adjacency and cached single-source shortest-path trees; add time-control gate diagnostics. No assertion or timeout reductions.

### T-023 — Setup and resource display
- **Observation:** Solo defaults to four empires; eight occupied colors leave no free selection. Mass labels preserve numerical balance. v0.13.6 passed all checks including eight peers; sparse mining routing resolved the timeout.
- **Consider:** Review small-window layout and color swap UX.

### T-024 — Local flow visibility and shared mining access
- **Observation:** Empire total includes ship cargo; actual stock remains local until docking. Native tooltip text can remain cached while hovering. Custom persistent resource panel reports last-step actual flows per owned system rather than averaging. Nearby field connections are based on existing anchor distance and radius.
- **Consider:** Check hover scroll/layout with many colonies, delivery-rate spikes (annualized from one tick), and access distance after large map scaling. One-time instant purchases are not continuous flows. Visual layout needs playtesting.

- v0.13.10: corrected the tooltip construction-category formatter and early UI regression fixture reference during static review; v0.13.8 passed all mandatory checks.

- v0.13.11: the hover regression caught compact inventory rounding hiding a 1 t change. Exact quantities in the detailed hover now show two decimal places in tons; field inventory labels also use tons. v0.13.10 passed all multiplayer checks and the economy suite.

### T-025 — Maintain target input
- Finite targets are provisionally capped at 9,999. Validate snapshot-safe editing and unlimited-to-finite drag behavior; cancellation stops automatic replacement to prevent immediate requeue.

- v0.14.1 adds local hover detail and latest-step demographic and crew rates; verify constrained layouts and infinity dragging under snapshot latency.

- v0.14.2: fix maintain row wrapping by enforcing single-line labels and compact input dimensions; verify actual window rendering.

### T-026 — Large match performance
- v0.62.1: User approved the eight-phase scalability program in TODO.md (5,000 total ships target; 10,000 stretch). Source audit of v0.62.0: combat has spatial cells but dense cells and sector pursuit still scan many candidates per hull; repair, handoff and staging contain broader fleet scans; pose synchronization runs again from _ship_poses; territory shader iterates region geometry per pixel; reliable snapshots still include ship dictionaries and pose stream is 20 bytes at 10 Hz. These are code observations, not measured bottleneck rankings. Establish reproducible baselines first, then execute the prioritized roadmap; existing validation entries remain open.
- Cached static military graph and lazy destination-indexed Dijkstra trees retain existing tie breaking without transmitting caches. Sparse graph makes this a practical alternative to Floyd–Warshall; profile before prewarming every destination. Civilian paths still require ownership-sensitive invalidation.

- v0.14.4 adds asteroid off-screen culling and logistics capacity bars. Dense overlapping traffic indicators and shader spatial caching remain candidates for visual profiling.

- v0.14.5 caches immutable asteroid unit polygons by position and seed; depletion still scales the same polygon each frame. Ship snapshot synchronization now occurs on economy changes rather than repeated pose queries. Actual frame-time savings require profiling.

- v0.14.5 failed both normal ENet scenarios: render targets lagged the live host state between publications. v0.14.6 restores pose-time synchronization (no weakened checks), retains asteroid geometry caching, and adds ownership-sensitive persistent logistics route caching. Mining depot decisions remain tick-local.

- v0.14.7 caches a conservative occupancy tile mask when claims change. Empty tiles skip the per-site shader loop; occupied tiles retain the same full-resolution continuous distance calculations. Dense territories may limit savings; GPU profiler and visual comparison outstanding.

- v0.14.8: user reports five players at 5× without noticeable lag in basic gameplay. Added 10× stress control and persistent mining path trees; no change to simulation resolution. Snapshot static-data separation remains outstanding.

- v0.14.9 fixes outdated four-button assertion caught by normal ENet 10× tests; allows repeat upgrades before population gates and filters finite ship limit input to digits. Verify pasted text and drag interaction visually.

- v0.14.10 updates stale Tech repeat UI assertion and limits civilian stock access by import target. This is a per-step access ceiling, not a permanent reserved stock floor; evaluate sustained shortages and whether a stronger reserve is needed.

- v0.15.0: provisional habitation starting capacity 10M × system size factor, three doubling upgrades with tripling recipes. Food equilibrium remains separate. Check pacing and visual density of perimeter indicators.

- v0.15.1 moves cancellation beside active progress, including shipyard assignments; verify visual layout and matching job refunds.

- v0.15.2 removes current construction eligibility from finite target validation. Existing queue scheduling still enforces eligibility; test unavailable shipyards and non-home logistics targets.

- v0.15.3 replaces absent procedural deposits with low-yield deposits and bounds site production modifiers. Explicitly unbuilt production and asteroid depletion remain unchanged.

- v0.15.4 adds local optional Perf overlay with FPS, host simulation/encoding timing, compressed snapshot size and payload throughput. Throughput excludes protocol overhead; no extra replication. Actual benchmarks outstanding.

- v0.15.5 adds sorted stock-share segments to each resource storage strip; tiny shares may be subpixel, and names are hidden when they do not fit. The numeric holdings/rates and live hover remain intact.

- v0.15.6 adapts header height regression to the two-row HUD and adds population distribution without revealing capacity. Visual validation remains outstanding.

- v0.16.0 uses 30 work per economy building, tripling successive recipes, one pending per resource. Warehouse and habitation retain their distinct upgrade rules. Trade switches require multiplayer and UI regression verification.

- v0.16.1 corrects perimeter carets to align with actual planned approach/departure lanes. Dense multi-resource routes need visual spacing checks.

- v0.16.2 introduces orbital construction frame visuals and replicated health values. Orbit is presentation-only in this prototype; damage, destruction and physical launch integration remain outstanding.

- v0.16.3 simplifies single-system HUD strips, equalizes population tile sizing and clarifies the overpopulation penalty label. Visual verification remains outstanding.

- v0.16.4 adds physical miner stand-off and deterministic local particle visuals with fixed per-hull limits. GPU/CPU cost and appearance still require fleet-heavy playtesting.

- v0.16.5 includes the first shipyard price and work in the colony hull. The conversion is immediately operational subject to existing population staffing; visual morph lasts three game years. Full combat integration remains outstanding.

- v0.16.6 adds font-measured abbreviated system labels in resource and population strips; verify small-segment readability visually.

- v0.16.7 adds Q/E owned-system camera focus. Uses a provisional 27% viewport radius for framing; verify at varied window sizes.

- v0.16.8 enables persistent discovered-system labels at 65% opacity when unselected. Check wide-zoom readability and label overlap visually.

- v0.16.9 implements hostile fighter attacks on shipyards, destruction and physical launches. Provisional 95-unit orbit, stationary targets lower priority than ships, no refund for destroyed work. Validate combat, compacted slots, and visual performance.

- v0.16.10 fixes missing optional chunk radius in synthetic mining fixtures and tests the stand-off distance instead of exact asteroid-center arrival. Extraction and delivery assertions remain intact.

- v0.16.12 derives the solo colony construction test window from recipe work and shipyard speed, checks the conversion, and exits promptly on failed assertions.

- v0.16.14 fixes HUD clearing with an empty state and updates map-view smoke assertions for bidirectional handle pushing and timed repeatable building cancellation. Earlier assertions expected superseded instant purchases and clamped handles.

- v0.16.15 updates the map-view colony fixture for the revised recipe and makes its assertions fail promptly. Existing assertions remain mandatory.

- v0.16.16 makes shipyard progress bars continuous rather than quantized and checks both authoritative and displayed work fractions across cancellation/compaction. CI required.

- v0.16.17 uses window content scale for compact UI (also affects map rendering); verify camera and modal sizing at all scales. Music bus is ready for future assets; existing upgrade effect uses SFX. Future shipyard rows hidden while existing concurrent orders remain supported by authority.

- v0.16.18 explicitly publishes the authoritative state before comparing shipyard work fractions in the map smoke test; retains the equality and cancellation checks and adds mismatch diagnostics. v0.16.17 passed all ENet scenarios but failed this assertion; root cause not yet verified.

- v0.16.19 extracts named map smoke scenarios with per-scenario failure messages and pass logs. Shared state and order are preserved to avoid changing test semantics; fully independent fixtures remain a follow-up. CI required.

- v0.16.20: User explicitly retired presentation-specific automated UI tests. Deleted the monolithic map smoke script and its UID after v0.16.19 introduced an out-of-scope mouse variable; retain parsing, startup, simulation, solo and ENet checks. Visual/map interaction coverage is manual; review direct rules coverage when adding gameplay features. No UI behavior changed in this commit.

- v0.16.21 extracts shared cohort dispatch while preserving distinct objective selection and wave completion rules. Existing simulation fixtures exercise both paths; visual playtesting and unified persistent lifecycle remain outstanding.

- v0.16.23 adds guarded documentation-only PR validation via skip-ci-docs. Main pushes still run full validation; the workflow change itself is not eligible for the shortcut.

- v0.16.24 fixes wrapping in match audio settings by using non-wrapping labels, minimum column widths and compact vertically centered controls. Manual verification at all UI scales remains outstanding.

- v0.16.25 introduces a right-hand solo setup settings panel with optional integer map seed (random by default), aligned roster columns and bottom-right Start Match. Verify constrained widths manually; existing solo and multiplayer tests remain mandatory.

- v0.16.26 exposes operation lifecycle membership for future policy feedback; no UI changes. Validation pending.

- v0.16.27: scope-select multiplayer matrix for presentation-only PRs; cache imported assets while retaining imports and metadata checks. Main pushes remain full coverage until safe identical-tree validation reuse is implemented. Measure actual CI savings before further changes.

- v0.16.28 replaces routine eight-peer ENet with three peers while retaining the eight-peer scenario on manual workflow dispatch. This reduces concurrent peer load but does not prove eight-player scalability on every PR.

- v0.16.29 fixes AI operation fragmentation when a member temporarily changes destination. Wave completion and regroup policy are unchanged; test covers retreat snapshot identity. Validation pending.

- v0.16.30 retains AI attack operation identity across successive cohorts without changing wave size or strategy. Regression exercises completion, return and relaunch. Formation slot continuity across an entirely empty wave is not guaranteed.

- v0.16.31 moves shared construction progress into the action row; economy repeat uses existing escalating building recipes and stops capped instant upgrades at level 3. Visual verification remains outstanding.

- v0.16.32 doubles the housing growth penalty at a given population below the new 5-million baseline ceiling. Food and demographic momentum remain independent; no hard population deletion or production penalty introduced.

- v0.16.33 increases crew costs using existing proportional construction deductions and refunds. Starting granted fleets and 10k home population unchanged; colony expansion now requires substantial demographic growth. Adjusted construction fixtures to supply people; food and early AI pacing need playtesting.

- v0.16.34 differentiates basic hull crew costs; logistics ships now consume 20% of initial home population if built before growth. Playtest early trade viability.

- v0.16.35 anchors system names to the drawn star radius instead of the full orbital extent. Check overlap with orbiting bodies and ships during manual zoom testing.

- v0.16.36: PR #79 failed economy repeat rotation with larger crews and timed out normal ENet checks. Fund population/materials in construction-specific fixtures; avoid AI saving indefinitely for a colony ship when food capacity cannot support it. Fix economy automatic building enqueue kind. Keep all assertions. Record agreed policy design in TODO before implementation.

- v0.16.37: three-peer regression timed out while two-peer passed. Record independently observed replicated command conditions across snapshots rather than requiring simultaneous transient queue states; retain final cancellation and shipyard count checks. Log missing condition IDs to isolate remaining failures.

- v0.16.38: all ENet cases passed on v0.16.37; economy assertion at second AI neutral colony hung the process. Fund mature AI expansion test explicitly and prevent secondary colony orders from consuming populations below crew requirements. CI unit scripts fail on script errors and have a 90-second hard bound; no removal of gameplay assertions. Actual opening AI balance remains a playtest concern.

- v0.17.0: initial policy definitions are intentionally inert with respect to fleet dispatch and economic output until the interface and behavior are wired. Warmup uses simulation elapsed time. Validate normalization upon equip/remove and invalidate targets during ownership changes in the integration stage.

- v0.17.1: card strip uses clipped bottom-edge buttons and a modal drop target with click fallback. Verify scaling, keyboard focus, right-panel overlap and drag experience manually. Policy allocation currently remains separate from fleet orders.

- v0.17.2: warming/targetless military policy shares rally at home; manual POI allocation retained when no military card is equipped. Existing allocator rounds target percentages before ship quotas; inspect small fleet rounding and overlapping targets. AI retains legacy orders.

- v0.17.3: provisional +20% manufactured output/farm output and -15% non-food consumption. Expansion dispatches existing colony hulls, does not enqueue duplicate autonomous builds. Verify compact card catalog at high UI scale and expansion under competing claims.

- v0.17.4: screenshot showed clipped titles, overlapping time controls and two simultaneous right panels. Use visible compact headers, opaque contextual inspector replacing regular right panel, and a centered in-scene picker permitting direct slot drops. Verify at all UI scales; no visual tests run locally.

- v0.17.5: core regression on PR #82 encountered a legacy fixture without explicit hull kind during the expansion scan. Skip scanning when no empire has Expansion active and retain the default logistics hull kind. CI preserves up to eight diagnostic lines after script errors before terminating, subject to the existing timeout.

- v0.17.9: zone painting currently assigns system nodes within the brush and computes connected components using map lanes; visual continuous territory geometry and stable allocation inheritance when components merge/split need improvement. Check that repeated editor rebuilds do not interrupt slider interaction, and validate authority rejection of overcommitted allocations in ENet tests. No Godot executable was available in the editing environment; do not merge without CI.

- v0.17.14: User screenshot confirmed policy brush produced no visible paint and Shipyards/Economy tabs remained during draft. Fixed visible world-space brush marks and inspector refresh visibility. Follow-up: fully geographic zone semantics (not merely selected system nodes), connectivity/merge-split allocation persistence and manual UI verification.

- v0.17.15: Geometry is now derived from overlapping brush stamps and targets inside each component. Persisting actual paint masks with committed policies and ensuring map overlays are visually consistent after commit remain follow-up UX tasks. The current GPU mask caps each draft at 128 stamps; consider a texture-backed mask for larger regions.

- v0.17.16: User screenshots revealed policy zone mask drift under zoom. Render shader now compares world-space stamps against inverse-projected pixels, with explicit refresh when zooming. Check under pan and UI scaling too.

- v0.17.26: Reported invasion forces not moving; likely minimum-three cohort rule deadlocked small per-POI allocations even with warmup complete. Explicit human zone orders now rally up to three available assigned ships rather than requiring three regardless of quota. Existing AI and legacy rally rules stay unchanged. Lasso eliminates stamp limit and stale erase indices; manual interaction and actual deployment observations still needed.

- v0.17.28: Idle groups use deterministic local V formations with a shared rotating anchor inside rally range. Membership can change on new orders or casualties; bounded movement rather than teleporting handles reassignment. Check visual cohesion and crowding with large stationed fleets.

- v0.17.29: AI threat heuristic is deliberately simple: nearby hostile fighters trigger a prioritized owned-system guard order, with coarse fleet-size thresholds to preserve attack cohorts. Potential oscillation near the threat radius and distant colonies competing for protection need playtesting. Reweighting a stable objective preserves invasion warmup.

- v0.17.30: Conquest changes local ownership, and civilian routes may already be in flight through newly hostile systems. Prevent hostile loading/unloading immediately; planned-route evacuation and rerouting, last-home recovery, and PDS resistance balance need review. Capture timing/coalition tie-break are provisional.

- v0.17.31: Fixed hostile civilian route endpoints on capture and made PDS destroyable. Evacuation prefers a reachable friendly destination using either end of the current lane; disconnected civilian hulls may remain stranded until territory changes. PDS HP and repair-loss behavior need playtesting. No automatic elimination of surviving ships or colonies; decide win/loss with match objective.

- v0.17.32: Exiled empires can settle neutral systems with colony ships; elimination disbands other hulls when no recovery is possible. A surviving colony ship may prolong a losing position, particularly with obstructed or long routes. Review playtest pacing and result UI before finalizing rules.

- v0.17.33: Reuse innermost existing field geometry for one (1–2 players) or two (3–8 players) finite raw-antimatter deposits. Check seed fairness, depletion and raw storage saturation before balancing processing and victory. Extraction is initially opt-in so existing opening economy is not automatically diverted; AI extraction policy awaits the objective design.

- v0.17.34: Godot's convert-indent-on-save setting was rewriting space-indented scripts into tabs on the user's machine. Standardize on Godot's native tabs and enforce the format with the gate; check that whitespace-normalized script/shader diffs are empty.

- v0.17.35: Wider sector patrols can pull idle fighters beyond the rally and capture radius. Keep pending rally, hostile-system occupation and contested-sector groups compact; defenders physically patrolling the same sector contest conquest. Verify visual patrol paths and response times at different zooms.

- v0.17.36: Fixed-resource bay coloring implied a cargo allocation limit that did not exist. Pack the displayed bays by actual tonnage, including single-resource full loads. A free starting home PDS strengthens early defense without spending stock; validate rush balance before changing combat values.

- v0.19.0: Hold and control groups supplement direct POI orders. Manually verify selection at dense zoom, mixed groups, right-click destinations, hold and mid-flight retargeting. Free-flight and explicit attack targeting are not implemented. The opening benchmark uses allied AIs and coarse one-year ticks: three seeds reached six worlds and 12–15 fighters at year 360, versus three worlds and 3–6 fighters in v0.18.0. Food-equilibrium bottlenecks and premature crew allocation were addressed; actual contested matches, isolated colonies, upper warehouse tiers and recovery after losses require further playtests.

- v0.20.0: Upfront material costs eliminate partly funded construction; repeat/maintain requests wait outside the queue. High-tier exponential shipyard/PDS recipes can exceed maximum warehouse capacity; review progression and cap/recipe choices before changing balance. Verify opening tempo, affordability feedback and material-flow spikes. Mining assignment intentionally respects field resource permissions and five-year mining stay; validate mixed selection, rock hit-testing, retargeting and depletion fallback in play. Explicit hostile-target commands remain a follow-up. No local Godot executable; CI required.

- v0.20.1: Theoretical local resource deltas expose production surplus at full storage and deficits at zero stock, instead of presenting capacity/consumption-limited rates as expected growth. Actual flow detail remains available on hover. Check sign readability, narrow columns and full/empty warehouses manually; small magnitudes rounding to 0.0 use neutral white. No economic behavior change.

- v0.20.2: The global resource HUD uses the sum of owned-system theoretical deltas, matching the local rows rather than rolling holdings changes. One-off purchases and variable external cargo flows are intentionally omitted from the forecast and remain in actual breakdowns; population rates unchanged. Verify top-bar widths and sign colors manually.

- v0.20.3: Collapsed cards now expose the cost and nominal duration before ordering. Actual completion can vary with queue position, assigned yard and crew/population availability. Verify grid height and readability at all UI scales, including the left shipyard stack; no rule changes or local visual verification.

- v0.20.4: User reported ~3 FPS at year 1170 / 10×, screenshot sim 281.20 ms, encode 0 ms. The authority batches ten 0.1-year steps on the main thread per 0.1-second timer callback. Remove unused rolling-resource sampling and reuse checked civilian route topology throughout each substep; route cache invalidation replaces the object so temporary evacuation topology cannot corrupt an existing substep cache. Add local phase diagnostics. Hypotheses: idle freighters scan every source/destination pair per step, miner searches revisit fields/anchors/depots/chunks, retreat repair searches scan many ships, and exploration res surveys all owned planets every step. Measure before changing scheduling or fleet behavior; no local FPS benchmark yet.

- v0.20.5: Put timing details on the Perf button tooltip rather than the mouse-transparent overlay so the map retains normal input.

- v0.20.6: Replaced multi-row recipe grids with a single compact icon/amount row, removing repeated tonnage suffixes in favor of exact tooltips. Button time estimates use a runtime-generated monochrome analog clock. Check title truncation, six-input recipes and narrow inspector scaling visually; no local visual test.

- v0.21.0: Planet selection reuses the visible orbit/body coordinates and existing authoritative defense slot indices. Names are stable system name plus Roman orbital number. Any undefended slot may be selected, retaining slot-indexed pricing and one pending defense per system. Outer slots can be significantly more expensive; review PDS price curve separately. Manual visual verification of small moving bodies, ship overlap and panel scaling remains.

- v0.21.1: System-first design is explicit: individual planet selection is only a convenient redundant shortcut. The existing Economy defense card now offers every named planet, including installed and in-progress defenses, and exposes the same costs, status and actions. Verify switching planets while snapshots arrive and selection retention; no changes to payment, limits or authoritative mechanics. Foreign systems retain their existing read-only/colonization overview; their orbital planet panels remain inspectable.

- v0.21.2: Numeric Economy comparisons derive a one-building preview from a shallow system copy with separately copied building counts; existing formulas handle first production unlocks, additive bonuses, labor and extraction caps. Fixed-current-population projections are not future forecasts; farm variation and population can change before completion. Verify readable detail wrapping, capped and max-tier states, and actual post-completion effects manually. No simulation changes.

- v0.21.3: Move living ship counts into disclosure captions to keep them adjacent to ship names. Avoid / 0 when no maintain target; retain / ∞ for continuous builds. Queue counts belong to the Build button rather than a second ambiguous title number. Verify long titles and multi-digit queued counts at constrained widths; full captions and pending counts available on hover. No local visual verification.

- v0.22.0: Layouts preserve local cluster counts/degree budgets but change cluster geometry and radial outer bridges. Antimatter sites use a bounded deterministic search in central/neutral regions before ordinary fields, with minimum edge clearance and no direct starting access. Scramble uses bounded separated random centers with a jittered lattice fallback. Existing economy fixtures explicitly use Grid topology; new layout tests cover all counts and two seeds per layout. Compare opening mining and colonization, relative starting travel to deposits, and larger match performance before changing balance. Local Godot not available; CI and manual playtesting required.

- v0.22.1: Replaced radial spanning-tree topology with explicit outer/inner cycles and intermediate spokes. Local radial paths reserve bridge ports; junction limit is at least two per sector. Three-sector minimum increases galaxy size for solo/2-player radial; compare longest-link normalization and expansion pace. Central search now uses the open interior, not a central system cluster. Added seed-cached map preview, explicit rerolls and actual match seed replication. Visual legibility and balance require manual verification. Competing preset PR #119 was closed in favor of validated #118; its legacy default conflicted with the requested Radial default.

- v0.22.2: Hex Grid adds an actual honeycomb bridge network, not just shifted square-grid positions. Full even-width patches may have more clusters than 3 per player; smallest patch is eight clusters. Test all player counts, bridge adjacency/cycles, deterministic seed, protected antimatter and real three-peer replication. Compare travel balance and preview legibility; no visual or local Godot validation.

- v0.23.0: User reported missing map previews. Replace parent-driven draw signal with a dedicated Control _draw, shared setup scroll/body and larger preview; root cause not reproduced locally. Refactor shared roster and settings. Host-only seed edits reset readiness. LAN browser uses bounded JSON query/reply on separate UDP port, expiry and explicit direct-address probes; no external service, no subnet scan. Verify real LAN broadcast and firewall/Tailscale behavior manually; CI loopback discovery tests cover reply and subsequent ENet join. Internet-wide listing needs a rendezvous service/Steam.

- v0.23.1: User requested individual-system hex cells and roughly 80/20 clustered/solo sectors. Hex uses six-node rings with some adjacent vertices incorporated to reach 80%; remaining vertices are unclustered. Preserve actual honeycomb bonds and max degree three. Nonhex inserts neutral systems into existing bridge segments, preserving original fields/indices and one longest lane. Adds about 25% to the old nonhex system count; verify late-game performance and economy opening, and whether shortened hex travel is balanced. Automated graph tests check actual adjacency, standalone ratio, connections and protected deposits; visual playtesting required.

- v0.23.2: The former degree check covered only star-star edges; derived asteroid access could exceed three. Persist capped field links and share the budget with stars, prioritizing special deposits then nearest ordinary access. Existing fixture maps without access metadata retain nearest-in-range fallback. Verify ordinary field count/early mining and special accessibility after port competition. Hex blocks now have explicit empty gaps, with one nearest bridge per adjacent block; local rings remain intact. Manual visual and balance verification pending.

- v0.23.3: Multi-access physical delivery fixture now explicitly defines both access lanes, as generated fields do. The former implicit radius could select nearer neutral systems ahead of the test home under the three-lane cap. Keep the same physical delivery and conservation assertions.

- v0.24.0: Planetless sectors are deterministic map metadata rather than separate node types. Homes and one nearby neutral neighbor are protected. Neutral occupation replaces colony settlement for empty systems; existing planetary economy remains unchanged. Orbital housing values provisional; population increases only by paid additions, no upkeep, normal crew costs and industrial outputs. Review imports/AI funding and whether zero upkeep creates excessive late-game industry. Existing full-planet economic scenarios explicitly select a fixture; mixed-map tests cover generation, capture, payment, zero consumption and live peer commands. Visual verification pending.

- v0.24.1: User requested shipyard Eco-Housing, +0.2 t/yr Organics per module and usable regenerating residents. Separate tracked eco pool from total population; existing total remains authoritative for staffing/labor. Crew drawn from eco pool first and refunds restore available habitat slots without duplicating total. Fixed capacity per completed yard, no new housing from upgrades. Planetary farming uses terrestrial residents, while eco surplus is independent. Starting population rises to 15k; verify opening pacing, crew regeneration and destruction/capture. Test coverage isolates old pure-planetary formulas and exercises both housing types. Visual playtesting pending.

- v0.24.2: User requested at most eight stars per player, variable spacing, smaller ships, and automatic equal-price planetary defenses. Compact radial has two rings (solo triangular), hex uses actual six-star cycles, ordinary layouts vary cluster membership and spacing. Exact seeded field access prioritizes reserved special fields then opening ports; test small-map mining and balance. Ship geometry previously directly scaled with projection; reduce world scale and cap screen scale. PDS authority rejects explicit slot targets; planet inspector uses the same system action. Manual visual and balance verification pending.

- v0.24.3: Authored higher-detail procedural hull art with shared local geometry, distinct silhouettes and detail LOD rather than adding image files or increasing rendered size. Retain logistics cargo art and class colors. Manual visual comparison and render performance confirmation remain outstanding.

- v0.24.4: Combat kills publish bounded sequence events (128 retained) in reliable snapshots, avoiding false explosions on successful colonization or elimination cleanup. Each client renders up to 32 short-lived bursts with original hull edge fragments and panel/cargo colors; no gameplay impact. Headless tests cover combat-only event creation; visual tuning and heavy-battle performance remain unverified.

- v0.24.5: Added open-berth gantry art, reused actual hull silhouettes for work-in-progress, selectable completed shipyards and system-parity inspector using existing validated upgrade commands. Selection clears on yard-count changes to avoid stale numbered-slot targets. All laser variants use source empire hue, with brighter core. Local visual verification is outstanding; check overlap priority and legibility at low zoom. No simulation changes.

- v0.24.6: The old 64× map zoom and fixed 1.25× ship-scale cap prevented meaningful inspection of the new hull art. Preserve exact overview sizing and use viewport-relative close-up ceiling, larger hit/cull regions, and frame-local centroid tracking from the same interpolated ship poses as rendering. Manual pan releases follow; selection drag suspends it. No authoritative changes. Check high-zoom camera precision, large territory geometry and viewport clipping in manual playtesting. Prior request for more recognizable Grid/Hex Grid geometry remains separate pending work.

- v0.24.7: Found a loaded-miner waiting state that continuously docks when every depot is full; now allow sector-bounded idle flight and periodic depot reacquisition, preserving physical delivery. Added civilian movement/conservation regression. Territory display no longer derives from fleet presence; captured but undeveloped sectors retain authority ownership without tint. Shade authored panels by empire using their original luminance, preserve cargo hues, and display PDS bodies without selecting system. Actual user-reported broad civilian stall has not been reproduced visually; check all hulls on real matches and storage/route availability. Manual visual verification pending.

- v0.24.8: User reported radial lanes passing closer systems; the zero-junction bridge preference rejected available third ports before considering distance. Select closest eligible bridge endpoints and revisit assigned bridges; retaining the spider-web topology means not every node can literally connect to its three closest systems. Added a targeted regression. Fixed selection highlights leaking to same-slot defended planets in other systems and empty trapped miners abandoning retry state. Manual visual and normal-match verification remains important.

- v0.24.9: CI caught the solo smoke fixture selecting a planetless adjacent system by index after the radial edge ordering changed. Choose a planetary neighbor (still asserting one exists) before issuing the colony order; retain the physical settlement and ownership assertions. The full economy and all ENet cases passed on v0.24.8.

- v0.25.0: Approved free positioning within the current convex sector, not across sectors. Local orders move and then hold all hull classes; civilian routes/jobs remain paused while holding, and fighter withdrawal resumes the saved point via lanes. Existing POI and mining orders keep priority when clicked, Alt-right-click explicitly chooses a local point. H toggles release. Group stacks can overlap at a shared point; review formation spacing and manual input feel before any further design change.

- v0.25.1: A hull entering the next sector on its actual lane can receive a local order before reaching the waypoint center. Fighters update the occupied sector only after a physical containment check; civilians retain their planned route for resuming work and actual docking.

- v0.25.2: Refine Grid and Hex Grid geometry with regular fine cells, midpoint standalone waypoints and neighboring-block loops, with deterministic spare-port allocation and the existing star budget. Compact square cells preserve the shorter internal travel distinct from longer bridges; allied-AI opening tests still reach colonies by year 138 across all three fixture seeds. Added local-edge regularity and cluster-cycle regression checks. Manual visual verification remains pending.

- v0.25.3: Box selection had an ownership filter both when adding and refreshing IDs, and H sent the entire selected list. Unify inspection selection across empires, filter command recipients separately and summarize selected cargo rather than stale empire totals. Foreign selections are read-only; group recall retains surviving foreign hulls too. Calendar origin changes to 2850 A.D. without altering elapsed time or gameplay; year and Menu exchange HUD positions. Manual interaction verification remains pending.

- v0.26.0/v0.28.0: Destruction yields gameplay salvage alongside the bounded visual event log. Cargo drops in full; structural recovery independently rolls 75%/0–20% per material. Debris now expires after independently randomized 90–120 simulation seconds; nearby safe hulls automatically tractor debris into free cargo. Keep transport/hold/combat priority and physical unloading. Playtest whether passive fighters/colony hulls should eventually return salvaged cargo automatically; currently they retain it to avoid abandoning strategic orders. Monitor recovery balance, cargo distribution and UX.

- v0.27.0: Explicit focus targeting and patrol use stable hull IDs and existing military routes, not teleportation or policy assignments. Retreating fighters were previously counted toward AI attack and defensive cohorts; count only ready hulls, choose POI/defenders by actual lane distance. Three opposing-AI 900-year coarse simulations (Radial/Grid duel and four-player Hex Grid) expanded first at years 96/133/183, lost 70/16/36 hulls and reached 91/87/180 peak hulls, respectively; all empires retained operational economies. At the actual 0.1-year timestep the radial duel expanded at 96.4, saw first hull loss at 111.2, and recovered from 93 destruction events to 32 fighters and four systems per side. No conquest winner by year 900; don't artificially force a decisive outcome before defining antimatter victory. Balance and actual UI interaction need human playtesting.

- v0.27.0 validation: three-peer Hex Grid runs exposed degenerate hull/cargo polygons at distant zoom and transient roster/chat RPC errors when multiple guests disconnected simultaneously. Use an owner-colored hull marker only at subpixel projection, cull tiny cargo detail consistently across hulls, and send roster/chat/snapshots only to registered ENet connections that are still connected. Regression still requires independent peer completion and the actual lobby return.

- v0.27.1: Subsequent three-peer run confirmed regular hull/cargo drawing and all independent completion checks but found the same triangulation failure in construction silhouette fills. Apply distant shipyard marker and safe morph/construction fill checks. A transient engine-level ENet send warning may still occur during simultaneous disconnect; the full lobby return passes.

- v0.28.1: User requested a StarCraft-like unified bottom console instead of left/right overlays. Reserve 43% of the available window height (normally 250–360 logical pixels, clamped at small heights), keep independent scroll areas and responsive grids, and use the full-width map above. A local headless sizing probe at 880×505, 1152×648, 1280×720 and 1920×1080 confirmed reserved map/console bounds, the two-column fallback and visible ship-build cards at normal width. Actual visual aesthetics, scrolling, hover and interaction still require manual verification. Consider a user-adjustable console height only after playtesting; no gameplay changes.

- v0.28.2: User requested more compact styling and a minimap. Scope the denser theme to the console, reduce target height to 32% (195–285 logical pixels), keep independent scroll areas and fit common ship-build cards in a two-column grid. The minimap draws sector/field links, known ownership, ships and camera rectangle using the existing projection and snapshots; clicks/drag pan locally without changing orders or selection. Headless sizing probe at four window sizes confirmed camera centering to within floating-point precision and the 1280×720 console shrinking from 310 to 230 logical pixels. Manual visual and large-fleet performance checks remain outstanding.

### T-Console-29 — Raised-wing console density
- **Type:** UX hypothesis.
- **Observation:** v0.29.1 places selection details in a lower center zone and commands on the raised right wing, with a persistent raised minimap on the left.
- **Consider:** Verify legibility and scrolling at 1152×648, ultrawide and increased UI scale; evaluate whether the 20% center recess leaves sufficient selection detail space.

### T-Console-29b — True stepped console outline
- **Type:** UX correction.
- **Observation:** The prior full-width console backdrop concealed the 20% center recess; v0.29.2 draws independent left, center and right panel silhouettes.
- **Consider:** Visually check border joins and map occlusion with and without a selection.

### T-Console-29c — Three-zone console structure
- **Type:** UX stabilization.
- **Observation:** The previous layout nested both content columns under a shared toolbar and left the right commands without independent scrolling. v0.29.4 places the minimap, center, and command wing as peers, gives the center a filling detail viewport, and scrolls the right commands beneath their toolbar.
- **Consider:** Manual visual regression at 1024×576 and larger, plus multiple UI scales.

### T-Sector-29d — Cursor-to-sector targeting
- **Type:** Command UX.
- **Observation:** Right-click commands previously chose the nearest POI center before checking sector containment, potentially snapping to an adjacent sector. v0.29.5 prioritizes the simulation's sector boundary and retains direct POI click fallback.
- **Consider:** A distinct hover outline for command sectors; ownership territory outlines are not equivalent to command-sector boundaries.

### T-29e — Separate occupation from territorial ownership
- **Type:** Gameplay state clarity.
- **Observation:** Conquest could change `owner` for a population-free, yard-free system even though `territory_claims` correctly rendered it unclaimed. v0.29.6 prevents conquest of such systems; colonization is required for lasting territorial control.
- **Consider:** Follow-up audit of `owner` versus `territory_claims` in AI and colonization permissions, especially legacy saves.

### T-29f — Explicit camera follow
- **Type:** Camera UX.
- **Observation:** Unit selection and control-group recall automatically enabled camera follow. v0.29.7 requires F to enable follow for the selected ship or fleet; selection changes and manual camera movement disable it.

### T-29g — Persistent center HUD
- **Type:** UI consistency.
- **Observation:** The center details panel was hidden when selection cleared, exposing the starfield and leaving an instruction label floating in its place. Keep the panel visible and blank instead.

### T-29h — Contested territory colors
- **Type:** Territory feedback.
- **Observation:** Contested territory disappeared when claims were neutralized. The renderer now alternates the colors of players with hostile fighter presence while retaining the simulation's contested-state logic; allies do not trigger color cycling.

### T-29i — Prefer local fighter commands
- **Type:** Command reliability.
- **Observation:** Right-click near a POI could still resolve as a sector move even when the cursor was inside the fighter's current sector. Prioritize local-position orders for fighters physically in the clicked sector before resolving cross-sector moves.

### T-29j — Geometric local orders versus stale lane anchors
- **Type:** Movement correctness.
- **Observation:** Local movement validation depended on `at`, which can lag the fighter's physical position. Successful local orders also overwrote `at`, corrupting subsequent lane routing. Validate physical containment and preserve lane anchor, and avoid redirecting local holds solely because `at` differs.

### T-29k — Fighter near-boundary click tolerance
- **Type:** Movement UX.
- **Observation:** Even with physical-sector validation, a click just beyond the mathematical sector edge fell back to nearest-POI routing. The command handler now uses a 64px proximity guard for selected fighters and clamps local destinations to their current sector boundary.
- **Consider:** Render the actual command sector boundary distinctly from territorial ownership, and add a regression test for near-edge clicks.

### T-29l — Shared sector geometry
- **Type:** Movement and territory consistency.
- **Finding:** Ownership shader used smooth unions and smaller neutral exclusions while the simulation used nearest-POI clipped disks. This allowed visibly claimed points to belong to a different command sector. Render the actual clipped disks using every POI center, prioritize the occupied sector at shared boundaries, and remove the 64px workaround. This intentionally trades merged/blobby territory silhouettes for accurate command boundaries.

### T-29m — Bounded command tabs and territory edges
- **Finding:** A scroll viewport containing a vertically shrinking tab container left only tab headers visible. Make the tab container fill the command wing, with a single scroll per page; put ship build cards before yard activity. Move time controls below the upper-right resource bar and use an inward antialiased territory edge to avoid hard clipped neutral bisectors.

### T-30a — RTS command card and selected-unit tiles
- **Implemented:** Five-column square command card with two-step targeting; cached per-unit ship silhouettes and green/orange/red health tiles in selection area. Existing cargo loading is salvage pickup, not arbitrary resource transfer. Move-only suppresses combat diversions during fighter travel; right-click retains contextual attack-move.
- **Verify:** Small viewport/UI scales, multi-unit selection, command cancellation, and networked commands. Consider distinct stop/resume-idle semantics and general cargo transfer later.

- v0.30.1: Preserve opportunistic salvage for held units as covered by ENet smoke tests; explicit Attack Move cannot issue a salvage-click order. Exercise move-only RPC payloads in the existing network smoke scenario.

### T-30b — Zoom-based planet detail
- User superseded selection-only planet visibility. All discovered systems now fade their bodies in at close range (40–100 logical-pixel projected system radius, 0.22s fade), including PDS frames. Orbital rings remain selected-system-only and fade with planets; PDS indicator stays visible at overview scale. Planet hit testing uses the same opacity and supports unselected systems.

### T-31a — Shipyard command card and rally
- Manual build orders pin to the selected completed shipyard. Preserve system maintenance policies and AI scheduling; show active and pinned jobs in center queue with refund cancellation. Rally uses a discovered system and an exact local point, with normal physical travel. Civilian automation resumes after rally; fighters and colony ships wait. Asteroid-field rally destinations are intentionally deferred because civilian routes use system indices.

### T-31b — Territory corners and production portraits
- Wedge-like outlines are caused by hard circle/bisector intersections, not random ownership corruption. Round intersections inward using the same two tightest radial constraints in simulation and shader; straight shared boundaries remain intentional. Production icons now use the actual hull/panel art, empire tint and readable captions; hover provides full cost, build time and unit stats. Check rendering performance on dense maps; shader now evaluates the rounded radius for claimed pixels.

### T-31c — Soft separation and inspector cleanup
- Remove Back to system buttons and the sector Fleet policy UI; keep existing automatic simulation policies for AI and compatibility. Double shipyard art/hit scale without changing ship dimensions or balance. A spatial-hash separation pass steers nearby hulls apart within the ordinary travel budget, avoids exact docking/mining/repair, and softens attraction to a shared local hold anchor. Radius 45 world units and strength 0.65 are provisional; verify dense-fleet motion and cost.

### T-31d — One-shot local movement
- Local point commands previously reused permanent hold state, preventing autonomous pursuit and nearby salvage approach. Transient local move targets now clear on arrival. Retain explicit hold and existing shipyard rally behavior; avoid separation preventing completion of crowded point orders. Verify civilian service resumption and multiplayer arrival.

### T-31e — Symmetric console wings
- The right wing previously expanded with the center, despite the fixed narrow minimap. Give both side panels the same responsive width (24% each, bounded 180–320 logical pixels), with only the middle expanding. Preserve square tactical slots and reflow production portraits; scroll narrow contextual content rather than allowing it to widen the wing. Verify small window and high UI scale manually.

### T-31f — SC2-inspired console contrast and lens strip
- Use a near-black console interior, relocate Logistics from the center toolbar to a persistent vertical icon strip beside the minimap, and move unit health color from the entire tile to the hull outline. Keep matched minimap/command widths and the original health thresholds. Check dark-background legibility and click/hover behavior in live play.

### T-31g — Focus all selections
- F previously followed only ships at the existing zoom and centered the mean of their positions, potentially leaving distant group members offscreen. Frame the bounding box of interpolated ships, fit static sectors/fields and focus precise rendered planet and orbital shipyard positions. Expand the view when a following fleet spreads; manual zoom-out is respected. Manual camera pan and new selections still release focus. Check close-up readability and fit at narrow windows.

### T-32a — Attack-move rally and visible type selection
- Fighter launch rallies previously suppressed fire and overrode combat maneuvering. Preserve the physical destination while ordinary combat and repair temporarily take precedence. Double-click now groups visible matching ships or selectable completed structures, with a building group list, shared owned shipyard commands and F framing. Validate dense and mixed-empire views; numbered yard identities cannot survive slot compaction, so invalidate affected systems' selected slots.

### T-33a — Order queues and painted lines
- Shift is now a queue modifier; patrol moved entirely to the command card. Authoritative per-unit FIFO is revalidated as orders become active; transient targets may expire before execution. Right-drag distributes orders with matching projected hull origins and common perpendicular facing. Verify very short lines and mixed fleets at sector boundaries; auto salvage and civilian work still take precedence after precise arrival.

### T-34a — Station and movement acceptance
- Station core is the sole ownership anchor; colonization establishes the station and first module. Station destruction resets the sector, drops exactly 20% of stored goods and requires recolonization. Review provisional 1,000 HP, art and physical docking paths; verify move-only clicks do not interrupt movement for combat, while explicit attack-move/rallies do. Module housing remains tied to completed shipyards, not the core itself.

### T-35a — Field transit and precise patrol
- Field access was exclusively star-to-deposit; central radial antimatter fields could not travel directly between each other. Persist field pair lanes, reserve the central corridor, and choose nearby unobstructed pairs within existing three-port limits. Patrol anchors retain exact world positions, and may terminate outside sector circles after lane travel. Verify the visual feedback, combat interruption and travel timing, especially over empty space. Multi-ship selection drops individual details; modifier clicks and icon-only aggregate cargo need manual acceptance.

### T-36a — Movement arrival and camera precision
- Formation slots previously kept an idle-only stationary flag indefinitely. Remove it; preserve exact arrival facing for one simulation tick and then allow ordinary wander, work and pursuit. Wheel zoom now uses reversible steps in log space that diminish toward close-up; verify mouse feel at both ends. Single and multi-ship cargo share the same icon-only row; verify narrow console fit.
- Existing neutral-occupation test asserts a held fighter's exact position beside another moving hull; it fails identically on v0.36.3 and v0.36.4. Investigate the intentional soft-separation/hold interaction separately; do not weaken the assertion as part of this arrival fix.

### T-36b — Control groups and selection footer
- Existing keyboard groups only remembered hull IDs, including foreign selections. Extend saved groups to owned selections of ships, structures, planets and systems, pruning lost members and potentially compacted numbered shipyard slots. Keep selection modes homogeneous as before; click/number recall does not pan. Remove redundant completed-shipyard activity cards without losing new-module construction/refunds by moving only those actions into Economy. Cargo footer remains outside the selection scroll area; review overflow at narrow widths.
- Headless UI scale probe surfaced triangulation warnings from existing field and shipyard artwork during camera resizing; inspect distant-zoom polygons separately if reproducible in play.

### T-37a — Mining lasers and normal selection
- Miners now have weak local self-defense without fighter pursuit or territory roles. Their paired weapon has 2 total damage per year and a 3× asteroid multiplier preserving the prior 6 t/yr extraction constant. Chunk remaining ore is its damageable amount; cargo/field budgets prevent lost resources. Mining pauses while firing at hostile entities and resumes the same work. Review balance around contested fields. Right-click-only placement supersedes v0.36.3 both-button modes; left cancels and selects normally.

### T-38a — Miner service and contextual orders
- Civilian sector clicks previously reset mining assignments rather than creating manual travel. Use star lanes followed by exact positioning; retain cargo/assignment and resume automated jobs only when the manual order completes. Focus fire tracks a specific hull or destructible building, including shipyard slot compaction. Manual cargo transfers respect actual free storage; dropped cargo uses ordinary expiry and avoids immediate automatic reacquisition by the dropper. Default-on miner repair searches nearby damaged allies before ordinary work, 5 HP/yr provisional, with no mining during repair; critical HP takes precedence. Validate cross-sector travel and repair balance in live matches. Star rendering previously blended two screen-space radii and clamped to 720 px; replace with proportional world geometry and progressive 40% translucency at max zoom. Station center hit priority keeps deposit commands usable through overlapping docked ships.

- v0.64.0: Direct tactical point and manual service flight no longer require intermediate sector waypoints; destination discovery/bounds remain. Autonomous economic and sector-target strategic routes retain graph semantics pending separate migration. Check arrival anchors, transit combat, off-region stops and route previews; runtime and peer verification pending.

- v0.251.2: Industry base yield reduced 5→1; legacy Industry shares the rate. Music minor skirmishes and station proximity no longer trigger Combat via war bonuses; station damage and multiple losses remain crisis exceptions. Predictive alignment unchanged. Playtest tuning pending.

- v0.251.3: User reports excessive max zoom; halve close-up scale (60%→30% viewport width). Middle double-click toggles endpoints using logarithmic midpoint, centers clicked world point on zoom-in and whole map on zoom-out; normal middle drag and wheel preserved. Direct piloting input unchanged. Visual playtest pending.

- v0.251.4: Increase crystal-bearing field share from 3–20% to 10–35%, guaranteed regional belts from 8% to 20%; preserve total ore and ordinary metal-only orbital belts. Restrict unassigned mining searches to current physical region; explicit assignments and delivery routing unchanged. Idle warning derives from owned idle mining-enabled hulls, not a new replicated field. Playtest pending.

- v0.251.5: Pirate expansion crash: generated star coordinate lookup used live station roster indices, including neutral destroyed deep-space records. Bound colony candidates and all three pirate patch scans by immutable generated system count; preserve deep-space records and normal pirate claims. Added focused regression. Runtime pending.
