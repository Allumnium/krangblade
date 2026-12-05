# Chapter 1 — Don't Wait Up: production and voice cues

The canonical script remains [CAMPAIGN_ACT_I_SCRIPT.md](CAMPAIGN_ACT_I_SCRIPT.md). This is the initial production audition, not a locked cast. The repository's existing ElevenLabs secret is used only by the main-branch GitHub Actions runner. No key is exported, no voices are cloned or added to the account, no Runway dependency. One take per spoken cue (29 total), no automatic paid retries. The archived survey record, written narration and poem are intentionally unvoiced. Each take retains a clean raw MP3 plus the corresponding processed preview; review before importing into Godot.

## Splash

Full-screen 16:9 illustration: Meridian's inhabited orbital frontier and a small outbound ship, with the enormous star and planet as the primary subjects; warm window lights contrast with cold space. Place the brightest objects left/upper center, reserve quiet lower-right space for the verse. No characters, no text baked into the artwork, no visible disaster or EVA spoilers. Asset: assets/campaign/splash_01.png. Use the already-implemented fade and immediate Continue. Ambient room/space tone and restrained score only, no poem reading. Final illustration and audio bed still pending.

## Scenes and audio direction

| Sequence | Illustration | Delivery |
|---|---|---|
| Home and school call | Elias's service-arm maintenance at the breakfast table; Eevee on a call | Warm, casual, teasing; keep family voices clear |
| Transport distress | Red emergency light, empty escort positions through window | Eevee's frightened, interrupted speech; Elias controlled; radio filtering |
| Imperial response | Rook's official channel | Measured, reassuring, not obviously villainous; radio filtering |
| Power record | Sable and Elias looking at logs | Precise, quietly alarming |
| Expedition | Regional chart and home station | Radio cues only on valid events; no spoilers |
| Repair list | Original dismantled shuttle, handwritten Ask Dad | Silent written passage, no explanatory voice-over |
| Departure | Scout telemetry and alternate gateway | Sable's calm confirmation |

## Recording cue manifest

| Cue | Speaker | Mix | Exact dialogue |
|---|---|---|---|
| act1_ch01_open_01 | Eevee | Clean | Guess what I bought. |
| act1_ch01_open_02 | Elias | Clean | Please tell me it has fewer than two engines. |
| act1_ch01_open_03 | Eevee | Clean | Technically it has none. That's why it was affordable. |
| act1_ch01_open_04 | Sable | Clean | I have inspected the shuttle. It is an excellent source of spare parts for a better shuttle. |
| act1_ch01_open_family_light | Elias | Clean | I'll leave the light on. Call me when you land. |
| act1_ch01_open_cass | Eevee | Clean | Tell Uncle Cass I got top marks in propulsion. He owes me ten credits. |
| act1_ch01_open_05 | Eevee | Clean | You always say that. Anyway, don't wait up. I'll message when we cross. |
| act1_ch01_open_06 | Eevee | Radio | Dad? They're leaving. The escorts. Can you hear me? |
| act1_ch01_open_07 | Elias | Radio | Stay where you are. Find a crew member. I'm calling Cass. |
| act1_ch01_open_08 | Eevee | Radio | Dad, I'm scared. |
| act1_ch01_open_09 | Rook | Radio | Elias, we're investigating a power failure. Don't send anyone through until we know what happened. |
| act1_ch01_open_10 | Sable | Clean | The disconnect was manual. Somebody closed the gate. There may be another route, but it isn't on our charts. |
| act1_ch01_end_02 | Sable | Clean | The route is confirmed. It leads beyond the old Imperial charts. I am ready when you are. |
| act1_ch01_radio_arrival | Sable | Radio | The Imperial investigation has no timetable. We have a station, a small fleet and an incomplete regional chart. Let's find another way out. |
| act1_ch01_radio_arrival_reply | Elias | Radio | I want a route to that convoy. Everything else serves that. |
| act1_ch01_radio_industry | Quartermaster | Radio | Metal production is online. We can support new hull construction. |
| act1_ch01_radio_yard | Sable | Radio | The shipyard is ready. Build a Scout before committing the expedition. |
| act1_ch01_radio_scout | Sable | Radio | Scout ready. Survey a gateway. |
| act1_ch01_radio_scout_reply | Scout pilot | Radio | Understood. I'll look for anything the Imperial charts missed. |
| act1_ch01_radio_gate_unknown | Sable | Radio | The gateway's position is charted. Its destination and condition still require a local survey. |
| act1_ch01_radio_gate | Sable | Radio | We have a possible route. Let's investigate. |
| act1_ch01_radio_route_confirm | Scout pilot | Radio | Command, I have a connection. It's old, but the telemetry is clean. |
| act1_ch01_radio_route_reply | Elias | Radio | Mark the route. Get everyone ready. |
| act1_ch01_radio_stall | Sable | Radio | We need a Scout to establish the route. Select the shipyard and queue one when resources permit. |
| act1_ch01_radio_loss | Sable | Radio | We've lost the Scout. We can replace it at the shipyard. |
| act1_ch01_radio_optional | Sable | Radio | An old survey beacon. Its last transmission predates our current charts. Someone was here before us. |
| act1_ch01_radio_success | Elias | Radio | We have a way forward. Set course for the next region. |
| act1_ch01_radio_failure | Sable | Radio | We no longer have the means to mount an expedition. Withdraw the surviving personnel. |
| act1_ch01_radio_retry | Sable | Radio | The northern connection is still closed. Let's establish the expedition again. |

## Gameplay and integration

Current preview actually supports constructing a Scout and surveying a gateway. Other authored objective/event rows require the final scenario, and must not be fired on a preview timer. Do not trigger a voice just because its recording exists. The planned introduction, optional beacon, failure and retry lines are recorded for future use. Preserve written-only archive and narration. Runtime playback, cue scheduling, general EVA suppression, final art, music, and voice casting acceptance remain separate tasks.

## Integration update (v0.206.4)

Generation run 47556536307 succeeded. Publication reuses artifact solarchy-campaign-ch01-audio, verifies exact IDs, roles and text against the catalog, imports only processed takes and preserves the casting manifest. Cinematic cards autoplay existing recordings and provide replay. Only Scout construction and gateway survey currently dispatch radio cues; remaining recordings are staged for later objectives. No additional generation.
