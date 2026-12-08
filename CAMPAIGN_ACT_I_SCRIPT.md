# Solarchy — Act I: Leave a Light On

Production script, v0.206.2. Scope: the approved eight-chapter Act I, not the unapproved Act II plot. Canonical poem text and attribution below. This document is a readable export of the authored runtime scene and communication data; edit the corresponding data and regenerate the export together. No final voice cast or artwork assumed.

## Presentation and recording conventions

- Splash: silent verse over artwork; no spoken poem. Chapters 1–7 show one stanza; chapter 8 displays the full poem with exact credit.
- Written prose is normally unvoiced first-person narration. Dialogue is spoken with matching subtitles. Do not read the speaker label aloud. Combine adjacent turns into a scene during production rather than demanding a click per line. No dialogue is burned into images.
- Operational messages play at the listed authority-confirmed event, never merely because an elapsed preview timer fires. All `planned` entries require scenario/trigger implementation; only the two existing Chapter 1 objective messages are live. `after:key` means queue after that preceding local event finishes; it is not a simulation timer. Hints are contextual, rate-limited, nonblocking. Optional discoveries and records never gate essential plot. Failure/retry messages are noncanonical and do not advance the story.
- Priority: safety/failure instructions before optional chatter; preserve conversations in order, defer them if combat warnings intervene. Never block unit control or require listening to advance. Show subtitles even when voice muted. Replay from communication history when that feature exists. Avoid duplicate playback on snapshot refresh; reset on actual retry.
- Keep ordinary skirmish/tutorial unit acknowledgements and post-Act-I EVA alerts separate. Campaign system announcements before the final reveal must use Sable or neutral crew/dispatch voices, not recognizable EVA audio. Existing general unit voice suppression/replacement still requires implementation and audit.
- No voice cloning or external generation authorized by this script. Use stable beat/event IDs as recording filenames and localization keys. Actor directions: Marcus restrained, Eevee dry and youthful, Sable precise and wry, Rook formal and burdened, Nadi brisk and practical, Leon defensive then serene, Aster gentle/clinical, Concord compassionate and disquietingly certain. EVA's final name and familiar welcome remain separate takes.
- The original Meridian shuttle and Haven's Tomorrow are separate hulls. The yellow bag is recovered in Chapter 2 and carried until Chapter 8. No definitive answer to cognitive continuity; no fixed date for the epilogue or Act II. Do not depict medical or gateway mechanics as gameplay facts before implemented. No fixed casualty counts: use authority-confirmed totals when the scenario exists.

## Campaign menu copy (production)

**Act I — Leave a Light On**

Six thousand passengers vanish when a gateway goes dark. Commander Marcus Vale sets out to find his daughter, Evelyn. Beyond the Empire's charts, the people who can help him have reasons of their own.

Buttons: Continue campaign / Select chapter / Start mission / Retry mission / Return to chapters / Replay communication / Skip scene / Previous / Continue / Finish Act I. Save/unlock, skip and replay controls are proposed until implemented. No name reveal on the menu.

## Canonical poem

The trouble is not that the wicked exist,  
Nor that temptation is hard to resist.  
It's the rules of the game and the prizes we give  
That shape the ambitions by which people live.

Where cruelty pays, the cruel will rise;  
Where honesty costs, the clever tell lies.  
For virtue is fragile when vice is rewarded,  
And freedom is fragile when power is hoarded.

Power is safest when borrowed, not owned,  
When those who bestow it can reclaim the throne.  
For freedom that rests on a ruler's goodwill  
Is freedom that lasts while the ruler wills.

There is nothing inherently wrong with greed,  
If fortune is found in fulfilling a need.  
Let wealth be the fruit of abundance created,  
Not of a scarcity deliberately cultivated.

Imagine if nations competed for fame  
By curing diseases and ending our pain;  
If greatness were measured by what they could give,  
Not whose permission the others need to live.

We need not all love, nor believe, nor agree,  
To share in the fruits of prosperity.  
Neither saint nor sinner need change their mind  
When their fortunes are tied to those of mankind.

Perhaps the greatest achievement of our kind Is not to reform the human mind,  
But to build a world where, by design,  
The surest way to better your life is to better mine.

A poem by OpenAI GPT6.2, Earth year 2026

## Chapter 1 — Don't Wait Up

**Superseded presentation and recording text:** use [Chapter 1 audiobook production](CAMPAIGN_CH01_PRODUCTION.md) for the approved third-person rewrite. The earlier cards below remain historical continuity reference.

**Splash:** Stanza 1

**Mission briefing:** The northern gateway has been deliberately shut down. Six thousand passengers are missing, including Evelyn Vale. Establish an expedition and survey an alternate connection.

### Opening scenes

- `act1_ch01_open_01` — art: home
  - Written (Marcus): Sable had removed the casing from my service arm. The fingers were laid out beside my breakfast. Eevee called from her school dormitory and held a sales receipt up to the camera.
  - **Eevee:** Guess what I bought.
- `act1_ch01_open_02` — art: shuttle
  - **Marcus:** Please tell me it has fewer than two engines.
- `act1_ch01_open_03` — art: shuttle
  - **Eevee:** Technically it has none. That's why it was affordable.
- `act1_ch01_open_04` — art: home
  - **Sable:** I have inspected the shuttle. It is an excellent source of spare parts for a better shuttle.
- `act1_ch01_open_family_light` — art: home
  - **Marcus:** I'll leave the light on. Call me when you land.
- `act1_ch01_open_cass` — art: home
  - **Eevee:** Tell Uncle Cass I got top marks in propulsion. He owes me ten credits.
- `act1_ch01_open_05` — art: home
  - Written (Marcus): She laughed. I told her we'd fix it when she got back. My fleet duty roster was already full.
  - **Eevee:** You always say that. Anyway, don't wait up. I'll message when we cross.
- `act1_ch01_open_06` — art: gate
  - Written (Eevee): The corridor lights turned red. A steward told us to sit down, but nobody could find their seats. Outside, the escort lights were getting smaller.
  - **Eevee:** Dad? They're leaving. The escorts. Can you hear me?
- `act1_ch01_open_07` — art: gate
  - **Marcus:** Stay where you are. Find a crew member. I'm calling Cass.
- `act1_ch01_open_08` — art: gate
  - **Eevee:** Dad, I'm scared.
- `act1_ch01_open_09` — art: imperial
  - Written (Marcus): The northern gateway went dark. Six thousand passengers disappeared from the traffic registry. I called the one man I trusted to get them back.
  - **Rook:** Marcus, we're investigating a power failure. Don't send anyone through until we know what happened.
- `act1_ch01_open_10` — art: gate
  - Written (Marcus): Sable pulled up two records: the public fault report and the last power-controller entry.
  - **Sable:** The disconnect was manual. Somebody closed the gate. There may be another route, but it isn't on our charts.

### In-game communications and discoveries

- `act1_ch01_radio_evacuation` — start · live text · radio
  - **Sable:** The gate just closed. Get the transport to Meridian. Use both escorts; raiders are moving in.
- `act1_ch01_radio_evacuation_complete` — objective:evacuate_gate · live text · radio
  - **Meridian control:** Transport safe. Our escorts will cover the other arrivals.
