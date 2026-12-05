"""Publish the existing Chapter 1 artifact, never call ElevenLabs."""
import json
import shutil
from pathlib import Path

root = Path("campaign-ch01-audio")
catalog = json.loads(Path("tools/audio/campaign_ch01_catalog.json").read_text())
manifest = json.loads((root / "manifest.json").read_text())
expected = {x["id"]: x for x in catalog["lines"]}
actual = {x["id"]: x for x in manifest["lines"]}
assert len(expected) == len(actual) == len(manifest["lines"]) == 29
assert expected.keys() == actual.keys()
assert manifest["model_id"] == catalog["model_id"]
for cue, line in expected.items():
    recorded = actual[cue]
    assert recorded["status"] == "complete"
    assert all(recorded[k] == line[k] for k in ("text", "role", "radio"))
    assert (root / "processed" / (cue + ".mp3")).stat().st_size > 128
assert {p.stem for p in (root / "processed").glob("*.mp3")} == expected.keys()
dest = Path("assets/audio/campaign/ch01")
dest.mkdir(parents=True, exist_ok=True)
for cue in expected:
    target = dest / (cue + ".mp3")
    if target.exists():
        raise SystemExit("Refusing to overwrite existing recording: " + str(target))
    shutil.copyfile(root / "processed" / target.name, target)
shutil.copyfile(root / "manifest.json", dest / "manifest.json")
print("Verified and copied 29 recorded dialogue cues")
