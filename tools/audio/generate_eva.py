"""Generate bounded EVA catalog with exact saved audition voice; no runtime API calls."""
import json
import argparse
import os
import urllib.parse
from pathlib import Path
from generate_voice import request, ROOT, CATALOG

def main():
    lines = json.loads((ROOT / "eva_catalog.json").read_text())
    parser = argparse.ArgumentParser()
    parser.add_argument("--replace", choices=sorted(lines), action="append")
    args = parser.parse_args()
    if args.replace:
        lines = {name: lines[name] for name in args.replace}
    if len(lines) > 60:
        raise SystemExit("EVA catalog exceeds approved batch limit")
    raw, _ = request("/v2/voices?" + urllib.parse.urlencode({"search": "Eva", "page_size": 100}))
    voices = [v for v in json.loads(raw)["voices"] if v["name"].casefold() == "eva - futuristic robot helper"]
    if len(voices) != 1:
        raise SystemExit("Exact EVA voice not found uniquely")
    voice = urllib.parse.quote(voices[0]["voice_id"], safe="")
    root = Path("assets/audio/eva")
    root.mkdir(parents=True, exist_ok=True)
    for name, text in lines.items():
        output = root / (name + ".mp3")
        if output.exists() and not args.replace:
            continue
        audio, mime = request("/v1/text-to-speech/" + voice + "?output_format=mp3_44100_128", {"text": text, "model_id": CATALOG["model_id"], "voice_settings": {"stability": 0.5, "similarity_boost": 0.75}})
        if not mime.startswith("audio/") or len(audio) < 128:
            raise SystemExit("Invalid audio: " + name)
        temporary = output.with_suffix(".mp3.tmp")
        temporary.write_bytes(audio)
        os.replace(temporary, output)
        print("Generated " + name, flush=True)

if __name__ == "__main__":
    main()
