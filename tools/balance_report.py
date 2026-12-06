#!/usr/bin/env python3
"""Bilan chiffré de l'équilibrage du Trias (chantier 07, #200).

Lit data/*.json et data/species/*.tres, puis écrit un rapport Markdown :
armes par tier, temps pour tuer, survie face au boss, faim, coût de chaque palier.
Rien n'est mesuré en jeu : ce sont des calculs à partir des valeurs, pour savoir
quoi régler avant et après les tests humains.

Usage :
    python3 tools/balance_report.py              # rapport sur la sortie standard
    python3 tools/balance_report.py --check      # code 1 si une cible de conception est ratée
    python3 tools/balance_report.py -o docs/equilibrage/rapport.md
"""
import argparse, glob, json, math, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Constantes du code (gardées ici à la main : si le code change, mettre à jour).
PLAYER_HP = 100.0                 # scripts/player/player.gd
BOSS_EXTRA_PLAYER = 0.6           # scripts/dino/boss.gd HEALTH_PER_EXTRA_PLAYER
BOSS_CHARGE_MULT = 1.3            # boss.gd : la charge fait attack_damage x 1,3
BOSS_BITE_CYCLE = 0.3 + 0.55 + 0.6   # approche + préparation + récupération (phase 1)
BOSS_CHARGE_CYCLE = 0.3 + 0.8 + 0.6 + 0.9   # approche + préparation + course + récupération
BOSS_BITE_RANGE = 36.0            # boss.gd BITE_RANGE
DINO_ATTACK_COOLDOWN = 1.0        # scripts/dino/dino.gd ATTACK_COOLDOWN
HARVEST_COOLDOWN = 0.4            # récolte au rythme de l'arme tenue (poing 0,4 s)

# Cibles de conception (doc du chantier 07, onglet « Recettes par palier »).
TIER_STEP_MIN, TIER_STEP_MAX = 0.20, 0.45     # « environ +30 % à chaque marche »
PALIERS = [  # nom, début h, fin h
    ("1 Arrivée", 0.0, 1.5), ("2 Expansion", 1.5, 4.0), ("3 Maîtrise", 4.0, 7.0), ("4 Gardien", 7.0, 9.0)]

# Équipement « attendu » à la fin de chaque palier (doc, onglet « Recettes par palier »).
KITS = {
    "1 Arrivée": ["etabli", "table_alchimie", "four", "feu_camp", "hache", "lance", "epee", "arc",
                  ("fleche", 10), "pioche_silex", ("charbon", 4)],
    "2 Expansion": ["fonderie", "sechoir", "lance_cuivre", "epee_cuivre", "pioche_cuivre", ("fleche_cuivre", 10),
                    "armure_cuir", "selle", "poste_travail", "balise_avant_poste",
                    "module_reservoir", "module_generateur", "module_infirmerie"],
    "3 Maîtrise": ["lance_fer", "epee_fer", "arc_composite", "armure_fer", "module_labo", "module_generateur_2"],
    "4 Gardien": [("rations", 2)],
}
# Cibles de référence pour le temps de combat.
REF_TARGETS = ["coelophysis", "herrerasaurus", "fasolasuchus", "postosuchus"]
TIER_NAME = {1: "pierre", 2: "cuivre", 3: "fer"}


def load(name):
    return json.load(open(os.path.join(ROOT, "data", name), encoding="utf-8"))


def species():
    out = {}
    for f in sorted(glob.glob(os.path.join(ROOT, "data/species/*.tres"))):
        t = open(f, encoding="utf-8").read()
        g = lambda k: (re.search(r"^%s = (.*)$" % k, t, re.M) or [None, None])[1]
        sid = os.path.basename(f)[:-5]
        out[sid] = dict(hp=float(g("max_health") or 0), atk=float(g("attack_damage") or 0),
                        speed=float(g("move_speed") or 0), aggressive=g("aggressive") == "true")
    return out