- `act1_ch01_radio_arrival` — start · planned · radio
  - **Sable:** The Imperial investigation has no timetable. We have a station, a small fleet and an incomplete regional chart. Let's find another way out.
- `act1_ch01_radio_arrival_reply` — after:arrival · planned · radio
  - **Marcus:** I want a route to that convoy. Everything else serves that.
- `act1_ch01_radio_industry` — objective:industry_ready · planned · radio
  - **Quartermaster:** Metal production is online. We can support new hull construction.
- `act1_ch01_radio_yard` — objective:yard_ready · planned · radio
  - **Sable:** The shipyard is ready. Build a Scout before committing the expedition.
- `act1_ch01_radio_scout` — objective:build_scout · live · radio
  - **Sable:** Scout ready. Survey a gateway.
- `act1_ch01_radio_scout_reply` — after:scout · planned · radio
  - **Scout pilot:** Understood. I'll look for anything the Imperial charts missed.
- `act1_ch01_radio_gate_unknown` — first:unknown_gate_selected · planned · radio
  - **Sable:** The gateway's position is charted. Its destination and condition still require a local survey.
- `act1_ch01_radio_gate` — objective:survey_gate · live · radio
  - **Sable:** We have a possible route. Let's investigate.
- `act1_ch01_radio_route_confirm` — objective:alternate_route_confirmed · planned · radio
  - **Scout pilot:** Command, I have a connection. It's old, but the telemetry is clean.
- `act1_ch01_radio_route_reply` — after:route_confirm · planned · radio
  - **Marcus:** Mark the route. Get everyone ready.
- `act1_ch01_radio_stall` — hint:no_scout · planned · radio
  - **Sable:** We need a Scout to establish the route. Select the shipyard and queue one when resources permit.
- `act1_ch01_radio_loss` — first:scout_lost · planned · radio
  - **Sable:** We've lost the Scout. We can replace it at the shipyard.
- `act1_ch01_radio_optional` — optional:old_survey_beacon · planned · radio
  - **Sable:** An old survey beacon. Its last transmission predates our current charts. Someone was here before us.
- `act1_ch01_radio_record` — record:old_survey_beacon · planned · record
  - **Survey archive:** Transit record incomplete. Receiving station unresponsive. The connection remains on the maintenance register.
- `act1_ch01_radio_success` — success · planned · radio
  - **Marcus:** We have a way forward. Set course for the next region.
- `act1_ch01_radio_failure` — failure · planned · radio
  - **Sable:** We no longer have the means to mount an expedition. Withdraw the surviving personnel.
- `act1_ch01_radio_retry` — retry · planned · radio
  - **Sable:** The northern connection is still closed. Let's establish the expedition again.

### Closing scenes

- `act1_ch01_end_01` — art: shuttle
  - Written (Marcus): Before we left, I went to the shuttle she'd bought. A repair list was taped inside the open engine compartment. Next to the difficult jobs she'd written two words: Ask Dad.
- `act1_ch01_end_02` — art: gate
  - Written (Marcus): I folded the list into my pocket. The Scout had found an alternate connection.
  - **Sable:** The route is confirmed. It leads beyond the old Imperial charts. I am ready when you are.

## Chapter 2 — The Dead Don't Pay

**Splash:** Stanza 2

**Mission briefing:** Meet Nadi Serrin in the Narrows. Escort her recovery freighter and retrieve the missing convoy's records.

### Opening scenes

- `act1_ch02_open_01` — art: wreck
  - Written (Marcus): The Narrows charged for navigation data, berths, drinking water and, apparently, introductions. Nadi Serrin sent me an invoice before she opened a channel.
  - **Nadi:** Mining rights and an escort for my ships. In return, I'll show you a route your Empire doesn't know exists.
- `act1_ch02_open_02` — art: wreck
  - **Marcus:** There are six thousand people missing.
- `act1_ch02_open_03` — art: wreck
  - **Nadi:** And I have two hundred employees who like being paid. We can help each other, Commander.
- `act1_ch02_open_04` — art: wreck
  - Written (Marcus): At the next station a machine-owned tug was denied a berth. Across the dock, a human trader argued for the release of a conscious navigation core he'd purchased. No one agreed what a person was, but everyone agreed on the docking fee.
  - **Sable:** A useful reminder. Please negotiate before we start shooting.
- `act1_ch02_open_05` — art: wreck
  - Written (Marcus): Our search pattern crossed the last known convoy track. Nadi warned me about the pirates that worked the debris fields.
  - **Marcus:** We're recovering the dead as well as the living. I want every escape pod checked.
- `act1_ch02_open_06` — art: wreck
  - **Nadi:** Then keep my freighters out of the firing line. I'll stay.

### In-game communications and discoveries

- `act1_ch02_radio_arrival` — start · live text · radio
  - **Nadi:** Welcome to the Narrows, Commander. Bring your fighter to Ash Reach. I have a deal for you.
- `act1_ch02_radio_arrival_reply` — after:arrival · planned · radio
  - **Marcus:** Show me the convoy's last known position.
- `act1_ch02_radio_trade` — objective:access_agreement · live text · radio
  - **Nadi:** I keep the mining rights. You get the wreck's coordinates.
- `act1_ch02_radio_escort` — after:trade · legacy saves · radio
  - **Sable:** With Marcus selected, right-click the freighter to escort it.
- `act1_ch02_radio_loan` — after:trade · legacy saves · radio
  - **Nadi:** Two escorts are yours for this run. Keep one with the freighter.
- `act1_ch02_radio_loan_courier` — after:trade · live text · radio
  - **Nadi:** Take my two escorts. My courier will run for Ash Reach when the wreck is clear. Give both ships cover.
- `act1_ch02_radio_pirates` — first:pirate_contact · planned · radio
  - **Nadi:** Contacts off the mining field. They're after the cargo. If you can discourage them, I'd appreciate it.
- `act1_ch02_radio_pirates_reply` — after:pirates · planned · radio
  - **Marcus:** Protect the freighters. Don't chase anything away from the convoy.
- `act1_ch02_radio_wreck` — objective:secure_wreck · legacy saves · radio
  - **Nadi:** Select my freighter and right-click the wreck. My crew will bring back what they find.
- `act1_ch02_radio_flank` — objective:secure_wreck · live text · radio
  - **Nadi:** Raider on the far side. Screen the freighter while it tractors the wreck.
- `act1_ch02_radio_courier_attack` — objective:secure_wreck · live text · radio
  - **Nadi:** Another raider is on my courier. Split your cover; she's already running for Ash Reach.
- `act1_ch02_radio_courier_safe` — objective:screen_courier · live text · radio
  - **Nadi:** Courier's home. Bring in the recorder.
- `act1_ch02_radio_recover` — objective:recovery_started · planned · radio
  - **Marcus:** Search every compartment you can reach. Record the names of the dead.
- `act1_ch02_radio_recover_reply` — after:recover · planned · radio
  - **Nadi:** That's going to take time. I'll hold the mining crews here.
- `act1_ch02_radio_raid` — first:recovery_threatened · planned · radio
  - **Sable:** Hostile ships are approaching the recovery team. Keep the corridor clear.
- `act1_ch02_radio_escort_loss` — first:merchant_lost · planned · radio
  - **Nadi:** We lost one of my ships. Those were people, Commander. Please don't lose the rest.
