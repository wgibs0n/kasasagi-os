#!/usr/bin/env python3
"""radiod: SIGNAL, the radio behind Radio.qml. Runs as signal-radio.service (systemd user unit), so music survives
the shell; clients talk over the control socket below.

Stations (signal-stations.json) are always on air: each has a programme worked out from its music and the clock, so
tuning in lands partway through whatever is on. Music: <music folder>/signal/<station id>/ (XDG), any audio files in any subfolders;
title and artist from tags, else "Artist - Title" filenames. Hidden files, ".~" partials and .nextcloud placeholders
are skipped; an empty folder is static. .signalignore (see IGNORE_FILE) takes songs off the air.
YouTube songs join a station through its STREAMS_FILE (see there): fetched ahead with yt-dlp, they play like files.
THE TAPE plays one album whole (`tape <track> <album key>`, `tape-pause`, `tape-step ±1`, `tape-eject`, `albums`);
a tape takes the radio off the air and tuning takes the tape out.
Tuning plays static and the station's motif (sounds/radio/tune-<id>.wav), then its ID; liners duck the music. The
next song is queued in mpv ahead (no gap); every 20 s it re-syncs to the broadcast (sleep, drift).
Volume, mute and the last station: ~/.local/state/quickshell/radio.json. mpv starts on demand and stops after 3 min
idle.

THE PROGRAMME (kept exact, so another device with the same library hears the same thing at the same moment):
  - song lengths and artists: from .signal-index.json in the library ({"version": 1, "stations": {id: {path: {"dur",
    "artist", "size", "mtime", "tags"} plus the album fields the phone's tape deck lists by: "album", "albumartist",
    "title", "track", "disc", "year", and "off": true for a song .signalignore leaves out of the programme}}}), written by this daemon with ffprobe and synced along with the music. Files under
    5 s are left out. "artist" is a key, not a credit: the first artist named (tags, else an "Artist - Title" name),
    lower-cased, featured artists cut off; "" when there's none.
  - the songs, sorted by path, make a deck as long as all of them end to end (L, summed one by one in that order). The
    station plays deck after deck, without a break, from EPOCH (2026-01-01 00:00 UTC): deck k starts at EPOCH + k * L,
    and the deck on at time t is floor((t - EPOCH) / L). Every song plays once a deck, whatever the hour or the day.
  - deck k, on its own: random numbers from mulberry32, seeded with the first 4 bytes (big endian) of
    sha256("<station id>/deck/<k>"). The songs shuffled (Fisher-Yates from the last index down, j = floor(r * (i+1))),
    then two numbers drawn for every slot in turn, roll then pick.
  - each artist spread out: an artist with c songs in the deck (n songs) has the deck cut into c slices; going through
    the shuffled songs in order, the artist's j-th (from 0) gets the place (j + r) / c, r a new draw (a song with no
    artist: r alone). Sorted by place (ties: shuffled order). Then dealt out in that order, each slot taking the first
    song left that doesn't clash: an artist's gap is min(ARTIST_GAP (3), (n - c) // c - 1) songs (what its share
    leaves room for, with some slack; "" or a gap under 1: never clashes), and a song clashes if its artist is among
    the last gap dealt. If every song left clashes, the first one left.
  - where deck k meets deck k-1 (taken on its own, as above): a slot in the first ARTIST_GAP that clashes (its song
    the one deck k-1 ended on, at slot 0, or its artist within its gap of it on either side, across the join) trades
    places with the first song from slot ARTIST_GAP to n-ARTIST_GAP-1 such that neither then clashes where it lands,
    the other slot of the trade aside; the slots are seen to in order. So a deck's last ARTIST_GAP songs are never moved, and
    the join never needs more than the one deck before. A deck of 3 to 6 songs only swaps its first two if it would
    open with the song before; smaller ones are left be.
  - on a voiced station, a slot gets a liner if roll < 0.35: on stations with their own announcer (OWN_VOICE) one of
    their liners, else their own if pick < 0.5 (scaled to that half) or one of the general ones; never the clip of
    the slot voiced before it in the deck. Then the join: if the deck's first liner is the one deck k-1's last liner
    was, it's picked again from the same pick avoiding that and the deck's next liner. The voice starts 2.5 s into
    the song. (The station ID isn't in the programme: it plays on tuning in.)

Control socket: $XDG_RUNTIME_DIR/signal-radio.sock. One command per line in, one JSON object per line out, to
every client.
  tune <station id> | off | volume <0-100> | mute [on|off] | voice on|off | sfx <0-1> | haunt | quit
  {"type": "ready"} on connect, then {"type": "state", station, title, artist, egg, volume, muted, announcing,
  liner, say, tuning, haunt} on every change. "say" is the words of the clip being spoken, if tools/announcers.json
  has them ("" otherwise).
  {"type": "cover", path} when a song comes on (and on connect): its cover art as an image file, "" for none (find_cover)
  {"type": "lyrics", kind, lines, t0, dur} when a song comes on (and on connect): the song's words for the transcript,
  read from disk (an .lrc beside the song, a YouTube song's in LIBRARY/.signal-lyrics/<id>.lrc, else its tags;
  tools/lyrics.py fetches the .lrc files ahead of time). A song without any is looked up on LRCLIB when the transcript
  is opened on it ("lyrics-fetch"; that song only, once a session); see LRCLIB below. kind is "timed", "plain", "instrumental", "none" (a song without),
  "search" (being looked up) or "" (nothing playing); "asked" is true once LRCLIB had nothing for it; lines are
  [[seconds into the song, text]], plain lyrics spread evenly over the song; t0 is the epoch time the song was at 0 s
  (sent again if it slips), dur its length.

The stations and their clips are mirrored into the library (LIBRARY/.station/: signal-stations.json, sounds/), so the
phone app (BOODO KHAN) gets them with the music.

From a shell:  radiod.py ctl <command>   radiod.py schedule <station id> [YYYY-MM-DD]
RADIOD_NULL=1 sends all audio to the null device; SIGNAL_LIBRARY points at another library (both for tests).
"""
import asyncio
import fnmatch
import bisect
import datetime
import hashlib
import json
import math
import os
import re
import shutil
import signal
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
STATIONS_FILE = HERE / "signal-stations.json"
ENABLED_FILE = HERE / "signal-stations-enabled.json"
CLIPS = HERE / "sounds" / "radio"
ANNOUNCERS = HERE / "tools" / "announcers.json"
TRANSCRIPTS = HERE / "tools" / "clip-transcripts.json"  # the words of the clips announcers.json didn't make
TUNE_SFX = HERE / "sounds" / "tune.wav"
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp"))
MPV_SOCK = RUNTIME / "signal-mpv.sock"
CTL_SOCK = RUNTIME / "signal-radio.sock"
STATE_FILE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "quickshell" / "radio.json"
NULL = os.environ.get("RADIOD_NULL") == "1"

GENERAL_LINERS = ["oneliner01", "oneliner2", "oneliner3", "oneliner04", "oneliner05", "oneliner06", "oneliner07", "thanks01", "thanks02"]
# stations with their own announcer (or none), never using the general SIGNAL clips (tools/announcers.json)
OWN_VOICE = {"neoperreo", "y2k", "anomaly", "zion", "nightbus", "lakeview", "wiretap", "sugar-exe", "flatline", "b-side", "underpass", "rotfront", "blackwall", "burning-chrome"}
LINER_CHANCE = 0.35
STATION_SHARE = 0.5  # of the liners, the share that is the station's own
LINER_DELAY = 2.5  # seconds into the song
ID_DELAY = 2.5  # seconds after tuning
DUCK_LEVEL = 0.5
DUCK_IN, DUCK_OUT = 0.16, 0.52  # down fast, up slow
TUNE_FADE_DELAY, TUNE_FADE = 0.45, 1.1  # the music comes up as the static dies away
RESUME_FADE = 2.0
CHECK_EVERY = 20  # seconds between looks at the clock
DRIFT = 4.0  # seconds off the broadcast before the radio catches up

# easter egg: a Zara Larsson record on Y2K
SUN_ARTIST = re.compile(r"zara larsson", re.I)

def music_dir():
    """The XDG music folder (user-dirs.dirs), or ~/Music."""
    conf = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "user-dirs.dirs"
    try:
        m = re.search(r'^XDG_MUSIC_DIR="(.*)"$', conf.read_text(), re.M)
    except OSError:
        m = None
    return Path(m.group(1).replace("$HOME", str(Path.home()))) if m else Path.home() / "Music"


LIBRARY = Path(os.environ.get("SIGNAL_LIBRARY") or music_dir() / "signal")
INDEX = LIBRARY / ".signal-index.json"
AUDIO = {".flac", ".mp3", ".ogg", ".oga", ".opus", ".m4a", ".aac", ".wav", ".wv", ".aif", ".aiff", ".ape"}
MIN_SONG = 5.0
EPOCH = 1767225600.0  # 2026-01-01 00:00 UTC: where every station's first deck starts
ARTIST_GAP = 3  # songs between two by the same artist, at least
# A station is its folder: every song in it, minus what its .signalignore leaves out. One pattern a line (# comments,
# blank lines): with a "/" it's matched from the station's folder down ("Kanye West/Yeezus/", "Rodeo/03 *.flac"),
# without one against any name in the path ("*.m4a", "Interlude*"); a trailing "/" matches folders only. Glob syntax
# (* ? [...]); a literal [ is written [[]. A pattern starting with "!" takes back what the ones above it ignored, and the
# last pattern that matches decides, as in .gitignore: "*" then "!.singles/" plays a station's singles and nothing else.
IGNORE_FILE = ".signalignore"
# A station's YouTube songs: a list of {"id", "title", "artist", "length"} ("length" in seconds or "m:ss"; "id" the
# video's id), from its playlist shipped here (STREAMS_DIR/<station id>.json: the station as it plays on this radio, so
# a new install has music at once; delete or edit it to change that) and its own <station folder>/.signal-streams.json
# (yours; an id in both takes yours). A shipped song you have on disk in that station (same title and artist) plays
# from disk only. Each is a song of the station's programme like a file there
# (track "yt:<id>"), fetched when it's next on. Read again whenever either changes. What each station streams is
# published for the phone (LIBRARY/.station/streams.json, {station: {track: {"dur", "artist", "title", "credit"}}}),
# which fetches them with its own yt-dlp, so both play the same programme.
# tools/signal-streams.py fills a station's own file from a list of links.
STREAMS_FILE = ".signal-streams.json"
STREAMS_DIR = HERE / "signal-streams"
YT_TRACK = "yt:"
YT_URL = "https://www.youtube.com/watch?v="
# the one dot folder a station plays from: radio-only singles, hidden from normal players
SINGLES = ".singles"
# dead frequency: mpv's own pink noise
STATIC = "av://lavfi:anoisesrc=color=pink:amplitude=0.06"
# the night haunt clip (Radio.qml decides when)
HAUNT_DIR = LIBRARY / ".haunt"
# a leading track number: "01 ", "01. ", "1-02 - "
TRACK_NO = re.compile(r"^\d{1,3}([-.]\d{1,3})?\s*[-.]?\s+")

