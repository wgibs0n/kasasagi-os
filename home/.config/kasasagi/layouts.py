#!/usr/bin/env python3
"""Display layouts kept per set of connected monitors, so home and work each remember theirs.

The display organizer (Super+Shift+D, Displays.qml) keeps every layout as a profile in
~/.local/state/kasasagi/layouts.json, keyed by the sorted list of connected monitors (make, model, serial; a port name
if a monitor reports none):

  {"version": 1, "profiles": {"<key>": {"monitors": [{id, name, off, mode, x, y, scale, transform}]}}}

The profile for the monitors connected now is written to ~/.local/state/kasasagi/outputs.kdl, which niri/config.kdl
includes; niri reloads it on every change, so writing the file is what applies a layout.

  layouts.py keep '<json>'   from the organizer: {"mons": [{name, off, mode, x, y, scale, transform}]};
                             stores the profile for the monitors connected now and writes outputs.kdl
  layouts.py sync            writes outputs.kdl from the stored profile for the monitors connected now, if there
                             is one (the shell runs it at startup and when the monitors change)
"""
import json
import os
import shutil
import subprocess
import sys

STATE_HOME = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
STATE = os.path.join(STATE_HOME, "kasasagi")
LAYOUTS = os.path.join(STATE, "layouts.json")
OUTPUTS = os.path.join(STATE, "outputs.kdl")
# where the layouts were kept before; read once if there is no file of our own yet
LEGACY = os.path.join(STATE_HOME, "hypr", "layouts.json")
HEADER = "// written by the display organizer (Quickshell, Displays.qml) through layouts.py; niri/config.kdl includes it\n"
TRANSFORMS = ["normal", "90", "180", "270"]


def live():
    """niri's outputs, {connector: output}; empty when niri can't be reached."""
    try:
        out = subprocess.run(["niri", "msg", "--json", "outputs"], capture_output=True, text=True, timeout=5).stdout
        d = json.loads(out)
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError, subprocess.SubprocessError):
        return {}


def ident(o):
    """The id a profile knows a monitor by: "desc:<make model serial>", or the port when it reports none."""
    desc = " ".join(p for p in (o.get("make"), o.get("model"), o.get("serial")) if p)
    return "desc:" + desc if desc else o["name"]


def kdl_name(o):
    """The name niri matches in an output section: make, model and serial ("Unknown" for a missing one), or the port
    when all three are missing."""
    parts = (o.get("make"), o.get("model"), o.get("serial"))
    if not any(parts):
        return o["name"]
    return " ".join(p or "Unknown" for p in parts)


def key_of(ids):
    return "|".join(sorted(ids))


def num(v):
    """1.0 -> 1, so a scale reads `scale 1`."""
    v = float(v)
    return str(int(v)) if v == int(v) else repr(v)


def kdl_str(t):
    return '"' + t.replace("\\", "\\\\").replace('"', '\\"') + '"'


def mode_for(o, mode):
    """`mode` ("2560x1440@59.95") as one of the output's own modes: niri only takes a refresh rate that matches a
    mode to the millihertz, so the nearest one at that size. None if the output has no mode of that size."""
    try:
        size, _, rate = (mode or "").partition("@")
        w, h = (int(v) for v in size.split("x"))
        want = float(rate) if rate else None
    except ValueError:
        return None
    same = [m for m in o.get("modes", []) if m["width"] == w and m["height"] == h]
    if not same:
        return None
    if want is None:
        return f"{w}x{h}"
    best = min(same, key=lambda m: abs(m["refresh_rate"] / 1000 - want))
    return f"{w}x{h}@{best['refresh_rate'] / 1000:.3f}"


def kdl_body(profile, outputs):
    by_id = {ident(o): o for o in outputs.values()}
    blocks = []
    for m in profile["monitors"]:
        o = by_id.get(m["id"])
        if o is None:
            continue
        lines = []
        if m["off"]:
            lines.append("off")
        else:
            mode = mode_for(o, m.get("mode"))
            if mode:
                lines.append(f'mode "{mode}"')
            lines.append(f"scale {num(m.get('scale', 1))}")
            lines.append(f'transform "{TRANSFORMS[int(m.get("transform", 0)) % 4]}"')
            lines.append(f"position x={int(m.get('x', 0))} y={int(m.get('y', 0))}")
        blocks.append(f"output {kdl_str(kdl_name(o))} {{\n" + "".join(f"    {l}\n" for l in lines) + "}\n")
    return HEADER + "".join(blocks)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        f.write(text)
    os.replace(tmp, path)


def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return None


def load():
    if not os.path.exists(LAYOUTS) and os.path.exists(LEGACY):
        os.makedirs(STATE, exist_ok=True)
        shutil.copyfile(LEGACY, LAYOUTS)
    try:
        d = json.loads(read(LAYOUTS) or "")
        if isinstance(d.get("profiles"), dict):
            return d
    except (ValueError, AttributeError):
        pass
    return {"version": 1, "profiles": {}}


def store(d):
    write(LAYOUTS, json.dumps(d, indent=1, ensure_ascii=False) + "\n")


def project(profile, outputs):
    """outputs.kdl for this profile; True if the file changed (niri then reloads it)."""
    body = kdl_body(profile, outputs)
    if read(OUTPUTS) == body:
        return False
    write(OUTPUTS, body)
    return True


def keep(payload):
    outputs = live()
    if not outputs:
        return
    mons = []
    for m in payload["mons"]:
        o = outputs.get(m["name"])
        if o is None:
            continue
        mons.append({"id": ident(o), "name": m["name"], "off": bool(m.get("off")), "mode": m.get("mode"),
                     "x": m.get("x", 0), "y": m.get("y", 0), "scale": m.get("scale", 1),
                     "transform": m.get("transform", 0)})
    if not mons:
        return
    profile = {"monitors": mons}
    d = load()
    d["profiles"][key_of(ident(o) for o in outputs.values())] = profile
    store(d)
    project(profile, outputs)


def sync():
    """Write the stored profile for the monitors connected now. True if outputs.kdl changed."""
    outputs = live()
    if not outputs:
        return False
    profile = load()["profiles"].get(key_of(ident(o) for o in outputs.values()))
    if profile is None:
        return False
    return project(profile, outputs)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["keep"] and len(a) == 2:
        keep(json.loads(a[1]))
    elif a[:1] == ["sync"] and len(a) == 1:
        print("changed" if sync() else "unchanged")
    else:
        sys.exit(__doc__)
