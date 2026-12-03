"""Generate the fixed, approved twelve SFX auditions; no runtime asset changes."""
import csv
import json
import os
from pathlib import Path
import urllib.request
import urllib.error

CATALOG = [
  [
    "warning",
    0.8,
    "Urgent double-pulse electronic bridge alarm, low metallic rasp under two sharp rising beeps, unmistakable tactical danger, immediate attack, clean abrupt end",
    "Short descending three-tone radar threat alarm, bright digital chirps with a dark low impact, urgent but not painful, immediate attack, clean end"
  ],
  [
    "ship_ready",
    0.7,
    "Clean futuristic hangar launch confirmation, two ascending rounded electronic tones with a tiny mechanical latch, confident and restrained",
    "Short bright starship systems-online chirp, warm glassy three-note rising flourish, crisp finish, clearly positive"
  ],
  [
    "complete",
    0.7,
    "Industrial machine completion signal, satisfying mechanical clunk followed by a soft high confirmation tone, clean and short",
    "Futuristic construction finished notification, compact two-note metallic bell and soft electronic shimmer, warm and precise"
  ],
  [
    "order",
    0.5,
    "Single crisp tactical console confirmation, dry relay click immediately followed by a short mid-pitched digital pip",
    "Short radio-console command accepted sound, soft low electronic tick followed by a quick upward frequency blip, no static tail"
  ],
  [
    "objective_complete",
    1,
    "Rewarding three-note ascending crystalline electronic chime resolving into a warm harmonic tone, compact achievement notification",
    "Short triumphant futuristic achievement sting, layered bell tones and a restrained low synth accent, bright resolved ending"
  ],
  [
    "click",
    0.5,
    "Very brief soft tactile mechanical interface button click with a tiny rounded electronic tick, onset within first 50 milliseconds, rest silence",
    "Very brief clean futuristic touchscreen tap, single dry high-mid digital pop with a subtle low body, onset within first 50 milliseconds, rest silence"
  ]
]
ROOT = Path("sfx-auditions")
MODEL = "eleven_text_to_sound_v3"

def main():
    ROOT.mkdir(exist_ok=True)
    manifest = []
    for cue, duration, a, b in CATALOG:
        for option, prompt in (("A", a), ("B", b)):
            manifest.append({"cue": cue, "option": option, "file": f"{cue}_{option}.mp3",
                             "duration_seconds": duration, "prompt": prompt + ". Isolated dry one-shot, no speech, no background music or ambience."})
    (ROOT / "manifest.json").write_text(json.dumps({"model": MODEL, "clips": manifest}, indent=2) + "\n")
    with (ROOT / "choices.csv").open("w", newline="") as output:
        writer = csv.writer(output)
        writer.writerow(["cue", "choice (A/B)"])
        writer.writerows((row[0], "") for row in CATALOG)
    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key:
        raise SystemExit("ELEVENLABS_API_KEY is missing")
    for clip in manifest:
        path = ROOT / clip["file"]
        if path.exists():
            raise SystemExit(f"Refusing to overwrite {path.name}")
        payload = json.dumps({"text": clip["prompt"], "model_id": MODEL, "loop": False,
                              "duration_seconds": clip["duration_seconds"], "prompt_influence": 0.5}).encode()
        request = urllib.request.Request(
            "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128",
            data=payload, headers={"xi-api-key": key, "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                audio = response.read()
                content_type = response.headers.get_content_type()
        except urllib.error.HTTPError as error:
            raise SystemExit(f"ElevenLabs HTTP {error.code} at {path.name}; partial artifact retained") from None
        if not content_type.startswith("audio/") or len(audio) < 128:
            raise SystemExit(f"Invalid audio at {path.name}")
        path.write_bytes(audio)
        print(f"Generated {path.name}: {len(audio)} bytes", flush=True)

if __name__ == "__main__":
    main()