def log(*a):
    print(*a, file=sys.stderr, flush=True)

# --- the programme ------------------------------------------------------------------------------------------------

def mulberry32(seed):
    a = seed & 0xFFFFFFFF

    def rng():
        nonlocal a
        a = (a + 0x6D2B79F5) & 0xFFFFFFFF
        t = a
        t = ((t ^ (t >> 15)) * (t | 1)) & 0xFFFFFFFF
        t ^= (t + (((t ^ (t >> 7)) * (t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
        return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296

    return rng

def deck_rng(sid, k):
    return mulberry32(int.from_bytes(hashlib.sha256(f"{sid}/deck/{k}".encode()).digest()[:4], "big"))

def midnight(day):
    return time.mktime(datetime.datetime.combine(day, datetime.time()).timetuple())

class Library:
    """The music on disk and how long each file is (the index, shared with other devices through the sync)."""

    def __init__(self):
        try:
            data = json.loads(INDEX.read_text())
            self.index = data.get("stations", {}) if data.get("version") == 1 else {}
        except (OSError, ValueError):
            self.index = {}
        self.version = {}  # per station, bumped when its index changes (the schedule cache keys on it)
        self.locks = {}
        self.published = None  # the last .station/streams.json written
        self.streams = {}  # per station: (the files' mtimes, shipped {track: {...}}, own {track: {"dur", "artist", "title", "credit"}})

    def load_streams(self, sid):
        """Reads the station's playlist and STREAMS_FILE again if either changed (a stat otherwise); bad entries are
        skipped."""
        files = (STREAMS_DIR / f"{sid}.json", LIBRARY / sid / STREAMS_FILE)
        mtime = []
        for f in files:
            try:
                mtime.append(f.stat().st_mtime)
            except OSError:
                mtime.append(None)
        mtime = tuple(mtime)
        if self.streams.get(sid, (None,))[0] == mtime:
            return
        lists = []
        for f, m in zip(files, mtime):
            try:
                got = json.loads(f.read_text(encoding="utf-8")) if m is not None else []
            except (OSError, ValueError) as e:
                log("streams not read:", f, e)
                got = []
            lists.append(self.read_streams(sid, got if isinstance(got, list) else []))
        self.streams[sid] = (mtime, *lists)
        self.version[sid] = self.version.get(sid, 0) + 1

    def read_streams(self, sid, items):
        out = {}
        for it in items:
            try:
                vid, dur = str(it["id"]).strip(), parse_length(it["length"])
            except (KeyError, TypeError, ValueError):
                log("stream skipped:", sid, it)
                continue
            if not re.fullmatch(r"[\w-]{6,20}", vid) or dur < MIN_SONG:
                log("stream skipped:", sid, it)
                continue
            title, artist = str(it.get("title") or vid), str(it.get("artist") or "")
            out[YT_TRACK + vid] = {"dur": dur, "artist": artist_key(artist, ""), "title": title, "credit": artist}
        return out

    def streamed(self, sid):
        """The station's YouTube songs in play: the shipped playlist and its own, less the shipped songs it has on disk
        (any file in the folder, on the air or not: one left off on purpose stays off)."""
        _, shipped, own = self.streams.get(sid, (None, {}, {}))
        have = set()
        for rel, m in self.index.get(sid, {}).items():
            title, artist = m.get("title") or "", m.get("artist") or ""
            if "\ufffd" in title + artist:  # tags in an encoding nobody declared: the file name says it
                title, artist = "", artist_key("", rel)
            have.add((same_title(title or self_title(rel)), artist))
            have.add((same_title(self_title(rel)), artist_key("", rel) or artist))  # the file's name, as a second say
        return {**{t: m for t, m in shipped.items() if (same_title(m["title"]), m["artist"]) not in have}, **own}

    def stream(self, sid, track):
        """The YouTube entry behind a track, or None (a file)."""
        return self.streamed(sid).get(track)

    def scan(self, sid):
        root = LIBRARY / sid
        out = {}
        rules = ignore_rules(root)
        # symlinked folders are followed, each once. Syncthing syncs symlinks only as links (not at all to Android),
        # so linked music only exists on this machine
        seen = set()
        for dirpath, dirs, names in os.walk(root, followlinks=True):
            real = os.path.realpath(dirpath)
            if real in seen:
                dirs[:] = []
                continue
            seen.add(real)
            dirs[:] = [d for d in dirs if d == SINGLES or not d.startswith((".", "~"))]
            for n in names:
                ext = Path(n).suffix.lower()
                if n.startswith((".", "~")) or ext not in AUDIO:
                    continue
                p = Path(dirpath) / n
                rel = p.relative_to(root).as_posix()
                try:
                    st = p.stat()
                except OSError:
                    continue
                # ignored songs stay indexed (the phone's tape plays whole albums), just marked off the air
                out[rel] = (st.st_size, int(st.st_mtime), bool(rules) and ignored(rel, rules))
        return out

    async def refresh(self, sid):
        """Brings the station's index up to date with its folder (only new or changed files are probed)."""
        lock = self.locks.setdefault(sid, asyncio.Lock())
        async with lock:
            self.load_streams(sid)
            found = await asyncio.to_thread(self.scan, sid)
            known = self.index.get(sid, {})
            changed = {rel: meta for rel, meta in found.items()
                       if rel not in known or (known[rel].get("size"), known[rel].get("mtime")) != meta[:2]
                       or "artist" not in known[rel] or "tags" not in known[rel]}
            gone = [rel for rel in known if rel not in found]
            # .signalignore changed: re-mark, no probe
            flipped = [rel for rel, meta in found.items()
                       if rel in known and rel not in changed and bool(known[rel].get("off")) != meta[2]]
            if not changed and not gone and not flipped:
                return
            entry = dict(known)
            for rel in gone:
                entry.pop(rel)
            for rel in flipped:
                entry[rel] = {k: v for k, v in entry[rel].items() if k != "off"}
                if found[rel][2]:
                    entry[rel]["off"] = True
            sem = asyncio.Semaphore(4)

            async def probe(rel, meta):
                async with sem:
                    dur, artist, words, album = await probe_file(LIBRARY / sid / rel)
                entry[rel] = {"dur": dur, "artist": artist_key(artist, rel), "size": meta[0], "mtime": meta[1],
                              "tags": TAGS_VERSION, **album}
                if meta[2]:
                    entry[rel]["off"] = True
                if words:
                    lyrics_out(LIBRARY / sid / rel, words)

            await asyncio.gather(*(probe(rel, meta) for rel, meta in changed.items()))
            self.index[sid] = entry
            self.version[sid] = self.version.get(sid, 0) + 1
            self.save()

    def publish_streams(self):
        """Writes what every station streams, as the programme has it, for the phone (.station/streams.json); only
        when it changed."""
        out = {sid: self.streamed(sid) for sid in sorted(self.streams)}
        text = json.dumps({sid: t for sid, t in out.items() if t}, ensure_ascii=False, separators=(",", ":"),
                          sort_keys=True)
        if text == self.published:
            return
        f = LIBRARY / ".station" / "streams.json"
        try:
            f.parent.mkdir(parents=True, exist_ok=True)
            with tempfile.NamedTemporaryFile("w", dir=f.parent, prefix=".streams.", delete=False, encoding="utf-8") as t:
                t.write(text)
            os.chmod(t.name, 0o644)
            os.replace(t.name, f)
            self.published = text
        except OSError as e:
            log("streams not published:", e)

    def save(self):
        try:
            with tempfile.NamedTemporaryFile("w", dir=LIBRARY, prefix=".signal-index.", delete=False) as f:
                json.dump({"version": 1, "stations": self.index}, f, separators=(",", ":"), sort_keys=True)
            os.chmod(f.name, 0o644)
            os.replace(f.name, INDEX)
        except OSError as e:
            log("index not saved:", e)

    def albums(self):
        """The tape's catalogue: [{"key", "artist", "title", "year", "tracks": [{"path", "title", "no", "disc", "dur"}]}],
        by album artist then year; an album in more than one station's folder is one album (a file once)."""
        albums = {}
        for sid, songs in self.index.items():
            for rel, m in songs.items():
                if not m.get("album") or rel.startswith(SINGLES + "/") or f"/{SINGLES}/" in rel:
                    continue
                artist = m.get("albumartist") or "Unknown"
                key = f"{artist}\t{m['album']}"
                a = albums.setdefault(key.casefold(), {"key": key, "artist": artist, "title": m["album"], "year": None,
                                                       "tracks": [], "names": set()})
                name = Path(rel).name
                if name in a["names"]:
                    continue
                a["names"].add(name)
                a["year"] = a["year"] or m.get("year")
                a["tracks"].append({"path": song_path(sid, rel), "title": m.get("title") or self_title(rel),
                                    "no": m.get("track"), "disc": m.get("disc"), "dur": m.get("dur") or 0})
        out = []
        for a in albums.values():
            a.pop("names")
            a["tracks"].sort(key=lambda t: (t["disc"] or 1, t["no"] or 10 ** 6, t["path"]))
            out.append(a)
        out.sort(key=lambda a: (re.sub(r"^the\s+", "", a["artist"].casefold()), a["year"] or 10 ** 6, a["title"].casefold()))
        return out

    def songs(self, sid):
        """[(path, seconds, artist key)] sorted by path: what the programme is made from."""
        files = ((rel, m["dur"], m.get("artist") or "") for rel, m in self.index.get(sid, {}).items()
                 if not m.get("off")
                 if isinstance(m.get("dur"), (int, float)) and m["dur"] >= MIN_SONG)
        streams = ((t, m["dur"], m["artist"]) for t, m in self.streamed(sid).items())
        return sorted([*files, *streams])

def self_title(rel):
    """A song's title from its file name, when its tags have none ("Artist - Title", the track number dropped)."""
    stem = TRACK_NO.sub("", Path(rel).stem)
    return stem.split(" - ", 1)[1].strip() if " - " in stem else stem

def ignore_rules(root):
    """The station's .signalignore, as its patterns (none if it hasn't one)."""
    try:
        text = (root / IGNORE_FILE).read_text(encoding="utf-8")
    except OSError:
        return []
    return [line.strip() for line in text.splitlines() if line.strip() and not line.lstrip().startswith("#")]

def ignored(rel, rules):
    """Whether a song's path in its station's folder (posix, relative) is left out: the last pattern that matches it
    decides (a "!" pattern takes it back in)."""
    parts = rel.split("/")
    out = False
    for pat in rules:
        keep = pat.startswith("!")
        if keep:
            pat = pat[1:]
        dirs_only = pat.endswith("/")
        p = pat.strip("/")
        if not p:
            continue
        if "/" in p:
            upto = len(parts) - 1 if dirs_only else len(parts)
            hit = any(fnmatch.fnmatchcase("/".join(parts[:i]), p) for i in range(1, upto + 1))
        else:
            hit = any(fnmatch.fnmatchcase(name, p) for name in (parts[:-1] if dirs_only else parts))
        if hit:
            out = not keep
    return out

def song_path(sid, track):
    """Where a station's song is: its folder plus the track, or its YouTube address."""
    if track.startswith(YT_TRACK):
        return YT_URL + track[len(YT_TRACK):]
    return os.path.normpath(LIBRARY / sid / track)

# streamed songs, fetched into a cache while the song before them plays, so they play like files (no wait, no gap,
# seekable); one tuned into before it's fetched plays straight off YouTube through mpv's yt-dlp hook while it
# downloads. The cache fills as you listen and keeps what it has: delete it any time.
STREAM_CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "signal-streams"
FETCHING = {}  # video id -> its download task
FAILED = {}  # track -> when it last couldn't be had: static in its slot, tried again after FAILED_FOR
FAILED_FOR = 600
FETCH_AT_ONCE = asyncio.Semaphore(2)
CACHED_TRACK = {}  # a cached file's path -> its track

def cached(track):
    """The cached file of a streamed song, or None."""
    vid = track[len(YT_TRACK):]
    hit = next((f for f in STREAM_CACHE.glob(f"{vid}.*") if f.suffix not in (".part", ".ytdl")), None)
    if hit:
        CACHED_TRACK[str(hit)] = track
        return str(hit)
    return None

async def fetch(track):
    """Downloads a streamed song's audio into the cache (once, however many ask) and returns the file, or None."""
    if (hit := cached(track)):
        return hit
    vid = track[len(YT_TRACK):]
    if vid not in FETCHING:
        async def run():
            STREAM_CACHE.mkdir(parents=True, exist_ok=True)
            async with FETCH_AT_ONCE:
                p = await asyncio.create_subprocess_exec(
                    "yt-dlp", "-q", "--no-warnings", "--no-playlist", "-f", "bestaudio/best", "-P", str(STREAM_CACHE),
                    "-o", "%(id)s.%(ext)s", song_path("", track),
                    stdout=asyncio.subprocess.DEVNULL, stderr=asyncio.subprocess.PIPE)
                _, err = await p.communicate()
            if p.returncode:
                FAILED[track] = time.time()
                log("stream not fetched:", track, err.decode(errors="replace").strip()[-200:])
            return cached(track)
        FETCHING[vid] = asyncio.create_task(run())
        FETCHING[vid].add_done_callback(lambda _: FETCHING.pop(vid, None))
    try:
        return await asyncio.wait_for(asyncio.shield(FETCHING[vid]), 180)
    except (asyncio.TimeoutError, KeyError):
        return None

async def play_path(sid, track, wait, left):
    """What mpv loads for a song: song_path, or a streamed song's cached file. One not cached yet is waited for
    (wait), or else plays off YouTube while it downloads. One that can't be had (gone, or no connection) is a dead
    frequency for the rest of its slot (left seconds): static, then the next song."""
    if track.startswith(YT_TRACK):
        hit = cached(track)
        if not hit and time.time() - FAILED.get(track, 0) < FAILED_FOR:
            return static_for(left)
        if not hit and wait:
            hit = await fetch(track) or (static_for(left) if track in FAILED else None)
        elif not hit:
            asyncio.ensure_future(fetch(track))
        if hit:
            return hit
    return song_path(sid, track)

def static_for(seconds):
    """STATIC that ends after seconds."""
    return f"{STATIC}:duration={max(seconds, 1):.2f}"

def same_title(title):
    """A title as two copies of one song share it: lower-cased, letters and digits only, without what's in brackets
    or a " - 2009 Remaster" style tail."""
    t = re.sub(r"[\(\[].*?[\)\]]", "", title.casefold())
    t = re.sub(r"\s-\s.*(remaster|version|edit|mix|mono|stereo|live).*$", "", t)
    return re.sub(r"[\W_]", "", t)

def track_of(sid, path):
    """song_path backwards: the track behind a path mpv reports (it normalises file paths, not addresses)."""
    if path in CACHED_TRACK:
        return CACHED_TRACK[path]
    if path.startswith(YT_URL):
        return YT_TRACK + path[len(YT_URL):]
    return os.path.relpath(os.path.normpath(path), LIBRARY / sid)

def parse_length(v):
    """Seconds from a number or "m:ss" / "h:mm:ss"."""
    if isinstance(v, (int, float)):
        return float(v)
    secs = 0.0
    for part in str(v).strip().split(":"):
        secs = secs * 60 + float(part)
    return secs

# bump to re-probe every entry's album fields
TAGS_VERSION = 1

def album_fields(tags):
    """What the phone's tape deck lists a song by, from its tags: {"album", "albumartist", "title", "track", "disc",
    "year"}, only the ones there are, and nothing at all for a song with no album tag (the deck leaves it out)."""
    album = (tags.get("album") or "").strip()
    if not album:
        return {}

    def num(v):
        m = re.match(r"\s*(\d+)", v or "")
        return int(m.group(1)) if m else None

    out = {"album": album,
           "albumartist": (tags.get("album_artist") or tags.get("albumartist") or tags.get("album artist")
                           or tags.get("artist") or "").strip(),
           "title": (tags.get("title") or "").strip(),
           "track": num(tags.get("track") or tags.get("tracknumber")),
           "disc": num(tags.get("disc") or tags.get("discnumber")),
           "year": num(tags.get("date") or tags.get("year") or tags.get("originaldate"))}
    return {k: v for k, v in out.items() if v not in (None, "")}

async def probe_file(path):
    """(seconds, artist, lyrics, album fields) for a file: its length, the artist its tags name (album artist if no
    artist), the lyrics in its tags ("" if none) and album_fields. One ffprobe, done anyway for the index."""
    try:
        p = await asyncio.create_subprocess_exec(
            "ffprobe", "-v", "error", "-show_entries", "format=duration:format_tags", "-of", "json",
            str(path), stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.DEVNULL)
        out, _ = await p.communicate()
        fmt = json.loads(out.decode()).get("format", {})
        tags = {k.lower(): v for k, v in (fmt.get("tags") or {}).items()}
        words = next((v for k, v in tags.items() if k.startswith(LYRIC_TAGS) and isinstance(v, str) and v.strip()), "")
        return (round(float(fmt["duration"]), 3), tags.get("artist") or tags.get("album_artist") or "", words,
                album_fields(tags))
    except (ValueError, KeyError, OSError):
        return None, "", "", {}

def lyrics_out(song, words):
    """Lyrics found in a song's tags, copied out to the .lrc beside it (the phone reads only .lrc files), so a new song
    arrives with its words without anything else to run. Never over an .lrc already there, never outside the library
    (a symlinked folder can lead out of it), and never asking anyone."""
    song = Path(os.path.normpath(song))
    lrc = song.with_suffix(".lrc")
    if LIBRARY not in song.parents or lrc.exists():
        return
    try:
        lrc.write_text(words.strip() + "\n", encoding="utf-8")
    except OSError as e:
        log("lyrics not copied out:", lrc, e)

# --- lyrics: LRCLIB ---------------------------------------------------------------------------------------------
# A song's words from LRCLIB (lrclib.net: open source, no account, no key), asked only for the song on air, when the
# transcript is opened on it and it has none (and by tools/lyrics.py for the whole library, which shares this):
# LRCLIB sees the song, not who. What's found is written where the radio reads it (lrc_path), so it's never asked
# again and it syncs to the phone; a song LRCLIB has nothing for isn't asked about again until the radio restarts.

LRCLIB = "https://lrclib.net/api"
LRCLIB_AGENT = "signal-radio/1"  # what LRCLIB asks for: the app, nothing about the person
LRCLIB_SLACK = 3.0  # seconds a match's length may be off by
LRCLIB_INSTRUMENTAL = "[00:00.00]♪ instrumental ♪\n"
# what a title often carries that LRCLIB's doesn't: "(feat. X)", "[Remastered 2011]", "- 2011 Remaster", "(Live)"...
TITLE_NOISE = re.compile(r"\s*([(\[][^)\]]*(feat|ft\.|remaster|version|edit|mix|live|mono|stereo|bonus|explicit|deluxe)"
                         r"[^)\]]*[)\]]|\s-\s.*(remaster|version|edit|mix|live|mono|stereo).*$)", re.I)
LYRICS_DIR = LIBRARY / ".signal-lyrics"  # YouTube songs' .lrc files, by video id

def lrc_path(path):
    """Where a song's .lrc is: beside its file, or for a YouTube song (its watch address, or its file in the stream
    cache) LYRICS_DIR/<id>.lrc."""
    path = str(path)
    if path.startswith(YT_URL):
        return LYRICS_DIR / (path[len(YT_URL):] + ".lrc")
    p = Path(path)
    if STREAM_CACHE in p.parents:
        return LYRICS_DIR / (p.name.split(".")[0] + ".lrc")
    return p.with_suffix(".lrc")

def lrclib_ask(endpoint, tries=3, timeout=30, **q):
    """An LRCLIB answer (parsed JSON), None for not found; raises if LRCLIB doesn't answer."""
    import urllib.error
    import urllib.parse
    import urllib.request
    url = f"{LRCLIB}/{endpoint}?" + urllib.parse.urlencode({k: v for k, v in q.items() if v not in (None, "")})
    req = urllib.request.Request(url, headers={"User-Agent": LRCLIB_AGENT})
    for attempt in range(tries):
        try:
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return json.loads(r.read().decode())
        except urllib.error.HTTPError as e:
            if e.code in (400, 404):
                return None
            if attempt + 1 < tries and (e.code == 429 or e.code >= 500):
                time.sleep(5 * (attempt + 1))
                continue
            raise
        except (urllib.error.URLError, TimeoutError):
            if attempt + 1 < tries:
                time.sleep(5 * (attempt + 1))
                continue
            raise
    raise RuntimeError("LRCLIB isn't answering")

def lrclib_usable(f):
    return bool(f and (f.get("syncedLyrics") or f.get("plainLyrics") or f.get("instrumental")))

def lrclib_rank(found, dur, slack):
    """What's usable within slack seconds of the song's length, best first: timed lyrics, then the closest length."""
    ok = [f for f in found if lrclib_usable(f)]
    if dur:
        ok = [f for f in ok if f.get("duration") is None or abs(f["duration"] - dur) <= slack]
    return sorted(ok, key=lambda f: (not f.get("syncedLyrics"), abs((f.get("duration") or dur or 0) - (dur or 0))))

def lrclib_best(found, dur):
    ranked = lrclib_rank(found or [], dur, LRCLIB_SLACK)
    return ranked[0] if ranked else None

def lrclib_lookup(title, artist, album, dur, **ask):
    """The best LRCLIB entry for a song, or None (tools/lyrics.py's way: the exact one, else a search)."""
    if artist and album and dur:
        hit = lrclib_ask("get", track_name=title, artist_name=artist, album_name=album, duration=round(dur), **ask)
        if lrclib_usable(hit):
            return hit
    hit = lrclib_best(lrclib_ask("search", track_name=title, artist_name=artist, **ask), dur)
    bare = TITLE_NOISE.sub("", title).strip()
    if not hit and bare and bare != title:
        hit = lrclib_best(lrclib_ask("search", track_name=bare, artist_name=artist, **ask), dur)
    return hit

def lrclib_text(hit):
    """An LRCLIB entry as an .lrc."""
    if hit.get("syncedLyrics"):
        return hit["syncedLyrics"].strip() + "\n"
    if hit.get("plainLyrics"):
        return hit["plainLyrics"].strip() + "\n"
    return LRCLIB_INSTRUMENTAL

def lrclib_write(lrc, text):
    """Writes an .lrc, never over one already there and never outside the library; False if it didn't."""
    lrc = Path(os.path.normpath(lrc))
    if LIBRARY not in lrc.parents or lrc.exists():
        return False
    lrc.parent.mkdir(parents=True, exist_ok=True)
    tmp = lrc.with_name(lrc.name + ".tmp")
    tmp.write_text(text, encoding="utf-8")
    os.chmod(tmp, 0o644)
    os.replace(tmp, lrc)
    return True

# --- lyrics: from disk ----------------------------------------------------------------------------------------------

LRC_STAMP = re.compile(r"\[(\d{1,3}):(\d{1,2}(?:[.:]\d{1,3})?)\]")
LRC_META = re.compile(r"^\[[a-z#]+:.*\]$", re.I)  # [ar:...], [ti:...], [offset:...]
LRC_OFFSET = re.compile(r"^\[offset:\s*([+-]?\d+)\]$", re.I | re.M)
INSTRUMENTAL = re.compile(r"^\W*instrumental\W*$", re.I)
# lower-cased tag names: Vorbis LYRICS / UNSYNCEDLYRICS, ID3 USLT as "lyrics-eng"
LYRIC_TAGS = ("lyrics", "unsyncedlyrics", "syncedlyrics", "uslt")

def parse_lyrics(text, dur):
    """(kind, [[seconds, line]]) from an .lrc or a tag: timed if it has [mm:ss] stamps, else plain, spread over the
    song (from 6% to 94% of it), like a teleprompter's steady roll."""
    text = text.replace("\r\n", "\n").replace("\r", "\n").strip()
    if not text:
        return "none", []
    m = LRC_OFFSET.search(text)
    shift = int(m.group(1)) / 1000 if m else 0.0  # positive: the words come sooner
    timed, plain = [], []
    for raw in text.split("\n"):
        line = raw.strip()
        stamps = []
        while (m := LRC_STAMP.match(line)):
            stamps.append(int(m.group(1)) * 60 + float(m.group(2).replace(":", ".")))
            line = line[m.end():].strip()
        line = re.sub(r"<\d{1,3}:\d{1,2}(?:\.\d{1,3})?>", "", line).strip()  # word-by-word stamps (enhanced LRC)
        if stamps:
            timed += [[max(0.0, round(t - shift, 2)), line] for t in stamps]
        elif line and not LRC_META.match(line):
            plain.append(line)
    words = [t for t in timed if t[1]] or [[0, p] for p in plain]
    if len(words) == 1 and INSTRUMENTAL.match(words[0][1]):
        return "instrumental", []
    if timed:
        return "timed", sorted(timed, key=lambda t: t[0])
    if not plain:
        return "none", []
    span = (dur or 180) * 0.88
    return "plain", [[round((dur or 180) * 0.06 + i * span / len(plain), 2), l] for i, l in enumerate(plain)]

COVER_NAMES = ("cover", "front", "folder", "albumart")
COVER_CACHE = Path(os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()) / "signal-covers"

def find_cover(path):
    """A song's cover art as an image file, "" for none: the folder's own (cover / front / folder / albumart .jpg .png
    .webp), else the picture embedded in the file, pulled out once with ffmpeg into a cache that lives as long as the
    session ($XDG_RUNTIME_DIR/signal-covers)."""
    folder = os.path.dirname(path)
    try:
        for name in sorted(os.listdir(folder)):
            stem, ext = os.path.splitext(name)
            if stem.lower() in COVER_NAMES and ext.lower() in (".jpg", ".jpeg", ".png", ".webp"):
                return os.path.join(folder, name)
    except OSError:
        pass
    streamed = path.startswith(YT_URL)
    out = COVER_CACHE / (hashlib.sha1(path.encode()).hexdigest() + ("-art" if streamed else "") + ".jpg")
    if out.exists():
        return str(out) if out.stat().st_size else ""
    COVER_CACHE.mkdir(parents=True, exist_ok=True)
    import subprocess
    # a streamed song: its video's thumbnail (the largest there is), less the bars around the art in it
    srcs = [f"https://i.ytimg.com/vi/{path[len(YT_URL):]}/{q}.jpg" for q in ("maxresdefault", "hqdefault")] if streamed else [path]
    for src in srcs:
        crop = art_crop(src) if streamed else None
        try:
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-an", "-map", "0:v:0", "-frames:v", "1",
                            *(["-vf", crop] if crop else []), "-q:v", "2", str(out)], capture_output=True, timeout=10)
        except Exception:
            pass
        if out.exists() and out.stat().st_size:
            break
    if not out.exists():
        out.touch()   # none: remembered as an empty file, so it isn't tried again
    return str(out) if out.stat().st_size else ""

ART_SCAN = (160, 90)  # the size a thumbnail is looked over at for its bars
ART_TOLERANCE = 18   # how far (0-255, per channel) a bar's pixels stray from its colour

def art_crop(src):
    """The ffmpeg crop that takes a video thumbnail down to the art in it, or None: YouTube letterboxes and pillarboxes
    an album's square art (a "- Topic" upload) in bars of one colour (black, or a shade of the art), and a widescreen
    video's 4:3 thumbnail in black above and below. Rows / columns all of the edge's own colour are bars."""
    import subprocess
    w, h = ART_SCAN
    try:
        r = subprocess.run(["ffmpeg", "-v", "error", "-i", src, "-frames:v", "1", "-vf", f"scale={w}:{h}",
                            "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True, timeout=10)
    except Exception:
        return None
    px = r.stdout
    if len(px) != w * h * 3:
        return None

    def at(x, y):
        i = (y * w + x) * 3
        return px[i:i + 3]

    def plain(cells, ref):
        return all(max(abs(a - b) for a, b in zip(c, ref)) <= ART_TOLERANCE for c in cells)

    def edge(n, line, ref=None):  # how many lines in from an edge are bars: of one colour, the edge's own (so a
        first = list(line(0))      # border the art has in a colour of its own stays), or ref's
        ref = ref or first[len(first) // 2]
        k = 0
        while k < n // 2 and plain(line(k), ref):
            k += 1
        return k

    # the letterbox first: black rows right across (a 4:3 thumbnail of a 16:9 video)
    black = bytes(3)
    top = edge(h, lambda y: (at(x, y) for x in range(w)), black)
    bottom = edge(h, lambda y: (at(x, h - 1 - y) for x in range(w)), black)
    if h - top - bottom < h * 0.3:
        return None  # one colour nearly all over: a plain picture, not bars
    rows = range(top, h - bottom)
    left = edge(w, lambda x: (at(x, y) for y in rows))
    right = edge(w, lambda x: (at(w - 1 - x, y) for y in rows))
    frame, y0 = f"ih*{h - top - bottom}/{h}", f"ih*{top}/{h}"
    if left and right:
        # bars both sides: an album's square art, as tall as the frame and in its middle (measured off the frame, not
        # off where the bars end: art whose edge is the bars' colour would be cut into), a hair in from its edges
        side = f"{frame}*0.985"
        return f"crop={side}:{side}:(iw-{side})/2:{y0}+({frame}-{side})/2"
    if top or bottom:
        return f"crop=iw:{frame}:0:{y0}"  # a widescreen video's frame
    return None

def find_lyrics(path, tags, dur):
    """The song's words: its .lrc (lrc_path), else its tags (Vorbis LYRICS / UNSYNCEDLYRICS, ID3 USLT as mpv names
    them)."""
    try:
        text = lrc_path(path).read_text(encoding="utf-8", errors="replace")
        return parse_lyrics(text, dur)
    except OSError:
        pass
    for k, v in (tags or {}).items():
        if isinstance(v, str) and k.lower().startswith(LYRIC_TAGS) and v.strip():
            return parse_lyrics(v, dur)
    return "none", []

V3_TAG = re.compile(r"\[[^\]]*\]\s*")  # eleven_v3's directions ("[laughs]", "[whispers]"): not words

def say_text(line):
    """A clip's script as words: a string, or segments (spoken strings, {"caller": ...} for a second voice, quoted;
    tones and sound effects aren't words), the voice directions dropped."""
    parts = []
    for seg in line if isinstance(line, list) else [line]:
        if isinstance(seg, str):
            parts.append(seg)
        elif isinstance(seg, dict) and isinstance(seg.get("words") or seg.get("say"), str):
            parts.append(seg.get("words") or seg["say"])
        elif isinstance(seg, dict) and isinstance(seg.get("caller"), str):
            parts.append(f"\"{V3_TAG.sub('', seg['caller']).strip()}\"")
    return " ".join(V3_TAG.sub("", t).strip() for t in parts if V3_TAG.sub("", t).strip())

def clip_words():
    """{clip name: its words}: each station's ID and its numbered liners from tools/announcers.json, and, for the clips
    that didn't come from there (the original stations' and SIGNAL's own), tools/clip-transcripts.json."""
    out = {}
    try:
        out.update({k: v for k, v in json.loads(TRANSCRIPTS.read_text()).items() if isinstance(v, str)})
    except (OSError, ValueError):
        pass
    try:
        data = json.loads(ANNOUNCERS.read_text())
    except (OSError, ValueError):
        return out
    for sid, a in data.items():
        if not isinstance(a, dict):
            continue
        if a.get("id"):
            out[f"station-id-{sid}"] = say_text(a["id"])
        for i, line in enumerate(a.get("liners") or [], 1):
            out[f"liner-{sid}-{i:02d}"] = say_text(line)
    return {k: v for k, v in out.items() if v}

MORE_ARTISTS = re.compile(r"\s*(?:;|/|,|\s&\s|\s(?:feat|ft)\.?\s|\sfeaturing\s|\sx\s|\svs\.?\s|\swith\s)", re.I)

def artist_key(artist, rel):
    """The artist a song counts as, for keeping one artist's songs apart: from the tags, else an "Artist - Title"
    filename; the first named, lower-cased."""
    if not artist:
        stem = TRACK_NO.sub("", Path(rel).stem)
        artist = stem.split(" - ", 1)[0] if " - " in stem else ""
    return MORE_ARTISTS.split(artist, 1)[0].strip().casefold()

class Programme:
    """Each station's programme: deck after deck of its songs, which song is on when and what the announcer says
    over it (the rules are in this file's header)."""

    def __init__(self, stations, library):
        self.stations = stations
        self.library = library
        self.plans = {}  # (sid, k) -> (version, plan)
        self.decks = {}  # (sid, k) -> (version, entries)

    def liner(self, sid, pick, avoid=()):
        pool = [f"liner-{sid}-{n:02d}" for n in range(1, self.stations[sid].get("liners", 0) + 1)]
        if sid in OWN_VOICE:
            choices, r = pool, pick
        elif pool and pick < STATION_SHARE:
            choices, r = pool, pick / STATION_SHARE
        else:
            choices, r = GENERAL_LINERS, (pick - STATION_SHARE) / (1 - STATION_SHARE) if pool else pick
        choices = [c for c in choices if c not in avoid] or choices
        return choices[min(len(choices) - 1, int(r * len(choices)))] if choices else None

    @staticmethod
    def length(songs):
        total = 0.0
        for _, dur, _ in songs:
            total += dur  # one by one, as the phone does (sum() would round differently)
        return total

    @staticmethod
    def artists(songs):
        count = {}
        for _, _, a in songs:
            if a:
                count[a] = count.get(a, 0) + 1
        return count

    def gaps(self, songs):
        """How many songs an artist keeps clear of its own: what its share of the deck leaves room for, with slack."""
        n, count = len(songs), self.artists(songs)
        return lambda a: min(ARTIST_GAP, (n - count[a]) // count[a] - 1) if a else 0

    def plan(self, sid, k):
        """Deck k on its own: (songs in order, the liners by slot, the draws by slot)."""
        key, version = (sid, k), self.library.version.get(sid, 0)
        hit = self.plans.get(key)
        if hit and hit[0] == version:
            return hit[1]
        songs = self.library.songs(sid)
        rng = deck_rng(sid, k)
        order = list(songs)
        for i in range(len(order) - 1, 0, -1):
            j = int(rng() * (i + 1))
            order[i], order[j] = order[j], order[i]
        draws = [(rng(), rng()) for _ in order]
        count, seen, place = self.artists(songs), {}, []
        for i, (_, _, a) in enumerate(order):
            j = seen.get(a, 0) if a else 0
            if a:
                seen[a] = j + 1
            place.append(((j + rng()) / (count[a] if a else 1), i))
        order = [order[i] for _, i in sorted(place)]
        gap = self.gaps(songs)
        dealt = []
        while order:
            j = next((j for j, s in enumerate(order)
                      if gap(s[2]) < 1 or s[2] not in {x[2] for x in dealt[-gap(s[2]):]}), 0)
            dealt.append(order.pop(j))
        voices, last = [None] * len(dealt), None
        if self.stations[sid].get("voiced"):
            for i, (roll, pick) in enumerate(draws):
                if roll < LINER_CHANCE:
                    voices[i] = last = self.liner(sid, pick, (last,))
        plan = (dealt, voices, draws)
        self.plans = {kk: v for kk, v in self.plans.items() if kk[0] != sid or abs(kk[1] - k) <= 3}
        self.plans[key] = (version, plan)
        return plan

    def deck(self, sid, k):
        """Deck k as it goes out, joined to the deck before it: [{track, start, dur, voice}]."""
        key, version = (sid, k), self.library.version.get(sid, 0)
        hit = self.decks.get(key)
        if hit and hit[0] == version:
            return hit[1]
        songs = self.library.songs(sid)
        order, voices, draws = self.plan(sid, k)
        prev, prev_voices, _ = self.plan(sid, k - 1)
        order, voices, n, g = list(order), list(voices), len(order), ARTIST_GAP
        gap = self.gaps(songs)

        def at(o):  # a slot, counting back into the deck before for o < 0
            return prev[o] if o < 0 else order[o]

        def fits(p, song, skip):
            if p == 0 and song[0] == prev[-1][0]:
                return False
            h = gap(song[2])
            if h < 1:
                return True
            return all(at(o)[2] != song[2] for o in range(p - h, min(n, p + h + 1)) if o != p and o != skip)

        if n >= 2 * g + 1:
            for i in range(g):
                if fits(i, order[i], None):
                    continue
                for q in range(g, n - g):
                    if fits(i, order[q], q) and fits(q, order[i], i):
                        order[i], order[q] = order[q], order[i]
                        break
        elif n > 2 and order[0][0] == prev[-1][0]:
            order[0], order[1] = order[1], order[0]
        said = [i for i, v in enumerate(voices) if v]
        before = next((v for v in reversed(prev_voices) if v), None)
        if said and before and voices[said[0]] == before:
            nxt = voices[said[1]] if len(said) > 1 else None
            voices[said[0]] = self.liner(sid, draws[said[0]][1], (before, nxt))
        t = EPOCH + k * self.length(songs)
        entries = []
        for (rel, dur, _), voice in zip(order, voices):
            entries.append({"track": rel, "start": t, "dur": dur, "voice": voice})
            t += dur
        self.decks = {kk: v for kk, v in self.decks.items() if kk[0] != sid or abs(kk[1] - k) <= 3}
        self.decks[key] = (version, entries)
        return entries

    def deck_at(self, sid, t):
        """The deck number on air at time t, or None for a dead frequency."""
        songs = self.library.songs(sid)
        return math.floor((t - EPOCH) / self.length(songs)) if songs else None

    def at(self, sid, t):
        """The entry on air at time t and how far into it, or None for a dead frequency."""
        k = self.deck_at(sid, t)
        if k is None:
            return None
        entries = self.deck(sid, k)
        i = max(0, bisect.bisect_right([e["start"] for e in entries], t) - 1)
        e = entries[i]
        return e, max(0.0, t - e["start"])

    def day(self, sid, day):
        """Everything on air during a day (from the song running at midnight): for the schedule."""
        t0, end = midnight(day), midnight(day + datetime.timedelta(days=1))
        k = self.deck_at(sid, t0)
        out = []
        while k is not None:
            entries = self.deck(sid, k)
            out += [e for e in entries if e["start"] < end and e["start"] + e["dur"] > t0]
            if not entries or entries[-1]["start"] + entries[-1]["dur"] >= end:
                break
            k += 1
        return out

# --- mpv --------------------------------------------------------------------------------------------------------

class Mpv:
    """mpv and its JSON IPC socket, started on the first command that needs it (and again after an idle stop): a radio
    that's off holds no player. `on_started` runs once it's up (the daemon puts its mute and volume back)."""

    def __init__(self, on_event, on_started=None):
        self.on_event = on_event
        self.on_started = on_started
        self.proc = None
        self.writer = None
        self.pending = {}
        self.next_id = 1
        self.reader_task = None
        self.lock = asyncio.Lock()

    def alive(self):
        return self.proc is not None and self.proc.returncode is None and self.writer is not None

    async def ensure(self):
        async with self.lock:
            if not self.alive():
                await self.start()

    async def start(self):
        MPV_SOCK.unlink(missing_ok=True)
        args = ["setpriv", "--pdeathsig", "TERM", "mpv", "--idle=yes", "--no-video", "--audio-client-name=signal-radio", "--no-config", "--no-terminal",
                f"--input-ipc-server={MPV_SOCK}", "--volume=0", "--prefetch-playlist=yes", "--gapless-audio=weak",
                "--ytdl=yes", "--ytdl-format=bestaudio/best"]  # yt-dlp only for addresses (streamed songs)
        if NULL:
            args.append("--ao=null")
        self.proc = await asyncio.create_subprocess_exec(*args, stdin=asyncio.subprocess.DEVNULL)
        for _ in range(100):
            try:
                reader, self.writer = await asyncio.open_unix_connection(str(MPV_SOCK))
                break
            except (FileNotFoundError, ConnectionRefusedError):
                await asyncio.sleep(0.05)
        else:
            raise RuntimeError("mpv's socket never came up")
        self.reader_task = asyncio.create_task(self.read(reader))
        # idle-active = a playlist ran out: the daemon watches for it
        await self.request("observe_property", 1, "idle-active")
        if self.on_started:
            self.on_started()
        log("mpv up")

    async def read(self, reader):
        try:
            while line := await reader.readline():
                try:
                    msg = json.loads(line)
                except ValueError:
                    continue
                rid = msg.get("request_id")
                if rid in self.pending:
                    self.pending.pop(rid).set_result(msg.get("data"))
                elif "event" in msg:
                    asyncio.create_task(self.on_event(msg))
        except ConnectionResetError:
            pass  # mpv went away (shutdown)

    def send(self, *cmd):
        """Fire and forget (volume ramps); dropped while mpv is down (nothing is playing then)."""
        if self.alive():
            self.writer.write(json.dumps({"command": list(cmd)}).encode() + b"\n")

    async def command(self, *cmd):
        await self.ensure()
        return await self.request(*cmd)

    async def request(self, *cmd):
        rid, self.next_id = self.next_id, self.next_id + 1
        fut = self.pending[rid] = asyncio.get_running_loop().create_future()
        self.writer.write(json.dumps({"command": list(cmd), "request_id": rid}).encode() + b"\n")
        return await asyncio.wait_for(fut, 10)

    async def stop(self):
        if self.proc and self.proc.returncode is None:
            self.proc.terminate()
            await self.proc.wait()
        self.writer = None
        for fut in self.pending.values():
            if not fut.done():
                fut.set_result(None)
        self.pending.clear()
        MPV_SOCK.unlink(missing_ok=True)

# --- the radio --------------------------------------------------------------------------------------------------

class Radio:
    def __init__(self):
        _enabled = set(json.loads(ENABLED_FILE.read_text())) if ENABLED_FILE.exists() else None
        self.stations = {s["id"]: s for s in json.loads(STATIONS_FILE.read_text()) if _enabled is None or s["id"] in _enabled}
        self.library = Library()
        self.programme = Programme(self.stations, self.library)
        self.mpv = Mpv(self.on_mpv_event, self.on_mpv_started)
        self.clients = set()
        self.server = None
        self.station = None
        self.title = self.artist = ""
        self.egg = ""
        self.volume, self.muted = 100, False
        self.voice_on, self.sfx_volume = True, 0.5
        self.cur = None  # the programme entry playing
        self.queued = None  # the one after it, queued in mpv
        self.duck = self.fade = 1.0
        self.ramps = {}
        self.announcing = self.tuning = False
        self.clip = ""
        self.words = clip_words()
        self.lyrics = {"type": "lyrics", "kind": "", "lines": [], "t0": 0, "dur": 0, "asked": False}
        # the song the lyrics are of, for looking them up: {"lrc", "title", "artist", "album", "dur"}; None with none
        self.song = None
        self.lyrics_missed = set()  # .lrc paths LRCLIB had nothing for, this session
        self.cover = {"type": "cover", "path": ""}
        self.haunting, self.haunt_return = False, None
        # {"key", "artist", "title", "year", "tracks"} and the track it's on; None: no tape
        self.tape, self.tape_at, self.tape_paused = None, 0, False
        # a track of the tape has come up: before that, mpv's idle reports (its first one, as it starts) aren't the end
        self.tape_live = False
        self.first_song = False
        self.serial = 0  # bumped on every tune/off/catch-up, so late events from before are dropped
        self.seq_task = self.liner_task = None
        self.voice_proc = self.sfx_proc = None
        self.wall = time.time() - time.monotonic()  # jumps when the machine has been asleep
        self.load_state()

    # --- state ---------------------------------------------------------------------------------------------

    def load_state(self):
        try:
            saved = json.loads(STATE_FILE.read_text())
        except (OSError, ValueError):
            saved = {}
        self.volume = int(saved.get("volume", 100))
        self.muted = bool(saved.get("muted", False))
        self.last_station = saved.get("station") if saved.get("station") in self.stations else None
        self.resume = self.last_station if saved.get("playing") else None

    def save_state(self):
        STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
        if self.station:
            self.last_station = self.station
        data = {"station": self.last_station, "playing": self.station is not None, "volume": self.volume, "muted": self.muted}
        with tempfile.NamedTemporaryFile("w", dir=STATE_FILE.parent, delete=False) as f:
            json.dump(data, f)
        os.replace(f.name, STATE_FILE)

    def state(self):
        return {"type": "state", "station": self.station, "title": self.title, "artist": self.artist, "egg": self.egg,
                "volume": self.volume, "muted": self.muted, "announcing": self.announcing,
                "liner": self.announcing and not self.clip.startswith("station-id-"),
                "say": self.words.get(self.clip, "") if self.announcing else "",
                "tuning": self.tuning, "haunt": self.haunting,
                "tape": None if not self.tape else {"key": self.tape["key"], "artist": self.tape["artist"],
                                                    "album": self.tape["title"], "year": self.tape["year"],
                                                    "at": self.tape_at, "count": len(self.tape["tracks"]),
                                                    "no": self.tape["tracks"][self.tape_at]["no"],
                                                    "paused": self.tape_paused}}

    def emit(self):
        self.broadcast(self.state())

    def set_lyrics(self, kind="", lines=(), t0=0.0, dur=0.0, asked=None, song=False):
        """Sends the transcript; asked None keeps the last one's (a resync), song (when given) is what it's of."""
        if song is not False:
            self.song = song
        if not kind:
            self.song = None
        if asked is None:
            asked = self.lyrics.get("asked", False) and kind == self.lyrics["kind"]
        self.lyrics = {"type": "lyrics", "kind": kind, "lines": list(lines), "t0": round(t0, 3), "dur": round(dur or 0, 2),
                       "asked": bool(asked)}
        self.broadcast(self.lyrics)
        if not kind:
            self.set_cover("")

    def song_of(self, path, tags, title, artist, dur):
        return {"lrc": str(lrc_path(path)), "title": title, "artist": artist, "dur": dur,
                "album": (tags or {}).get("album", "") if isinstance(tags, dict) else ""}

    async def lyrics_lookup(self):
        """The transcript open on the song on air, which has no words: LRCLIB is asked for that song (once a session),
        and what it has is written to the song's .lrc and shown."""
        song, lyr = self.song, self.lyrics
        if not song or lyr["kind"] != "none" or lyr["asked"]:
            return
        lrc = Path(song["lrc"])
        if lrc.exists() or song["lrc"] in self.lyrics_missed:
            self.set_lyrics(lyr["kind"], lyr["lines"], lyr["t0"], lyr["dur"], asked=True)
            return
        self.set_lyrics("search", [], lyr["t0"], lyr["dur"], asked=False)
        text = None
        try:
            hit = await asyncio.to_thread(lrclib_lookup, song["title"], song["artist"], song["album"], song["dur"],
                                          tries=1, timeout=10)
            if hit:
                text = lrclib_text(hit)
                await asyncio.to_thread(lrclib_write, lrc, text)
            else:
                self.lyrics_missed.add(song["lrc"])
        except Exception as e:
            log("lyrics lookup failed:", song["artist"], "-", song["title"], e)
        if self.song is not song:
            return  # another song's on now
        kind, lines = parse_lyrics(text, song["dur"]) if text else ("none", [])
        log(f"lyrics: {song['artist']} - {song['title']}: {kind}")
        self.set_lyrics(kind, lines, self.lyrics["t0"], self.lyrics["dur"], asked=kind == "none")

    def set_cover(self, path):
        self.cover = {"type": "cover", "path": path}
        self.broadcast(self.cover)

    async def show_cover(self, path, still):
        """Finds path's cover off the loop and sends it, unless another song has come on meanwhile (still())."""
        cover = await asyncio.to_thread(find_cover, path)
        if still():
            self.set_cover(cover)

    def broadcast(self, msg):
        line = (json.dumps(msg) + "\n").encode()
        for w in list(self.clients):
            try:
                w.write(line)
            except Exception:
                self.clients.discard(w)

    # --- volume: the user's level, times the duck, times the tuning fade --------------------------------------

    def apply_volume(self):
        self.mpv.send("set_property", "volume", round(self.volume * self.duck * self.fade, 1))

    async def ramp(self, attr, target, seconds):
        """Moves self.<attr> to target in 40ms steps; a newer ramp of the same attribute replaces this one."""
        if (old := self.ramps.get(attr)) and not old.done() and old is not asyncio.current_task():
            old.cancel()
        self.ramps[attr] = asyncio.current_task()
        start, steps = getattr(self, attr), max(1, round(seconds / 0.04))
        for i in range(1, steps + 1):
            setattr(self, attr, start + (target - start) * i / steps)
            self.apply_volume()
            await asyncio.sleep(0.04)

    def ramp_later(self, attr, target, seconds):
        task = asyncio.create_task(self.ramp(attr, target, seconds))
        self.ramps[attr] = task
        return task

    # --- tuning ------------------------------------------------------------------------------------------------

    def kill_audio(self):
        for t in (self.seq_task, self.liner_task):
            if t and not t.done():
                t.cancel()
        for p in (self.voice_proc, self.sfx_proc):
            if p and p.returncode is None:
                p.terminate()
        self.announcing = False
        self.duck = 1.0

    async def tune(self, sid, resume=False):
        if sid not in self.stations:
            return
        # re-tuning the same station keeps it playing (a haunt is still left by tuning back)
        if sid == self.station and not resume and not self.haunting:
            return
        self.kill_audio()
        self.serial += 1
        self.haunting = False
        self.eject()
        self.station, self.title, self.artist, self.egg = sid, "", "", ""
        self.first_song, self.tuning = True, True
        self.set_lyrics()
        self.fade = 0.0
        self.apply_volume()
        self.mpv.send("set_property", "mute", self.muted)
        self.save_state()
        self.emit()
        self.seq_task = asyncio.create_task(self.tune_sequence(sid, self.serial, resume))

    async def tune_sequence(self, sid, serial, resume):
        try:
            sfx = CLIPS / f"tune-{sid}.wav"
            if not sfx.exists():
                sfx = TUNE_SFX
            if not resume and self.sfx_volume > 0 and not NULL:
                self.sfx_proc = await asyncio.create_subprocess_exec(
                    "pw-play", f"--volume={self.sfx_volume}", str(sfx), stderr=asyncio.subprocess.DEVNULL)
            await self.library.refresh(sid)
            if serial != self.serial:
                return
            await self.play_live()
            await asyncio.sleep(0 if resume else TUNE_FADE_DELAY)
            await self.ramp("fade", 1.0, RESUME_FADE if resume else TUNE_FADE)
            self.tuning = False
            self.emit()
            if not resume:
                await asyncio.sleep(max(0, ID_DELAY - TUNE_FADE_DELAY - TUNE_FADE))
                if self.stations[sid].get("voiced"):
                    log(f"voice: station-id-{sid} (tuned in)")
                    await self.announce(f"station-id-{sid}")
        except asyncio.CancelledError:
            raise
        except Exception as e:
            log("tune failed:", e)

    async def play_live(self):
        """Puts on whatever the station is broadcasting right now, partway through; static if it has nothing."""
        on = self.programme.at(self.station, time.time())
        self.queued = None
        if on is None:
            self.cur = None
            await self.mpv.command("loadfile", STATIC, "replace")
            return
        self.cur, offset = on
        serial = self.serial
        path = await play_path(self.station, self.cur["track"], False, self.cur["start"] + self.cur["dur"] - time.time())
        if serial != self.serial:
            return
        offset = time.time() - self.cur["start"]
        if offset > 0.5 and not path.startswith("av://"):
            await self.mpv.command("loadfile", path, "replace", -1, f"start={offset:.2f}")
        else:
            await self.mpv.command("loadfile", path, "replace")

    async def off(self):
        self.kill_audio()
        self.serial += 1
        self.haunting = False
        self.eject()
        self.station, self.title, self.artist, self.egg, self.tuning = None, "", "", "", False
        self.cur = self.queued = None
        self.set_lyrics()
        self.mpv.send("stop")
        self.save_state()
        self.emit()

    async def catch_up(self):
        """Back onto the broadcast after a sleep or a drift: a short dip, then wherever the station is now."""
        self.kill_audio()
        self.serial += 1
        await self.ramp("fade", 0.0, 0.3)
        await self.play_live()
        self.ramp_later("fade", 1.0, 0.8)

    # --- the tape ---------------------------------------------------------------------------------------------

    def eject(self):
        """The tape out (a station tuned, the radio off): the player unpaused for whatever comes next."""
        if self.tape:
            self.tape, self.tape_at, self.tape_paused = None, 0, False
            self.mpv.send("set_property", "pause", False)

    async def tape_play(self, key, at):
        """The album from track `at` to its end; the radio off the air while it plays."""
        album = next((a for a in self.library.albums() if a["key"] == key), None)
        if not album or not album["tracks"]:
            return
        at = max(0, min(at, len(album["tracks"]) - 1))
        self.kill_audio()
        self.serial += 1
        self.haunting = False
        self.station, self.title, self.artist, self.egg, self.tuning = None, "", "", "", False
        self.cur = self.queued = None
        self.tape, self.tape_at, self.tape_paused = album, at, False
        self.tape_live = False
        self.fade = self.duck = 1.0
        self.apply_volume()
        self.mpv.send("set_property", "mute", self.muted)
        self.mpv.send("set_property", "pause", False)
        await self.mpv.command("loadfile", album["tracks"][at]["path"], "replace")
        for t in album["tracks"][at + 1:]:
            await self.mpv.command("loadfile", t["path"], "append")
        self.save_state()
        self.emit()

    async def tape_pause(self):
        if not self.tape:
            return
        if self.tape_paused and await self.mpv.command("get_property", "idle-active"):
            await self.tape_play(self.tape["key"], 0)
            return
        self.tape_paused = not self.tape_paused
        self.mpv.send("set_property", "pause", self.tape_paused)
        # the transcript's clock: held while paused
        if not self.tape_paused:
            try:
                pos = await self.mpv.command("get_property", "time-pos")
                if isinstance(pos, (int, float)) and self.lyrics["kind"]:
                    self.set_lyrics(self.lyrics["kind"], self.lyrics["lines"], time.time() - pos, self.lyrics["dur"])
            except Exception:
                pass
        self.emit()

    async def tape_step(self, d):
        """The next track; the previous one, or back to the start of this one when it's past 3 s in."""
        if not self.tape:
            return
        if d < 0:
            pos = await self.mpv.command("get_property", "time-pos")
            if isinstance(pos, (int, float)) and pos > 3 or self.tape_at == 0:
                await self.mpv.command("seek", 0, "absolute")
                return
        at = self.tape_at + d
        if 0 <= at < len(self.tape["tracks"]):
            await self.tape_play(self.tape["key"], at)

    async def on_tape_loaded(self):
        """A track of the tape has come up (picked, or the one before it ended): which one, its credit and its words."""
        try:
            path = os.path.normpath(await self.mpv.command("get_property", "path") or "")
            tags = await self.mpv.command("get_property", "metadata")
        except Exception:
            return
        tape = self.tape
        if not tape:
            return
        at = next((i for i, t in enumerate(tape["tracks"]) if os.path.normpath(t["path"]) == path), None)
        if at is None:
            return
        self.tape_at = at
        self.tape_live = True
        track = tape["tracks"][at]
        self.title, self.artist = self.credit(path, tags)
        self.title = track["title"] or self.title
        self.emit()
        kind, lines = await asyncio.to_thread(find_lyrics, path, tags, track["dur"])
        if self.tape is tape and self.tape_at == at:
            self.set_lyrics(kind, lines, time.time(), track["dur"], asked=False,
                            song=self.song_of(path, tags, self.title, self.artist, track["dur"]))
            await self.show_cover(path, lambda: self.tape is tape and self.tape_at == at)

    async def clock(self):
        """Every CHECK_EVERY seconds: is the radio still where the broadcast is? (and new music in the folder)"""
        while True:
            await asyncio.sleep(CHECK_EVERY)
            if self.library.published is not None:  # the whole library indexed once: playlists edited since, for the phone
                for sid in self.stations:
                    self.library.load_streams(sid)
                self.library.publish_streams()
            if not self.station or self.haunting or self.tuning:
                self.wall = time.time() - time.monotonic()
                continue
            try:
                await self.library.refresh(self.station)
                wall = time.time() - time.monotonic()
                slept, self.wall = abs(wall - self.wall) > DRIFT, wall
                if self.cur is None:
                    if self.programme.at(self.station, time.time()) is not None:
                        await self.catch_up()  # music arrived on a dead frequency
                    continue
                pos = await self.mpv.command("get_property", "time-pos")
                if self.cur["track"].startswith(YT_TRACK) and (pos is None or self.cur["track"] in FAILED):
                    continue  # a streamed song still coming up, or static in its place
                behind = (time.time() - self.cur["start"]) - (pos if isinstance(pos, (int, float)) else 0)
                if isinstance(pos, (int, float)) and self.lyrics["kind"] and abs(time.time() - pos - self.lyrics["t0"]) > 0.3:
                    self.set_lyrics(self.lyrics["kind"], self.lyrics["lines"], time.time() - pos, self.lyrics["dur"])
                if slept or abs(behind) > DRIFT:
                    log(f"catching up with the broadcast ({behind:+.1f}s{', after a sleep' if slept else ''})")
                    await self.catch_up()
            except Exception as e:
                log("clock check failed:", e)

    # --- mpv events ----------------------------------------------------------------------------------------

    async def on_mpv_event(self, ev):
        name = ev["event"]
        if self.tape:
            if name == "file-loaded":
                await self.on_tape_loaded()
            elif name == "end-file" and ev.get("reason") == "error":
                log("tape track failed:", ev.get("file_error"))
            elif name == "property-change" and ev.get("name") == "idle-active" and ev.get("data") and self.tape_live:
                self.tape_paused = True
                self.title = self.artist = ""
                self.set_lyrics()
                self.emit()
            return
        if self.haunting:
            if name == "end-file" and ev.get("reason") in ("eof", "error"):
                await self.end_haunt()
            return
        if name == "file-loaded" and self.station:
            await self.on_loaded(self.serial)
        elif name == "end-file" and ev.get("reason") == "error" and self.station:
            log("song failed:", ev.get("file_error"))
            if self.cur and self.cur["track"].startswith(YT_TRACK) and not cached(self.cur["track"]):
                FAILED[self.cur["track"]] = time.time()  # off YouTube and it didn't come: static in its slot
        elif name == "property-change" and ev.get("name") == "idle-active" and ev.get("data") and self.station and not self.tuning:
            await asyncio.sleep(1)
            if self.station and await self.mpv.command("get_property", "idle-active"):
                await self.catch_up()  # the queue ran dry (a file went missing): back to the broadcast

    async def on_loaded(self, serial):
        sid = self.station
        try:
            path = await self.mpv.command("get_property", "path") or ""
            tags = await self.mpv.command("get_property", "metadata")
        except Exception:
            return
        if serial != self.serial:
            return
        if path.startswith("av://"):
            if self.queued:  # a streamed song that couldn't be had, queued as static: its slot is on
                self.cur, self.queued = self.queued, None
            self.title, self.artist, self.egg = "", "", ""  # static
            self.emit()
            self.set_lyrics()
            return
        track = track_of(sid, path)
        if self.queued and self.queued["track"] == track:
            self.cur, self.queued = self.queued, None
        elif not self.cur or self.cur["track"] != track:
            await self.catch_up()
            return
        cur = self.cur
        st = self.library.stream(sid, track)
        self.title, self.artist = (st["title"], st["credit"]) if st else self.credit(track, tags)
        self.egg = "sun" if sid == "y2k" and SUN_ARTIST.search(self.artist) else ""
        self.emit()
        kind, lines = await asyncio.to_thread(find_lyrics, path, tags, cur["dur"])
        try:
            pos = await self.mpv.command("get_property", "time-pos")
            # a streamed song comes up seconds late (yt-dlp looks it up first): on to where the broadcast is
            late = time.time() - cur["start"] - (pos if isinstance(pos, (int, float)) else 0.0)
            if st and late > 1.5 and time.time() - cur["start"] < cur["dur"] - 5:
                await self.mpv.command("seek", round(time.time() - cur["start"], 2), "absolute")
                pos = await self.mpv.command("get_property", "time-pos")
        except Exception:
            pos = None
        if serial != self.serial:
            return
        self.set_lyrics(kind, lines, time.time() - (pos if isinstance(pos, (int, float)) else 0.0), cur["dur"], asked=False,
                        song=self.song_of(YT_URL + track[len(YT_TRACK):] if st else path, tags, self.title, self.artist,
                                          cur["dur"]))
        await self.show_cover(song_path(sid, track) if st else path, lambda: serial == self.serial and self.cur is cur)
        voice = cur["voice"]
        if self.egg == "sun":
            voice = "liner-y2k-sun"
        if self.first_song:
            self.first_song = False  # the tuning ID is what plays over the first song
        elif voice:
            if self.liner_task and not self.liner_task.done():
                self.liner_task.cancel()
            self.liner_task = asyncio.create_task(self.voice_at(voice, path, serial, "liner"))
        # queue the next one now so there's no gap (a streamed one looked up first, while this one plays)
        nxt = self.programme.at(sid, cur["start"] + cur["dur"] + 0.01)
        await self.mpv.command("playlist-clear")
        if nxt:
            self.queued = nxt[0]
            nxt_path = await play_path(sid, self.queued["track"], True, self.queued["dur"])
            if serial != self.serial or self.cur is not cur:
                return
            await self.mpv.command("loadfile", nxt_path, "append")

    async def voice_at(self, clip, path, serial, why):
        """The voice LINER_DELAY seconds into the song as it actually plays (not as the programme has it, which a
        catch-up or a library change can shift); skipped if the radio joined the song past that point."""
        joined = None
        for _ in range(200):  # 20 s at most
            if serial != self.serial:
                return
            try:
                if await self.mpv.command("get_property", "path") != path:
                    return  # the song changed under it
                pos = await self.mpv.command("get_property", "time-pos")
            except Exception:
                pos = None
            if isinstance(pos, (int, float)):
                if joined is None:
                    joined = pos
                    if joined > LINER_DELAY + 1:
                        log(f"voice skipped ({why}, {clip}): joined the song {joined:.0f}s in")
                        return
                if pos >= LINER_DELAY:
                    log(f"voice: {clip} ({why}, {pos:.1f}s into the song)")
                    await self.announce(clip)
                    return
            await asyncio.sleep(0.1)

    def credit(self, rel, tags):
        """(title, artist) from the file's tags, else from its name: "Artist - Title", track number dropped."""
        tags = {k.lower(): v for k, v in (tags or {}).items()}
        title, artist = tags.get("title", ""), tags.get("artist", "") or tags.get("album_artist", "")
        if title and artist:
            return title, artist
        stem = TRACK_NO.sub("", Path(rel).stem)
        if " - " in stem:
            a, t = stem.split(" - ", 1)
            return title or t.strip(), artist or a.strip()
        return title or stem, artist

    # --- the 00:00-04:00 easter egg ------------------------------------------------------------------------

    def haunt_file(self):
        return next((p for p in sorted(HAUNT_DIR.glob("haunt.*")) if p.suffix.lower() in AUDIO), None)

    async def haunt(self):
        """The station cuts out mid-song and the clip plays in its place, as if the dial had jumped."""
        src = self.haunt_file()
        if not self.station or self.haunting or not src:
            return
        self.haunt_return = self.station
        self.kill_audio()
        for t in self.ramps.values():
            t.cancel()
        self.serial += 1
        self.haunting, self.tuning = True, False
        self.title = self.artist = self.egg = ""
        self.cur = self.queued = None
        self.set_lyrics()
        self.fade = self.duck = 1.0
        self.apply_volume()
        self.mpv.send("set_property", "mute", self.muted)
        if self.sfx_volume > 0 and not NULL:
            self.sfx_proc = await asyncio.create_subprocess_exec(
                "pw-play", f"--volume={self.sfx_volume}", str(TUNE_SFX), stderr=asyncio.subprocess.DEVNULL)
        await self.mpv.command("loadfile", str(src), "replace")
        await self.mpv.command("playlist-clear")
        self.emit()

    async def end_haunt(self):
        """The clip is over: the station is back, wherever its broadcast has got to."""
        sid, self.haunting, self.haunt_return = self.haunt_return, False, None
        if sid:
            await self.tune(sid, resume=True)
        else:
            await self.off()

    # --- announcer ---------------------------------------------------------------------------------------

    async def announce(self, clip):
        path = CLIPS / f"{clip}.mp3"
        if not self.voice_on or self.muted or self.announcing or not path.exists():
            return
        self.announcing = True
        self.clip = clip
        self.emit()
        try:
            await self.ramp("duck", DUCK_LEVEL, DUCK_IN)
            args = ["setpriv", "--pdeathsig", "TERM", "mpv", "--no-video", "--no-terminal", "--no-config",
                    f"--volume={60 + self.volume * 0.3:.0f}", str(path)]
            if NULL:
                args.insert(4, "--ao=null")
            self.voice_proc = await asyncio.create_subprocess_exec(*args, stdin=asyncio.subprocess.DEVNULL)
            await self.voice_proc.wait()
            await asyncio.sleep(0.15)
        finally:
            self.announcing = False
            self.ramp_later("duck", 1.0, DUCK_OUT)
            self.emit()

    # --- commands ------------------------------------------------------------------------------------------

    async def command(self, line):
        cmd, _, arg = line.strip().partition(" ")
        arg = arg.strip()
        if cmd == "tune":
            await self.tune(arg)
        elif cmd == "off":
            await self.off()
        elif cmd == "volume" and arg.lstrip("-").isdigit():
            self.volume = max(0, min(100, int(arg)))
            self.apply_volume()
            self.save_state()
            self.emit()
        elif cmd == "mute":
            self.muted = {"on": True, "off": False}.get(arg, not self.muted)
            self.mpv.send("set_property", "mute", self.muted)
            if self.muted and self.voice_proc and self.voice_proc.returncode is None:
                self.voice_proc.terminate()
            self.save_state()
            self.emit()
        elif cmd == "voice":
            self.voice_on = arg != "off"
        elif cmd == "sfx":
            try:
                self.sfx_volume = max(0.0, min(1.0, float(arg)))
            except ValueError:
                pass
        elif cmd == "haunt":
            await self.haunt()
        elif cmd == "albums":
            self.broadcast({"type": "albums", "albums": [{k: v for k, v in a.items() if k != "tracks"} |
                                                        {"tracks": [{k: t[k] for k in ("title", "no", "dur")} for t in a["tracks"]]}
                                                        for a in self.library.albums()]})
        elif cmd == "tape":
            at, _, key = arg.partition(" ")
            if at.isdigit() and key:
                await self.tape_play(key, int(at))
        elif cmd == "tape-pause":
            await self.tape_pause()
        elif cmd == "tape-step" and arg.lstrip("-+").isdigit():
            await self.tape_step(1 if int(arg) > 0 else -1)
        elif cmd == "tape-eject":
            if self.tape:
                self.eject()
                self.title = self.artist = ""
                self.set_lyrics()
                self.mpv.send("stop")
                self.emit()
        elif cmd == "lyrics-fetch":
            asyncio.create_task(self.lyrics_lookup())
        elif cmd == "state":
            self.emit()
        elif cmd == "quit":
            raise asyncio.CancelledError

    async def client(self, reader, writer):
        self.clients.add(writer)
        writer.write((json.dumps({"type": "ready"}) + "\n").encode())
        writer.write((json.dumps(self.state()) + "\n").encode())
        writer.write((json.dumps(self.lyrics) + "\n").encode())
        writer.write((json.dumps(self.cover) + "\n").encode())
        try:
            while line := await reader.readline():
                try:
                    await self.command(line.decode())
                except asyncio.CancelledError:
                    asyncio.get_running_loop().call_soon(self.main_task.cancel)
                    break
                except Exception as e:
                    log("command failed:", line, e)
        except (ConnectionResetError, BrokenPipeError):
            pass
        finally:
            self.clients.discard(writer)
            writer.close()

    def on_mpv_started(self):
        self.mpv.send("set_property", "mute", self.muted)
        self.mpv.send("set_property", "volume", round(self.volume * self.duck * self.fade, 1))

    async def idle_watch(self):
        """mpv stopped after 3 min with the radio off and no tape in the deck: ~100 MB back; the next tune starts it."""
        quiet = 0
        while True:
            await asyncio.sleep(30)
            if self.station is None and self.tape is None and not self.announcing:
                quiet += 30
                if quiet >= 180 and self.mpv.alive():
                    await self.mpv.stop()
                    log("mpv idle: stopped")
            else:
                quiet = 0

    async def run(self):
        self.main_task = asyncio.current_task()
        CTL_SOCK.unlink(missing_ok=True)
        server = await asyncio.start_unix_server(self.client, path=str(CTL_SOCK))
        os.chmod(CTL_SOCK, 0o600)
        asyncio.create_task(self.clock())
        asyncio.create_task(self.idle_watch())
        # index the whole library in the background so every programme is ready
        asyncio.create_task(self.index_all())
        if self.resume:
            await self.tune(self.resume, resume=True)
        self.server = server
        await asyncio.Event().wait()

    def mirror(self):
        """Copies the stations and their clips into the library (LIBRARY/.station/), so a phone with the synced library
        (the SIGNAL SIMSTIM app) has the same stations, IDs, liners and tuning sounds, and the words of the clips
        (clip-words.json, for its transcript). Only what changed is copied; clips that are gone here are removed there."""
        dest = LIBRARY / ".station"
        want = {"sounds/tune.wav": TUNE_SFX,
                "sounds/radio-off.wav": HERE / "sounds" / "radio-off.wav"}
        for f in CLIPS.iterdir():
            if f.suffix in (".mp3", ".wav"):
                want[f"sounds/radio/{f.name}"] = f
        changed = 0
        for rel, src in want.items():
            dst = dest / rel
            try:
                s1 = src.stat()
                if dst.exists() and dst.stat().st_size == s1.st_size and int(dst.stat().st_mtime) == int(s1.st_mtime):
                    continue
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src, dst)
                changed += 1
            except OSError as e:
                log("mirror:", rel, e)
        for f in (dest / "sounds/radio").glob("*") if (dest / "sounds/radio").exists() else []:
            if f"sounds/radio/{f.name}" not in want:
                f.unlink(missing_ok=True)
                changed += 1
        # the stations; {clip: words}, for the phone's transcript
        stations = json.loads(STATIONS_FILE.read_text())
        for name, text in (("signal-stations.json", json.dumps(stations, ensure_ascii=False, indent=2) + "\n"),
                           ("clip-words.json", json.dumps(clip_words(), ensure_ascii=False, indent=0, sort_keys=True))):
            wf = dest / name
            try:
                if not wf.exists() or wf.read_text(encoding="utf-8") != text:
                    wf.parent.mkdir(parents=True, exist_ok=True)
                    wf.write_text(text, encoding="utf-8")
                    changed += 1
            except OSError as e:
                log("mirror:", name, e)
        if changed:
            log(f"mirrored {changed} station file(s) into {dest}")

    async def index_all(self):
        try:
            await asyncio.to_thread(self.mirror)
        except Exception as e:
            log("mirror failed:", e)
        gone = [sid for sid in self.library.index if sid not in self.stations]
        if gone:  # stations taken off the dial
            for sid in gone:
                del self.library.index[sid]
            self.library.save()
        for sid in self.stations:
            try:
                await self.library.refresh(sid)
            except Exception as e:
                log("indexing failed:", sid, e)
        self.library.publish_streams()

    async def shutdown(self):
        # saved state kept so the radio comes back on. Clients are hung up first: the server waits for them and the
        # shell's never closes
        for w in list(self.clients):
            w.close()
        if self.server:
            self.server.close()
        self.kill_audio()
        CTL_SOCK.unlink(missing_ok=True)
        await self.mpv.stop()

async def already_running():
    try:
        _, w = await asyncio.open_unix_connection(str(CTL_SOCK))
        w.close()
        return True
    except OSError:
        return False

async def main():
    if await already_running():
        log("SIGNAL is already on air:", CTL_SOCK)
        return
    radio = Radio()
    loop = asyncio.get_running_loop()
    task = asyncio.current_task()
    for sig in (signal.SIGTERM, signal.SIGINT):
        loop.add_signal_handler(sig, task.cancel)
    try:
        await radio.run()
    except asyncio.CancelledError:
        pass
    finally:
        await radio.shutdown()

# --- from a shell ---------------------------------------------------------------------------------------------

async def ctl(line):
    """Sends one command to the running radio and prints its state after."""
    reader, writer = await asyncio.open_unix_connection(str(CTL_SOCK))
    writer.write((line + "\n").encode())
    await writer.drain()
    last = None
    try:
        while True:
            msg = json.loads(await asyncio.wait_for(reader.readline(), 1.5))
            if msg.get("type") == "state":
                last = msg
    except (asyncio.TimeoutError, ValueError):
        pass
    writer.close()
    print(json.dumps(last))

async def show_schedule(sid, day):
    stations = {s["id"]: s for s in json.loads(STATIONS_FILE.read_text())}
    lib = Library()
    await lib.refresh(sid)
    now = time.time()
    for e in Programme(stations, lib).day(sid, day):
        mark = ">" if e["start"] <= now < e["start"] + e["dur"] else " "
        when = datetime.datetime.fromtimestamp(e["start"]).strftime("%H:%M:%S")
        print(f"{mark} {when}  {e['dur']:7.1f}s  {e['track']}" + (f"   [{e['voice']}]" if e["voice"] else ""))

if __name__ == "__main__":
    if sys.argv[1:2] == ["ctl"]:
        asyncio.run(ctl(" ".join(sys.argv[2:])))
    elif sys.argv[1:2] == ["schedule"] and len(sys.argv) > 2:
        day = datetime.date.fromisoformat(sys.argv[3]) if len(sys.argv) > 3 else datetime.date.today()
        asyncio.run(show_schedule(sys.argv[2], day))
    else:
        asyncio.run(main())
