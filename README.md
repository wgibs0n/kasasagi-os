<img width="994" height="320" alt="banner" src="https://github.com/user-attachments/assets/a87bef73-0128-43f1-ba92-2b5c482e1d4f" />

<p align="center">
THE SKY ABOVE THE PORT WAS THE COLOR OF TELEVISION, TUNED TO A DEAD CHANNEL.<br>
An immersive computing experience. Heavily inspired by SIGNALIS, Neuromancer and Deus Ex: MD.<br>
</p>

https://github.com/user-attachments/assets/f98492fc-ec60-4d34-a410-2b146a76e31e

+++ FEATURES +++
- [MAGPIE INTERFACE](#themes-replika) IN REPLIKA RED, STANDARD ISSUE
- [SIGNAL RADIO AND TAPES](#signal-radio-and-tapes), ZERO LATENCY MEDIA INTERACTION
- [COVERT MODE](#covert-mode) FOR OPERATORS IN CUTTHROAT CORPO ENVIRONMENTS
- [BAR PANELS](#bar-panels-launcher-clipboard), EVERY CONTROL ONE KEYSTROKE DEEP
- [ARSENAL](#the-arsenal): CAPTURE, RECORD, COUNTER-INTRUSION

The focus of this project is to create a fun, fast and very keyboard-focused Linux rice with an immersive design and personality of its own without losing functionality; screen sharing, screen recording, system monitoring, drag and drop and the rest of your basic tasks can be performed with no friction.

+++ STACK +++
- [HYPRLAND](https://hypr.land), THE WAYLAND COMPOSITOR
- [QUICKSHELL](https://quickshell.org) (QT 6, QML), THE WHOLE MAGPIE INTERFACE
- PYTHON AND MPV, THE SIGNAL RADIO AND THE DISPLAY LAYOUTS
- PIPEWIRE, NETWORKMANAGER AND BLUEZ, FOR AUDIO, NETWORK AND BLUETOOTH
- SDDM AND PLYMOUTH, THE LOGIN SCREEN AND THE BOOT SPLASH

<br>

## Install

### Compatibility

> [!NOTE]
> KASASAGI OS sideloads into your system as its own Hyprland session. Pick it at the login screen; your previous desktop stays untouched and keeps its own look.

Compatible distros:

- Arch Linux
- Fedora 44+
- NixOS (use the [`ninsei` branch](https://github.com/wgibs0n/kasasagi-os/tree/ninsei))

1. Clone the repo and start the installer:

   ```
   git clone -b release https://github.com/wgibs0n/kasasagi-os.git ~/kasasagi-os
   cd ~/kasasagi-os
   ./kasasagi install
   ```
<img width="1141" height="777" alt="The KASASAGI OS installer waiting for authorization" src="https://github.com/user-attachments/assets/a9fe4adf-42d8-4172-b303-7b761483dbfe" />


2. Follow the install prompt. It's very simple, and it stops if something fails: it undoes everything before exiting.

3. Log out and pick Hyprland at the login screen once the install is done.

> [!TIP]
> Hit <kbd>Super</kbd> + <kbd>F1</kbd> for the cheat sheet.

`./kasasagi packages` lists what gets installed, without installing anything.

<br>

### Entrench (optional): the Replika boot splash and login screen

<img width="960" height="540" alt="The Replika boot splash" src="https://github.com/user-attachments/assets/68e6ddf9-95df-454d-a858-8da60be37f4c" />

<img width="1920" height="1080" alt="login-power" src="https://github.com/user-attachments/assets/94da3452-38df-4680-bc8b-f581bde8f9d1" />

`./kasasagi install --entrench` adds the login screen and boot splash from the clip. The normal install stays in your home folder; this one also changes a few system settings (with `sudo`).

> [!WARNING]
> Entrench touches your login manager, boot splash, kernel line and boot image. Proceed if you know what you're doing. The normal install gives you the whole desktop without any of this.

What it touches:

- **Packages:** `sddm`, `weston`, `qt6-wayland` and `plymouth` (plus the Plymouth plugins on Fedora).
- **Login screen:** SDDM in the Replika theme. If you use another login manager, SDDM takes its place until you uninstall.
- **Boot splash:** the Replika Plymouth theme and its font, set as your default.
- **Boot:** `quiet splash` (`rhgb quiet` on Fedora) is added to the kernel line, and the boot image is rebuilt (`mkinitcpio` on Arch, `dracut` on Fedora).

It never writes over an existing theme folder, and your previous login manager, splash and kernel line are remembered. Every change is logged in `~/.local/state/kasasagi/manifest`, and `./kasasagi uninstall` puts it all back and removes only what entrench added. If the login screen ever misbehaves, press Ctrl+Alt+F3, log in and run it from there.

<br>

### Update

```
cd ~/kasasagi-os
./kasasagi update
```

It pulls the newest release and puts in place what the installer copied: new packages, fonts and cursors, and with `--entrench` the login screen and boot splash. Your own changes in the checkout are never overwritten, and if it stops partway, run it again to finish. Log out and back in afterwards.

Coming from 1.0.x? That installer has no `update` yet: run `git pull` once, then `./kasasagi update`.

<br>

### Uninstall

From another desktop or a TTY (not from inside KASASAGI):

```
cd ~/kasasagi-os
./kasasagi uninstall
```

Everything it added comes out, and your old configs go back in place.

<br>

## Features

### Magpie Interface

https://github.com/user-attachments/assets/5630f2a5-832b-4419-9287-012bc50844f3

The Magpie interface is the layer that sits on top of Hyprland: bar, panels, launcher, lock screen, notifications and OSD, all drawn by Quickshell components. It comes in two flavours:

- **Replika**: the default. A mysterious, but calming, brutalist SIGNALIS terminal.
- **Covert**: a discreet skin out of Deus Ex: Mankind Divided, see [Covert mode](#covert-mode).

#### Backdrops

Replika draws its own desktop, live, and <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>S</kbd> switches between its two scenes.

- **Survey**: the default. A real mountain range built from elevation data, a different one each day (Khumbu, Baltoro, Khan Tengri, Denali, Mount Saint Elias, Cerro Fitz Roy, Klyuchevskaya Sopka, Aletschgletscher, Elbrus and Chaparrastique), drawn as a point cloud with six survey crosses and a title block. The weather is live: snowfall, rain, overcast, whiteout and spindrift fall through the picture, and the snow lies above a snowline measured from NASA's satellite snow cover for that range.
- **The Sprawl**: an isometric district drawn from OpenStreetMap, a different one each day (Mong Kok, Shinjuku, Namba, Silom and Raffles Place).

A workspace with tiled windows fades the sheet to bare charcoal, so it never gets in the way.

#### The bar

https://github.com/user-attachments/assets/3bf544de-ca22-424a-9e8c-7a049f46be69

Replika's bar reads like a pocket LCD: every readout (radio band, volume, keyboard layout, Bluetooth, network, battery) is an IBM Carbon icon on its own display cell, ghosted when off and lit when on. It even borrows a Casio's tricks: every segment lights up for a moment when you log in, and it chimes on the hour (switch it off in the inbox; Do Not Disturb silences it).

#### Display organizer

Managing your monitors works like opening the inventory in Resident Evil 4. <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>D</kbd> lays every screen out on a board as an item: pick one up, turn it and drop it next to the others. Each one has its own card with its resolution, scale and workspaces. A new arrangement undoes itself after 15 seconds unless you keep it. It also remembers every setup you plug in.

<img width="1280" height="720" alt="display-organizer" src="https://github.com/user-attachments/assets/a6b96f46-6e83-459c-ab78-3dbfdf021471" />

<br>

### SIGNAL radio and tapes

https://github.com/user-attachments/assets/dcd79f7e-06e7-4021-888b-0a16223c750f

#### How it works

SIGNAL is built to feel like a real radio, not a playlist. Its stations don't wait for you to press play: they're on air all the time, whether you're listening or not. Switch one on and you join it mid-song, like turning the dial in a car, and the song you missed is gone until it comes around again.

Every station plays its whole collection before repeating itself, in a fresh order each time round, so nothing gets worn out. Changing stations crackles through static, then the station's jingle and its call sign. Now and then the host talks over the intro of a song, the way a late-night DJ would.

YouTube songs sit in the same rotation as your own files. When one hasn't reached you yet, the air fills with static until it comes through, like a signal fading in.

TAPE DECK (local files only) is the other half: when you'd rather pick, load a tape and play an album start to finish. Loading a tape takes the radio off the air; tuning a station ejects it.

Open the panel with <kbd>Super</kbd> + <kbd>M</kbd> or the radio button in the bar, <kbd>T</kbd> swaps to the tape deck; the keys are on its page in <kbd>Super</kbd> + <kbd>F1</kbd>.

#### Your music

Every station is a folder named after its ID, in your music directory:

```
~/Music/signal/<station-id>/
```

Drop audio files anywhere inside it, subfolders included (FLAC, MP3, Ogg, Opus, M4A, WAV and most others). Title and artist come from the tags, or from an `Artist - Title` filename. Songs under 5 seconds are skipped. The station IDs are in `~/.config/quickshell/signal-stations.json`.

To take songs off the air without deleting them, put a `.signalignore` in the station's folder, gitignore style:

```
Interlude*
Some Artist/Some Album/
!keep-this.flac
```

#### Songs from YouTube

Every station ships with a playlist of YouTube songs, so the radio plays out of the box with no music of your own. You can add your own the same way: no downloading, tagging or renaming, just links.

Put the links in a text file, one per line (videos, YouTube Music tracks and whole playlists all work; `#` starts a comment):

```
# late night
https://music.youtube.com/watch?v=dQw4w9WgXcQ
https://www.youtube.com/watch?v=...
https://music.youtube.com/playlist?list=...
```

Then hand it to the station:

```
~/.config/quickshell/tools/signal-streams.py <station-id> links.txt
~/.config/quickshell/tools/signal-streams.py <station-id> --list      # what the station has
```

It looks every link up and prints a table of what it found. Title and artist are a best guess (YouTube Music's own credits, else an `Artist - Title` video name, else the channel), so check the table. The radio picks the songs up within a minute, no restart.

The songs land in the station's streams file, `~/Music/signal/<station-id>/.signal-streams.json`, a plain list you can edit by hand:

```jsonyes
[
  { "id": "4ZNGdD0Hxss", "title": "Yes", "artist": "Manic Street Preachers", "length": "5:00" }
]
```

`id` is the YouTube video ID, `length` is seconds or `m:ss`. Fix a title or an artist by hand and it stays fixed: running the tool again only adds new songs. Delete an entry to take it off the air.

The shipped playlists live in `~/.config/quickshell/signal-streams/<station-id>.json`, same format. They always play alongside your music; a shipped song you also have as a file is skipped, so nothing doubles up. Downloads are cached in `~/.cache/signal-streams/`.

#### Turning stations off

`~/.config/quickshell/signal-stations-enabled.json` lists the active station IDs. Remove the ones you don't want, then restart the radio and the shell:

```
systemctl --user restart signal-radio quickshell
```

If the file is missing, every station is on.

#### Hosts

I wrote different characters for each station, while importing some straight from [SIGNAL](https://github.com/hyphen8d/signal) everything is pre-rendered so don't worry about connectivity or performance. Some of my favorite ones are:

- **DJ CHROMa** (NEOPERREO): a Salvadorian DJ with an augmented arm, she perfectly blends oldhead and nu reggaeton.
- **NONO** (SUGAR.EXE): an AI stuck in a forgotten MMORPG game, has no idea servers were turned off years ago.
- **HOUNGAN** (BLACKWALL): a voodoo boy turned disc jockey; she paints the night dark, in French and Kreyòl.

#### Stations List

The precise cut: 18 stations of my own, below. On top of those, 18 stations come straight from the original project [SIGNAL](https://github.com/hyphen8d/signal).

<details>
<summary><b>Frequency log</b> (18 stations)</summary>

| Station | Host | On air |
|---|---|---|
| NEOPERREO | DJ CHROMa | cyber dembow, perreo hasta abajo |
| Y2K | BRITT | pop for girlies, certified hood classics |
| ANOMALY | DANILA | get out of here, stalker (post-Soviet rock and pop) |
| LSTR | — | You shouldn't have returned. (the SIGNALIS soundtrack) |
| WIRETAP | IRIS | 808s, ad-libs and someone else on the line |
| ZION | MC STATIC | rolling breaks, liquid basslines, '95 forever (jungle, drum & bass) |
| NIGHTBUS | HARRY | 2-step rain, the last bus home (UK 2-step, dub techno) |
| SUGAR.EXE | NONO | candy-coated glitch, hearts in overflow (hyperpop, glitch pop) |
| FLATLINE | S.A.M. | no pulse, just patterns (Warp-style IDM, acid, electro) |
| TOLUCA | — | visibility is poor today (Silent Hill soundtracks) |
| B-SIDE | ROWAN | jangling guitars, bedroom confessions (2000s-2010s indie) |
| UNDERPASS | LENE | concrete, rain and a bassline (post-punk, experimental) |
| VAULT ARCHIVES | — | the overseer's tapes; outside, the wasteland hums (Fallout 1&2 score) |
| KSUB 120 | VESPER | flannel, fuzz pedals and 120 minutes (alt rock) |
| BLACKWALL | HOUNGAN | low tide in Pacifica, voices under the static (trip-hop, dark breakcore) |
| THE LOOP | VESPER | soul samples, where the grid starts at zero (jazz rap, backpack rap) |
| SOULCRAFT | VESPER | one voice, one room, the words that stay (singer-songwriter) |
| MEMORY CARD | VESPER | breaks off a burned demo disc, 15 blocks free (net jungle) |

VESPER is the default SIGNAL voice; the other hosts run their own stations. Stations without a host play music only.

</details>

<br>

### Covert mode

https://github.com/user-attachments/assets/4b31a04f-1d93-4910-b71c-0f33daee8485

Covert mode (<kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>X</kbd>) is an elegant and discreet theme based on the UI of Deus Ex: Mankind Divided. Built for operators deployed in the deep recesses of concrete jungles, it keeps a low profile while concealing KASASAGI's chrome. It wraps Magpie's interface and can be hot-plugged: no Quickshell restart required.

<br>

### Bar panels, launcher, clipboard

KASASAGI OS is driven from the keyboard, with the mouse as a backup. Every panel, menu and tool follows the same few rules, so once you know one you know them all:

- **Move** with Vim keys, <kbd>H</kbd> <kbd>J</kbd> <kbd>K</kbd> <kbd>L</kbd> (the arrow keys work too).
- **Use** with <kbd>Enter</kbd>: tune, run, copy, connect, jump.
- **Leave** with <kbd>Esc</kbd>: it backs out one step, then closes.
- <kbd>/</kbd> filters a list, <kbd>Tab</kbd> switches level or view.
- A panel takes the keys as soon as it opens; no clicking it first.

> [!TIP]
> You don't need to memorise anything. <kbd>Super</kbd> + <kbd>F1</kbd> opens the key map: every shortcut on the system, plus a page per panel showing what each key does.

| Keys | Opens |
|---|---|
| <kbd>Super</kbd> + <kbd>D</kbd> | Launcher |
| <kbd>Super</kbd> + <kbd>Tab</kbd> | Workspace switcher |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>V</kbd> | Clipboard history |
| <kbd>Super</kbd> + <kbd>M</kbd> | SIGNAL |
| <kbd>Super</kbd> + <kbd>I</kbd> | System status |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>D</kbd> | Display organizer |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>A</kbd> / <kbd>T</kbd> / <kbd>N</kbd> / <kbd>B</kbd> / <kbd>C</kbd> | Audio / Bluetooth / Network / Battery / Calendar |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>E</kbd> | Power menu |
| <kbd>Super</kbd> + <kbd>Escape</kbd> | Lock |
| <kbd>Super</kbd> + <kbd>F1</kbd> | Key map |

<br>

### The arsenal

#### Capture

<kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>S</kbd> freezes the screen: drag a box or click a window, and it's copied to your clipboard and saved. <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>A</kbd> opens it to draw on first, and <kbd>Print</kbd> takes the whole monitor. <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>R</kbd> records the screen with its sound, a monitor or just a box, until you press it again or click the red dot in the bar. Screenshots land in `~/Pictures/Screenshots`, recordings in `~/Videos/Recordings`, ready to drop in any chat.

<details>
<summary><b>Easy Screencap</b></summary>

https://github.com/user-attachments/assets/81c1ff7a-d5d1-4c59-918c-edac9de82be4

</details>

#### Terminal on tap

<kbd>Super</kbd> + <kbd>Z</kbd> drops a terminal down over whatever you're doing, and hides it again with the same key; it keeps running in the background. For any other window you want out of sight but within reach, the scratchpad parks it one key away.

#### Paranoid mode (ICE)

<kbd>Super</kbd> + <kbd>P</kbd> arms <em>Intrusion Countermeasures Electronics</em>. While it's armed, your deck watches its own back:

- **Your machine:** someone logging in over SSH, the microphone or the camera switching on, a USB device being plugged in.
- **Your network:** a new port opening, a device you've never seen joining your network, and DNS slipping around your VPN (the bar shows LEAK).
- **Your lock screen:** a wrong password takes the intruder's picture with the webcam and files it in `~/Pictures/Intruders`.

While deactivated nothing is watched at all.

<details>
<summary><b>Incoming SSH link</b> (sound on)</summary>

https://github.com/user-attachments/assets/8f0d2df6-32db-40f9-b79f-3444baf9064f

</details>

#### VPN

<img width="470" height="682" alt="network-panel" src="https://github.com/user-attachments/assets/a27fd8fc-a6b1-43dd-b75a-c42e870d5b81" />

WireGuard, OpenVPN and Tailscale in one place. The network panel has built-in indicators for these technologies, netrunning ain't ever been easier ;).

Got an `.ovpn` file? Drop it in your Downloads folder and it shows up in the panel; pick it and it's imported and connected.

<br>

### Future plans

- Netbird lamp on network
- ClockworkPi uConsole port (when I get the damn thing)
- House/Detroit Techno and Emo stations.

<br>

## Bug reporting

Open an issue at [the issue tracker](https://github.com/wgibs0n/kasasagi-os/issues) and fill in:

```
UNIT       distro, version, desktop (e.g. Fedora 45 KDE)
ENTRENCH   yes / no
LOGS       install.log and manifest, in ~/.local/state/kasasagi/
SHELL      for shell glitches: journalctl --user -b | grep -i quickshell
```

In scope: Arch and Fedora 44+. Reports for other distros are welcome but won't be fixed for now.

<br>

## Credits

Still, I did not do all the heavy lifting, and I want to properly credit everyone for their code and design contributions.

### SIGNAL radio

[hyphen8d](https://github.com/hyphen8d) and his superb [Signal](https://github.com/hyphen8d/signal) radio project. You're amazing, man. This project alone changed my music and single-listening habits, and it provided the creative (and code) framework for my implementation of Signal here. It all comes from a place of admiration; I hope you like my little reinterpretation.

### SIGNALIS

[SIGNALIS](https://store.steampowered.com/app/1262350/SIGNALIS/) by rose-engine. They truly created an immaculate body of art: the art direction and attention to detail seep into everything and really stick with you. When I played it back in 2023 I loved the UI design; it felt brutalist, cold and clinical. I had zero Linux or programming skills back then, so taking on a project like this feels surreal sometimes.

### Erik Dubois and ArcoLinux ([github.com/arconetpro](https://github.com/arconetpro), now defunct)

This project taught me everything about tinkering and truly making Linux your own; many of the design foundations, in code and in personality, come from here. Thank you for all your teachings, Erik Dubois, and much fortune in your future endeavours.

### Also in the kit

- [grimblast](https://github.com/hyprwm/contrib) (MIT) from hyprwm/contrib, shipped in `bin/` for screenshots.
- [IBM Carbon](https://github.com/carbon-design-system/carbon) icons (Apache-2.0) for Replika's bar and panels; the licence ships in `home/.config/quickshell/icons/carbon/`.

### Data and services

Weather by [Open-Meteo](https://open-meteo.com/), maps from [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors, snow cover from NASA GIBS, terrain from the AWS Terrain Tiles, streamed songs fetched from YouTube with [yt-dlp](https://github.com/yt-dlp/yt-dlp). Attributions and licences are in [CREDITS.md](CREDITS.md).

<br>

## License

This is free software: break it, fork it, steal it, make it yours. KASASAGI is released into the public domain ([Unlicense](LICENSE)): do whatever you want with it.

SIGNALIS, Cyberpunk 2077, Deus Ex and Neuromancer belong to their respective owners; this is a fan project, not affiliated with or endorsed by any of them. No music files are included: SIGNAL plays your own library, and its shipped playlists are only links, fetched from YouTube when a song comes up.