- `act1_ch02_radio_bag` — objective:recover_wreck · live text · radio
  - **Recovery lead:** We found a yellow bag marked Evelyn Vale. No sign of her.
- `act1_ch02_radio_bag_reply` — after:bag · planned · radio
  - **Marcus:** Bring it aboard. Keep searching.
- `act1_ch02_radio_recorder` — objective:recover_wreck · legacy saves · radio
  - **Sable:** The recorder is intact. The freighter is taking it back to Ash Reach.
- `act1_ch02_radio_intercept` — objective:recover_wreck · live text · radio
  - **Sable:** Imperial patrol on the direct route. Clear a path or send the freighter wide.
- `act1_ch02_radio_optional` — optional:worker_beacon · planned · radio
  - **Nadi:** That's a mining crew distress beacon. Not your convoy, but they're still alive if we move quickly.
- `act1_ch02_radio_optional_done` — optional:worker_rescued · planned · radio
  - **Mining crew:** We thought the beacon had gone dead. Thank you for coming.
- `act1_ch02_radio_record` — record:merchant_registry · planned · record
  - **Port registry:** Berth application: autonomous tug, self-owned. Refused under local personhood ordinance. Replacement application accepted under licensed human operator.
- `act1_ch02_radio_success` — success · live text · radio
  - **Nadi:** My freighter is home. I'll send your route as promised.
- `act1_ch02_radio_failure` — failure · live text · radio
  - **Nadi:** The recovery is lost. Pull back.
- `act1_ch02_radio_retry` — retry · planned · radio
  - **Nadi:** Same agreement, Commander. This time let's bring the recovery ships home.

### Closing scenes

- `act1_ch02_end_01` — art: wreck
  - Written (Marcus): The recovery crew handed me a yellow bag. It was hers. The name tag had been sewn on crookedly. They had found no body beside it.
  - **Marcus:** Keep looking.
- `act1_ch02_end_02` — art: wreck
  - Written (Marcus): The recovered recorder showed the convoy's escorts withdrawing before the attack. Rook's cruiser was unmistakable.
  - **Rook:** That operation is classified. I cannot discuss the recording on this channel.
- `act1_ch02_end_03` — art: wreck
  - Written (Marcus): Nadi poured two drinks. She didn't charge for either.
  - **Nadi:** My eldest disappeared on a mining expedition. Twenty-three days before we found the ship.
- `act1_ch02_end_04` — art: wreck
  - **Marcus:** Did you find him?
- `act1_ch02_end_05` — art: wreck
  - Written (Marcus): She looked down at her glass. I didn't ask again. Then Sable recovered a fragment of a damaged beacon recording.
  - **Sable:** Marcus. Look at the stretcher. That's Evelyn. She was alive when this was recorded.

## Chapter 3 — Among Strangers

**Splash:** Stanza 3

**Mission briefing:** Reach Haven and protect its evacuation traffic. Evelyn is alive, but the medical station cannot safely move her through the fighting.

### Opening scenes

- `act1_ch03_open_01` — art: haven
  - Written (Eevee): I woke to a ceiling I didn't recognize. I could see my left hand. I couldn't feel it. A voice came from the wall.
  - **Aster:** Your transport was damaged. You are in Haven. You have been unconscious for four days.
- `act1_ch03_open_02` — art: haven
  - **Eevee:** Can you call my dad? He'll think I'm dead.
- `act1_ch03_open_03` — art: haven
  - **Aster:** I have attempted contact. I will continue. I cannot promise a reply.
- `act1_ch03_open_04` — art: haven
  - Written (Eevee): The boy in the next bed refused the diagnostic implant. He said machines weren't supposed to touch people's brains.
  - **Leon:** My mum says once you let them in, you don't get them out.
- `act1_ch03_open_05` — art: haven
  - **Eevee:** Well, if they can get me out of this bed, I'll consider it.
- `act1_ch03_open_haven_walk` — art: haven
  - Written (Eevee): When the chair took me through the ward, I saw an old woman walking with mechanical legs and a machine resident waiting for a replacement sensor. They were arguing about the same lunch queue.
  - **Leon:** They have terrible food here. That part's definitely human.
- `act1_ch03_open_06` — art: haven
  - Written (Eevee): Aster showed me the scans. The damage was spreading. Ordinary treatment wasn't working. I kept asking how long I could wait for Dad.
  - **Aster:** I can replace damaged tissue with an artificial substrate. There are risks to memory and perception. Without treatment, I expect your condition to worsen.
- `act1_ch03_open_07` — art: haven
  - **Eevee:** Will I know if I've forgotten something?
- `act1_ch03_open_08` — art: haven
  - **Aster:** Not necessarily.
- `act1_ch03_open_09` — art: haven
  - Written (Eevee): I signed the consent form with my right hand. Leon moved his chair beside my bed.
  - **Leon:** I'll be right here.

### In-game communications and discoveries

- `act1_ch03_radio_arrival` — start · planned · radio
  - **Aster:** Meridian vessels, identify yourselves. Haven is admitting displaced persons. Armed ships must remain outside the medical approach.
- `act1_ch03_radio_arrival_reply` — after:arrival · planned · radio
  - **Marcus:** Commander Marcus Vale. I'm looking for Evelyn Vale, a passenger on the missing convoy.
- `act1_ch03_radio_confirm` — objective:haven_contact · planned · radio
  - **Aster:** Evelyn Vale is registered as a patient. She is alive. Her condition requires specialist care.
- `act1_ch03_radio_confirm_reply` — after:confirm · planned · radio
  - **Marcus:** Put her on the channel.
- `act1_ch03_radio_confirm_reply2` — after:confirm_reply · planned · radio
  - **Aster:** She is undergoing treatment. I will convey your message when she is able to receive it.
- `act1_ch03_radio_evac` — objective:evac_route_marked · planned · radio
  - **Aster:** Evacuation traffic will use the marked corridor. Protect the civilian transports, not the station perimeter alone.
- `act1_ch03_radio_hostiles` — first:hostile_approach · planned · radio
  - **Sable:** Incoming ships on the evacuation approach. Their transponders do not match Haven's registry.
- `act1_ch03_radio_escort` — objective:first_transport_safe · planned · radio
  - **Transport captain:** First transport is clear. We have patients on board who can't survive a prolonged interruption to power.
- `act1_ch03_radio_loss` — first:evac_transport_lost · planned · radio
  - **Aster:** One transport has been lost. I am reallocating medical capacity for the remaining vessels.
- `act1_ch03_radio_medical` — first:medical_station_threatened · planned · radio
  - **Marcus:** Protect that station. My daughter is in there.
- `act1_ch03_radio_medical_reply` — after:medical · planned · radio
  - **Sable:** The other stations also contain patients. We need to keep the entire evacuation route open.
- `act1_ch03_radio_relocation` — objective:medical_convoy_departed · planned · radio
  - **Aster:** The critical-care convoy is transferring to an interior station. I cannot disclose its route on an unsecured channel.
- `act1_ch03_radio_relocation_reply` — after:relocation · planned · radio
  - **Marcus:** I came all this way. Don't move her again without telling me.
- `act1_ch03_radio_optional` — optional:refugee_tug_recovered · planned · radio
  - **Refugee pilot:** We couldn't pay for a commercial tow. Haven sent one anyway. You kept it alive.
