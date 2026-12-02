"""Generate exactly one approved voice line; never log credentials or API bodies."""
import argparse
import json
import os
from pathlib import Path
import urllib.request
import urllib.parse
import urllib.error

ROOT = Path(__file__).resolve().parent
CATALOG = json.loads((ROOT / "voice_catalog.json").read_text())
BASE = "https://api.elevenlabs.io"
def request(path, payload=None):
    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key:
        raise SystemExit("ELEVENLABS_API_KEY is missing")
    headers = {"xi-api-key": key}
    data = None
    if payload is not None:
        data = json.dumps(payload).encode()
        headers["Content-Type"] = "application/json"
    try:
        with urllib.request.urlopen(urllib.request.Request(BASE + path, data=data, headers=headers), timeout=60) as response:
            return response.read(), response.headers.get_content_type()
    except urllib.error.HTTPError as error:
        raise SystemExit(f"ElevenLabs HTTP {error.code}; check permissions, voice availability and credits") from None

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--line", default="fighter_select", choices=[x["id"] for x in CATALOG["lines"]])
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise SystemExit("Refusing to overwrite existing audio")
    line = next(x for x in CATALOG["lines"] if x["id"] == args.line)
    expected = CATALOG["voices"][line["voice"]]
    query = urllib.parse.urlencode({"search": line["voice"], "page_size": 100})
    raw, _ = request("/v2/voices?" + query)
    matches = [v for v in json.loads(raw)["voices"] if v["name"].casefold() == expected.casefold()]
    if len(matches) != 1:
        raise SystemExit(f"Expected exactly one saved voice named {expected}; found {len(matches)}")
    voice_id = urllib.parse.quote(matches[0]["voice_id"], safe="")
    audio, content_type = request("/v1/text-to-speech/" + voice_id + "?output_format=mp3_44100_128", {
        "text": line["text"], "model_id": CATALOG["model_id"], "voice_settings": CATALOG["voice_settings"],
    })
    if not content_type.startswith("audio/") or len(audio) < 128:
        raise SystemExit("Response was not valid audio content")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(audio)
    print(f"Generated {line['id']}: {len(audio)} bytes")

if __name__ == "__main__":
    main()