def weapons(items):
    rows = []
    for iid, d in items.items():
        w = d.get("weapon")
        if not w or iid == "poing":
            continue
        fam = d.get("family", iid)
        tier = int(d.get("tier", 1))
        rows.append(dict(id=iid, name=d["name"], family=fam, tier=tier, dmg=float(w["damage"]),
                         cd=float(w["cooldown"]), rng=float(w["range"]), nonlethal=bool(w.get("nonlethal")),
                         projectile="projectile_speed" in w))
    rows.sort(key=lambda r: (r["family"], r["tier"]))
    return rows


def raw_cost(recipes, item, n=1.0, acc=None):
    """Décompose en ressources de base (ce qui n'a pas de recette, plus le charbon gardé à part)."""
    acc = {} if acc is None else acc
    r = recipes.get(item)
    if r is None:
        acc[item] = acc.get(item, 0) + n
        return acc
    batches = n / float(r.get("count", 1))
    for k, q in r["inputs"].items():
        raw_cost(recipes, k, q * batches, acc)
    return acc


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("-o", "--out")
    ap.add_argument("--dodge", type=float, default=0.7, help="part des attaques du boss esquivées")
    a = ap.parse_args()

    items, recipes, surv, nodes = load("items.json"), load("recipes.json"), load("survival.json"), load("resource_nodes.json")
    boss_tiers = {int(k): float(v) for k, v in load("boss.json").get("postosuchus", {}).get("health_by_tier", {}).items()}
    sp = species()
    W = weapons(items)
    L, warn = [], []
    p = L.append

    p("# Bilan chiffré de l'équilibrage du Trias")
    p("")
    p("Généré par `tools/balance_report.py` à partir de `data/`. Calculs, pas mesures : à confronter aux tests en jeu.")
    p("Hypothèse : %d %% des attaques du boss esquivées (option --dodge)." % (a.dodge * 100))
    p("")

    # 1. Armes
    p("## 1. Armes par tier")
    p("")
    p("| Arme | Famille | Tier | Dégâts | Cadence (s) | DPS | Portée | Marche vs tier précédent |")
    p("|---|---|---|---|---|---|---|---|")
    prev = {}
    for w in W:
        dps = w["dmg"] / w["cd"]
        step = ""
        if w["family"] in prev:
            s = w["dmg"] / prev[w["family"]] - 1
            step = "%+d %%" % round(s * 100)
            if not (TIER_STEP_MIN <= s <= TIER_STEP_MAX):
                warn.append("%s : marche de %+d %% sur la famille %s (cible +20 à +45 %%)" % (w["name"], s * 100, w["family"]))
        prev[w["family"]] = w["dmg"]
        p("| %s | %s | %d | %g | %g | %.1f | %g | %s |" % (w["name"], w["family"], w["tier"], w["dmg"], w["cd"], dps, w["rng"], step))
    p("")
    best = {}
    for w in W:
        if w["nonlethal"]:
            continue
        t = w["tier"]
        dps = w["dmg"] / w["cd"]
        if dps > best.get(t, (0, ""))[0]:
            best[t] = (dps, w["name"])
    lance = {w["tier"]: w for w in W if w["family"] == "lance"}
    epee = {w["tier"]: w for w in W if w["family"] == "epee"}
    for t in sorted(set(lance) & set(epee)):
        r = (epee[t]["dmg"] / epee[t]["cd"]) / (lance[t]["dmg"] / lance[t]["cd"])
        if r > 1.35:
            warn.append("Tier %s : l'épée fait %.1fx le DPS de la lance (portée %g contre %g). La lance n'a que la portée pour elle."
                        % (TIER_NAME.get(t, t), r, epee[t]["rng"], lance[t]["rng"]))
    p("Meilleure arme létale par tier (DPS) : " + ", ".join("%s %s (%.1f)" % (TIER_NAME.get(t, t), n, d) for t, (d, n) in sorted(best.items())) + ".")
    p("")

    # 2. Temps pour tuer
    p("## 2. Coups et secondes pour tuer (solo)")
    p("")
    p("Secondes = frappe pure, sans déplacement. Boss en coop : PV x (1 + 0,6 par joueur en plus).")
    p("")
    lethal = [w for w in W if not w["nonlethal"]]
    hdr = "| Cible | PV | " + " | ".join(w["name"] for w in lethal) + " |"
    p(hdr)
    p("|---|---|" + "---|" * len(lethal))
    for sid in REF_TARGETS:
        if sid not in sp:
            continue
        hp = sp[sid]["hp"]
        cells = ["%d coups, %.0f s" % (math.ceil(hp / w["dmg"]), math.ceil(hp / w["dmg"]) * w["cd"]) for w in lethal]
        p("| %s | %g | %s |" % (sid, hp, " | ".join(cells)))
    boss = sp.get("postosuchus")
    if boss:
        for n in (2, 4):
            hp = boss["hp"] * (1 + BOSS_EXTRA_PLAYER * (n - 1))
            cells = ["%d coups par joueur" % math.ceil(hp / n / w["dmg"]) for w in lethal]
            p("| boss à %d joueurs | %g | %s |" % (n, hp, " | ".join(cells)))
    p("")

    # 3. Survie face au boss
    if boss:
        p("## 3. Le joueur face au boss (solo)")
        p("")
        bite, charge = boss["atk"], boss["atk"] * BOSS_CHARGE_MULT
        p("Morsure %g (portée %g), charge %g. Au contact, une morsure toutes les %.2f s (phase 1)." % (bite, BOSS_BITE_RANGE, charge, BOSS_BITE_CYCLE))
        p("Modèle : le joueur ne prend des coups que pendant qu'il frappe au contact. Il gagne si le temps de contact")
        p("qu'il encaisse (morsures non esquivées) dépasse de 15 % le temps de contact qu'il faut pour vider les PV du boss.")
        p("Sans repas ni soin pendant le combat. Les armes qui portent plus loin que la morsure restent hors de portée de la morsure (mais pas de la charge).")
        p("")
        armors = [("aucune", 0.0)] + sorted(((d["name"], float(d["armor"])) for d in items.values() if "armor" in d), key=lambda x: x[1])
        melee = [w for w in lethal if not w["projectile"]]
        if boss_tiers:
            p("PV du boss selon la meilleure arme du groupe : " + ", ".join("%s %g" % (TIER_NAME.get(k, k), v) for k, v in sorted(boss_tiers.items())) + ".")
            p("")
        p("| Arme | Contact nécessaire (s) | " + " | ".join("Armure : %s" % n for n, _ in armors) + " |")
        p("|---|---|" + "---|" * len(armors))
        verdict = {}
        for w in melee:
            hp_t = boss_tiers.get(w["tier"], boss["hp"])   # PV du boss face à cette arme (data/boss.json)
            need = hp_t / (w["dmg"] / w["cd"])
            cells = []
            for name, red in armors:
                if w["rng"] > BOSS_BITE_RANGE:
                    per = charge * (1 - red) / BOSS_CHARGE_CYCLE   # seule la charge le touche
                else:
                    per = bite * (1 - red) / BOSS_BITE_CYCLE
                hold = PLAYER_HP / (per * (1 - a.dodge))
                v = "gagne" if hold > need * 1.15 else ("serré" if hold > need * 0.85 else "perd")
                verdict[(w["id"], name)] = v
                cells.append("%s (tient %.0f s)" % (v, hold))
            p("| %s | %.0f | %s |" % (w["name"], need, " | ".join(cells)))
        p("")
        p("Cible (décision du 2026-12-06) : les PV suivent la meilleure arme du groupe, donc le combat est à peu près aussi dur à chaque tier.")
        p("")
        for fam in sorted({w["family"] for w in melee}):
            needs = [boss_tiers.get(w["tier"], boss["hp"]) / (w["dmg"] / w["cd"]) for w in melee if w["family"] == fam]
            if len(needs) > 1 and max(needs) > min(needs) * 1.25:
                warn.append("Boss : avec la famille %s, le temps de contact varie de %.0f à %.0f s selon le tier (cible : à peu près égal)." % (fam, min(needs), max(needs)))
        top = armors[-1][0]
        iron_lose = [w["name"] for w in melee if w["tier"] == 3 and verdict[(w["id"], top)] == "perd"]
        if iron_lose:
            warn.append("Boss : en %s, %s perd encore (calcul)." % (top, ", ".join(iron_lose)))

    # 4. Faim
    p("## 4. Faim et nourriture")
    p("")
    per_h = float(surv["hunger_per_minute"]) * 60
    p("Faim perdue : %g par heure de jeu (un plein de %g tient %.0f min)." % (per_h, surv["hunger_max"], surv["hunger_max"] / surv["hunger_per_minute"]))
    p("")
    p("| Repas | Faim rendue | Repas par heure | Viande par heure |")
    p("|---|---|---|---|")
    for iid, d in items.items():
        f = d.get("food")
        if not f:
            continue
        meat = raw_cost(recipes, iid).get("viande", 0)
        n = per_h / f["hunger"]
        p("| %s | %g | %.1f | %.1f |" % (d["name"], f["hunger"], n, n * meat))
    p("")
    p("Viande par mise à mort : 1 + PV/40. Coelophysis %d, Herrerasaurus %d, petit herbivore (50 PV) %d."
      % (1 + int(sp["coelophysis"]["hp"] / 40), 1 + int(sp["herrerasaurus"]["hp"] / 40), 1 + int(50 / 40)))
    hide_min = float(surv["hide_min_health"])
    lph, bph = float(surv["leather_per_health"]), float(surv["bone_per_health"])
    p("Cuir et os (dinos de %g PV et plus) : Coelophysis %d cuir %d os, Fasolasuchus %d cuir %d os."
      % (hide_min, 1 + int(80 / lph), 1 + int(80 / bph), 1 + int(212 / lph), 1 + int(212 / bph)))
    p("")

    # 5. Coût des paliers
    p("## 5. Coût de l'équipement attendu à chaque palier")
    p("")
    p("Ressources de base après décomposition des recettes. Frappes = coups pour les récolter (hache pour le bois, %g s par coup)." % HARVEST_COOLDOWN)
    p("")
    item_node = {d["item"]: (k, d) for k, d in nodes.items()}
    p("| Palier | Durée cible | Ressources | Frappes | Récolte pure (min) | Filons à casser | Cuir à chasser |")
    p("|---|---|---|---|---|---|---|")
    for name, h0, h1 in PALIERS:
        acc = {}
        for entry in KITS[name]:
            iid, n = entry if isinstance(entry, tuple) else (entry, 1)
            raw_cost(recipes, iid, n, acc)
        hits, veins = 0.0, 0.0
        for res, q in acc.items():
            if res in item_node:
                nid, nd = item_node[res]
                per_hit = nd["yield"] * nd.get("tool_bonus", 1) / nd["hits"]
                hits += q / per_hit
                if nid.startswith("filon"):
                    veins += q / nd["yield"]
        txt = ", ".join("%g %s" % (round(q, 1), k) for k, q in sorted(acc.items(), key=lambda x: -x[1]))
        p("| %s | %g h à %g h | %s | %d | %.0f | %d | %g |" % (name, h0, h1, txt, hits, hits * HARVEST_COOLDOWN / 60, math.ceil(veins), acc.get("cuir", 0)))
    p("")
    p("La récolte pure ne compte ni la marche ni la chasse : elle doit rester une petite part de la durée cible.")
    p("")

    # Alertes
    p("## Alertes")
    p("")
    if warn:
        for w in warn:
            p("- " + w)
    else:
        p("Aucune cible ratée.")
    p("")

    text = "\n".join(L)
    if a.out:
        os.makedirs(os.path.dirname(os.path.join(ROOT, a.out)) or ".", exist_ok=True)
        open(os.path.join(ROOT, a.out), "w", encoding="utf-8").write(text)
    else:
        print(text)
    if a.check and warn:
        print("\n".join("ALERTE " + w for w in warn), file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