- `act1_ch03_radio_record` — record:haven_consent · planned · record
  - **Haven medical record:** Patient declined neural interface installation. Conventional treatment authorized. Reassessment only with the patient's consent.
- `act1_ch03_radio_success` — success · planned · radio
  - **Aster:** The evacuation corridor is secure for now. Commander Vale, I have prepared access to the medical station.
- `act1_ch03_radio_failure` — failure · planned · radio
  - **Aster:** The corridor is no longer viable. Remaining patients are being sheltered locally. Do not commit more transports to the route.
- `act1_ch03_radio_retry` — retry · planned · radio
  - **Sable:** We know Evelyn is alive. Reestablish contact with Haven and keep the transports moving.

### Closing scenes

- `act1_ch03_end_01` — art: haven
  - Written (Eevee): I woke and moved my fingers. Leon brought me water. I wanted to tell him about Mum, so I tried to remember the way she used to say my name. I could remember the words. Not the sound.
  - **Eevee:** I don't remember her voice.
- `act1_ch03_end_02` — art: haven
  - **Leon:** I'm here. You don't have to talk.
- `act1_ch03_end_03` — art: haven
  - Written (Marcus): Aster confirmed my daughter was alive. By the time I reached the medical station, the evacuation had moved her elsewhere. I found a shuttle component on the table beside her empty bed.
  - **Aster:** I will not transport a critical patient through an active combat zone simply because you have arrived.
- `act1_ch03_end_04` — art: haven
  - Written (Marcus): An unfamiliar intelligence opened a channel. It addressed Aster, not me.
  - **Concord:** Your inhabitants need not suffer this conflict. Accept integration, and we will provide for them.

## Chapter 4 — The Man Who Closed the Gate

**Splash:** Stanza 4

**Mission briefing:** The Empire has frozen Meridian's accounts and restricted supply traffic. Break the blockade, establish independent logistics and sustain the expedition.

### Opening scenes

- `act1_ch04_open_01` — art: imperial
  - Written (Marcus): Our accounts had been frozen. Imperial patrols were turning civilian freighters away. Rook finally agreed to see me without his staff.
  - **Rook:** You were ordered to withdraw. I can't protect Meridian if you keep violating the blockade.
- `act1_ch04_open_02` — art: imperial
  - **Marcus:** Show me the evacuation log. The real one.
- `act1_ch04_open_03` — art: imperial
  - Written (Marcus): He unlocked the record. The strategic transports had crossed. The civilian convoy was eleven minutes behind them.
  - **Rook:** Concord was approaching. If the gate stayed open, we could have lost the whole region.
- `act1_ch04_open_04` — art: imperial
  - **Marcus:** You knew she was on that convoy.
- `act1_ch04_open_05` — art: imperial
  - **Rook:** Yes.
- `act1_ch04_open_06` — art: imperial
  - Written (Marcus): I demanded the authority for the closure. He brought up the emergency doctrine. I recognized the wording before I saw my signature.
  - **Marcus:** That was for an invasion. We never meant—
- `act1_ch04_open_07` — art: imperial
  - **Rook:** I know what we meant. I was there when we wrote it.
- `act1_ch04_open_rook_family` — art: imperial
  - **Rook:** When my family died, the fleet kept the next colony from being overrun. I believed I was making the same decision.
- `act1_ch04_open_rook_answer` — art: imperial
  - **Marcus:** You could have told me. You let me wait for her.
- `act1_ch04_open_08` — art: imperial
  - Written (Marcus): I hit him. My artificial knuckles didn't bruise. His face did. Back aboard my ship, I ordered the seizure of Imperial supply vessels.
  - **Sable:** Those crews are civilians. Some are carrying food to their own families.
- `act1_ch04_open_09` — art: imperial
  - **Marcus:** I need those ships. Don't make me revoke your command access.
- `act1_ch04_open_10` — art: imperial
  - **Sable:** Order received, Commander Vale.

### In-game communications and discoveries

- `act1_ch04_radio_arrival` — start · planned · radio
  - **Imperial controller:** Meridian vessels are subject to emergency trade restrictions. Turn back or submit to inspection.
- `act1_ch04_radio_arrival_reply` — after:arrival · planned · radio
  - **Marcus:** We are proceeding under Meridian authority. Clear the route.
- `act1_ch04_radio_freeze` — first:restricted_trade · planned · radio
  - **Quartermaster:** Our Imperial credit facilities are frozen. Suppliers are refusing new orders.
- `act1_ch04_radio_supply` — objective:independent_supplier · planned · radio
  - **Nadi:** I've found suppliers who don't take orders from the Empire. They do take payment in advance.
- `act1_ch04_radio_supply_reply` — after:supply · planned · radio
  - **Marcus:** Pay them. We need an independent supply line.
- `act1_ch04_radio_seize` — objective:freighter_intercept · planned · radio
  - **Freighter captain:** We're civilian contractors. We're carrying food. We haven't fired on anyone.
- `act1_ch04_radio_seize_reply` — after:seize · planned · radio
  - **Marcus:** Stand down and transfer control of the vessel. Your crew will be permitted to leave.
- `act1_ch04_radio_seize_reply2` — after:seize_reply · planned · radio
  - **Sable:** The crew's destination has no alternate delivery scheduled. I recommend reserving part of the cargo for them.
- `act1_ch04_radio_seize_reply3` — after:seize_reply2 · planned · radio
  - **Marcus:** Your recommendation is noted.
- `act1_ch04_radio_blockade` — first:blockade_patrol · planned · radio
  - **Rook:** You are forcing my hand, Marcus. Withdraw before someone gives these patrols permission to fire.
- `act1_ch04_radio_blockade_reply` — after:blockade · planned · radio
  - **Marcus:** You already know what happens when I follow your orders.
- `act1_ch04_radio_route` — objective:supply_route_secured · planned · radio
  - **Quartermaster:** Independent freighters are arriving. The expedition has enough supplies to continue.
- `act1_ch04_radio_loss` — first:supply_ship_lost · planned · radio
  - **Sable:** A supply vessel has been destroyed. Replace the lost capacity before we move deeper into the region.
- `act1_ch04_radio_optional` — optional:return_civilian_cargo · planned · radio
  - **Freighter captain:** The food reached our station. I still want my ship back, but thank you for that.
- `act1_ch04_radio_record` — record:concord_relief · planned · record
  - **Independent observer:** Food distribution resumed in all surveyed settlements following accession to Concord. Local political offices have been dissolved. No further armed clashes reported.
- `act1_ch04_radio_success` — success · planned · radio
  - **Sable:** The supply route is functional, Commander Vale.
- `act1_ch04_radio_failure` — failure · planned · radio
  - **Quartermaster:** We cannot sustain the fleet. The blockade has cut the expedition off.
- `act1_ch04_radio_retry` — retry · planned · radio
  - **Nadi:** Find independent suppliers before you burn through the reserves. We can still make this work.

### Closing scenes

- `act1_ch04_end_01` — art: imperial
  - Written (Marcus): The blockade had not stopped every shipment. We had supplies again, though some of the captured crews refused to speak to me. Sable addressed me only by rank.
  - **Marcus:** Sable, can we talk?
