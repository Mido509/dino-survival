# dino-survival (titre provisoire)

Survie-craft 2D vue de dessus, progression par boss, capture de dinosaures. Coop jusqu'à 4 joueurs, l'hôte fait autorité.
Moteur : **Godot 4.7.1**.

## Lancer le prototype
Ouvrir le projet dans Godot 4.7.1, lancer la scène principale.
- **Jouer seul / Héberger** : démarre une partie (port 24680).
- **Rejoindre** : entrer l'IP de l'hôte.

Touches : ZQSD ou WASD ou flèches pour bouger, Espace pour frapper, E pour capturer (lasso), R pour changer l'ordre des alliés.

Règles du prototype :
- Un dino sauvage meurt à 0 PV. Il faut l'affaiblir sans le tuer avant de le capturer.
- Le lasso vise le dino à portée qui a la meilleure chance d'être capturé.
- Alliés : ordres suivre / attaquer ma cible / rester ici. Ils défendent toujours leur propriétaire.
- Retenue : les alliés arrêtent de frapper un dino sauvage sous 30 % de PV, pour laisser la capture au joueur.
- Un allié mis K.O. retourne au vaisseau (stockage en mémoire pour l'instant).
- Un joueur à 0 PV réapparaît au vaisseau (centre de la carte) après 3 secondes.
- Un herbivore blessé fuit 3 secondes puis s'arrête.

## Tests (sans écran)
```
godot --headless --path . --script res://tests/run_tests.gd   # tests unitaires
GODOT=godot tests/net_test.sh                                  # test coop hôte + client
```

## Structure
- `data/species/` : une espèce = un fichier `.tres` (aucun code à écrire)
- `scripts/components/` : vie, capture
- `scripts/dino/` : créature, fiche autonome de dino (`DinoRecord`, identifiant stable du propriétaire)
- `scripts/net/` : réseau (autoload `Net`)
- `scripts/world/` : monde du prototype, bot de test
