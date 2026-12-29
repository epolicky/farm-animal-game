"""Packs the game for the download page on policky-hq. Run after changing the game, then republish policky-hq/site.

Writes site/game-files.json: one record per line, {"path", "text"} or {"path", "base64"}. The Godot engine and the
.godot cache are left out, because Play.bat downloads one and builds the other.
"""
import base64
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent
paths = [root / "Play.bat", root / "README.md"]
paths += sorted(p for p in (root / "game").rglob("*") if p.is_file() and ".godot" not in p.parts)
records = []
for p in paths:
    record = {"path": p.relative_to(root).as_posix()}
    data = p.read_bytes()
    try:
        record["text"] = data.decode("utf-8")
    except UnicodeDecodeError:
        record["base64"] = base64.b64encode(data).decode()
    records.append(json.dumps(record, ensure_ascii=False))
out = root / "policky-hq" / "site" / "game-files.json"
out.write_text("[\n" + ",\n".join(records) + "\n]\n", encoding="utf-8", newline="\n")
print(f"{len(records)} files, {out.stat().st_size / 1e6:.1f} MB")
