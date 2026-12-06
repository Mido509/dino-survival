# Bilan chiffré de l'équilibrage du Trias

Généré par `tools/balance_report.py` à partir de `data/`. Calculs, pas mesures : à confronter aux tests en jeu.
Hypothèse : 70 % des attaques du boss esquivées (option --dodge).

## 1. Armes par tier

| Arme | Famille | Tier | Dégâts | Cadence (s) | DPS | Portée | Marche vs tier précédent |
|---|---|---|---|---|---|---|---|
| Arc | arc | 1 | 7 | 0.6 | 11.7 | 160 |  |
| Arc composite | arc | 3 | 10 | 0.6 | 16.7 | 200 | +43 % |
| Épée en silex | epee | 1 | 10 | 0.35 | 28.6 | 24 |  |
| Épée de cuivre | epee | 2 | 13 | 0.35 | 37.1 | 24 | +30 % |
| Épée de fer | epee | 3 | 17 | 0.35 | 48.6 | 25 | +31 % |
| Gourdin | gourdin | 1 | 9 | 0.7 | 12.9 | 20 |  |
| Lance | lance | 1 | 11 | 0.5 | 22.0 | 42 |  |
| Lance de cuivre | lance | 2 | 14 | 0.5 | 28.0 | 42 | +27 % |
| Lance de fer | lance | 3 | 19 | 0.5 | 38.0 | 44 | +36 % |

Meilleure arme létale par tier (DPS) : pierre Épée en silex (28.6), cuivre Épée de cuivre (37.1), fer Épée de fer (48.6).

## 2. Coups et secondes pour tuer (solo)

Secondes = frappe pure, sans déplacement. Boss en coop : PV x (1 + 0,6 par joueur en plus).

| Cible | PV | Arc | Arc composite | Épée en silex | Épée de cuivre | Épée de fer | Lance | Lance de cuivre | Lance de fer |
|---|---|---|---|---|---|---|---|---|---|
| coelophysis | 80 | 12 coups, 7 s | 8 coups, 5 s | 8 coups, 3 s | 7 coups, 2 s | 5 coups, 2 s | 8 coups, 4 s | 6 coups, 3 s | 5 coups, 2 s |
| herrerasaurus | 128 | 19 coups, 11 s | 13 coups, 8 s | 13 coups, 5 s | 10 coups, 4 s | 8 coups, 3 s | 12 coups, 6 s | 10 coups, 5 s | 7 coups, 4 s |
| fasolasuchus | 212 | 31 coups, 19 s | 22 coups, 13 s | 22 coups, 8 s | 17 coups, 6 s | 13 coups, 5 s | 20 coups, 10 s | 16 coups, 8 s | 12 coups, 6 s |
| postosuchus | 800 | 115 coups, 69 s | 80 coups, 48 s | 80 coups, 28 s | 62 coups, 22 s | 48 coups, 17 s | 73 coups, 36 s | 58 coups, 29 s | 43 coups, 22 s |
| boss à 2 joueurs | 1280 | 92 coups par joueur | 64 coups par joueur | 64 coups par joueur | 50 coups par joueur | 38 coups par joueur | 59 coups par joueur | 46 coups par joueur | 34 coups par joueur |
| boss à 4 joueurs | 2240 | 80 coups par joueur | 56 coups par joueur | 56 coups par joueur | 44 coups par joueur | 33 coups par joueur | 51 coups par joueur | 40 coups par joueur | 30 coups par joueur |

## 3. Le joueur face au boss (solo)

Morsure 22 (portée 36), charge 28.6. Au contact, une morsure toutes les 1.45 s (phase 1).
Modèle : le joueur ne prend des coups que pendant qu'il frappe au contact. Il gagne si le temps de contact
qu'il encaisse (morsures non esquivées) dépasse de 15 % le temps de contact qu'il faut pour vider les PV du boss.
Sans repas ni soin pendant le combat. Les armes qui portent plus loin que la morsure restent hors de portée de la morsure (mais pas de la charge).

PV du boss selon la meilleure arme du groupe : pierre 600, cuivre 800, fer 1000.

| Arme | Contact nécessaire (s) | Armure : aucune | Armure : Armure de cuir | Armure : Armure de cuir clouté | Armure : Armure de fer |
|---|---|---|---|---|---|
| Épée en silex | 21 | serré (tient 22 s) | gagne (tient 26 s) | gagne (tient 29 s) | gagne (tient 37 s) |
| Épée de cuivre | 22 | serré (tient 22 s) | gagne (tient 26 s) | gagne (tient 29 s) | gagne (tient 37 s) |
| Épée de fer | 21 | serré (tient 22 s) | gagne (tient 26 s) | gagne (tient 29 s) | gagne (tient 37 s) |
| Lance | 27 | serré (tient 30 s) | gagne (tient 36 s) | gagne (tient 40 s) | gagne (tient 51 s) |
| Lance de cuivre | 29 | serré (tient 30 s) | gagne (tient 36 s) | gagne (tient 40 s) | gagne (tient 51 s) |
| Lance de fer | 26 | gagne (tient 30 s) | gagne (tient 36 s) | gagne (tient 40 s) | gagne (tient 51 s) |

Cible (décision du 2026-12-06) : les PV suivent la meilleure arme du groupe, donc le combat est à peu près aussi dur à chaque tier.

## 4. Faim et nourriture

Faim perdue : 150 par heure de jeu (un plein de 100 tient 40 min).

| Repas | Faim rendue | Repas par heure | Viande par heure |
|---|---|---|---|
| Viande | 12 | 12.5 | 12.5 |
| Viande grillée | 30 | 5.0 | 5.0 |
| Brochette de prêle | 45 | 3.3 | 3.3 |
| Ragoût | 60 | 2.5 | 5.0 |
| Rations d'expédition | 100 | 1.5 | 6.0 |

Viande par mise à mort : 1 + PV/40. Coelophysis 3, Herrerasaurus 4, petit herbivore (50 PV) 2.
Cuir et os (dinos de 80 PV et plus) : Coelophysis 2 cuir 1 os, Fasolasuchus 4 cuir 2 os.

## 5. Coût de l'équipement attendu à chaque palier

Ressources de base après décomposition des recettes. Frappes = coups pour les récolter (hache pour le bois, 0.4 s par coup).

| Palier | Durée cible | Ressources | Frappes | Récolte pure (min) | Filons à casser | Cuir à chasser |
|---|---|---|---|---|---|---|
| 1 Arrivée | 0 h à 1.5 h | 36 bois, 28 pierre, 16 fibre | 122 | 1 | 0 | 0 |
| 2 Expansion | 1.5 h à 4 h | 92 bois, 60 minerai_cuivre, 28 pierre, 18 cuir, 16 fibre, 2 os | 358 | 2 | 30 | 18 |
| 3 Maîtrise | 4 h à 7 h | 89 bois, 48 minerai_fer, 12 cuir, 4 minerai_cuivre, 3 os | 293 | 2 | 26 | 12 |
| 4 Gardien | 7 h à 9 h | 8 viande, 4 fougere, 4 prele, 4 os, 2 cuir | 8 | 0 | 0 | 2 |

La récolte pure ne compte ni la marche ni la chasse : elle doit rester une petite part de la durée cible.

## Alertes

Aucune cible ratée.