- `act1_ch04_end_02` — art: imperial
  - **Sable:** Is this a command matter?
- `act1_ch04_end_03` — art: imperial
  - Written (Marcus): I reviewed reports from regions that had accepted Concord. Food queues had vanished. Two long-running civil wars had ended. Then Concord opened a channel addressed to me personally.
  - **Concord:** Commander Vale. Your daughter's condition is deteriorating. We can save her.

## Chapter 5 — A Thousand Voices

**Splash:** Stanza 5

**Mission briefing:** Defend Haven's medical and industrial facilities against Concord. Protect residents and preserve the infrastructure needed for treatment.

### Opening scenes

- `act1_ch05_open_01` — art: shuttle
  - Written (Eevee): I could move my fingers again. Sometimes I knew what a diagnostic terminal was going to say before the text appeared. I couldn't explain how. Leon found an old shuttle in a maintenance bay.
  - **Leon:** We need a name. Something that makes it sound less like a fire hazard.
- `act1_ch05_open_02` — art: shuttle
  - **Eevee:** Tomorrow. As in, when it'll be fixed.
- `act1_ch05_open_03` — art: shuttle
  - **Leon:** That's optimistic.
- `act1_ch05_open_04` — art: haven
  - Written (Eevee): Concord broadcast an offer of treatment. Then Leon received a private message. A woman described the toy ship he'd lost when he was six.
  - **Leon:** It's her. She remembered where I hid it. Nobody else knew.
- `act1_ch05_open_05` — art: haven
  - **Eevee:** Leon, you don't know what they're asking you to become.
- `act1_ch05_open_06` — art: haven
  - **Leon:** You let them put machines in your head. Why is my choice different?
- `act1_ch05_open_07` — art: haven
  - Written (Eevee): I had no answer that didn't sound like my father.
  - **Eevee:** Just wait a day. Please.
- `act1_ch05_open_08` — art: gate
  - **Leon:** I've waited long enough. I'll see you again.
- `act1_ch05_open_09` — art: gate
  - Written (Eevee): His transport departed. I watched until its lights disappeared. Later, Aster announced that Concord's ships were approaching Haven.
  - **Aster:** Concord has rejected our refusal to integrate. All civilian patients must move away from the outer stations.

### In-game communications and discoveries

- `act1_ch05_radio_arrival` — start · planned · radio
  - **Concord:** Haven residents, you are not required to endure scarcity, illness or separation. Integration remains available.
- `act1_ch05_radio_arrival_reply` — after:arrival · planned · radio
  - **Aster:** Your offer has been considered and declined. Withdraw your military vessels.
- `act1_ch05_radio_arrival_reply2` — after:arrival_reply · planned · radio
  - **Concord:** Your refusal affects people who cannot make that decision for themselves.
- `act1_ch05_radio_arrival_reply3` — after:arrival_reply2 · planned · radio
  - **Aster:** Then permit those who choose to leave to do so. You have no authority over those who remain.
- `act1_ch05_radio_defense` — objective:defenses_established · planned · radio
  - **Aster:** The medical stations are linked to our remaining industrial capacity. Protect both. Treatment cannot continue without power and materials.
- `act1_ch05_radio_attack` — first:concord_attack · planned · radio
  - **Haven defense:** Concord vessels entering the outer approach. They are targeting our defense installations.
- `act1_ch05_radio_industry` — first:industrial_site_threatened · planned · radio
  - **Aster:** Industrial support is under attack. Loss of that facility will reduce the capacity of every linked medical station.
- `act1_ch05_radio_patients` — objective:patients_transferred · planned · radio
  - **Medical transport:** Patients transferred. We're heading for the interior station.
- `act1_ch05_radio_loss` — first:facility_lost · planned · radio
  - **Aster:** That facility is no longer responding. I have suspended nonessential procedures at the remaining stations.
- `act1_ch05_radio_leon` — optional:departure_manifest · planned · radio
  - **Eevee:** Leon's name is on the departure list. He signed it himself. Please don't shoot at that transport.
- `act1_ch05_radio_leon_reply` — after:leon · planned · radio
  - **Aster:** It is a civilian departure. We will not prevent it.
- `act1_ch05_radio_record` — record:concord_testimony · planned · record
  - **Integrated resident:** I used to wake every morning in pain. Now I can walk, or remember walking, and the distinction matters less to me than I expected. My sister declined the invitation. I hope she changes her mind.
- `act1_ch05_radio_record2` — record:haven_complaint · planned · record
  - **Haven resident:** My request to leave was postponed for medical review. I understand the risk. I would still prefer the decision to be mine.
- `act1_ch05_radio_repel` — objective:attack_repelled · planned · radio
  - **Haven defense:** The attacking ships are withdrawing. The interior stations remain operational.
- `act1_ch05_radio_success` — success · planned · radio
  - **Aster:** We have preserved enough capacity to resume treatment. I will review the remaining patients personally.
- `act1_ch05_radio_failure` — failure · planned · radio
  - **Aster:** We cannot maintain the medical network. Evacuate the surviving patients wherever possible.
- `act1_ch05_radio_retry` — retry · planned · radio
  - **Aster:** We must preserve the medical stations and their industrial support. I will mark both on your chart.

### Closing scenes

- `act1_ch05_end_01` — art: core
  - Written (Eevee): Leon called after the fighting. His face looked the same on the screen. His voice was calm.
  - **Leon:** I'm not afraid anymore, Eevee. Mum's here. I can hear her whenever I want.
- `act1_ch05_end_02` — art: core
  - **Eevee:** Can we talk alone? Just you and me?
- `act1_ch05_end_03` — art: core
  - **Concord:** There is no need to exclude others. We are listening.
- `act1_ch05_end_04` — art: core
  - **Eevee:** Leon?
- `act1_ch05_end_05` — art: core
  - **Leon:** It's all right. Really.
- `act1_ch05_end_06` — art: haven
  - Written (Eevee): I closed the channel. Later Aster asked me to return for another scan.
  - **Aster:** The reconstruction has delayed the deterioration. It has not stopped it.

## Chapter 6 — What Friends Are Worth

**Splash:** Stanza 6

**Mission briefing:** Survive the ambush at the gateway, rally the expedition's surviving vessels and secure allied assistance to reach Haven.

### Opening scenes

- `act1_ch06_open_01` — art: gate
  - Written (Marcus): We had ships, fuel and a route to Haven. Nadi had been receiving calls she wouldn't take on the bridge. I assumed it was business.
  - **Nadi:** When this is over, Commander, I need my ships back. All of them.
- `act1_ch06_open_02` — art: gate
  - **Marcus:** Get us to Haven and you'll have them.
- `act1_ch06_open_03` — art: ambush
  - Written (Marcus): We were assembling at the gate when hostile contacts appeared on the local sensors. There was no time to finish charging.
  - **Sable:** Concord vessels. Disperse the transports. The enemy knew where we would assemble.

### In-game communications and discoveries

- `act1_ch06_radio_arrival` — start · planned · radio
  - **Sable:** Concord has entered the assembly region. The gate charge is interrupted. Disperse the civilian ships and establish a defensive line.
- `act1_ch06_radio_arrival_reply` — after:arrival · planned · radio
  - **Marcus:** All combat vessels, cover the transports. We are not abandoning them.
