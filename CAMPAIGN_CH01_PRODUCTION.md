# Chapter 1 — Don't Wait Up: audiobook production

This is a production archive, not the playable mission spec. The audiobook pages and station-building expedition below are superseded for live play. The [current Chapter 1 scenario](scripts/campaign_mission.gd) uses the escort beacon, damaged transport rescue, offline Northern Gate, and relic fighter sortie to clear the alternate gate. Live radio is in [campaign_dialogue.gd](scripts/campaign_dialogue.gd).

Approved third-person narration. Marcus (Marc) Vale replaces Elias. Silent splash, three opening pages, one closing page. All text inside left panel, full-scene art. Sequential playback, progressive reveal, pause/replay/read-all and manual navigation. Other chapters grouped into at most five pages, pending third-person adaptation and recordings.

## A promise

Art: home

**Narrator:** The morning began, as many did in the Vale household, with Marcus undergoing repairs. Sable had removed the casing from his artificial arm, arranging its mechanical fingers beside his unfinished breakfast. His daughter, Evelyn, called from her school dormitory. She was sixteen, fiercely independent, and had apparently found another way to spend her savings.

**Eevee:** Guess what I bought.

**Marcus:** Please tell me it has fewer than two engines.

**Eevee:** Technically, it has none. That's why it was affordable.

**Sable:** I have inspected the shuttle. It is an excellent source of spare parts for a better shuttle.

**Eevee:** Nobody asked you, Sable.

**Marcus:** We'll take a look at it when you get home.

**Eevee:** Together? Like, actually together?

**Marcus:** Together.

**Narrator:** Marcus glanced at his duty roster. He already knew how difficult that promise would be to keep.

**Eevee:** Oh, tell Uncle Cass I got top marks in propulsion. He owes me ten credits.

**Marcus:** I'll remind him. Call me when you land. I'll leave the light on.

**Eevee:** Don't wait up, Dad.

## The last transmission

Art: gate

**Narrator:** Three days later, Evelyn's transport approached the northern gateway. Marcus was still working when her call came through. The picture was broken. Behind her, passengers were shouting. Emergency lights illuminated the corridor.

**Eevee:** Dad? Something's happening.

**Marcus:** Eevee? What's going on?

**Eevee:** They're leaving. The escorts. I can see them leaving.

**Marcus:** Where's the crew? Find someone in uniform.

**Eevee:** Nobody knows what's happening.

**Marcus:** Listen to me. Stay where you are. I'm calling Cass.

**Eevee:** Dad?

**Marcus:** I'm here.

**Eevee:** Dad, I'm scared.

**Narrator:** The transmission ended. Marcus tried calling again. Then again. Across Meridian, the northern gateway disappeared from the navigation network. Six thousand passengers went with it.

## Beyond the charts

Art: imperial

**Narrator:** Admiral Cassian Rook had served alongside Marcus for most of his adult life. He was one of the few people Marcus trusted without reservation.

**Rook:** Marc, we're investigating a power failure. Until we understand what happened, nobody is authorized to approach the connection.

**Marcus:** My daughter's on that convoy.

**Rook:** I know. We're doing everything we can.

**Marcus:** Then give me something to do.

**Rook:** Go home, Marc. I'll contact you personally when we know more.

**Narrator:** Hours passed without another call. Sable continued examining the gateway's maintenance records.

**Sable:** Marc. There is something you should see.

**Marcus:** What is it?

**Sable:** The public report identifies a power failure. The controller records indicate a manual disconnection.

**Marcus:** Someone shut it down?

**Sable:** Yes.

**Marcus:** Can we reopen it?

**Sable:** Not from this side. However, older navigation records suggest there may be another connection into the region.

**Marcus:** How old?

**Sable:** Old enough that I cannot guarantee the route still exists.

**Marcus:** Get the fleet ready.

**Sable:** The Empire has not authorized an expedition.

**Marcus:** I didn't ask them to.

**Narrator:** By morning, Meridian's shipyards were preparing for an expedition into territory absent from the Imperial charts. Marcus had no idea what he would find. He only knew who he was looking for.

