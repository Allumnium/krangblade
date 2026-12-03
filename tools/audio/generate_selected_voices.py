"""Generate isolated unit lines from the exact user-approved casting manifest."""
import json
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
        for action, line in zip(("select", "move", "attack"), lines):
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
