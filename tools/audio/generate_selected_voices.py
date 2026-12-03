"""Generate isolated unit lines from the exact user-approved casting manifest."""
import json
import sys
import subprocess
import urllib.parse
from pathlib import Path
from generate_voice import request, CATALOG

SELECTIONS = [
  [
    "fighter",
    "B",
    "fighter",
    [
      "Standing by.",
      "Changing vector.",
      "Going in hot."
    ]
  ],
  [
    "cruiser",
    "B",
    "cruiser",
    [
      "Awaiting orders.",
      "Helm, bring us around.",
      "All batteries, engage."
    ]
  ],
  [
    "destroyer",
    "C",
    "destroyer",
    [
      "You have the bridge.",
      "Set our heading.",
      "Open fire."
    ]
  ],
  [
    "railgun_ship",
    "A",
    "railgun",
    [
      "Fire control standing by.",
      "Repositioning.",
      "Firing solution acquired."
    ]
  ],
  [
    "scout",
    "A",
    "scout",
    [
      "Ready to explore.",
      "Let's take a look."
    ]
  ],
  [
    "harvester",
    "C",
    "harvester",
    [
      "Ready for another shift.",
      "Moving the rig."
    ]
  ],
  [
    "freighter",
    "A",
    "freighter",
    [
      "Cargo captain here.",
      "Setting course."
    ]
  ],
  [
    "science_ship",
    "B",
    "lab",
    [
      "Research team online.",
      "We'll investigate."
    ]
  ],
  [
    "colony_ship",
    "A",
    "colony",
    [
      "Expedition standing by.",
      "Onward, then."
    ]
  ],
  [
    "pirate",
    "A",
    "pirate",
    [
      "Anything worth taking?"
    ]
  ]
]
EXTRA = {
  "fighter": [
    "I'm on it.",
    "Copy, command.",
    "Let's move.",
    "Loud and clear.",
    "Flight path confirmed.",
    "Checking out. Clear skies."
  ],
  "cruiser": [
    "Orders received.",
    "Helm, execute.",
    "Understood, command.",
    "We'll handle it.",
    "Proceeding as ordered.",
    "Standing down."
  ],
  "destroyer": [
    "Make it so.",
    "All hands, ready.",
    "The order is given.",
    "You have my word.",
    "Helm, carry on.",
    "Our watch has ended."
  ],
  "railgun": [
    "Coordinates received.",
    "Systems ready.",
    "Confirmed.",
    "Calculations complete.",
    "Executing orders.",
    "Powering down."
  ],
  "scout": [
    "Oh, over there?",
    "Sure, why not?",
    "This looks interesting.",
    "Probably safe!",
    "Yep, I see it.",
    "Guess I'm going home!"
  ],
  "harvester": [
    "Right away, boss.",
    "Let's get to work.",
    "Engines running.",
    "On the clock.",
    "We've got it covered.",
    "That's my last shift."
  ],
  "freighter": [
    "Route confirmed.",
    "Rolling out.",
    "Cargo secure.",
    "Dispatch received.",
    "On schedule.",
    "Final delivery complete."
  ],
  "lab": [
    "An interesting proposition.",
    "Understood.",
    "Adjusting our course.",
    "Let's investigate.",
    "Parameters accepted.",
    "Concluding operations."
  ],
  "colony": [
    "Course confirmed.",
    "We'll get there safely.",
    "Navigation plotted.",
    "We're on our way.",
    "For a new beginning.",
    "It's been an honor."
  ],
  "pirate": [
    "You got it.",
    "Fine by me.",
    "Let's get moving.",
    "Whatever pays.",
    "Aye, boss.",
    "I'm taking my cut and leaving."
  ]
}
RADIO = "highpass=f=450,lowpass=f=2700,equalizer=f=1500:t=q:w=1.2:g=4,acompressor=threshold=0.08:ratio=6:attack=5:release=60,alimiter=limit=0.8"
OUT = Path("selected-unit-voices")

def main():
    manifest = json.loads(Path("voice-auditions/manifest.json").read_text())
    entries = {(x["role"], x["option"]): x for x in manifest}
    plan = []
    for role, option, prefix, lines in SELECTIONS:
        selected = entries[(role, option)]
        if not selected.get("voice_id"):
            raise SystemExit("Missing selected voice ID: " + role)
        actions = ("select", "move", "attack")
        if "--extra" in sys.argv:
            lines = EXTRA[prefix]
            actions = tuple("command_%d" % i for i in range(1, 6)) + ("disband",)
        for action, line in zip(actions, lines):
            plan.append({"file": prefix + "_" + action + ".mp3", "role": role,
                         "option": option, "voice_id": selected["voice_id"],
                         "voice_name": selected["voice_name"], "text": line})
    OUT.mkdir(exist_ok=True)
    (OUT / "manifest.json").write_text(json.dumps(plan, indent=2) + "\n")
    for entry in plan:
        target = OUT / entry["file"]
        if target.exists():
            raise SystemExit("Refusing to overwrite " + str(target))
        raw = target.with_suffix(".raw")
        audio, kind = request("/v1/text-to-speech/" + urllib.parse.quote(entry["voice_id"], safe="") + "?output_format=mp3_44100_128",
                              {"text": entry["text"], "model_id": CATALOG["model_id"], "voice_settings": CATALOG["voice_settings"]})
        if not kind.startswith("audio/") or len(audio) < 128:
            raise SystemExit("Invalid audio: " + entry["file"])
        raw.write_bytes(audio)
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(raw), "-af", RADIO, "-ac", "1", "-b:a", "128k", str(target)], check=True)
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(target), "-f", "null", "-"], check=True)
        raw.unlink()
        print("Generated " + entry["file"], flush=True)

if __name__ == "__main__":
    main()
