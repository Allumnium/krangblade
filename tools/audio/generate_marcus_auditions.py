"""Five Marcus casting conversations; use one fixed EVA performance in every mix.
No account modifications, no runtime asset replacement, no automatic retries.
"""
import json
import subprocess
import urllib.parse
from pathlib import Path

from generate_voice import request, ROOT
from generate_auditions import available_voices, metadata

OUT = Path("marcus-auditions")
SETTINGS = {"stability": 0.5, "similarity_boost": 0.75}

def ffmpeg(*args):
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", *map(str, args)], check=True)

def main():
    catalog = json.loads((ROOT / "marcus_audition_catalog.json").read_text())
    previous = json.loads(Path("assets/audio/campaign/audiobook/manifest.json").read_text())["cast"]
    old = json.loads(Path("assets/audio/campaign/ch01/manifest.json").read_text())["cast"]
    lines, options = catalog["lines"], catalog["options"]
    assert len(lines) == 8 and [x["role"] for x in lines] == ["EVA", "Marcus"] * 4
    assert [x["option"] for x in options] == list("ABCDE")
    if OUT.exists():
        raise SystemExit("Refusing to overwrite previous audition")
    OUT.mkdir()
    voices = available_voices()
    eva = [v for v in voices if v["name"].casefold() == "eva - futuristic robot helper"]
    if len(eva) != 1:
        raise SystemExit("Expected exactly one existing EVA voice")
    eva = eva[0]
    excluded = {v["voice_id"] for v in previous.values()} | {v["voice_id"] for v in old.values()} | {eva["voice_id"]}
    candidates = [v for v in voices if v.get("category") in ("premade", "professional") and
                  v["voice_id"] not in excluded and
                  str((v.get("labels") or {}).get("gender", "")).lower() == "male" and
                  not any(term in metadata(v) for term in ("childish", "child voice", "cartoon", "monster", "villain", "ruthless"))]
    if len(candidates) < 5:
        raise SystemExit("Fewer than five eligible distinct male voices; no paid requests made")
    cast = []
    for option in options:
        terms = option["terms"]
        def rank(v):
            description = metadata(v)
            return (-sum(len(terms)-i for i, term in enumerate(terms) if term in description),
                    v["name"].casefold(), v["voice_id"])
        v = min(candidates, key=rank)
        candidates.remove(v)
        cast.append({**option, "voice_id": v["voice_id"], "voice_name": v["name"], "status": "pending", "file": option["option"] + "_Marcus_and_EVA.mp3"})
    manifest = {"model_id": catalog["model_id"], "eva": {"voice_id": eva["voice_id"], "voice_name": eva["name"]}, "script": lines, "options": cast, "completed_takes": []}
    def save():
        (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    save()
    rawdir = OUT / "raw"
    rawdir.mkdir()
    work = OUT / "work"
    work.mkdir()
    def take(name, voice_id, text):
        raw = rawdir / (name + ".mp3")
        wav = work / (name + ".wav")
        audio, mime = request("/v1/text-to-speech/" + urllib.parse.quote(voice_id, safe="") + "?output_format=mp3_44100_128",
                              {"text": text, "model_id": catalog["model_id"], "voice_settings": SETTINGS})
        if not mime.startswith("audio/") or len(audio) < 128:
            raise SystemExit("Invalid audio for " + name)
        raw.write_bytes(audio)
        ffmpeg("-i", raw, "-af", "highpass=f=70,loudnorm=I=-19:LRA=7:TP=-2", "-ar", "44100", "-ac", "1", "-c:a", "pcm_s16le", wav)
        manifest["completed_takes"].append(name)
        save()
        return wav
    # Four fixed EVA clips plus four lines per candidate = exactly 24 TTS requests.
    fixed = {i: take("eva_%02d" % i, eva["voice_id"], line["text"]) for i, line in enumerate(lines) if line["role"] == "EVA"}
    gap = work / "gap.wav"
    ffmpeg("-f", "lavfi", "-i", "anullsrc=r=44100:cl=mono", "-t", "0.45", "-c:a", "pcm_s16le", gap)
    for entry in cast:
        label = entry["option"]
        sequence = []
        for i, line in enumerate(lines):
            clip = fixed[i] if i in fixed else take("%s_%02d" % (label, i), entry["voice_id"], line["text"])
            if sequence:
                sequence.append(gap)
            sequence.append(clip)
        listing = work / (label + ".txt")
        listing.write_text("".join("file '%s'\n" % p.name for p in sequence))
        target = OUT / entry["file"]
        ffmpeg("-f", "concat", "-safe", "0", "-i", listing, "-c:a", "libmp3lame", "-b:a", "128k", target)
        ffmpeg("-i", target, "-f", "null", "-")
        entry["status"] = "complete"
        save()
        print("Completed option " + label + ": " + entry["voice_name"], flush=True)
    assert len(manifest["completed_takes"]) == 24
    print("All five dialogue mixes complete.")

if __name__ == "__main__":
    main()
