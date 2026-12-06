"""Generate the bounded Marcus command batch using the approved campaign cast."""
import hashlib
import json
import subprocess
from pathlib import Path
from generate_voice import request, ROOT
from generate_selected_voices import RADIO

LINES = {
    "select": "I'm here.",
    "move": "Setting course.",
    "attack": "I'll handle it.",
    "command_1": "Understood.",
    "command_2": "I'm on it.",
    "command_3": "Let's move.",
    "command_4": "Copy that.",
    "command_5": "All right, then.",
}
OUT = Path("marcus-command-voices")
ASSETS = Path("assets/audio/unit_voices")

def main():
    catalog = json.loads((ROOT / "campaign_audiobook_catalog.json").read_text())
    voice = catalog["fixed_cast"]["Marcus"]
    assert voice["voice_id"] == "N2lVS1w4EtoT3dr4eOWO"
    assert voice["voice_name"] == "Callum - Husky Trickster"
    assert len(LINES) == 8
    targets = {key: ASSETS / ("marcus_" + key + ".mp3") for key in LINES}
    if OUT.exists() or any(p.exists() for p in targets.values()):
        raise SystemExit("Refusing to overwrite or regenerate existing batch")
    OUT.mkdir()
    (OUT / "raw").mkdir()
    (OUT / "processed").mkdir()
    settings = {"stability": 0.5, "similarity_boost": 0.75}
    report = {"cast": voice, "model_id": catalog["model_id"], "voice_settings": settings, "lines": []}
    def save():
        (OUT / "manifest.json").write_text(json.dumps(report, indent=2) + "\n")
    save()
    for key, line in LINES.items():
        name = targets[key].name
        raw = OUT / "raw" / name
        processed = OUT / "processed" / name
        audio, mime = request("/v1/text-to-speech/" + voice["voice_id"] + "?output_format=mp3_44100_128",
                              {"text": line, "model_id": catalog["model_id"], "voice_settings": settings})
        if not mime.startswith("audio/") or len(audio) < 128:
            raise SystemExit("Invalid audio: " + name)
        raw.write_bytes(audio)
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", str(raw), "-af", RADIO,
                        "-ac", "1", "-b:a", "128k", str(processed)], check=True)
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", str(processed), "-f", "null", "-"], check=True)
        report["lines"].append({"file": name, "text": line, "sha256": hashlib.sha256(processed.read_bytes()).hexdigest()})
        save()
        print("Generated " + name, flush=True)
    assert len(report["lines"]) == 8
    for key, path in targets.items():
        path.write_bytes((OUT / "processed" / path.name).read_bytes())

if __name__ == "__main__":
    main()