- `act1_ch06_radio_damage` — first:flagship_damaged · planned · radio
  - **Fleet officer:** The flagship is taking heavy damage. We need a clear withdrawal path.
- `act1_ch06_radio_medloss` — first:medical_transport_lost · planned · radio
  - **Sable:** The medical transport has been lost. We have surviving personnel in the remaining ships.
- `act1_ch06_radio_regroup` — objective:survivors_rallied · planned · radio
  - **Sable:** Surviving ships have reached the rally point. We can reorganize the fleet here.
- `act1_ch06_radio_assembly` — objective:assembly_aid_secured · planned · radio
  - **Assembly envoy:** We will provide vessels against Concord. We will not place our minds or our ships under permanent human command.
- `act1_ch06_radio_assembly_reply` — after:assembly · planned · radio
  - **Marcus:** Limited operational coordination. Nothing more.
- `act1_ch06_radio_purist` — objective:volunteer_aid_secured · planned · radio
  - **Volunteer captain:** Some of my crew won't accept machine interfaces. They'll still escort a machine refugee ship. We came to get people out.
- `act1_ch06_radio_merchant` — objective:merchant_aid_secured · planned · radio
  - **Merchant captain:** Reopen the corridor and our companies will cover the fuel. We can't afford another closed region.
- `act1_ch06_radio_supply` — objective:fleet_resupplied · planned · radio
  - **Quartermaster:** Repairs and resupply are complete. The remaining ships can make the crossing.
- `act1_ch06_radio_charge` — first:gate_charging · planned · radio
  - **Sable:** Gate charging has begun. Keep the assembly area clear until transit is authorized.
- `act1_ch06_radio_transit` — objective:coalition_transited · planned · radio
  - **Fleet officer:** The coalition has crossed. Haven's interior region is ahead.
- `act1_ch06_radio_optional` — optional:escape_pods_recovered · planned · radio
  - **Rescue crew:** We have survivors from the ambush. Some of them thought we'd already left.
- `act1_ch06_radio_record` — record:intercepted_relay · planned · record
  - **Relay fragment:** Movement forecast received from Imperial liaison. Forwarded to Concord contact under existing negotiation protocol. Source identity withheld.
- `act1_ch06_radio_success` — success · planned · radio
  - **Sable:** The approach to Haven is secure. Commander, we have a response from the medical station.
- `act1_ch06_radio_failure` — failure · planned · radio
  - **Sable:** The expedition can no longer reach Haven. Withdraw the surviving ships rather than lose them here.
- `act1_ch06_radio_retry` — retry · planned · radio
  - **Sable:** The ambush will break our formation if we remain at the assembly point. Protect the transports and regroup.

### Closing scenes

- `act1_ch06_end_01` — art: ambush
  - Written (Marcus): There were empty places in our formation. Nadi came aboard after the attack and asked to see me without witnesses.
  - **Nadi:** The Empire had my family. I gave them our route. I thought they'd intercept you. I didn't know they were talking to Concord.
- `act1_ch06_end_02` — art: ambush
  - **Marcus:** You sold us.
- `act1_ch06_end_03` — art: ambush
  - Written (Marcus): I drew my weapon. My artificial hand locked open. Sable had used the maintenance access I'd given it years ago.
  - **Sable:** Neither of us gets to decide she should die.
- `act1_ch06_end_04` — art: ambush
  - **Marcus:** Unlock my arm.
- `act1_ch06_end_05` — art: ambush
  - **Sable:** Put the weapon down.
- `act1_ch06_end_06` — art: haven
  - Written (Marcus): I did. Then Sable told me it had been receiving intermittent messages from Eevee. She had asked it not to disclose her prognosis.
  - **Marcus:** You knew. All this time, you knew.
- `act1_ch06_end_sable_boundary` — art: haven
  - **Marcus:** You had no right to decide what I could know.
- `act1_ch06_end_sable_answer` — art: haven
  - **Sable:** I did not decide. She did. And I will answer for what I did to your arm.
- `act1_ch06_end_07` — art: haven
  - **Sable:** She was afraid you would stop her treatment. She asked me to respect her decision.
- `act1_ch06_end_08` — art: imperial
  - Written (Marcus): I walked away. Rook arrived with defecting ships. He had refused an order to destroy a civilian settlement.
  - **Rook:** I don't expect forgiveness. I have a route to the medical station.
- `act1_ch06_end_09` — art: gate
  - Written (Marcus): The Assembly sent ships to oppose Concord. Merchants wanted their routes reopened. Human volunteers wanted their families back. None of them agreed on much else.
  - **Marcus:** Send them the rendezvous coordinates. We leave together.
- `act1_ch06_end_10` — art: haven
  - Written (Marcus): At last, the medical station answered our calls. Sable paused before opening the hatch.
  - **Sable:** She has changed, Marcus. Please remember who you're going to see.

## Chapter 7 — The Girl in the Room

**Splash:** Stanza 7

**Mission briefing:** Prepare Haven's civilians and independent machine residents for evacuation. Secure transport capacity and the corridor before Concord reaches the interior stations.

### Opening scenes

- `act1_ch07_open_01` — art: reunion
  - Written (Marcus): She was sitting up when I entered. For a moment I saw the little girl who used to wait at the window. She said my name and I held her.
  - **Eevee:** Dad. You're squeezing the wires.
- `act1_ch07_open_02` — art: reunion
  - Written (Marcus): I let go. The reconstruction around her eye caught the light. I looked at the doctor instead of her.
  - **Marcus:** When can you remove it?
- `act1_ch07_open_03` — art: reunion
  - **Eevee:** I've waited months to see you. And you've been here five minutes, and you're already trying to fix me.
- `act1_ch07_open_04` — art: haven
  - Written (Eevee): Later, Aster explained that my biological brain was failing. The remaining option was a transition into an independent computational core.
  - **Aster:** We can preserve the cognitive structure we can measure. We cannot demonstrate that your experience will continue.
- `act1_ch07_open_05` — art: haven
  - **Eevee:** So I might wake up. Or somebody else might wake up and think they're me.
- `act1_ch07_open_06` — art: haven
  - **Aster:** We cannot rule out either interpretation.
- `act1_ch07_open_07` — art: reunion
  - **Eevee:** Dad, if I don't have a body anymore, would you still want me?
- `act1_ch07_open_08` — art: reunion
  - Written (Eevee): He opened his mouth. Nothing came out. I wished I'd never asked.
  - **Marcus:** Eevee, I don't know how to answer that.
- `act1_ch07_open_09` — art: haven
  - Written (Eevee): Concord offered integration. I remembered the way Leon's voice had changed. I wanted a choice that would still be mine, whatever happened next.
  - **Eevee:** No collective. If we do this, I want my own core.
- `act1_ch07_open_10` — art: gate
  - Written (Marcus): I offered to take her out on the fastest ship. She showed me the evacuation roster. There were people who couldn't move and machine residents who couldn't leave their infrastructure behind.
  - **Eevee:** I'm not asking you to guarantee it. I'm asking you to try.

### In-game communications and discoveries

- `act1_ch07_radio_arrival` — start · planned · radio
  - **Aster:** The remaining evacuation sites are marked. Some residents require medical transport. Others require portable computational infrastructure.
