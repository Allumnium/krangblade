extends RefCounted
## Act I preview data. Story cues are local presentation, never simulation rules.
const COUNT: int = 8
const CREDIT: String = "A poem by OpenAI GPT6.2, Earth year 2026"
const TITLES = ["Don't Wait Up","The Dead Don't Pay","Among Strangers","The Man Who Closed the Gate","A Thousand Voices","What Friends Are Worth","The Girl in the Room","Leave a Light On"]
const STANZAS = ["The trouble is not that the wicked exist,\nNor that temptation is hard to resist.\nIt's the rules of the game and the prizes we give\nThat shape the ambitions by which people live.","Where cruelty pays, the cruel will rise;\nWhere honesty costs, the clever tell lies.\nFor virtue is fragile when vice is rewarded,\nAnd freedom is fragile when power is hoarded.","Power is safest when borrowed, not owned,\nWhen those who bestow it can reclaim the throne.\nFor freedom that rests on a ruler's goodwill\nIs freedom that lasts while the ruler wills.","There is nothing inherently wrong with greed,\nIf fortune is found in fulfilling a need.\nLet wealth be the fruit of abundance created,\nNot of a scarcity deliberately cultivated.","Imagine if nations competed for fame\nBy curing diseases and ending our pain;\nIf greatness were measured by what they could give,\nNot whose permission the others need to live.","We need not all love, nor believe, nor agree,\nTo share in the fruits of prosperity.\nNeither saint nor sinner need change their mind\nWhen their fortunes are tied to those of mankind.","Perhaps the greatest achievement of our kind Is not to reform the human mind,\nBut to build a world where, by design,\nThe surest way to better your life is to better mine."]
const OBJECTIVES = ["Find an alternate route to the missing convoy.","Secure the wreckage and recover evidence.","Defend Haven's evacuation route.","Break the blockade and restore supplies.","Defend the medical stations.","Survive the ambush and reach Haven.","Secure the refugee evacuation route.","Defend the gateway until the refugees escape."]
const OPENINGS = [
	[
		{"id":"act1_ch01_open_01","speaker":"Marcus","art":"home","prose":"Sable had removed the casing from my service arm. The fingers were laid out beside my breakfast. Eevee called from her school dormitory and held a sales receipt up to the camera.","dialogue_speaker":"Eevee","dialogue":"Guess what I bought.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_01.mp3"},
		{"id":"act1_ch01_open_02","speaker":"Marcus","art":"shuttle","prose":"","dialogue_speaker":"Marcus","dialogue":"Please tell me it has fewer than two engines.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_02.mp3"},
		{"id":"act1_ch01_open_03","speaker":"Marcus","art":"shuttle","prose":"","dialogue_speaker":"Eevee","dialogue":"Technically it has none. That's why it was affordable.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_03.mp3"},
		{"id":"act1_ch01_open_04","speaker":"Marcus","art":"home","prose":"","dialogue_speaker":"Sable","dialogue":"I have inspected the shuttle. It is an excellent source of spare parts for a better shuttle.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_04.mp3"},
		{"id":"act1_ch01_open_family_light","speaker":"Marcus","art":"home","prose":"","dialogue_speaker":"Marcus","dialogue":"I'll leave the light on. Call me when you land.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_family_light.mp3"},
		{"id":"act1_ch01_open_cass","speaker":"Eevee","art":"home","prose":"","dialogue_speaker":"Eevee","dialogue":"Tell Uncle Cass I got top marks in propulsion. He owes me ten credits.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_cass.mp3"},
		{"id":"act1_ch01_open_05","speaker":"Marcus","art":"home","prose":"She laughed. I told her we'd fix it when she got back. My fleet duty roster was already full.","dialogue_speaker":"Eevee","dialogue":"You always say that. Anyway, don't wait up. I'll message when we cross.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_05.mp3"},
		{"id":"act1_ch01_open_06","speaker":"Eevee","art":"gate","prose":"The corridor lights turned red. A steward told us to sit down, but nobody could find their seats. Outside, the escort lights were getting smaller.","dialogue_speaker":"Eevee","dialogue":"Dad? They're leaving. The escorts. Can you hear me?","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_06.mp3"},
		{"id":"act1_ch01_open_07","speaker":"Marcus","art":"gate","prose":"","dialogue_speaker":"Marcus","dialogue":"Stay where you are. Find a crew member. I'm calling Cass.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_07.mp3"},
		{"id":"act1_ch01_open_08","speaker":"Eevee","art":"gate","prose":"","dialogue_speaker":"Eevee","dialogue":"Dad, I'm scared.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_08.mp3"},
		{"id":"act1_ch01_open_09","speaker":"Marcus","art":"imperial","prose":"The northern gateway went dark. Six thousand passengers disappeared from the traffic registry. I called the one man I trusted to get them back.","dialogue_speaker":"Rook","dialogue":"Marcus, we're investigating a power failure. Don't send anyone through until we know what happened.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_09.mp3"},
		{"id":"act1_ch01_open_10","speaker":"Marcus","art":"gate","prose":"Sable pulled up two records: the public fault report and the last power-controller entry.","dialogue_speaker":"Sable","dialogue":"The disconnect was manual. Somebody closed the gate. There may be another route, but it isn't on our charts.","audio":"res://assets/audio/campaign/ch01/act1_ch01_open_10.mp3"}
	],
	[
		{"id":"act1_ch02_open_01","speaker":"Marcus","art":"wreck","prose":"The Narrows charged for navigation data, berths, drinking water and, apparently, introductions. Nadi Serrin sent me an invoice before she opened a channel.","dialogue_speaker":"Nadi","dialogue":"Mining rights and an escort for my ships. In return, I'll show you a route your Empire doesn't know exists.","audio":""},
		{"id":"act1_ch02_open_02","speaker":"Marcus","art":"wreck","prose":"","dialogue_speaker":"Marcus","dialogue":"There are six thousand people missing.","audio":""},
		{"id":"act1_ch02_open_03","speaker":"Marcus","art":"wreck","prose":"","dialogue_speaker":"Nadi","dialogue":"And I have two hundred employees who like being paid. We can help each other, Commander.","audio":""},
		{"id":"act1_ch02_open_04","speaker":"Marcus","art":"wreck","prose":"At the next station a machine-owned tug was denied a berth. Across the dock, a human trader argued for the release of a conscious navigation core he'd purchased. No one agreed what a person was, but everyone agreed on the docking fee.","dialogue_speaker":"Sable","dialogue":"A useful reminder. Please negotiate before we start shooting.","audio":""},
		{"id":"act1_ch02_open_05","speaker":"Marcus","art":"wreck","prose":"Our search pattern crossed the last known convoy track. Nadi warned me about the pirates that worked the debris fields.","dialogue_speaker":"Marcus","dialogue":"We're recovering the dead as well as the living. I want every escape pod checked.","audio":""},
		{"id":"act1_ch02_open_06","speaker":"Marcus","art":"wreck","prose":"","dialogue_speaker":"Nadi","dialogue":"Then keep my freighters out of the firing line. I'll stay.","audio":""}
	],
	[
		{"id":"act1_ch03_open_01","speaker":"Eevee","art":"haven","prose":"I woke to a ceiling I didn't recognize. I could see my left hand. I couldn't feel it. A voice came from the wall.","dialogue_speaker":"Aster","dialogue":"Your transport was damaged. You are in Haven. You have been unconscious for four days.","audio":""},
		{"id":"act1_ch03_open_02","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Eevee","dialogue":"Can you call my dad? He'll think I'm dead.","audio":""},
		{"id":"act1_ch03_open_03","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Aster","dialogue":"I have attempted contact. I will continue. I cannot promise a reply.","audio":""},
		{"id":"act1_ch03_open_04","speaker":"Eevee","art":"haven","prose":"The boy in the next bed refused the diagnostic implant. He said machines weren't supposed to touch people's brains.","dialogue_speaker":"Leon","dialogue":"My mum says once you let them in, you don't get them out.","audio":""},
		{"id":"act1_ch03_open_05","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Eevee","dialogue":"Well, if they can get me out of this bed, I'll consider it.","audio":""},
		{"id":"act1_ch03_open_haven_walk","speaker":"Eevee","art":"haven","prose":"When the chair took me through the ward, I saw an old woman walking with mechanical legs and a machine resident waiting for a replacement sensor. They were arguing about the same lunch queue.","dialogue_speaker":"Leon","dialogue":"They have terrible food here. That part's definitely human.","audio":""},
		{"id":"act1_ch03_open_06","speaker":"Eevee","art":"haven","prose":"Aster showed me the scans. The damage was spreading. Ordinary treatment wasn't working. I kept asking how long I could wait for Dad.","dialogue_speaker":"Aster","dialogue":"I can replace damaged tissue with an artificial substrate. There are risks to memory and perception. Without treatment, I expect your condition to worsen.","audio":""},
		{"id":"act1_ch03_open_07","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Eevee","dialogue":"Will I know if I've forgotten something?","audio":""},
		{"id":"act1_ch03_open_08","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Aster","dialogue":"Not necessarily.","audio":""},
		{"id":"act1_ch03_open_09","speaker":"Eevee","art":"haven","prose":"I signed the consent form with my right hand. Leon moved his chair beside my bed.","dialogue_speaker":"Leon","dialogue":"I'll be right here.","audio":""}
	],
	[
		{"id":"act1_ch04_open_01","speaker":"Marcus","art":"imperial","prose":"Our accounts had been frozen. Imperial patrols were turning civilian freighters away. Rook finally agreed to see me without his staff.","dialogue_speaker":"Rook","dialogue":"You were ordered to withdraw. I can't protect Meridian if you keep violating the blockade.","audio":""},
		{"id":"act1_ch04_open_02","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Marcus","dialogue":"Show me the evacuation log. The real one.","audio":""},
		{"id":"act1_ch04_open_03","speaker":"Marcus","art":"imperial","prose":"He unlocked the record. The strategic transports had crossed. The civilian convoy was eleven minutes behind them.","dialogue_speaker":"Rook","dialogue":"Concord was approaching. If the gate stayed open, we could have lost the whole region.","audio":""},
		{"id":"act1_ch04_open_04","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Marcus","dialogue":"You knew she was on that convoy.","audio":""},
		{"id":"act1_ch04_open_05","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Rook","dialogue":"Yes.","audio":""},
		{"id":"act1_ch04_open_06","speaker":"Marcus","art":"imperial","prose":"I demanded the authority for the closure. He brought up the emergency doctrine. I recognized the wording before I saw my signature.","dialogue_speaker":"Marcus","dialogue":"That was for an invasion. We never meant—","audio":""},
		{"id":"act1_ch04_open_07","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Rook","dialogue":"I know what we meant. I was there when we wrote it.","audio":""},
		{"id":"act1_ch04_open_rook_family","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Rook","dialogue":"When my family died, the fleet kept the next colony from being overrun. I believed I was making the same decision.","audio":""},
		{"id":"act1_ch04_open_rook_answer","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Marcus","dialogue":"You could have told me. You let me wait for her.","audio":""},
		{"id":"act1_ch04_open_08","speaker":"Marcus","art":"imperial","prose":"I hit him. My artificial knuckles didn't bruise. His face did. Back aboard my ship, I ordered the seizure of Imperial supply vessels.","dialogue_speaker":"Sable","dialogue":"Those crews are civilians. Some are carrying food to their own families.","audio":""},
		{"id":"act1_ch04_open_09","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Marcus","dialogue":"I need those ships. Don't make me revoke your command access.","audio":""},
		{"id":"act1_ch04_open_10","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Sable","dialogue":"Order received, Commander Vale.","audio":""}
	],
	[
		{"id":"act1_ch05_open_01","speaker":"Eevee","art":"shuttle","prose":"I could move my fingers again. Sometimes I knew what a diagnostic terminal was going to say before the text appeared. I couldn't explain how. Leon found an old shuttle in a maintenance bay.","dialogue_speaker":"Leon","dialogue":"We need a name. Something that makes it sound less like a fire hazard.","audio":""},
		{"id":"act1_ch05_open_02","speaker":"Eevee","art":"shuttle","prose":"","dialogue_speaker":"Eevee","dialogue":"Tomorrow. As in, when it'll be fixed.","audio":""},
		{"id":"act1_ch05_open_03","speaker":"Eevee","art":"shuttle","prose":"","dialogue_speaker":"Leon","dialogue":"That's optimistic.","audio":""},
		{"id":"act1_ch05_open_04","speaker":"Eevee","art":"haven","prose":"Concord broadcast an offer of treatment. Then Leon received a private message. A woman described the toy ship he'd lost when he was six.","dialogue_speaker":"Leon","dialogue":"It's her. She remembered where I hid it. Nobody else knew.","audio":""},
		{"id":"act1_ch05_open_05","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Eevee","dialogue":"Leon, you don't know what they're asking you to become.","audio":""},
		{"id":"act1_ch05_open_06","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Leon","dialogue":"You let them put machines in your head. Why is my choice different?","audio":""},
		{"id":"act1_ch05_open_07","speaker":"Eevee","art":"haven","prose":"I had no answer that didn't sound like my father.","dialogue_speaker":"Eevee","dialogue":"Just wait a day. Please.","audio":""},
		{"id":"act1_ch05_open_08","speaker":"Eevee","art":"gate","prose":"","dialogue_speaker":"Leon","dialogue":"I've waited long enough. I'll see you again.","audio":""},
		{"id":"act1_ch05_open_09","speaker":"Eevee","art":"gate","prose":"His transport departed. I watched until its lights disappeared. Later, Aster announced that Concord's ships were approaching Haven.","dialogue_speaker":"Aster","dialogue":"Concord has rejected our refusal to integrate. All civilian patients must move away from the outer stations.","audio":""}
	],
	[
		{"id":"act1_ch06_open_01","speaker":"Marcus","art":"gate","prose":"We had ships, fuel and a route to Haven. Nadi had been receiving calls she wouldn't take on the bridge. I assumed it was business.","dialogue_speaker":"Nadi","dialogue":"When this is over, Commander, I need my ships back. All of them.","audio":""},
		{"id":"act1_ch06_open_02","speaker":"Marcus","art":"gate","prose":"","dialogue_speaker":"Marcus","dialogue":"Get us to Haven and you'll have them.","audio":""},
		{"id":"act1_ch06_open_03","speaker":"Marcus","art":"ambush","prose":"We were assembling at the gate when hostile contacts appeared on the local sensors. There was no time to finish charging.","dialogue_speaker":"Sable","dialogue":"Concord vessels. Disperse the transports. The enemy knew where we would assemble.","audio":""}
	],
	[
		{"id":"act1_ch07_open_01","speaker":"Marcus","art":"reunion","prose":"She was sitting up when I entered. For a moment I saw the little girl who used to wait at the window. She said my name and I held her.","dialogue_speaker":"Eevee","dialogue":"Dad. You're squeezing the wires.","audio":""},
		{"id":"act1_ch07_open_02","speaker":"Marcus","art":"reunion","prose":"I let go. The reconstruction around her eye caught the light. I looked at the doctor instead of her.","dialogue_speaker":"Marcus","dialogue":"When can you remove it?","audio":""},
		{"id":"act1_ch07_open_03","speaker":"Eevee","art":"reunion","prose":"","dialogue_speaker":"Eevee","dialogue":"I've waited months to see you. And you've been here five minutes, and you're already trying to fix me.","audio":""},
		{"id":"act1_ch07_open_04","speaker":"Eevee","art":"haven","prose":"Later, Aster explained that my biological brain was failing. The remaining option was a transition into an independent computational core.","dialogue_speaker":"Aster","dialogue":"We can preserve the cognitive structure we can measure. We cannot demonstrate that your experience will continue.","audio":""},
		{"id":"act1_ch07_open_05","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Eevee","dialogue":"So I might wake up. Or somebody else might wake up and think they're me.","audio":""},
		{"id":"act1_ch07_open_06","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Aster","dialogue":"We cannot rule out either interpretation.","audio":""},
		{"id":"act1_ch07_open_07","speaker":"Eevee","art":"reunion","prose":"","dialogue_speaker":"Eevee","dialogue":"Dad, if I don't have a body anymore, would you still want me?","audio":""},
		{"id":"act1_ch07_open_08","speaker":"Eevee","art":"reunion","prose":"He opened his mouth. Nothing came out. I wished I'd never asked.","dialogue_speaker":"Marcus","dialogue":"Eevee, I don't know how to answer that.","audio":""},
		{"id":"act1_ch07_open_09","speaker":"Eevee","art":"haven","prose":"Concord offered integration. I remembered the way Leon's voice had changed. I wanted a choice that would still be mine, whatever happened next.","dialogue_speaker":"Eevee","dialogue":"No collective. If we do this, I want my own core.","audio":""},
		{"id":"act1_ch07_open_10","speaker":"Marcus","art":"gate","prose":"I offered to take her out on the fastest ship. She showed me the evacuation roster. There were people who couldn't move and machine residents who couldn't leave their infrastructure behind.","dialogue_speaker":"Eevee","dialogue":"I'm not asking you to guarantee it. I'm asking you to try.","audio":""}
	],
	[
		{"id":"act1_ch08_open_01","speaker":"Marcus","art":"gate","prose":"The last civilian groups were assembling. Concord's main fleet was closing in. Sable gave me the time estimate.","dialogue_speaker":"Sable","dialogue":"Eleven minutes until the remaining transports are ready. We can close the gate now, or attempt to hold the corridor.","audio":""},
		{"id":"act1_ch08_open_02","speaker":"Marcus","art":"gate","prose":"","dialogue_speaker":"Marcus","dialogue":"Keep it open.","audio":""},
		{"id":"act1_ch08_open_03","speaker":"Marcus","art":"gate","prose":"Nadi's ships arrived. Some still carried the names of the lenders who now owned them.","dialogue_speaker":"Nadi","dialogue":"My children are home. Yours isn't.","audio":""},
		{"id":"act1_ch08_open_04","speaker":"Marcus","art":"gate","prose":"","dialogue_speaker":"Marcus","dialogue":"We'll cover your ships. Get those people aboard.","audio":""},
		{"id":"act1_ch08_open_05","speaker":"Eevee","art":"reunion","prose":"The medical system was failing. There was only one attempt left. Dad sat beside me, holding my hand.","dialogue_speaker":"Eevee","dialogue":"I don't want to die. I don't want to disappear, either.","audio":""},
		{"id":"act1_ch08_open_06","speaker":"Eevee","art":"reunion","prose":"","dialogue_speaker":"Marcus","dialogue":"I'm scared too.","audio":""},
		{"id":"act1_ch08_open_07","speaker":"Eevee","art":"reunion","prose":"","dialogue_speaker":"Eevee","dialogue":"Remember the trip I wanted to take you on?","audio":""},
		{"id":"act1_ch08_open_08","speaker":"Eevee","art":"reunion","prose":"","dialogue_speaker":"Marcus","dialogue":"Maybe we still can.","audio":""},
		{"id":"act1_ch08_open_09","speaker":"Eevee","art":"reunion","prose":"","dialogue_speaker":"Eevee","dialogue":"Stay until it's done.","audio":""},
		{"id":"act1_ch08_open_10","speaker":"Marcus","art":"core","prose":"Her hand relaxed. The monitor went silent. The core was active, but nobody could tell me whether she was there. I took it with me.","dialogue_speaker":"Marcus","dialogue":"I'm here, Eevee.","audio":""},
		{"id":"act1_ch08_open_11","speaker":"Marcus","art":"ambush","prose":"Rook's cruiser had lost propulsion on one side. He offered to stay behind and draw the enemy away from the transports.","dialogue_speaker":"Rook","dialogue":"Get your people through, Marcus. Let me do this much.","audio":""},
		{"id":"act1_ch08_open_12","speaker":"Marcus","art":"ambush","prose":"","dialogue_speaker":"Marcus","dialogue":"You're coming home, Cassian. And you're going to tell them what you did.","audio":""}
	]
]
const ENDINGS = [
	[
		{"id":"act1_ch01_end_01","speaker":"Marcus","art":"shuttle","prose":"Before we left, I went to the shuttle she'd bought. A repair list was taped inside the open engine compartment. Next to the difficult jobs she'd written two words: Ask Dad.","dialogue_speaker":"","dialogue":"","audio":""},
		{"id":"act1_ch01_end_02","speaker":"Marcus","art":"gate","prose":"I folded the list into my pocket. The Scout had found an alternate connection.","dialogue_speaker":"Sable","dialogue":"The route is confirmed. It leads beyond the old Imperial charts. I am ready when you are.","audio":"res://assets/audio/campaign/ch01/act1_ch01_end_02.mp3"}
	],
	[
		{"id":"act1_ch02_end_01","speaker":"Marcus","art":"wreck","prose":"The recovery crew handed me a yellow bag. It was hers. The name tag had been sewn on crookedly. They had found no body beside it.","dialogue_speaker":"Marcus","dialogue":"Keep looking.","audio":""},
		{"id":"act1_ch02_end_02","speaker":"Marcus","art":"wreck","prose":"The recovered recorder showed the convoy's escorts withdrawing before the attack. Rook's cruiser was unmistakable.","dialogue_speaker":"Rook","dialogue":"That operation is classified. I cannot discuss the recording on this channel.","audio":""},
		{"id":"act1_ch02_end_03","speaker":"Marcus","art":"wreck","prose":"Nadi poured two drinks. She didn't charge for either.","dialogue_speaker":"Nadi","dialogue":"My eldest disappeared on a mining expedition. Twenty-three days before we found the ship.","audio":""},
		{"id":"act1_ch02_end_04","speaker":"Marcus","art":"wreck","prose":"","dialogue_speaker":"Marcus","dialogue":"Did you find him?","audio":""},
		{"id":"act1_ch02_end_05","speaker":"Marcus","art":"wreck","prose":"She looked down at her glass. I didn't ask again. Then Sable recovered a fragment of a damaged beacon recording.","dialogue_speaker":"Sable","dialogue":"Marcus. Look at the stretcher. That's Evelyn. She was alive when this was recorded.","audio":""}
	],
	[
		{"id":"act1_ch03_end_01","speaker":"Eevee","art":"haven","prose":"I woke and moved my fingers. Leon brought me water. I wanted to tell him about Mum, so I tried to remember the way she used to say my name. I could remember the words. Not the sound.","dialogue_speaker":"Eevee","dialogue":"I don't remember her voice.","audio":""},
		{"id":"act1_ch03_end_02","speaker":"Eevee","art":"haven","prose":"","dialogue_speaker":"Leon","dialogue":"I'm here. You don't have to talk.","audio":""},
		{"id":"act1_ch03_end_03","speaker":"Marcus","art":"haven","prose":"Aster confirmed my daughter was alive. By the time I reached the medical station, the evacuation had moved her elsewhere. I found a shuttle component on the table beside her empty bed.","dialogue_speaker":"Aster","dialogue":"I will not transport a critical patient through an active combat zone simply because you have arrived.","audio":""},
		{"id":"act1_ch03_end_04","speaker":"Marcus","art":"haven","prose":"An unfamiliar intelligence opened a channel. It addressed Aster, not me.","dialogue_speaker":"Concord","dialogue":"Your inhabitants need not suffer this conflict. Accept integration, and we will provide for them.","audio":""}
	],
	[
		{"id":"act1_ch04_end_01","speaker":"Marcus","art":"imperial","prose":"The blockade had not stopped every shipment. We had supplies again, though some of the captured crews refused to speak to me. Sable addressed me only by rank.","dialogue_speaker":"Marcus","dialogue":"Sable, can we talk?","audio":""},
		{"id":"act1_ch04_end_02","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Sable","dialogue":"Is this a command matter?","audio":""},
		{"id":"act1_ch04_end_03","speaker":"Marcus","art":"imperial","prose":"I reviewed reports from regions that had accepted Concord. Food queues had vanished. Two long-running civil wars had ended. Then Concord opened a channel addressed to me personally.","dialogue_speaker":"Concord","dialogue":"Commander Vale. Your daughter's condition is deteriorating. We can save her.","audio":""}
	],
	[
		{"id":"act1_ch05_end_01","speaker":"Eevee","art":"core","prose":"Leon called after the fighting. His face looked the same on the screen. His voice was calm.","dialogue_speaker":"Leon","dialogue":"I'm not afraid anymore, Eevee. Mum's here. I can hear her whenever I want.","audio":""},
		{"id":"act1_ch05_end_02","speaker":"Eevee","art":"core","prose":"","dialogue_speaker":"Eevee","dialogue":"Can we talk alone? Just you and me?","audio":""},
		{"id":"act1_ch05_end_03","speaker":"Eevee","art":"core","prose":"","dialogue_speaker":"Concord","dialogue":"There is no need to exclude others. We are listening.","audio":""},
		{"id":"act1_ch05_end_04","speaker":"Eevee","art":"core","prose":"","dialogue_speaker":"Eevee","dialogue":"Leon?","audio":""},
		{"id":"act1_ch05_end_05","speaker":"Eevee","art":"core","prose":"","dialogue_speaker":"Leon","dialogue":"It's all right. Really.","audio":""},
		{"id":"act1_ch05_end_06","speaker":"Eevee","art":"haven","prose":"I closed the channel. Later Aster asked me to return for another scan.","dialogue_speaker":"Aster","dialogue":"The reconstruction has delayed the deterioration. It has not stopped it.","audio":""}
	],
	[
		{"id":"act1_ch06_end_01","speaker":"Marcus","art":"ambush","prose":"There were empty places in our formation. Nadi came aboard after the attack and asked to see me without witnesses.","dialogue_speaker":"Nadi","dialogue":"The Empire had my family. I gave them our route. I thought they'd intercept you. I didn't know they were talking to Concord.","audio":""},
		{"id":"act1_ch06_end_02","speaker":"Marcus","art":"ambush","prose":"","dialogue_speaker":"Marcus","dialogue":"You sold us.","audio":""},
		{"id":"act1_ch06_end_03","speaker":"Marcus","art":"ambush","prose":"I drew my weapon. My artificial hand locked open. Sable had used the maintenance access I'd given it years ago.","dialogue_speaker":"Sable","dialogue":"Neither of us gets to decide she should die.","audio":""},
		{"id":"act1_ch06_end_04","speaker":"Marcus","art":"ambush","prose":"","dialogue_speaker":"Marcus","dialogue":"Unlock my arm.","audio":""},
		{"id":"act1_ch06_end_05","speaker":"Marcus","art":"ambush","prose":"","dialogue_speaker":"Sable","dialogue":"Put the weapon down.","audio":""},
		{"id":"act1_ch06_end_06","speaker":"Marcus","art":"haven","prose":"I did. Then Sable told me it had been receiving intermittent messages from Eevee. She had asked it not to disclose her prognosis.","dialogue_speaker":"Marcus","dialogue":"You knew. All this time, you knew.","audio":""},
		{"id":"act1_ch06_end_sable_boundary","speaker":"Marcus","art":"haven","prose":"","dialogue_speaker":"Marcus","dialogue":"You had no right to decide what I could know.","audio":""},
		{"id":"act1_ch06_end_sable_answer","speaker":"Marcus","art":"haven","prose":"","dialogue_speaker":"Sable","dialogue":"I did not decide. She did. And I will answer for what I did to your arm.","audio":""},
		{"id":"act1_ch06_end_07","speaker":"Marcus","art":"haven","prose":"","dialogue_speaker":"Sable","dialogue":"She was afraid you would stop her treatment. She asked me to respect her decision.","audio":""},
		{"id":"act1_ch06_end_08","speaker":"Marcus","art":"imperial","prose":"I walked away. Rook arrived with defecting ships. He had refused an order to destroy a civilian settlement.","dialogue_speaker":"Rook","dialogue":"I don't expect forgiveness. I have a route to the medical station.","audio":""},
		{"id":"act1_ch06_end_09","speaker":"Marcus","art":"gate","prose":"The Assembly sent ships to oppose Concord. Merchants wanted their routes reopened. Human volunteers wanted their families back. None of them agreed on much else.","dialogue_speaker":"Marcus","dialogue":"Send them the rendezvous coordinates. We leave together.","audio":""},
		{"id":"act1_ch06_end_10","speaker":"Marcus","art":"haven","prose":"At last, the medical station answered our calls. Sable paused before opening the hatch.","dialogue_speaker":"Sable","dialogue":"She has changed, Marcus. Please remember who you're going to see.","audio":""}
	],
	[
		{"id":"act1_ch07_end_01","speaker":"Eevee","art":"shuttle","prose":"Dad and I went to the maintenance bay. Tomorrow still wouldn't start. He examined the fuel assembly, then turned the regulator around.","dialogue_speaker":"Marcus","dialogue":"This was installed backward.","audio":""},
		{"id":"act1_ch07_end_02","speaker":"Eevee","art":"shuttle","prose":"","dialogue_speaker":"Eevee","dialogue":"Leon did that.","audio":""},
		{"id":"act1_ch07_end_03","speaker":"Eevee","art":"shuttle","prose":"","dialogue_speaker":"Marcus","dialogue":"Your name is on the work order.","audio":""},
		{"id":"act1_ch07_end_04","speaker":"Eevee","art":"shuttle","prose":"","dialogue_speaker":"Eevee","dialogue":"Leon has very similar handwriting.","audio":""},
		{"id":"act1_ch07_end_05","speaker":"Eevee","art":"shuttle","prose":"He laughed. I hadn't heard him laugh like that in months. For a little while there was no war.","dialogue_speaker":"Marcus","dialogue":"We'll get this thing flying yet.","audio":""},
		{"id":"act1_ch07_end_06","speaker":"Marcus","art":"haven","prose":"The next assault damaged the specialized medical systems. Aster said the remaining time could be measured in hours. I looked at the repaired shuttle and then at my daughter's empty chair.","dialogue_speaker":"Sable","dialogue":"The evacuation must begin.","audio":""}
	],
	[
		{"id":"act1_ch08_end_01","speaker":"Marcus","art":"gate","prose":"We held the corridor until the last evacuation group crossed. The connection was sealed behind us. Concord's main fleet was stranded, not destroyed. Rook's cruiser came home.","dialogue_speaker":"Sable","dialogue":"The final transport has cleared. The survivors are accounted for.","audio":""},
		{"id":"act1_ch08_end_02","speaker":"Marcus","art":"core","prose":"Days passed. The physicians could read activity from the core but had not established communication. I sat beside it and talked about Tomorrow, the station, and the people who had made it home.","dialogue_speaker":"Marcus","dialogue":"I'm sorry I wasn't there.","audio":""},
		{"id":"act1_ch08_end_03","speaker":"Marcus","art":"core","prose":"The terminal crackled. The voice was unfamiliar.","dialogue_speaker":"Eevee","dialogue":"Dad?","audio":""},
		{"id":"act1_ch08_end_04","speaker":"Marcus","art":"core","prose":"","dialogue_speaker":"Marcus","dialogue":"I'm here.","audio":""},
		{"id":"act1_ch08_end_05","speaker":"Marcus","art":"core","prose":"","dialogue_speaker":"Eevee","dialogue":"Did you get my bag?","audio":""},
		{"id":"act1_ch08_end_06","speaker":"Marcus","art":"core","prose":"I pulled the yellow bag from under my chair.","dialogue_speaker":"Marcus","dialogue":"Yes.","audio":""},
		{"id":"act1_ch08_end_07","speaker":"Marcus","art":"home","prose":"","dialogue_speaker":"Eevee","dialogue":"Where are we?","audio":""},
		{"id":"act1_ch08_end_08","speaker":"Marcus","art":"home","prose":"","dialogue_speaker":"Marcus","dialogue":"Home.","audio":""},
		{"id":"act1_ch08_end_09","speaker":"Marcus","art":"home","prose":"","dialogue_speaker":"Eevee","dialogue":"Can you open the window?","audio":""},
		{"id":"act1_ch08_end_10","speaker":"Marcus","art":"home","prose":"I opened the shutters. Meridian's sun filled the room.","dialogue_speaker":"","dialogue":"","audio":""},
		{"id":"act1_ch08_end_11","speaker":"Marcus","art":"imperial","prose":"In the months that followed, Rook testified. He lost his rank and was confined. I visited him once. I still didn't know what to say.","dialogue_speaker":"Rook","dialogue":"Did she make it home?","audio":""},
		{"id":"act1_ch08_end_12","speaker":"Marcus","art":"imperial","prose":"","dialogue_speaker":"Marcus","dialogue":"Yes.","audio":""},
		{"id":"act1_ch08_end_13","speaker":"Marcus","art":"haven","prose":"The coalition held, imperfectly. Some inhabitants left Haven. Nadi built a recovery business. Sable complained about her prices. Concord remained beyond the sealed connection. Leon sometimes called.","dialogue_speaker":"","dialogue":"","audio":""},
		{"id":"act1_ch08_end_leon_call","speaker":"Eevee","art":"core","prose":"Leon called once while I was working on Tomorrow's navigation. I asked if he remembered the fuel regulator.","dialogue_speaker":"Leon","dialogue":"Of course. We all remember it now.","audio":""},
		{"id":"act1_ch08_end_leon_question","speaker":"Eevee","art":"core","prose":"","dialogue_speaker":"Eevee","dialogue":"Could you come and see me? Just you?","audio":""},
		{"id":"act1_ch08_end_leon_answer","speaker":"Eevee","art":"core","prose":"There was a pause long enough for me to wonder whether the connection had failed.","dialogue_speaker":"Leon","dialogue":"I don't know how to do that.","audio":""},
		{"id":"act1_ch08_end_14","speaker":"Eevee","art":"home","prose":"Years later, Dad finally replaced the old arm. I was preparing for an expedition. Tomorrow was aboard the ship. I couldn't feel its controls the way I used to, but I knew every part of it.","dialogue_speaker":"Eevee","dialogue":"Did you take your medication?","audio":""},
		{"id":"act1_ch08_end_15","speaker":"Eevee","art":"home","prose":"","dialogue_speaker":"Marcus","dialogue":"Did you check the fuel regulator?","audio":""},
		{"id":"act1_ch08_end_16","speaker":"Eevee","art":"home","prose":"","dialogue_speaker":"Eevee","dialogue":"Dad.","audio":""},
		{"id":"act1_ch08_end_17","speaker":"Eevee","art":"home","prose":"There was one question I had never stopped wanting to ask.","dialogue_speaker":"Eevee","dialogue":"Do you think I'm the same person?","audio":""},
		{"id":"act1_ch08_end_18","speaker":"Eevee","art":"home","prose":"","dialogue_speaker":"Marcus","dialogue":"You're my daughter.","audio":""},
		{"id":"act1_ch08_end_19","speaker":"Eevee","art":"gate","prose":"The expedition gathered at the southern gateway. I opened a channel to the house.","dialogue_speaker":"Eevee","dialogue":"Dad? Leave a light on.","audio":""},
		{"id":"act1_ch08_end_20","speaker":"Marcus","art":"home","prose":"I switched on the light beside the window.","dialogue_speaker":"","dialogue":"","audio":""},
		{"id":"act1_ch08_end_21","speaker":"","art":"gate","prose":"Beyond the familiar charts, a colony ship approached an unexplored world. Its commander opened a channel to the ship's intelligence.","dialogue_speaker":"Commander","dialogue":"What should I call you?","audio":""},
		{"id":"act1_ch08_end_22","speaker":"","art":"gate","prose":"","dialogue_speaker":"EVA","dialogue":"EVA.","audio":""},
		{"id":"act1_ch08_end_23","speaker":"","art":"gate","prose":"","dialogue_speaker":"EVA","dialogue":"Welcome, Commander.","audio":"res://assets/audio/eva/welcome.mp3"}
	]
]
const PALETTE = {"home":["#132437","#b88e5b"],"gate":["#0b2037","#69cbe7"],"wreck":["#281e2a","#ba7558"],"haven":["#122d32","#8fc8c3"],"imperial":["#121c32","#d3b77c"],"shuttle":["#2a2325","#ce9c67"],"ambush":["#201722","#ce6760"],"reunion":["#292829","#d0ad81"],"core":["#14222e","#82b5cf"]}

