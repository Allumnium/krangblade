"""Replace only the 22 Chapter 1 Marcus cues with the exact approved A audition.
Use the trusted audition artifact, not another metadata-ranked casting search.
Generate first, preserve raw takes, then publish the complete batch atomically.
"""
import argparse
import hashlib
import json
import subprocess
import urllib.parse
from pathlib import Path
from generate_voice import request, ROOT
from generate_campaign_audiobook import RADIO, CLEAN

ASSETS = Path("assets/audio/campaign/audiobook")
OUT = Path("marcus-recast")
AUDITION = Path("marcus-approved/manifest.json")
CATALOG = ROOT / "campaign_audiobook_catalog.json"
SETTINGS = {"stability": 0.5, "similarity_boost": 0.75}

def read(path):
    return json.loads(path.read_text())

def write(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n")

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def inputs():
    audition = read(AUDITION)
    options = audition["options"]
    assert len(options) == 5 and all(o["status"] == "complete" for o in options)
    assert len(audition["completed_takes"]) == 24
    selected = [o for o in options if o["option"] == "A"]
    assert len(selected) == 1 and selected[0]["voice_name"] == "Callum - Husky Trickster"
    voice = {k: selected[0][k] for k in ("voice_id", "voice_name")}
    old = read(ASSETS / "manifest.json")
    catalog = read(CATALOG)
    assert old["model_id"] == catalog["model_id"] == audition["model_id"]
    assert old["cast"]["Marcus"]["voice_name"] == "Roderich - Crude & Ruthless"
    assert voice["voice_id"] not in {v["voice_id"] for v in old["cast"].values()}
    assert len(old["lines"]) == len(catalog["lines"]) == 66
    expected = {x["id"]: x for x in catalog["lines"]}
    assert len(expected) == 66 and {x["id"] for x in old["lines"]} == expected.keys()
    for line in old["lines"]:
        assert line["status"] == "complete"
        assert all(line[k] == expected[line["id"]][k] for k in ("role", "text", "radio"))
    targets = [x for x in catalog["lines"] if x["role"] == "Marcus"]
    assert len(targets) == 22
    return voice, old, catalog, targets

def generate():
    voice, old, catalog, targets = inputs()
    if OUT.exists():
        raise SystemExit("Refusing to overwrite a previous recast")
    OUT.mkdir()
    (OUT / "raw").mkdir()
    (OUT / "processed").mkdir()
    report = {"audition_run": 47559793253, "option": "A", "cast": voice,
              "model_id": catalog["model_id"], "voice_settings": SETTINGS, "lines": [],
              "unchanged_sha256": {x["id"]: sha(ASSETS / (x["id"] + ".mp3"))
                                   for x in old["lines"] if x["role"] != "Marcus"}}
    write(OUT / "manifest.json", report)
    for line in targets:
        cue = line["id"]
        raw = OUT / "raw" / (cue + ".mp3")
        target = OUT / "processed" / raw.name
        audio, mime = request("/v1/text-to-speech/" + urllib.parse.quote(voice["voice_id"], safe="") +
                              "?output_format=mp3_44100_128", {
            "text": line["text"], "model_id": catalog["model_id"], "voice_settings": SETTINGS})
        if not mime.startswith("audio/") or len(audio) < 128:
            raise SystemExit("Invalid audio for " + cue)
        raw.write_bytes(audio)
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", str(raw), "-af",
                        RADIO if line["radio"] else CLEAN, "-ac", "1", "-b:a", "128k", str(target)], check=True)
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", str(target), "-f", "null", "-"], check=True)
        report["lines"].append({**line, **voice, "status": "complete", "sha256": sha(target)})
        write(OUT / "manifest.json", report)
        print("Recast " + cue, flush=True)

def publish():
    voice, old, catalog, targets = inputs()
    report = read(OUT / "manifest.json")
    actual = {x["id"]: x for x in report["lines"]}
    assert report["cast"] == voice and report["option"] == "A" and len(actual) == len(report["lines"]) == 22
    assert actual.keys() == {x["id"] for x in targets}
    for line in targets:
        recorded = actual[line["id"]]
        assert recorded["status"] == "complete" and recorded["voice_id"] == voice["voice_id"]
        assert all(recorded[k] == line[k] for k in ("role", "text", "radio"))
        assert sha(OUT / "processed" / (line["id"] + ".mp3")) == recorded["sha256"]
    for cue, digest in report["unchanged_sha256"].items():
        assert sha(ASSETS / (cue + ".mp3")) == digest
    assert len(report["unchanged_sha256"]) == 44
    for i, line in enumerate(old["lines"]):
        if line["id"] in actual:
            (ASSETS / (line["id"] + ".mp3")).write_bytes((OUT / "processed" / (line["id"] + ".mp3")).read_bytes())
            old["lines"][i] = {**line, **voice}
    old["cast"]["Marcus"] = voice
    old["marcus_casting"] = {"option": "A", "audition_run": 47559793253}
    write(ASSETS / "manifest.json", old)
    # Persist all seven exact approved/current identities for future generation.
    catalog["fixed_cast"] = old["cast"]
    write(CATALOG, catalog)
    for cue, digest in report["unchanged_sha256"].items():
        assert sha(ASSETS / (cue + ".mp3")) == digest
    print("Verified 22 Callum replacements and 44 byte-identical existing recordings", flush=True)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("phase", choices=["generate", "publish"])
    args = parser.parse_args()
    (generate if args.phase == "generate" else publish)()
