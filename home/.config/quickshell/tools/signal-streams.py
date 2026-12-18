#!/usr/bin/env python3
"""Adds YouTube songs to a SIGNAL station: looks each link up with yt-dlp and writes its id, title, artist and length
into the station's streams file (<music folder>/signal/<station id>/.signal-streams.json), which radiod reads as
part of the station's music (see STREAMS_FILE in radiod.py).

    signal-streams.py <station id> <link or list file>...     links, playlists, or text files of links (one a line,
                                                                # comments); "-" reads links from stdin
    signal-streams.py <station id> --list                     what the station has
    signal-streams.py --ship <station id> ...                 the same, on the playlist that ships with the radio
                                                                (signal-streams/<station id>.json, played while a
                                                                station has no music of its own on disk)

Songs already in the file are left as they are (fix a title or an artist by hand and it stays fixed). Titles and
artists are a best guess (YouTube Music's own track and artist, else an "Artist - Title" video title (hyphen or dash), else the
channel): check the table it prints. radiod picks the file up by itself within a minute, no restart.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from radiod import LIBRARY, STATIONS_FILE, STREAMS_DIR, STREAMS_FILE  # noqa: E402

# video-title noise: (Official Video), [Official Music Video], (Lyrics), (Audio), (HD), (Visualizer)...
NOISE = re.compile(r"\s*[(\[](?:official|lyric|lyrics|audio|video|hd|hq|4k|visuali[sz]er|music video|mv)\b[^)\]]*[)\]]",
                   re.I)
DASH = re.compile(r"\s[-\u2013\u2014]\s")  # "Artist - Title", with a hyphen or a dash
CHANNEL = re.compile(r"\s*(?:-\s*topic|vevo|official)$", re.I)


def links(args):
    for a in args:
        if a == "-":
            yield from (l.strip() for l in sys.stdin if l.strip() and not l.lstrip().startswith("#"))
        elif Path(a).is_file():
            yield from (l.strip() for l in Path(a).read_text().splitlines() if l.strip() and not l.lstrip().startswith("#"))
        else:
            yield a


def guess(info):
    """(title, artist) for a video: YouTube Music's track and artist, else "Artist - Title", else title and channel."""
    title = NOISE.sub("", info.get("title") or "").strip()
    artist = info.get("artist") or (info.get("artists") or [None])[0]
    if info.get("track") and artist:
        return info["track"], artist.split(",")[0].strip()
    parts = DASH.split(title, 1)
    if len(parts) == 2:
        return parts[1].strip(), parts[0].strip()
    return title, CHANNEL.sub("", info.get("channel") or info.get("uploader") or "").strip()


def main():
    args = sys.argv[1:]
    ship = args[:1] == ["--ship"]
    args = args[1:] if ship else args
    if len(args) < 2:
        sys.exit(__doc__)
    sid = args[0]
    if sid not in {s["id"] for s in json.loads(STATIONS_FILE.read_text())}:
        sys.exit(f"no station {sid!r} in {STATIONS_FILE.name}")
    f = STREAMS_DIR / f"{sid}.json" if ship else LIBRARY / sid / STREAMS_FILE
    have = json.loads(f.read_text(encoding="utf-8")) if f.exists() else []
    if args[1] == "--list":
        for s in have:
            print(f"{s['id']:12}  {s.get('length', '?'):>6}  {s.get('artist', '')} - {s.get('title', '')}")
        return
    known = {s["id"] for s in have}
    todo = list(dict.fromkeys(links(args[1:])))
    if not todo:
        sys.exit("no links")
    # one yt-dlp for all of them; playlists open up into their videos
    p = subprocess.run(["yt-dlp", "-j", "--skip-download", "--no-warnings", "--ignore-errors", *todo],
                       capture_output=True, text=True)
    added = []
    for line in p.stdout.splitlines():
        try:
            info = json.loads(line)
        except ValueError:
            continue
        if info.get("id") in known or not info.get("duration"):
            continue
        title, artist = guess(info)
        secs = round(float(info["duration"]))
        entry = {"id": info["id"], "title": title, "artist": artist, "length": f"{secs // 60}:{secs % 60:02d}"}
        have.append(entry)
        known.add(info["id"])
        added.append(entry)
    for e in p.stderr.splitlines():
        if e.startswith("ERROR"):
            print(e, file=sys.stderr)
    if added:
        f.parent.mkdir(parents=True, exist_ok=True)
        tmp = f.with_suffix(".tmp")
        tmp.write_text(json.dumps(have, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        tmp.replace(f)
    for s in added:
        print(f"+ {s['id']:12}  {s['length']:>6}  {s['artist']} - {s['title']}")
    print(f"{len(added)} added to {f} ({len(have)} in all)")


if __name__ == "__main__":
    main()