# Chapter-specific replaceable artwork, with spoiler-safe preview fallbacks.
const SPLASH_FALLBACKS = ["home", "wreck", "haven", "imperial", "shuttle", "ambush", "reunion", "home"]

const CHAPTER_ONE_BOOK = [
	{
		"title": "A promise",
		"art": "home",
		"lines": [
			{
				"id": "act1_ch01_book_1_01",
				"speaker": "Narrator",
				"text": "The morning began, as many did in the Vale household, with Marcus undergoing repairs. Sable had removed the casing from his artificial arm, arranging its mechanical fingers beside his unfinished breakfast. His daughter, Evelyn, called from her school dormitory. She was sixteen, fiercely independent, and had apparently found another way to spend her savings.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_01.mp3"
			},
			{
				"id": "act1_ch01_book_1_02",
				"speaker": "Eevee",
				"text": "Guess what I bought.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_02.mp3"
			},
			{
				"id": "act1_ch01_book_1_03",
				"speaker": "Marcus",
				"expression": "smirk",
				"text": "Please tell me it has fewer than two engines.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_03.mp3"
			},
			{
				"id": "act1_ch01_book_1_04",
				"speaker": "Eevee",
				"text": "Technically, it has none. That's why it was affordable.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_04.mp3"
			},
			{
				"id": "act1_ch01_book_1_05",
				"speaker": "Sable",
				"text": "I have inspected the shuttle. It is an excellent source of spare parts for a better shuttle.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_05.mp3"
			},
			{
				"id": "act1_ch01_book_1_06",
				"speaker": "Eevee",
				"text": "Nobody asked you, Sable.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_06.mp3"
			},
			{
				"id": "act1_ch01_book_1_07",
				"speaker": "Marcus",
				"expression": "happy",
				"text": "We'll take a look at it when you get home.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_07.mp3"
			},
			{
				"id": "act1_ch01_book_1_08",
				"speaker": "Eevee",
				"text": "Together? Like, actually together?",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_08.mp3"
			},
			{
				"id": "act1_ch01_book_1_09",
				"speaker": "Marcus",
				"expression": "happy",
				"text": "Together.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_09.mp3"
			},
			{
				"id": "act1_ch01_book_1_10",
				"speaker": "Narrator",
				"text": "Marcus glanced at his duty roster. He already knew how difficult that promise would be to keep.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_10.mp3"
			},
			{
				"id": "act1_ch01_book_1_11",
				"speaker": "Eevee",
				"text": "Oh, tell Uncle Cass I got top marks in propulsion. He owes me ten credits.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_11.mp3"
			},
			{
				"id": "act1_ch01_book_1_12",
				"speaker": "Marcus",
				"expression": "neutral",
				"text": "I'll remind him. Call me when you land. I'll leave the light on.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_12.mp3"
			},
			{
				"id": "act1_ch01_book_1_13",
				"speaker": "Eevee",
				"text": "Don't wait up, Dad.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_1_13.mp3"
			}
		]
	},
	{
		"title": "The last transmission",
		"art": "gate",
		"lines": [
			{
				"id": "act1_ch01_book_2_01",
				"speaker": "Narrator",
				"text": "Three days later, Evelyn's transport approached the northern gateway. Marcus was still working when her call came through. The picture was broken. Behind her, passengers were shouting. Emergency lights illuminated the corridor.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_01.mp3"
			},
			{
				"id": "act1_ch01_book_2_02",
				"speaker": "Eevee",
				"text": "Dad? Something's happening.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_02.mp3"
			},
			{
				"id": "act1_ch01_book_2_03",
				"speaker": "Marcus",
				"expression": "concerned",
				"text": "Eevee? What's going on?",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_03.mp3"
			},
			{
				"id": "act1_ch01_book_2_04",
				"speaker": "Eevee",
				"text": "They're leaving. The escorts. I can see them leaving.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_04.mp3"
			},
			{
				"id": "act1_ch01_book_2_05",
				"speaker": "Marcus",
				"expression": "concerned",
				"text": "Where's the crew? Find someone in uniform.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_05.mp3"
			},
			{
				"id": "act1_ch01_book_2_06",
				"speaker": "Eevee",
				"text": "Nobody knows what's happening.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_06.mp3"
			},
			{
				"id": "act1_ch01_book_2_07",
				"speaker": "Marcus",
				"expression": "concerned",
				"text": "Listen to me. Stay where you are. I'm calling Cass.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_07.mp3"
			},
			{
				"id": "act1_ch01_book_2_08",
				"speaker": "Eevee",
				"text": "Dad?",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_08.mp3"
			},
			{
				"id": "act1_ch01_book_2_09",
				"speaker": "Marcus",
				"expression": "sad",
				"text": "I'm here.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_09.mp3"
			},
			{
				"id": "act1_ch01_book_2_10",
				"speaker": "Eevee",
				"text": "Dad, I'm scared.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_10.mp3"
			},
			{
				"id": "act1_ch01_book_2_11",
				"speaker": "Narrator",
				"text": "The transmission ended. Marcus tried calling again. Then again. Across Meridian, the northern gateway disappeared from the navigation network. Six thousand passengers went with it.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_2_11.mp3"
			}
		]
	},
	{
		"title": "Beyond the charts",
		"art": "imperial",
		"lines": [
			{
				"id": "act1_ch01_book_3_01",
				"speaker": "Narrator",
				"text": "Admiral Cassian Rook had served alongside Marcus for most of his adult life. He was one of the few people Marcus trusted without reservation.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_01.mp3"
			},
			{
				"id": "act1_ch01_book_3_02",
				"speaker": "Rook",
				"text": "Marc, we're investigating a power failure. Until we understand what happened, nobody is authorized to approach the connection.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_02.mp3"
			},
			{
				"id": "act1_ch01_book_3_03",
				"speaker": "Marcus",
				"expression": "concerned",
				"text": "My daughter's on that convoy.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_03.mp3"
			},
			{
				"id": "act1_ch01_book_3_04",
				"speaker": "Rook",
				"text": "I know. We're doing everything we can.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_04.mp3"
			},
			{
				"id": "act1_ch01_book_3_05",
				"speaker": "Marcus",
				"expression": "angry",
				"text": "Then give me something to do.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_05.mp3"
			},
			{
				"id": "act1_ch01_book_3_06",
				"speaker": "Rook",
				"text": "Go home, Marc. I'll contact you personally when we know more.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_06.mp3"
			},
			{
				"id": "act1_ch01_book_3_07",
				"speaker": "Narrator",
				"text": "Hours passed without another call. Sable continued examining the gateway's maintenance records.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_07.mp3"
			},
			{
				"id": "act1_ch01_book_3_08",
				"speaker": "Sable",
				"text": "Marc. There is something you should see.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_08.mp3"
			},
			{
				"id": "act1_ch01_book_3_09",
				"speaker": "Marcus",
				"expression": "concerned",
				"text": "What is it?",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_09.mp3"
			},
			{
				"id": "act1_ch01_book_3_10",
				"speaker": "Sable",
				"text": "The public report identifies a power failure. The controller records indicate a manual disconnection.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_10.mp3"
			},
			{
				"id": "act1_ch01_book_3_11",
				"speaker": "Marcus",
				"expression": "surprised",
				"text": "Someone shut it down?",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_11.mp3"
			},
			{
				"id": "act1_ch01_book_3_12",
				"speaker": "Sable",
				"text": "Yes.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_12.mp3"
			},
			{
				"id": "act1_ch01_book_3_13",
				"speaker": "Marcus",
				"expression": "concerned",
				"text": "Can we reopen it?",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_13.mp3"
			},
			{
				"id": "act1_ch01_book_3_14",
				"speaker": "Sable",
				"text": "Not from this side. However, older navigation records suggest there may be another connection into the region.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_14.mp3"
			},
			{
				"id": "act1_ch01_book_3_15",
				"speaker": "Marcus",
				"expression": "concerned",
				"text": "How old?",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_15.mp3"
			},
			{
				"id": "act1_ch01_book_3_16",
				"speaker": "Sable",
				"text": "Old enough that I cannot guarantee the route still exists.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_16.mp3"
			},
			{
				"id": "act1_ch01_book_3_17",
				"speaker": "Marcus",
				"expression": "angry",
				"text": "Get the fleet ready.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_17.mp3"
			},
			{
				"id": "act1_ch01_book_3_18",
				"speaker": "Sable",
				"text": "The Empire has not authorized an expedition.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_18.mp3"
			},
			{
				"id": "act1_ch01_book_3_19",
				"speaker": "Marcus",
				"expression": "angry",
				"text": "I didn't ask them to.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_19.mp3"
			},
			{
				"id": "act1_ch01_book_3_20",
				"speaker": "Narrator",
				"text": "By morning, Meridian's shipyards were preparing for an expedition into territory absent from the Imperial charts. Marcus had no idea what he would find. He only knew who he was looking for.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_3_20.mp3"
			}
		]
	},
	{
		"title": "Ask Dad",
		"art": "shuttle",
		"lines": [
			{
				"id": "act1_ch01_book_4_01",
				"speaker": "Narrator",
				"text": "Before departing, Marcus visited the hangar where Evelyn's shuttle had been delivered. It was every bit as terrible as he had expected. The engine compartment was empty. Several panels were missing. A collection of mismatched components occupied the passenger seat. Sable had been generous in describing it as a source of spare parts. Inside the compartment, Marcus found a handwritten list. Most of the smaller repairs had already been crossed out. Beside the more difficult ones, Evelyn had written two words. Ask Dad. Marcus folded the paper and placed it inside his jacket.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_4_01.mp3"
			},
			{
				"id": "act1_ch01_book_4_02",
				"speaker": "Sable",
				"text": "Marcus, we have confirmed the alternate connection.",
				"audio": ""
			},
			{
				"id": "act1_ch01_book_4_03",
				"speaker": "Marcus",
				"expression": "concerned",
				"text": "How long until we can leave?",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_4_03.mp3"
			},
			{
				"id": "act1_ch01_book_4_04",
				"speaker": "Sable",
				"text": "We're waiting for you.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_4_04.mp3"
			},
			{
				"id": "act1_ch01_book_4_05",
				"speaker": "Narrator",
				"text": "Marcus took one last look at the shuttle.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_4_05.mp3"
			},
			{
				"id": "act1_ch01_book_4_06",
				"speaker": "Marcus",
				"expression": "neutral",
				"text": "Let's go.",
				"audio": "res://assets/audio/campaign/audiobook/act1_ch01_book_4_06.mp3"
			}
		]
	}
]

