pragma Singleton

import QtQuick
import Quickshell

// The Nerd Font codepoints the shell draws its icons with, mapped onto IBM Carbon icons (icons/carbon) for Replika.
// name(code): the Carbon icon, or "" where Replika keeps the font glyph (and always in covert).
Singleton {
    readonly property var map: ({
        // weather (Weather.qml)
        0xf0590: "cloudy", 0xf0591: "fog", 0xf0594: "asleep", 0xf0595: "partly-cloudy", 0xf0597: "rain",
        0xf0598: "snow", 0xf0599: "sun", 0xf067e: "thunderstorm", 0xf0f31: "partly-cloudy--night", 0xf0f36: "snow--heavy",
        // devices (Bluetooth slots)
        0xf00af: "bluetooth", 0xf011c: "mobile", 0xf02cb: "headphones", 0xf030c: "keyboard", 0xf0379: "screen",
        0xf037d: "touch--1", 0xf04c3: "volume--up", 0xf0eb5: "game--console",
        // telemetry
        0xf01da: "download", 0xf0552: "upload", 0xf035b: "chip", 0xf0ee0: "chip", 0xf061a: "chip", 0xf050f: "temperature",
        0xf05f6: "activity", 0xf0150: "time", 0xf051f: "hourglass",
        // power and battery
        0xf0079: "battery--full", 0xf007a: "battery--low", 0xf0084: "battery--charging", 0xf008e: "battery--empty",
        0xf0241: "lightning", 0xf0e7: "lightning", 0xf032a: "sprout", 0xf05d1: "scales", 0xf06a5: "plug",
        0xf033e: "locked", 0xf0343: "logout", 0xf0425: "power", 0xf04b2: "asleep", 0xf0709: "restart",
        0xf00de: "light", 0xf00df: "light", 0xf00e0: "light--filled",
        // panel tabs, controls, transport
        0xf00ed: "calendar", 0xf0439: "radio", 0xf0536: "triangle--solid", 0xf0537: "triangle--outline",
        0xf057e: "volume--up", 0xf0581: "volume--mute", 0xf036c: "microphone", 0xf036d: "microphone--off",
        0xf040a: "play", 0xf03e4: "pause", 0xf04ad: "skip--forward", 0xf04ae: "skip--back",
        0xf0156: "close", 0xf0141: "chevron--left", 0xf0142: "chevron--right",
        // network
        0xf0928: "wifi", 0xf0925: "wifi", 0xf0922: "wifi", 0xf091f: "wifi", 0xf092f: "wifi--off", 0xf05aa: "wifi--off",
        0xf0200: "network--1", 0xf0582: "openvpn", 0xf099d: "security", 0xf0ecc: "warning--alt",
        // EINGRIFF's tools, the status pills
        0xf05ad: "close--outline", 0xf068c: "warning--alt", 0xf0e59: "popup", 0xf0293: "maximize", 0xf0120: "download",
        0xf01a3: "center--circle", 0xf0208: "view", 0xf04b3: "awake"
    })
    function name(code: int): string {
        return Theme.icons ? "" : (map[code] ?? "");
    }
}
