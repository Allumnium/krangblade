"""Chapter 1 bounded ElevenLabs production audition; no account modifications.
Run on trusted GitHub main with the repository secret. Preserve raw takes and
processed previews. Stop on the first failure; do not automatically retry.
"""
import json
import re
import subprocess
import urllib.parse
from pathlib import Path

from generate_voice import request, ROOT
from generate_auditions import available_voices, metadata

OUT = Path("campaign-audiobook")
RADIO = "highpass=f=450,lowpass=f=2700,equalizer=f=1500:t=q:w=1.2:g=4,acompressor=threshold=0.08:ratio=6:attack=5:release=60,alimiter=limit=0.8"
CLEAN = "highpass=f=70,acompressor=threshold=0.125:ratio=2,alimiter=limit=0.8"

def main():
    catalog = json.loads((ROOT / "campaign_audiobook_catalog.json").read_text())
    lines = catalog["lines"]
    if len(lines) != 66 or len({x["id"] for x in lines}) != len(lines):
        raise SystemExit("Unexpected audiobook batch")
    if OUT.exists():
        raise SystemExit("Refusing to overwrite previous batch")
    OUT.mkdir()
    cast = dict(catalog["fixed_cast"])
    voices = [v for v in available_voices() if v.get("category") in ("premade", "professional")]
    used = {v["voice_id"] for v in cast.values()} | {"JBFqnCBsd6RMkjVDRZzb"}
    roles = [
        ("Marcus", ["gravelly", "raspy", "rough", "weathered", "gruff", "deep", "mature", "baritone"]),
        ("Narrator", ["deep", "resonant", "warm", "smooth", "narrator", "storyteller", "bass", "calm"]),
    ]
    for role, terms in roles:
        eligible = [v for v in voices if v["voice_id"] not in used and str((v.get("labels") or {}).get("gender", "")).lower() == "male" and "eva" not in v["name"].casefold()]
        if not eligible:
            raise SystemExit("No eligible voice for " + role)
        eligible.sort(key=lambda v: (-sum((len(terms)-i) for i, term in enumerate(terms) if term in metadata(v)), v["name"].casefold(), v["voice_id"]))
        v = eligible[0]
        used.add(v["voice_id"])
        cast[role] = {"voice_id": v["voice_id"], "voice_name": v["name"]}
    assert all(re.fullmatch(r"act1_ch01_[a-z0-9_]+", x["id"]) and x["role"] in cast and x["text"] for x in lines)
    plan = [{**line, **cast[line["role"]], "status": "pending"} for line in lines]
    def save():
        (OUT / "manifest.json").write_text(json.dumps({"model_id": catalog["model_id"], "cast": cast, "lines": plan}, indent=2) + "\n")
    save()
    for entry in plan:
        raw = OUT / "raw" / (entry["id"] + ".mp3")
        target = OUT / "processed" / (entry["id"] + ".mp3")
        raw.parent.mkdir(exist_ok=True)
        target.parent.mkdir(exist_ok=True)
        audio, mime = request("/v1/text-to-speech/" + urllib.parse.quote(entry["voice_id"], safe="") + "?output_format=mp3_44100_128", {
            "text": entry["text"], "model_id": catalog["model_id"],
            "voice_settings": {"stability": 0.5, "similarity_boost": 0.75}
        })
        if not mime.startswith("audio/") or len(audio) < 128:
            raise SystemExit("Invalid audio for " + entry["id"])
        raw.write_bytes(audio)
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(raw), "-af", RADIO if entry["radio"] else (CLEAN + ",aecho=0.8:0.85:24:0.055" if entry["role"] == "Narrator" else CLEAN), "-ac", "1", "-b:a", "128k", str(target)], check=True)
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(target), "-f", "null", "-"], check=True)
        entry["status"] = "complete"
        save()
        print("Generated " + entry["id"], flush=True)

if __name__ == "__main__":
    main()