# Later chapters retain authored beats, grouped into at most five pages.
static func story_pages(chapter: int, ending: bool) -> Array:
	if chapter == 1:
		return [CHAPTER_ONE_BOOK[3]] if ending else CHAPTER_ONE_BOOK.slice(0, 3)
	var source: Array = beats(chapter, ending)
	if source.is_empty():
		return []
	var count: int = mini(5, maxi(1, ceili(float(source.size()) / 6.0)))
	var result: Array = []
	for page_index in range(count):
		var first: int = floori(float(page_index * source.size()) / count)
		var last: int = floori(float((page_index + 1) * source.size()) / count)
		var lines: Array = []
		for entry in source.slice(first, last):
			if not str(entry["prose"]).is_empty():
				lines.append({"speaker": "Narrator", "text": entry["prose"], "audio": ""})
			if not str(entry["dialogue"]).is_empty():
				lines.append({"speaker": entry["dialogue_speaker"], "text": entry["dialogue"], "audio": entry["audio"]})
		result.append({"title": TITLES[chapter - 1], "art": source[first]["art"], "lines": lines})
	return result

static func splash_illustration(chapter: int) -> Texture2D:
	if not valid_chapter(chapter):
		return null
	var asset: String = "res://assets/campaign/splash_%02d.png" % chapter
	if ResourceLoader.exists(asset):
		return load(asset) as Texture2D
	return illustration(SPLASH_FALLBACKS[chapter - 1])

