#!/usr/bin/env python3
"""Builds data/species/<id>.tres for the 50 Trias animals from data/atlas/trias.json.
Gameplay numbers come from size and diet; species that already existed keep their tuned stats."""
import json, os, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
atlas = json.load(open(os.path.join(ROOT, "data/atlas/trias.json")))

KEEP = ("max_health", "move_speed", "attack_damage", "aggressive", "flee_chance", "retaliates",
        "capture_base", "roles", "diet", "placeholder_color", "placeholder_size", "special_brew", "acquisition")


def esc(t):
    return t.replace("\\", "\\\\").replace('"', '\\"')


def stats(s):
    m, kind, d = s["m"], s["kind"], s["diet"].lower()
    carn = d.startswith("carnivore") or d.startswith("insectivore") or d.startswith("durophage")
    herb = d.startswith("herbivore") or d.startswith("omnivore")
    hp = round(min(400, 18 + 26 * m))
    if kind == "land":
        speed = 95 if m < 1.6 else (80 if m < 3 else (62 if m < 6 else 50))
    elif kind in ("water", "ocean"):
        speed = 55 if m < 3 else 45
    elif kind == "air":
        speed = 75
    else:
        speed = 95
    atk = round(2 + 2.2 * m) if carn else round(1 + 1.2 * m)
    aggressive = kind == "land" and carn and m >= 2.0
    retaliates = (not aggressive) and m >= 3.0
    flee = 1.0 if kind in ("tiny", "air") or m < 1.5 else (0.6 if not retaliates else 0.0)
    capture = round(max(0.1, 0.85 - 0.08 * m), 2)
    roles = []
    if herb and m >= 3:
        roles += [0, 1]
    elif herb:
        roles += [1]
    if carn and m >= 2:
        roles += [2]
    if m < 2:
        roles += [3]
    tameable = kind == "land"
    diet = 0 if herb else 1
    return dict(max_health=float(hp), move_speed=float(speed), attack_damage=float(atk), aggressive=aggressive,
                flee_chance=flee, retaliates=retaliates, capture_base=capture, roles=roles, diet=diet, tameable=tameable)


def fmt(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float):
        return repr(round(v, 3))
    if isinstance(v, list):
        return "Array[int]([%s])" % ", ".join(str(x) for x in v)
    return str(v)


def existing(path):
    out = {}
    if os.path.exists(path):
        for line in open(path):
            k, _, v = line.partition(" = ")
            if k.strip() in KEEP:
                out[k.strip()] = v.strip()
    return out


for s in atlas["species"]:
    path = os.path.join(ROOT, "data/species/%s.tres" % s["id"])
    keep = existing(path)
    st = stats(s)
    habitat = {"land": 0, "tiny": 0, "water": 1, "air": 2, "ocean": 3}[s["kind"]]
    activity = 0
    if s["kind"] == "tiny":
        activity = 2   # small early mammals come out at night (game choice)
    lines = ['[gd_resource type="Resource" script_class="SpeciesData" load_steps=2 format=3]', "",
             '[ext_resource type="Script" path="res://scripts/data/species_data.gd" id="1"]', "", "[resource]",
             'script = ExtResource("1")', 'id = &"%s"' % s["id"], 'display_name = "%s"' % esc(s["name"]), "era = 0"]
    vals = {k: fmt(st[k]) for k in ("diet", "roles", "max_health", "move_speed", "attack_damage", "aggressive",
                                     "flee_chance", "retaliates", "capture_base")}
    vals["acquisition"] = "0"
    vals.update(keep)   # tuned species keep their numbers
    for k in ("diet", "roles", "acquisition"):
        lines.append("%s = %s" % (k, vals[k]))
    lines.append("activity = %d" % activity)
    for k in ("max_health", "move_speed", "attack_damage", "aggressive", "flee_chance", "retaliates", "capture_base"):
        lines.append("%s = %s" % (k, vals[k]))
    if "special_brew" in vals:
        lines.append("special_brew = %s" % vals["special_brew"])
    lines += ["atlas_no = %d" % s["n"], 'size_text = "%s"' % esc(s["size"]), 'diet_text = "%s"' % esc(s["diet"]),
              'fossils = "%s"' % esc(s["fossils"]), 'period = "%s"' % esc(s["period"]), 'description = "%s"' % esc(s["desc"]),
              "fragmentary = %s" % fmt(bool(s.get("fragment"))), "habitat = %d" % habitat,
              "tameable = %s" % fmt(st["tameable"] and not s.get("boss")), 'hidden = "%s"' % s.get("hidden", ""),
              "sprite_scale = %s" % fmt(float(s.get("scale", 1.0)))]
    lines.append("placeholder_color = %s" % vals.get("placeholder_color", "Color(0.6, 0.5, 0.4, 1)"))
    sz = json.load(open("/tmp/sizes.json")).get(s["id"])
    lines.append("placeholder_size = Vector2(%d, %d)" % ((max(6, round(sz[0] * 0.7)), max(5, round(sz[1] * 0.45))) if sz else (12, 8)))
    open(path, "w").write("\n".join(lines) + "\n")
print("ok", len(atlas["species"]))