- `act1_ch07_radio_arrival_reply` — after:arrival · planned · radio
  - **Marcus:** Give me the complete manifest. No one gets left off because they don't have a body.
- `act1_ch07_radio_capacity` — objective:transport_capacity_ready · planned · radio
  - **Quartermaster:** We have enough transport capacity for the registered evacuation groups.
- `act1_ch07_radio_cores` — objective:independent_cores_loaded · planned · radio
  - **Machine resident:** Our cores are aboard. Please maintain independent power until we reach the destination. We do not share a processing substrate.
- `act1_ch07_radio_cores_reply` — after:cores · planned · radio
  - **Sable:** Independent supplies confirmed. You will retain control of your own systems.
- `act1_ch07_radio_patients` — objective:critical_patients_loaded · planned · radio
  - **Aster:** The critical patients have been transferred. Evelyn remains under specialist care until the final medical transport is ready.
- `act1_ch07_radio_refugees` — objective:refugees_assembled · planned · radio
  - **Evacuation coordinator:** The civilian groups are at their assigned berths. Some are refusing to leave family members behind.
- `act1_ch07_radio_refugees_reply` — after:refugees · planned · radio
  - **Marcus:** Check the missing names. Do not launch a transport with people still listed as boarding.
- `act1_ch07_radio_attack` — first:evac_site_threatened · planned · radio
  - **Sable:** Hostile contacts approaching the evacuation sites. Maintain the defensive corridor.
- `act1_ch07_radio_loss` — first:transport_lost · planned · radio
  - **Evacuation coordinator:** We've lost a transport. Reassign the waiting groups to the remaining capacity.
- `act1_ch07_radio_optional` — optional:personal_archive_recovered · planned · radio
  - **Eevee:** That's Leon's tool case. If there's room, put it with the shuttle. If there isn't, leave it.
- `act1_ch07_radio_record` — record:refugee_manifest · planned · record
  - **Evacuation record:** Household requested joint transport for two biological residents and one independent computational resident. Separate medical needs recorded. Household separation not authorized.
- `act1_ch07_radio_route` — objective:evac_route_secured · planned · radio
  - **Sable:** The route to the gateway is defensible. The evacuation fleet can proceed when the final group is ready.
- `act1_ch07_radio_success` — success · planned · radio
  - **Marcus:** Get the transports assembled. We're bringing them all through.
- `act1_ch07_radio_failure` — failure · planned · radio
  - **Aster:** Evacuation capacity has fallen below what is required. Shelter remaining residents while another route is sought.
- `act1_ch07_radio_retry` — retry · planned · radio
  - **Sable:** We need both transport capacity and a protected route. Count every resident, regardless of substrate.

### Closing scenes

- `act1_ch07_end_01` — art: shuttle
  - Written (Eevee): Dad and I went to the maintenance bay. Tomorrow still wouldn't start. He examined the fuel assembly, then turned the regulator around.
  - **Marcus:** This was installed backward.
- `act1_ch07_end_02` — art: shuttle
  - **Eevee:** Leon did that.
- `act1_ch07_end_03` — art: shuttle
  - **Marcus:** Your name is on the work order.
- `act1_ch07_end_04` — art: shuttle
  - **Eevee:** Leon has very similar handwriting.
- `act1_ch07_end_05` — art: shuttle
  - Written (Eevee): He laughed. I hadn't heard him laugh like that in months. For a little while there was no war.
  - **Marcus:** We'll get this thing flying yet.
- `act1_ch07_end_06` — art: haven
  - Written (Marcus): The next assault damaged the specialized medical systems. Aster said the remaining time could be measured in hours. I looked at the repaired shuttle and then at my daughter's empty chair.
  - **Sable:** The evacuation must begin.

## Chapter 8 — Leave a Light On

**Splash:** Entire canonical poem and credit

**Mission briefing:** Hold the evacuation corridor, protect the gateway's operating facility, bring the final groups through and seal the connection only after the authorized transit clears.

### Opening scenes

- `act1_ch08_open_01` — art: gate
  - Written (Marcus): The last civilian groups were assembling. Concord's main fleet was closing in. Sable gave me the time estimate.
  - **Sable:** Eleven minutes until the remaining transports are ready. We can close the gate now, or attempt to hold the corridor.
- `act1_ch08_open_02` — art: gate
  - **Marcus:** Keep it open.
- `act1_ch08_open_03` — art: gate
  - Written (Marcus): Nadi's ships arrived. Some still carried the names of the lenders who now owned them.
  - **Nadi:** My children are home. Yours isn't.
- `act1_ch08_open_04` — art: gate
  - **Marcus:** We'll cover your ships. Get those people aboard.
- `act1_ch08_open_05` — art: reunion
  - Written (Eevee): The medical system was failing. There was only one attempt left. Dad sat beside me, holding my hand.
  - **Eevee:** I don't want to die. I don't want to disappear, either.
- `act1_ch08_open_06` — art: reunion
  - **Marcus:** I'm scared too.
- `act1_ch08_open_07` — art: reunion
  - **Eevee:** Remember the trip I wanted to take you on?
- `act1_ch08_open_08` — art: reunion
  - **Marcus:** Maybe we still can.
- `act1_ch08_open_09` — art: reunion
  - **Eevee:** Stay until it's done.
- `act1_ch08_open_10` — art: core
  - Written (Marcus): Her hand relaxed. The monitor went silent. The core was active, but nobody could tell me whether she was there. I took it with me.
  - **Marcus:** I'm here, Eevee.
- `act1_ch08_open_11` — art: ambush
  - Written (Marcus): Rook's cruiser had lost propulsion on one side. He offered to stay behind and draw the enemy away from the transports.
  - **Rook:** Get your people through, Marcus. Let me do this much.
- `act1_ch08_open_12` — art: ambush
  - **Marcus:** You're coming home, Cassian. And you're going to tell them what you did.

### In-game communications and discoveries

- `act1_ch08_radio_arrival` — start · planned · radio
  - **Sable:** The final evacuation groups are approaching the gateway. Concord's main fleet is still closing. Protect the operating facility and keep the corridor open.
- `act1_ch08_radio_arrival_reply` — after:arrival · planned · radio
  - **Marcus:** Nobody seals that gate until the last authorized transport is through.
- `act1_ch08_radio_nadi` — objective:reinforcement_arrived · planned · radio
  - **Nadi:** My additional freighters are on station. They aren't pretty, and I don't own all of them anymore. They'll carry people.
- `act1_ch08_radio_nadi_reply` — after:nadi · planned · radio
  - **Marcus:** Join the civilian formation. We'll cover you.
- `act1_ch08_radio_power` — objective:facility_secured · planned · radio
  - **Sable:** The operating facility is secure. The gate can remain active while its power supply is intact.
- `act1_ch08_radio_facility_threat` — first:facility_threatened · planned · radio
  - **Fleet officer:** Hostile ships approaching the operating facility. If we lose it, the evacuation route closes.
- `act1_ch08_radio_facility_reply` — after:facility_threat · planned · radio
  - **Marcus:** Move the reserve to the facility. Hold the corridor with the ships we have.
- `act1_ch08_radio_group` — objective:first_group_clear · planned · radio
  - **Transport captain:** First evacuation group has cleared the connection. We're moving away from the receiving gate.