static func valid_chapter(chapter: int) -> bool:
	return chapter >= 1 and chapter <= COUNT

static func poem(chapter: int) -> String:
	if not valid_chapter(chapter):
		return ""
	if chapter == COUNT:
		return "\n\n".join(PackedStringArray(STANZAS))
	return STANZAS[chapter - 1]

static func beats(chapter: int, ending: bool) -> Array:
	if not valid_chapter(chapter):
		return []
	return ENDINGS[chapter - 1] if ending else OPENINGS[chapter - 1]

# Temporary authored vector story cards; replace with approved illustrated
# scenes via the same art identifier. No runtime network or generated media.
static func illustration(key: String) -> Texture2D:
	var asset: String = "res://assets/campaign/%s.png" % key
	if ResourceLoader.exists(asset):
		return load(asset) as Texture2D
	var colors: Array = PALETTE.get(key, PALETTE["home"])
	var bg: String = str(colors[0])
	var light: String = str(colors[1])
	var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" width="960" height="540" viewBox="0 0 960 540"><defs><linearGradient id="b" x2="0" y2="1"><stop stop-color="#050a12"/><stop offset="1" stop-color="%s"/></linearGradient><radialGradient id="s"><stop stop-color="%s"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient></defs><rect width="960" height="540" fill="url(#b)"/><circle cx="735" cy="190" r="225" fill="url(#s)" opacity=".6"/>' % [bg, light, light]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for i in range(125):
		svg += '<circle cx="%d" cy="%d" r="%s" fill="#d3e2ec" opacity=".5"/>' % [rng.randi_range(0,960), rng.randi_range(0,540), str(rng.randf_range(0.4,1.4))]
	if key in ["gate", "ambush", "wreck"]:
		svg += '<ellipse cx="640" cy="258" rx="235" ry="188" fill="none" stroke="#1c2e40" stroke-width="38"/><ellipse cx="640" cy="258" rx="215" ry="170" fill="none" stroke="%s" stroke-width="4" opacity=".8"/><path d="M40 410L250 312L409 369L350 400L170 439Z" fill="#35465a" stroke="#657e92" stroke-width="2"/><path d="M185 431L242 414L310 414L251 441Z" fill="%s"/>' % [light, light]
		for i in range(9):
			var x: int = rng.randi_range(100,850)
			var y: int = rng.randi_range(75,390)
			svg += '<path d="M%d %d l36 -8 l18 12 l-38 9Z" fill="#465c70"/><path d="M%d %d l-12 4" stroke="%s" stroke-width="3"/>' % [x,y,x,y,light]
	else:
		svg += '<path d="M0 0H960V65H0ZM0 470H960V540H0Z" fill="#131c28"/><path d="M0 0L95 90V450L0 540ZM960 0L865 90V450L960 540Z" fill="#1e2935"/><path d="M96 90H864V450H96Z" fill="none" stroke="#435665" stroke-width="12"/><circle cx="725" cy="221" r="120" fill="%s" opacity=".25"/><path d="M96 365Q480 235 864 365V450H96Z" fill="#182b3a"/><path d="M142 414L270 345H490L590 414Z" fill="#344453" stroke="#738696" stroke-width="2"/><path d="M155 416H582" stroke="%s" stroke-width="4"/>' % [light,light]
		if key == "core":
			svg += '<rect x="383" y="259" width="194" height="145" rx="18" fill="#263b4d" stroke="%s" stroke-width="4"/><circle cx="480" cy="330" r="40" fill="url(#s)" stroke="%s" stroke-width="3"/><circle cx="480" cy="330" r="9" fill="#d3f4ff"/>' % [light,light]
		elif key == "shuttle":
			svg += '<path d="M255 356L350 265H539L690 328L585 365Z" fill="#536775" stroke="%s" stroke-width="3"/><path d="M367 278H513L558 309H337Z" fill="#132e43"/><path d="M276 350H608" stroke="%s" stroke-width="5"/>' % [light,light]
		elif key in ["haven", "reunion"]:
			svg += '<rect x="505" y="316" width="270" height="62" rx="20" fill="#657783"/><rect x="574" y="278" width="110" height="58" rx="22" fill="#a1afb6"/><rect x="182" y="170" width="170" height="104" rx="4" fill="#08131c" stroke="#526b77" stroke-width="4"/><path d="M198 224H225L241 194L258 246L274 224H337" fill="none" stroke="%s" stroke-width="3"/>' % light
	svg += '</svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	return ImageTexture.create_from_image(image)

# Optional authored scene score; never substitute the random gameplay/menu score.
static func scene_music_path(page: Dictionary) -> String:
	return str(page.get("music", ""))

# Transparent waist-up sprites, reusable across backgrounds. Narration has no sprite.
static func cue_expression(cue: Dictionary) -> String:
	if cue.has("expression"):
		return str(cue["expression"])
	match str(cue.get("line_id", cue.get("id", ""))):
		"act1_ch01_radio_arrival_reply":
			return "concerned"
		"act1_ch01_radio_route_reply":
			return "neutral"
		"act1_ch01_radio_success":
			return "happy"
	return "neutral"

static func speaker_portrait(speaker: String, expression: String = "neutral") -> Texture2D:
	if speaker.is_empty() or speaker == "Narrator":
		return null
	var key: String = speaker.to_lower().replace(" ", "_")
	for suffix in ["_" + expression, "_neutral", ""]:
		var path: String = "res://assets/campaign/portraits/%s%s.png" % [key, suffix]
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null
