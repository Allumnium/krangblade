"""Bounded casting auditions using available account voices; never modify saved voices."""
import csv
import json
import re
import subprocess
import urllib.parse
from pathlib import Path

from generate_voice import request, CATALOG, ROOT

OUT = Path("voice-auditions")
ROLES = json.loads((ROOT / "audition_catalog.json").read_text())

def available_voices():
    found = {}
    token = None
    for _ in range(20):
        query = {"page_size": 100, "include_total_count": "false", "include_custom_rates": "false"}
        if token:
            query["next_page_token"] = token
        raw, _ = request("/v2/voices?" + urllib.parse.urlencode(query))
        data = json.loads(raw)
        for voice in data["voices"]:
            found[voice["voice_id"]] = voice
        if not data.get("has_more"):
            return list(found.values())
        token = data.get("next_page_token")
        if not token:
            break
    raise SystemExit("Voice pagination incomplete; no paid auditions attempted")

def metadata(voice):
    labels = voice.get("labels") or {}
    return " ".join([voice["name"], voice.get("description") or "", *map(str, labels.values())]).lower().replace("-", " ")

def rank(role, voices, usage):
    gender = role["gender"]
    eligible = [v for v in voices if str((v.get("labels") or {}).get("gender", "")).lower() == gender]
    if len(eligible) < 3:
        raise SystemExit("Fewer than three eligible voices for " + role["role"])
    def score(v):
        desc = metadata(v)
        return sum(3 for term in role["terms"] if term in desc) - 4 * usage.get(v["voice_id"], 0)
    eligible.sort(key=lambda v: (-score(v), v["name"].lower(), v["voice_id"]))
    if role["role"] == "cruiser":
        preferred = [v for v in eligible if v["name"].casefold() == CATALOG["voices"]["Roderich"].casefold()]
        if not preferred:
            raise SystemExit("Saved Roderich voice missing")
        eligible = preferred + [v for v in eligible if v not in preferred]
    return eligible[:3]

def main():
    saved = OUT / "manifest.json"
    if saved.exists():
        plan = json.loads(saved.read_text())
        expected = {(role["role"], option): role["text"] for role in ROLES for option in "ABC"}
        actual = {(entry["role"], entry["option"]): entry["text"] for entry in plan}
        if actual != expected:
            raise SystemExit("Resume manifest does not match casting catalog")
        for entry in plan:
            target = OUT / entry["file"]
            if target.resolve().parent != (OUT / entry["role"]).resolve() or target.suffix != ".mp3":
                raise SystemExit("Invalid resume filename")
            if entry["status"] == "complete":
                if not target.is_file():
                    raise SystemExit("Completed recording missing: " + entry["file"])
                subprocess.run(["ffmpeg", "-v", "error", "-i", str(target), "-f", "null", "-"], check=True)
            elif target.exists():
                raise SystemExit("Unverified recording already exists: " + entry["file"])
        print("Resuming fixed casting manifest; preserving completed recordings", flush=True)
    else:
        voices = available_voices()
        # Default and already-saved community voices only; no cloning or account changes.
        voices = [v for v in voices if v.get("category") in ("premade", "professional") or v["name"].casefold() in {n.casefold() for n in CATALOG["voices"].values()}]
        usage = {}
        plan = []
        for role in ROLES:
            candidates = rank(role, voices, usage)
            for index, v in enumerate(candidates):
                usage[v["voice_id"]] = usage.get(v["voice_id"], 0) + 1
                letter = "ABC"[index]
                filename = role["role"] + "/" + letter + "_" + re.sub(r"[^a-zA-Z0-9_-]+", "_", v["name"]).strip("_")[:70] + ".mp3"
                plan.append(dict(role=role["role"], option=letter, voice_name=v["name"], voice_id=v["voice_id"], text=role["text"], file=filename, status="pending"))
    if len(plan) != 39:
        raise SystemExit("Unexpected casting count")
    OUT.mkdir(exist_ok=True)
    def manifest():
        (OUT / "manifest.json").write_text(json.dumps(plan, indent=2) + "\n")
        with (OUT / "choices.csv").open("w", newline="") as handle:
            writer = csv.DictWriter(handle, fieldnames=["role","option","voice_name","voice_id","text","file","status"])
            writer.writeheader()
            writer.writerows(plan)
    manifest()
    for entry in plan:
        if entry["status"] == "complete":
            print("Reusing " + entry["file"], flush=True)
            continue
        target = OUT / entry["file"]
        target.parent.mkdir(exist_ok=True)
        raw_path = target.with_suffix(".raw")
        audio, content_type = request("/v1/text-to-speech/" + urllib.parse.quote(entry["voice_id"], safe="") + "?output_format=mp3_44100_128", {"text": entry["text"], "model_id": CATALOG["model_id"], "voice_settings": CATALOG["voice_settings"]})
        if not content_type.startswith("audio/") or len(audio) < 128:
            raise SystemExit("Invalid audio for " + entry["file"])
        raw_path.write_bytes(audio)
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(raw_path), "-af", "highpass=f=300,lowpass=f=3400,acompressor=threshold=0.125:ratio=3", str(target)], check=True)
        raw_path.unlink()
        entry["status"] = "complete"
        manifest()
        print("Generated " + entry["file"], flush=True)

if __name__ == "__main__":
    main()
