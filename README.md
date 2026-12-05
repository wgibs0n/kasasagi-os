<p align="center">
  <img width="994" height="320" alt="KASASAGI OS" src="https://github.com/user-attachments/assets/2e331505-3bc3-426f-b2c0-2d36b34110b4" />
</p>

<p align="center">
YOUR TERMINAL TO A WORLD THAT NEVER WAS.<br>
An immersive computing experience. Heavily inspired by SIGNALIS, Neuromancer and Cyberpunk 2077.<br>
</p>

https://github.com/user-attachments/assets/81b0e2af-aaca-4a96-8c26-717842b0f2d9

+++ FEATURES +++
- [MAGPIE INTERFACE WITH REPLIKA AND BARTMOSS SKINS](#themes-replika-and-bartmoss)
- [SIGNAL RADIO AND TAPES](#signal-radio-and-tapes), ZERO LATENCY MEDIA INTERACTION
- [COVERT MODE](#covert-mode) FOR OPERATORS IN CUTTHROAT CORPO ENVIRONMENTS
- [BAR PANELS](#bar-panels-launcher-clipboard), EMBEDDED INTERACTIONS FOR YOUR CYBERDECK
- [ARSENAL](#the-arsenal) FOR ENGINEERS AND INFILTRATORS

The focus of this project is to create a fun, fast and very keyboard-focused Linux rice with an immersive design and personality of its own without loosing functionality; screen sharing, screen recording, system monitoring, drag and drop and the rest of your basic tasks can be performed with no friction.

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

   <img width="970" height="632" alt="The KASASAGI OS installer waiting for authorization" src="https://github.com/user-attachments/assets/5fde829a-1851-473f-8454-be9701b42af4" />

2. Follow the install prompt. It's very simple, and it stops if something fails: it undoes everything before exiting.

3. Log out and pick Hyprland at the login screen once the install is done.

> [!TIP]
> Hit <kbd>Super</kbd> + <kbd>F1</kbd> for the cheat sheet.

`./kasasagi packages` lists what gets installed, without installing anything.

<br>

### Entrench (optional): the Replika boot splash and login screen

<img width="960" height="540" alt="The Replika boot splash" src="https://github.com/user-attachments/assets/baaf6139-9cdc-46fd-99ba-50344ae1c970" />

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

### Uninstall

From another desktop or a TTY (not from inside KASASAGI):

```
cd ~/kasasagi-os
./kasasagi uninstall
```

Everything it added comes out, and your old configs go back in place.

<br>

## Features

### Themes (Replika and bartmoss)

https://github.com/user-attachments/assets/57c71147-f60b-40ca-8df3-114a181a74d0

The Magpie interface is the layer that sits on top of Hyprland: bar, panels, launcher, lock screen, notifications and OSD, all drawn by Quickshell. It comes in two flavours:

- **Replika**: the default. A mysterious, but calming, red-on-white SIGNALIS terminal.
- **bartmoss**: an overwhelmingly busy netrunner deck. Navy, acid yellow and cyan.

Switch between them with the layer glyph on the display organizer (<kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>D</kbd>). Terminals, window borders and file manager themes follow the active layer.

#### Display organizer

Managing your monitors works like opening the inventory in Resident Evil 4. <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>D</kbd> lays every screen out on a board as an item: pick one with <kbd>H</kbd> <kbd>J</kbd> <kbd>K</kbd> <kbd>L</kbd>, lift it with <kbd>Enter</kbd>, turn it with <kbd>R</kbd> and drop it next to the others. Each one has its own card with its resolution, scale and workspaces. A new arrangement undoes itself after 15 seconds unless you keep it. It also remembers every setup you plug in.

<details>
<summary><b>The display organizer</b></summary>

<img width="1280" height="720" alt="display-organizer" src="https://github.com/user-attachments/assets/a6b96f46-6e83-459c-ab78-3dbfdf021471" />

</details>

#### Backdrops

Replika and bartmoss draw their own desktop, live. Neither is a wallpaper image.

- **Replika** shows a survey sheet: a real mountain range built from elevation data, a different one each day (Khumbu, Baltoro, Khan Tengri, Denali, Mount Saint Elias, Cerro Fitz Roy, Klyuchevskaya Sopka, Aletschgletscher, Elbrus and Chaparrastique), drawn as a point cloud with six survey crosses and a title block. The weather is live: snowfall, rain, overcast, whiteout and spindrift fall through the picture, and the snow lies above a snowline measured from NASA's satellite snow cover for that range.
- **bartmoss** shows a net map: one district of a real city a day, built from OpenStreetMap buildings and streets, raised into towers and drawn isometric (Mong Kok in Kowloon, Shinjuku, Namba in Osaka, Silom in Bangkok and Raffles Place in Singapore). Mist drifts between the towers and traffic runs through the streets: the lanes light up with your network throughput, headlights for download and taillights for upload.

A workspace with windows fades the sheet to bare charcoal, so it never gets in the way. <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>H</kbd> hides the title block, and brings it back.

<details>
<summary><b>Replika's survey sheet</b></summary>

<img width="1920" height="1080" alt="replika" src="https://github.com/user-attachments/assets/54ffd5d1-f3b3-4e52-8fe2-cfa29b33f3e7" />

</details>

<details>
<summary><b>bartmoss's net map</b></summary>

<img width="1920" height="1080" alt="bartmoss" src="https://github.com/user-attachments/assets/cd4f0014-e3de-4c87-bb79-7d4c9060f6ac" />

</details>

<br>

### SIGNAL radio and tapes

https://github.com/user-attachments/assets/1dae71cd-fbc4-453d-b6e3-66130e10926d

My fork of [SIGNAL](https://github.com/hyphen8d/signal) tries to simulate a real broadcast. Every station is always on air: its programme worked out from the available music, time and runtime, so tuning in lands you in the middle of whatever is playing.

#### The radio

- Switching stations plays static and the station's motif, then its ID.
- Hosts drop liners between songs.
- Every song plays once per cycle, and the same artist never plays back to back.
- It runs as a background service (`signal-radio`), so the music and programming survive a shell restart.

#### Tapes

TAPE DECK is a minimalist media player, built for people who prefer to listen albums back to back, while still providing a flexible interface. Loading a tape takes the radio off the air; tuning to a station ejects it.

#### Controls

Open and close the panel with <kbd>Super</kbd> + <kbd>M</kbd>, or click the radio button in the bar. The keys work as soon as it opens, and <kbd>Esc</kbd> closes it.

**On the radio**

| Keys | What |
|---|---|
| <kbd>J</kbd> / <kbd>↓</kbd> and <kbd>K</kbd> / <kbd>↑</kbd> | Move down / up the station list |
| <kbd>Enter</kbd> | Tune the selected station (again to switch off) |
| <kbd>P</kbd> | Power: radio off, or back to the last station |
| <kbd>B</kbd> | Switch band (YM / ZM) |
| <kbd>V</kbd> / <kbd>Shift</kbd> + <kbd>V</kbd> | Volume down / up |
| <kbd>M</kbd> | Mute |
| <kbd>C</kbd> | Cycle the screen: spectrum, transcript, cover art |
| <kbd>T</kbd> | Open the tape |

**On the tape**

| Keys | What |
|---|---|
| <kbd>J</kbd> / <kbd>↓</kbd> and <kbd>K</kbd> / <kbd>↑</kbd> | Move down / up |
| <kbd>Enter</kbd> or <kbd>L</kbd> | Open an artist or an album, or play the track |
| <kbd>Backspace</kbd> or <kbd>H</kbd> | Back one level (artists, albums, tracks) |
| <kbd>/</kbd> | Search: type to filter, <kbd>Enter</kbd> opens a result, <kbd>Esc</kbd> clears it |
| <kbd>A</kbd> | Sort by artist or by album |
| <kbd>P</kbd> or <kbd>Space</kbd> | Pause / play |
| <kbd>,</kbd> / <kbd>.</kbd> | Previous / next track |
| <kbd>V</kbd>, <kbd>M</kbd>, <kbd>C</kbd> | Volume, mute and screen, as on the radio |
| <kbd>T</kbd> | Back to the radio |

#### Hosts

I wrote different characters for each station, while importing some straight from [SIGNAL](https://github.com/hyphen8d/signal) everything is pre-rendered so don't worry about connectivity or performance. Some of my favorite ones are:

- **DJ CHROMa** (NEOPERREO): a Salvadorian DJ with an augmented arm, she perfectly blends oldhead and nu reggaeton.
- **NONO** (SUGAR.EXE): an AI stuck in a forgotten MMORPG game, has no idea servers were turned off years ago.
- **HOUNGAN** (BLACKWALL): Voodoo Boy turned disc jockey, with a real skill for painting moods dark with his mixes and thoughts.

#### Stations List

<details>
<summary><b>Frequency log</b> (30 stations)</summary>

| Station | Host | On air |
|---|---|---|
| CIPHER | VESPER | digital infiltration, late-night breakbeat |
| COLD WAVE | VESPER | synthetic hearts, borrowed neon (new wave, synth-pop) |
| ATOMIC | VESPER | atomic swing, radioactive nostalgia |
| HACKBACK | VESPER | golden age hip-hop, coast to coast legends |
| NEOPERREO | DJ CHROMa | cyber dembow, perreo hasta abajo |
| Y2K | BRITT | pop for girlies, certified hood classics |
| ANOMALY | DANILA | get out of here, stalker (post-Soviet rock and pop) |
| ROTFRONT | — | You shouldn't have returned. (the SIGNALIS soundtrack) |
| DISTORTION FIELD | VESPER | raw nerve, drop-D angst (industrial, nu metal) |
| THE CRYPT | VESPER | a ruin, a keep, a tape left running (noise rap) |
| DRIFT MODE | VESPER | fade to black, ambient descent |
| WIRETAP | IRIS | 808s, ad-libs and someone else on the line |
| ZION | MC STATIC | rolling breaks, liquid basslines, '95 forever (jungle, drum & bass) |
| NIGHTBUS | HARRY | 2-step rain, the last bus home (UK 2-step, dub techno) |
| SUGAR.EXE | NONO | candy-coated glitch, hearts in overflow (hyperpop, glitch pop) |
| FLATLINE | S.A.M. | no pulse, just patterns (Warp-style IDM, acid, electro) |
| LAKEVIEW | — | visibility is poor today (Silent Hill soundtracks) |
| B-SIDE | ROWAN | jangling guitars, bedroom confessions (2000s-2010s indie) |
| UNDERPASS | LENE | concrete, rain and a bassline (post-punk, experimental) |
| NEON STASIS | VESPER | closing time in a mall that never was (vaporwave, george clanton, proto vapor) |
| VAULT ARCHIVES | — | the overseer's tapes; outside, the wasteland hums (Fallout 1&2 score) |
| IDDQD | — | shareware nights, MIDI from the dark corridors (Doom, Quake, System Shock, etc, soundtracks) |
| KSUB 120 | VESPER | flannel, fuzz pedals and 120 minutes (alt rock) |
| BURNING CHROME | RUST | long solos, long drives, dad's tapes (classic rock) |
| RÄDA LOUNGE | — | noches bohemias, rock en tu idioma |
| MINERVA | — | un verano que se quedó en pausa (latin pop) |
| BLACKWALL | HOUNGAN | low tide in Pacifica, voices under the static (trip-hop, dark breakcore) |
| THE LOOP | VESPER | soul samples, where the grid starts at zero (jazz rap, backpack rap) |
| SOULCRAFT | VESPER | one voice, one room, the words that stay (singer-songwriter) |
| MEMORY CARD | VESPER | breaks off a burned demo disc, 15 blocks free (net jungle) |

VESPER is the network voice; the other hosts run their own stations. Stations without a host play music only.

</details>

#### Setup

<details>
<summary><b>Tuning the receiver</b></summary>

**Loading music**

Each station is a folder in your music directory (or wherever your XDG music folder is):

```
~/Music/signal/<station-id>/
```

Drop any audio files in any station subdirectory. Title and artist metadata come from the tags, or from `Artist - Title` filenames. An empty folder plays static.

**Taking songs off the air**

Put a `.signalignore` file in the station's folder, one pattern per line, gitignore style:

```
Interlude*
Some Artist/Some Album/
!keep-this.flac
```

**Disabling stations**

`~/.config/quickshell/signal-stations-enabled.json` lists the active station IDs. Remove the IDs you don't want, then restart the radio and the shell:

```
systemctl --user restart signal-radio quickshell
```

If the file is missing, every station is on.

</details>

<br>

### Covert mode

https://github.com/user-attachments/assets/2e137add-d08e-422b-a4f8-a34960affb74

Covert mode (<kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>X</kbd>) is an elegant and discreet theme based on the UI of Deus Ex: Mankind Divided. Built for operators deployed in the deep recesses of concrete jungles, it keeps a low profile while concealing KASASAGI's chrome. It wraps Magpie's interface and can be hot-plugged: no Quickshell restart required.

<br>

### Bar panels, launcher, clipboard

Everything is a keystroke away. <kbd>Super</kbd> + <kbd>F1</kbd> shows the full cheat sheet; the essentials:

| Keys | What |
|---|---|
| <kbd>Super</kbd> + <kbd>D</kbd> | Launcher |
| <kbd>Super</kbd> + <kbd>Tab</kbd> | Window switcher |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>V</kbd> | Clipboard history |
| <kbd>Super</kbd> + <kbd>M</kbd> | Media panel (SIGNAL) |
| <kbd>Super</kbd> + <kbd>I</kbd> | System status |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>D</kbd> | Display organizer |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>A</kbd> / <kbd>T</kbd> / <kbd>N</kbd> / <kbd>B</kbd> | Audio / Bluetooth / Network / Battery panels |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>C</kbd> | Calendar |
| <kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>W</kbd> | Toggle WireGuard (the selected tunnel) |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>E</kbd> | Power menu |
| <kbd>Super</kbd> + <kbd>Escape</kbd> | Lock |

<br>

### The arsenal

| Keys | What |
|---|---|
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>S</kbd> | Screenshot an area |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>A</kbd> | Screenshot an area and annotate it |
| <kbd>Print</kbd> | Screenshot the whole screen |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>R</kbd> | Start / stop screen recording |
| <kbd>Super</kbd> + <kbd>P</kbd> | Paranoid mode (ICE) |
| <kbd>Super</kbd> + <kbd>Z</kbd> | Drop-down terminal |
| <kbd>Super</kbd> + <kbd>X</kbd> | Show the scratchpad |
| <kbd>Super</kbd> + <kbd>Shift</kbd> + <kbd>X</kbd> | Send the window to the scratchpad |

#### Paranoid mode (ICE)

Paranoid mode activates <em>Intrusion Countermeasures Electronics</em>. It fires alerts on SSH logins, microphone and camera use, new USB devices and network scans. It also watchdogs your computer while locked: intruders get their photo taken and stored inside your holos directory, aka `~/Pictures/Intruders`.

<details>
<summary><b>Incoming SSH link</b> (sound on)</summary>

https://github.com/user-attachments/assets/d3f6d4f3-6e1a-4afe-83af-7909b7f3a59e

</details>

#### VPN
<img width="596" height="218" alt="network-panel-crop" src="https://github.com/user-attachments/assets/59f94e0f-ea3e-4920-b7f3-bdd493bdf726" />

WireGuard, OpenVPN and Tailscale in one place. The network panel has built-in indicators for these technologies, netrunning ain't ever been easier ;).

<kbd>Super</kbd> + <kbd>Ctrl</kbd> + <kbd>W</kbd> is a shortcut to toggle WireGuard.

<br>

### Future plans

- Warhammer 40k theme (in the works)
- SIGNAL Radio Classic mode with yt-dlp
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

### Data and services

Weather by [Open-Meteo](https://open-meteo.com/), maps from [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors, snow cover from NASA GIBS, terrain from the AWS Terrain Tiles. Attributions and licences are in [CREDITS.md](CREDITS.md).

<br>

## License

This is free software: break it, fork it, steal it, make it yours. KASASAGI is released into the public domain ([Unlicense](LICENSE)): do whatever you want with it.

SIGNALIS, Cyberpunk 2077, Deus Ex and Neuromancer belong to their respective owners; this is a fan project, not affiliated with or endorsed by any of them. No music is included: SIGNAL plays your own library.