## Ask Dad

Art: shuttle

**Narrator:** Before departing, Marcus visited the hangar where Evelyn's shuttle had been delivered. It was every bit as terrible as he had expected. The engine compartment was empty. Several panels were missing. A collection of mismatched components occupied the passenger seat. Sable had been generous in describing it as a source of spare parts. Inside the compartment, Marcus found a handwritten list. Most of the smaller repairs had already been crossed out. Beside the more difficult ones, Evelyn had written two words. Ask Dad. Marcus folded the paper and placed it inside his jacket.

**Sable:** Commander, the expedition is ready. The Scout has confirmed the alternate connection.

**Marcus:** How long until we can leave?

**Sable:** We're waiting for you.

**Narrator:** Marcus took one last look at the shuttle.

**Marcus:** Let's go.

## Mission communications

- act1_ch01_radio_arrival — **Sable:** We have limited resources, Commander. Establish production and prepare the expedition.
- act1_ch01_radio_arrival_reply — **Marcus:** Every hour matters. Let's get moving.
- act1_ch01_radio_industry — **Quartermaster:** Metal production is online.
- act1_ch01_radio_yard — **Sable:** We can begin constructing exploration vessels.
- act1_ch01_radio_scout — **Scout pilot:** Scout ready. Where are we looking?
- act1_ch01_radio_scout_reply — **Marcus:** Anywhere the Empire hasn't looked.
- act1_ch01_radio_gate_unknown — **Sable:** The gateway's position is charted. Its destination and condition still require a local survey.
- act1_ch01_radio_gate — **Sable:** Investigate the gateway. We need to establish where it leads.
- act1_ch01_radio_route_confirm — **Sable:** The connection is operational. We have another way into the region.
- act1_ch01_radio_route_reply — **Marcus:** Mark the route. Get everyone ready.
- act1_ch01_radio_stall — **Sable:** We need a Scout to establish the route. Select the shipyard and queue one when resources permit.
- act1_ch01_radio_loss — **Sable:** We've lost our Scout. Prepare a replacement.
- act1_ch01_radio_optional — **Scout pilot:** There's an old transmitter out here. Looks like nobody's touched it in years.
- act1_ch01_radio_success — **Marcus:** Assemble the expedition. We're going through.
- act1_ch01_radio_failure — **Sable:** We can no longer sustain the expedition. Withdraw the surviving personnel.
- act1_ch01_radio_retry — **Sable:** The northern connection is still closed. Let's establish the expedition again.

Thirteen of these cues dispatched in the old Chapter 1 expedition. The current mission has its own [live radio catalog](scripts/campaign_dialogue.gd). Original recordings are preserved separately.

## Approved Marcus casting

Option A (Callum – Husky Trickster) selected in the Marcus/EVA audition, run 47559793253. Retain conversational performance, same voice settings, and exact spoken script. Regenerate only Marcus's 22 current cues; keep Brian narration and all other voices unchanged. The earlier audition and Roderich takes are historical, not approved future casting. Publication records the exact voice ID in the canonical catalog and asset manifest.

## Archived Chapter 1 expedition — v0.208.0

Meridian starts with one station, one Small shipyard, three Harvesters, one Freighter and 1,500 GC. The fixed-seed two-region scenario names Meridian, Vesper, Hearth and Far Lantern on the departure side; Narrows Approach, Ash Reach, Longwatch and Pale Harbor beyond the alternate gateway. No unrelated AI competitor or pirates. Normal construction and travel apply. Build Industry at Meridian, expand shipyard capacity to two (Medium upgrade or second Small), construct a Scout, survey two neighboring systems, discover the alternate endpoint and transit a surviving Scout to the Narrows. No arbitrary deadline. Scout loss allows replacement; failure occurs only when no viable station or colony recovery hull remains. Existing recorded radio cues are released in order into chat and subtitle when played. The northern shutdown is narrative context, not a simulated gate state. Remaining optional beacon and retry events require actual scenario support. Tuning and graphical playtest pending.