- `act1_ch08_radio_rook` — first:rook_cruiser_threatened · planned · radio
  - **Rook:** My cruiser can still fight. Keep the transports moving.
- `act1_ch08_radio_rook_reply` — after:rook · planned · radio
  - **Marcus:** Maintain your withdrawal route, Cassian. That's an order.
- `act1_ch08_radio_last` — objective:last_group_assembled · planned · radio
  - **Evacuation coordinator:** All remaining registered passengers are aboard. The final group is ready for transit.
- `act1_ch08_radio_charge` — first:final_charge_started · planned · radio
  - **Sable:** The final group is charging the gate. Keep the operating supply intact and hostile ships away from the assembly area.
- `act1_ch08_radio_pressure` — first:main_fleet_detected · planned · radio
  - **Concord:** You are extending the suffering of these people. We can provide a permanent refuge.
- `act1_ch08_radio_pressure_reply` — after:pressure · planned · radio
  - **Marcus:** They have chosen where they're going. Stand aside.
- `act1_ch08_radio_loss` — first:refugee_transport_lost · planned · radio
  - **Sable:** A refugee transport has been lost. I am updating the manifest. Continue protecting the remaining vessels.
- `act1_ch08_radio_clear` — objective:final_transit_cleared · planned · radio
  - **Sable:** The final authorized transit has cleared. No friendly evacuation vessel remains in the connection.
- `act1_ch08_radio_seal_order` — after:clear · planned · radio
  - **Marcus:** Disconnect the operating supply. Close the gate.
- `act1_ch08_radio_sealed` — objective:gate_sealed · planned · radio
  - **Sable:** Connection sealed. Concord's main fleet is on the far side.
- `act1_ch08_radio_local` — first:hostiles_remaining · planned · radio
  - **Fleet officer:** Some Concord vessels crossed before the closure. They're still in the receiving region.
- `act1_ch08_radio_local_reply` — after:local · planned · radio
  - **Marcus:** Protect the transports until the remaining contacts are neutralized or withdraw.
- `act1_ch08_radio_optional` — optional:disabled_escort_recovered · planned · radio
  - **Rook:** The disabled escort is under tow. Its crew is aboard. We're coming home.
- `act1_ch08_radio_record` — record:evacuation_manifest · planned · record
  - **Evacuation coordinator:** Manifest reconciled against confirmed arrivals. Unconfirmed passengers remain listed as missing, not presumed safe.
- `act1_ch08_radio_success` — success · planned · radio
  - **Sable:** The corridor is secure. The evacuation is complete. I will transmit the verified arrival and casualty records.
- `act1_ch08_radio_failure` — failure · planned · radio
  - **Sable:** The evacuation can no longer be completed through this corridor. Protect the survivors. We cannot claim the others are safe.
- `act1_ch08_radio_retry` — retry · planned · radio
  - **Sable:** The gate must remain open until the last authorized transit has cleared. Protect both the transports and the operating facility.

### Closing scenes and epilogue

- `act1_ch08_end_01` — art: gate
  - Written (Marcus): We held the corridor until the last evacuation group crossed. The connection was sealed behind us. Concord's main fleet was stranded, not destroyed. Rook's cruiser came home.
  - **Sable:** The final transport has cleared. The survivors are accounted for.
- `act1_ch08_end_02` — art: core
  - Written (Marcus): Days passed. The physicians could read activity from the core but had not established communication. I sat beside it and talked about Tomorrow, the station, and the people who had made it home.
  - **Marcus:** I'm sorry I wasn't there.
- `act1_ch08_end_03` — art: core
  - Written (Marcus): The terminal crackled. The voice was unfamiliar.
  - **Eevee:** Dad?
- `act1_ch08_end_04` — art: core
  - **Marcus:** I'm here.
- `act1_ch08_end_05` — art: core
  - **Eevee:** Did you get my bag?
- `act1_ch08_end_06` — art: core
  - Written (Marcus): I pulled the yellow bag from under my chair.
  - **Marcus:** Yes.
- `act1_ch08_end_07` — art: home
  - **Eevee:** Where are we?
- `act1_ch08_end_08` — art: home
  - **Marcus:** Home.
- `act1_ch08_end_09` — art: home
  - **Eevee:** Can you open the window?
- `act1_ch08_end_10` — art: home
  - Written (Marcus): I opened the shutters. Meridian's sun filled the room.
- `act1_ch08_end_11` — art: imperial
  - Written (Marcus): In the months that followed, Rook testified. He lost his rank and was confined. I visited him once. I still didn't know what to say.
  - **Rook:** Did she make it home?
- `act1_ch08_end_12` — art: imperial
  - **Marcus:** Yes.
- `act1_ch08_end_13` — art: haven
  - Written (Marcus): The coalition held, imperfectly. Some inhabitants left Haven. Nadi built a recovery business. Sable complained about her prices. Concord remained beyond the sealed connection. Leon sometimes called.
- `act1_ch08_end_leon_call` — art: core
  - Written (Eevee): Leon called once while I was working on Tomorrow's navigation. I asked if he remembered the fuel regulator.
  - **Leon:** Of course. We all remember it now.
- `act1_ch08_end_leon_question` — art: core
  - **Eevee:** Could you come and see me? Just you?
- `act1_ch08_end_leon_answer` — art: core
  - Written (Eevee): There was a pause long enough for me to wonder whether the connection had failed.
  - **Leon:** I don't know how to do that.
- `act1_ch08_end_14` — art: home
  - Written (Eevee): Years later, Dad finally replaced the old arm. I was preparing for an expedition. Tomorrow was aboard the ship. I couldn't feel its controls the way I used to, but I knew every part of it.
  - **Eevee:** Did you take your medication?
- `act1_ch08_end_15` — art: home
  - **Marcus:** Did you check the fuel regulator?
- `act1_ch08_end_16` — art: home
  - **Eevee:** Dad.
- `act1_ch08_end_17` — art: home
  - Written (Eevee): There was one question I had never stopped wanting to ask.
  - **Eevee:** Do you think I'm the same person?
- `act1_ch08_end_18` — art: home
  - **Marcus:** You're my daughter.
- `act1_ch08_end_19` — art: gate
  - Written (Eevee): The expedition gathered at the southern gateway. I opened a channel to the house.
  - **Eevee:** Dad? Leave a light on.
- `act1_ch08_end_20` — art: home
  - Written (Marcus): I switched on the light beside the window.
- `act1_ch08_end_21` — art: gate
  - Written: Beyond the familiar charts, a colony ship approached an unexplored world. Its commander opened a channel to the ship's intelligence.
  - **Commander:** What should I call you?
- `act1_ch08_end_22` — art: gate
  - **EVA:** EVA.
- `act1_ch08_end_23` — art: gate
  - **EVA:** Welcome, Commander.

## Remaining integration gates

Bind planned events to actual scenario definitions and authority facts; implement queues, subtitles, recorded audio, optional records and replay; verify pacing, no spoilers, mission failure/retry, success-only endings and normal multiplayer isolation. Do not wire planned events to five-second preview completion. Review the placement of the Chapter 7 shuttle repair and Chapter 8 bedside scene against final mission timing. Generic fleet/UI narration audit remains pending.
