#!/usr/bin/env python3
"""lyrics: fetch the library's lyrics ahead of time, as .lrc files next to the songs.

SIGNAL's transcript (C on the radio panel) reads what's on disk: a song's .lrc beside it (song.flac -> song.lrc),
else lyrics in its tags; opened on a song without any, it asks LRCLIB for that one song itself (radiod.py). This
fills in the .lrc files for the whole library in one batch, from LRCLIB
(lrclib.net: open source, no account, no key): the server sees (title, artist, album, length) from your IP. Nothing
else is sent; the User-Agent names no one.

  .lrc with [mm:ss.xx] stamps   timed lyrics (the transcript follows the song line by line)
  .lrc without stamps           plain lyrics (the transcript scrolls them at a steady pace)
  [00:00.00]♪ instrumental ♪    LRCLIB knows it has no words

Songs LRCLIB has nothing for are noted in the library's .signal-lyrics.json and not asked again for MISS_DAYS days.
A song that already has an .lrc is never touched; delete an .lrc to have it fetched again. A song with lyrics in its
tags gets them copied out to an .lrc, asking no one (the phone reads only .lrc files).

  tools/lyrics.py [station ...]       every station, or the ones named
  tools/lyrics.py --dry-run ...       say what would be fetched, ask nothing
  tools/lyrics.py --retry ...         ask again for the misses too
  tools/lyrics.py --limit N ...       stop after N songs asked about (for a test)
"""
import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import radiod  # noqa: E402  the library's index and where it lives

MISSES = radiod.LIBRARY / ".signal-lyrics.json"
MISS_DAYS = 60
PAUSE = 0.4  # between requests: one at a time, gently


def tags(path):
    """(title, artist, album, seconds, the lyrics in its tags or "") from ffprobe."""
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration:format_tags", "-of", "json", str(path)],
                         capture_output=True, text=True).stdout
    fmt = json.loads(out or "{}").get("format", {})
    t = {k.lower(): v for k, v in (fmt.get("tags") or {}).items()}
    has = next((v.strip() for k, v in t.items() if k.startswith(("lyrics", "unsyncedlyrics", "syncedlyrics", "uslt")) and v.strip()), "")
    try:
        dur = float(fmt.get("duration"))
    except (TypeError, ValueError):
        dur = None
    return t.get("title", ""), t.get("artist", "") or t.get("album_artist", ""), t.get("album", ""), dur, has


def credit(rel, title, artist):
    """Title and artist as the radio shows them: the tags, else an "Artist - Title" filename."""
    if title and artist:
        return title, artist
    stem = radiod.TRACK_NO.sub("", Path(rel).stem)
    if " - " in stem:
        a, t = stem.split(" - ", 1)
        return title or t.strip(), artist or a.strip()
    return title or stem, artist


# LRCLIB, as the radio asks it (radiod.py: the transcript looks the song on air up when opened on it without words)
ask = radiod.lrclib_ask
best = radiod.lrclib_best
lookup = radiod.lrclib_lookup
text = radiod.lrclib_text


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("stations", nargs="*")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--retry", action="store_true")
    ap.add_argument("--limit", type=int, default=0)
    a = ap.parse_args()

    index = radiod.Library().index
    stations = a.stations or sorted(index)
    try:
        misses = json.loads(MISSES.read_text())
    except (OSError, ValueError):
        misses = {}
    now = time.time()
    asked = got = synced = copied = 0

    def save():
        if not a.dry_run:
            tmp = MISSES.with_suffix(".tmp")
            tmp.write_text(json.dumps(misses, indent=0, sort_keys=True))
            os.replace(tmp, MISSES)

    try:
        for sid in stations:
            for rel in sorted(index.get(sid, {})):
                path = Path(os.path.normpath(radiod.LIBRARY / sid / rel))
                lrc = path.with_suffix(".lrc")
                key = f"{sid}/{rel}"
                if lrc.exists() or not path.exists():
                    continue
                title, artist, album, dur, has = tags(path)
                if has:
                    # already in its tags: out to an .lrc, no one asked
                    if a.dry_run:
                        print(f"  would copy from the tags: {rel}")
                    else:
                        lrc.write_text(has + "\n", encoding="utf-8")
                        misses.pop(key, None)
                        copied += 1
                    continue
                if not a.retry and now - misses.get(key, 0) < MISS_DAYS * 86400:
                    continue
                title, artist = credit(rel, title, artist)
                if a.limit and asked >= a.limit:
                    raise StopIteration
                asked += 1
                if a.dry_run:
                    print(f"  would ask: {artist} - {title}  [{album}]  {dur and round(dur)}s")
                    continue
                hit = lookup(title, artist, album, dur)
                time.sleep(PAUSE)
                if not hit:
                    misses[key] = int(now)
                    print(f"  --    {sid}: {artist} - {title}")
                    continue
                misses.pop(key, None)
                body = text(hit)
                lrc.write_text(body, encoding="utf-8")
                got += 1
                kind = "timed" if hit.get("syncedLyrics") else "plain" if hit.get("plainLyrics") else "instr"
                synced += kind == "timed"
                print(f"  {kind:5} {sid}: {artist} - {title}")
                if asked % 25 == 0:
                    save()
    except (StopIteration, KeyboardInterrupt):
        pass
    finally:
        save()
    print(f"copied {copied} from tags; asked about {asked}, found {got} ({synced} timed)")


if __name__ == "__main__":
    main()
