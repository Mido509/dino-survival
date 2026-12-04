# dino-survival (titre provisoire)

> Pour reprendre le développement (nouvelle conversation ou séance) : lire d'abord [`docs/PASSATION.md`](docs/PASSATION.md).

Survie-craft 2D vue de dessus, progression par boss, capture de dinosaures. Coop jusqu'à 4 joueurs, l'hôte fait autorité.
Moteur : **Godot 4.7.1**.

## Lancer le prototype
Ouvrir le projet dans Godot 4.7.1, lancer la scène principale.
- **Jouer seul / Héberger** : démarre une partie (port 24680).
- **Rejoindre** : entrer l'IP de l'hôte.

Contrôles :
| Touche | Action |
| --- | --- |
| ZQSD / WASD / flèches | bouger |
| Souris | viser |
| Espace | frapper / récolter |
| 1 à 5 | arme : poings, gourdin, lance, épée, arc (Tab : arme suivante) |
| E | donner un breuvage |
| R | ordre des alliés (suivre / attaquer / rester) |
| F | utiliser un objet (offrande) |
| C | fabrication (cliquer une recette) |
| I | inventaire |
| B | poser une palissade (devant toi, perpendiculaire à ta visée) |
| G | poser un portail |
| X | démonter la construction devant toi (objet rendu) |
| V | utiliser une balise de renvoi : toutes tes ressources partent dans la soute du vaisseau |
| T | retour au vaisseau : 3 s sans bouger ni être touché, coûte 5 d'énergie du vaisseau (T à nouveau pour annuler) |
| Échap | menu (reprendre, sauvegarder, quitter) |
| F5 | sauvegarde rapide (hôte) |

Menu d'accueil : continuer un monde, nouvelle partie (ne remplace jamais une sauvegarde : « monde » devient « monde-2 »), rejoindre un ami.

Règles du prototype :
- Apprivoisement par breuvage (une recette par régime, recette spéciale possible par espèce via `special_brew`) :
  - herbivore : breuvage d'herbes (2 fougères + 1 prêle), sans combat ; il est attiré si tu portes le breuvage
  - carnivore : breuvage de chair (2 viandes + 1 cycas), seulement une fois affaibli
  - le breuvage est consommé à chaque tentative
- Un dino sauvage meurt à 0 PV et donne de la viande.
- Récolte : arbre → bois (x2 avec la hache), rocher → pierre, buisson → fibre, plantes → fougère, prêle, cycas. Les ressources repoussent.
- Hache : 3 bois + 2 pierres + 2 fibres.
- Postes de fabrication (à fabriquer à la main, puis « Poser » depuis l'inventaire, communs à l'équipe, sauvegardés) :
  - Établi (5 bois, 2 pierres) : hache, gourdin, lance, épée, arc, flèches
  - Table d'alchimie (4 bois, 3 pierres, 2 fibres) : breuvages, offrande au Postosuchus
  - il faut être à moins de 40 px du poste ; données dans `data/structures.json` et champ `station` des recettes
- Alliés : ordres suivre / attaquer ma cible / rester ici. Ils défendent toujours leur propriétaire.
- Retenue : les alliés arrêtent de frapper un dino sauvage sous 30 % de PV, pour laisser la capture au joueur.
- Un allié mis K.O. retourne au vaisseau (stockage en mémoire pour l'instant).
- Un joueur à 0 PV réapparaît au vaisseau (centre de la carte) après 3 secondes.
- Un herbivore blessé fuit 3 secondes puis s'arrête.
- Armes (stats dans `data/items.json`) :
  - gourdin : large balayage, lent, repousse, **non létal** (laisse au moins 1 PV) : l'outil pour affaiblir un carnivore à apprivoiser
  - lance : longue portée, coup étroit
  - épée en silex : rapide, large balayage, la plus chère (pierre)
  - arc : tire des flèches (à fabriquer), s'arrêtent sur arbres et rochers
- Champ de force du vaisseau (réglages dans `data/ship.json`) :
  - bois → charbon au four à charbon (four : 8 pierres + 2 bois ; 3 bois = 2 charbons)
  - charbon déposé au vaisseau (F près du vaisseau) : 1 charbon = 10 énergie, réserve max 100
  - niveaux 0 à 3 : rayon 0 / 70 / 110 / 160 px, consommation 0 / 3 / 6 / 12 énergie par minute
  - résistance : chaque carnivore repoussé coûte de l'énergie (0,2 × ses dégâts)
  - à 0 énergie le champ s'éteint : plus de zone sûre ni de régénération des alliés
  - départ : niveau 1, 30 d'énergie (environ 10 minutes)
- Un allié sous 25 % de PV arrête de se battre et revient vers son propriétaire.
- Palissades et enclos :
  - palissade (établi : 2 bois + 1 fibre → 2 segments), portail (établi : 4 bois + 2 fibres + 1 pierre)
  - les segments se posent sur les bords d'une grille de 16 px ; un contour blanc montre où ira le prochain
  - le portail laisse passer joueurs et dinos apprivoisés, il bloque les dinos sauvages
  - X démonte la construction devant toi et rend l'objet, sans perte
  - un enclos est une zone fermée par palissades et portails (calcul par remplissage, `scripts/world/enclosure.gd`) : base du futur calcul de défense hors ligne

## Cartes et biomes
Une carte par ère, décrite dans `data/eras/<ere>.json` : taille, biomes, ressources et espèces par biome.
La carte est générée à partir d'une graine : l'hôte envoie seulement la graine, chaque joueur reconstruit la même carte.
Ajouter une ère ou un biome = éditer un JSON.

Trias (1600 × 1200) :
| Biome | Créatures | Ressources dominantes |
| --- | --- | --- |
| Plaine aride | Coelophysis, Desmatosuchus | pierre, cycas |
| Forêt de fougères | Plateosaurus, Eoraptor | bois, fougère, fibre |
| Berges | Herrerasaurus, Plateosaurus | prêle, fibre |

Tempéraments : Eoraptor fuit toujours, Desmatosuchus (cuirassé) ne fuit jamais et riposte.
Option `--seed=N` pour reproduire une carte.

## Soute du vaisseau, balise et retour
- La soute est commune à l'équipe et voyage avec le vaisseau. Elle ne prend que les ressources (bois, pierre, fibre, plantes, viande, charbon).
- À la console (F près du vaisseau) : « Tout déposer » vide tes ressources dans la soute ; un clic sur un objet de la soute le prend en entier.
- Balise de renvoi (établi : 2 pierre, 1 charbon, 1 fibre) : à usage unique, envoie toutes tes ressources dans la soute, où que tu sois.
- Retour au vaisseau (T) : 3 s immobile, annulé si tu bouges ou si tu es touché ; coûte 5 d'énergie ; tes alliés en ordre « suivre » à moins de 300 px viennent avec toi.

## Poste de travail
- Établi : 6 bois, 3 pierre, 2 fibre. Se pose comme un poste de fabrication. F près du poste ouvre son panneau.
- « Mettre au travail » : tes alliés qui te suivent, à moins de 140 px, travaillent au poste (3 par poste). « Rappeler » : ils te suivent à nouveau. « Prendre la production » : tout passe dans ton inventaire.
- Production selon le premier rôle utile de l'espèce (`data/work.json`) :
  - récolte (Plateosaurus, Desmatosuchus) : 4 par minute, la plante du biome du poste (cycas, fougère, prêle) et de la fibre ;
  - chasse (Coelophysis, Herrerasaurus) : 2 viandes par minute, et ils gardent le poste ;
  - exploration (Eoraptor) : 3 par minute, fibre et pierre.
- Stock limité à 400 objets par poste ; au-delà, la production est perdue.
- Les ouvriers restent dans leur ère : ils ne montent pas dans le vaisseau au saut, et continuent si leur propriétaire est déconnecté.
- Absence (jeu fermé ou autre ère) : la production est calculée au retour, 8 h maximum. Une part est perdue selon le danger du biome (part de prédateurs) : rien si le poste est dans un enclos fermé, moitié moins avec un chasseur parmi les ouvriers, tout le danger sinon. Aucun dino n'est perdu. Un message résume la production à l'arrivée.

## Carte du Trias (générée)
- 9600 × 7200 px, recalculée sur chaque machine à partir de la graine (`scripts/world/map_gen.gd`).
- Relief sur 3 niveaux : vallée (berges), mi-hauteur (forêt de fougères), plateaux (plaine aride). Falaises infranchissables, rampes là où passent les sentiers ; toute la carte est accessible depuis le vaisseau.
- Rivière dans la vallée, 4 gués ; cuvettes : une sur deux devient une mare, l'autre est comblée.
- Massifs denses en forêt, clairières, carrières, prairies de prêle, arène du boss sur un plateau ; sentiers entre le vaisseau et tous ces lieux.
- Environ 27 000 ressources : seules celles des zones de 512 px autour des joueurs existent en jeu (`resource_field.gd`). Le réseau ne transporte que les ressources récoltées.
- Faune autour des joueurs : 12 dinos sauvages par joueur, retirés à plus de 1600 px de tout joueur.
- Aperçu d'une carte sans lancer le jeu : `godot --headless --path . --script res://tests/map_preview.gd -- --seed=7 --out=carte.png`.
- Le Jurassique garde l'ancienne carte (bruit simple) pour l'instant.

## Ambiance de la carte (animée par le code)

Tout est local à chaque joueur, rien ne passe par le réseau. Désactivé en headless.

- Vent global (`scripts/world/ambience.gd`) : direction qui tourne lentement, force entre calme et rafales, partagé avec les shaders par la variable globale `wind`.
- Arbres, buissons, fougères, prêles, cycas, herbes et roseaux plient au vent (`shaders/sway.gdshader`, décalage arrondi au pixel, rafales qui traversent la carte). Amplitude par espèce dans `Ambience.AMP`.
- Feuilles portées par le vent en forêt, poussière en plaine aride.
- Eau : reflets lents, scintillements, écume qui respire sur les berges (masque `assets/tiles/trias_water.png` calculé depuis l'atlas).
- Poisson qui saute de temps en temps sur l'eau visible.
- Éclaboussures et rond dans l'eau quand un joueur ou un dino traverse un gué. `Ambience.splash(pos, taille)` est réutilisable.

## Falaises organiques

- Le shader du sol (`cliffs()` dans `shaders/ground_structured.gdshader`) calcule un relief lissé entre les centres des cellules, avec un seuil qui ondule au bruit : les bords des plateaux sont courbes au lieu de suivre la grille. L'ondulation ne mord que dans la cellule haute, celle qui est bloquée, donc le gameplay ne change pas.
- Vue 3/4 : face rocheuse haute sur les chutes vers le sud (bord éclairé en haut, sombre au pied, facettes et fissures), faces de côté étroites à l'est (ombre) et à l'ouest (lumière), rebord fin sur les chutes vers le nord, ombre portée au pied.
- Au pied des falaises, le sol bas reprend la tuile pleine de son terrain (`_full_tiles` dans world.gd) : plus d'herbe du plateau qui descend en escalier.
- Chaque marche de niveau est lissée à part : une chute de deux niveaux ondule autant qu'une chute d'un niveau.
- Au pied d'une falaise, le sol vient d'une seconde grille double construite avec les seules cellules basses (`dual_tile_image(atlas, true)`) : les transitions entre terrains bas sont gardées.
- Les rampes n'ont ni face ni rebord : l'autotile dessine le chemin qui descend, ses bords restent organiques.
- Sentiers : ils ne passent plus par l'autotile par cellules. Le shader les dessine en courbes à partir du masque des tracés lissés (`trails_soft`), avec un bord usé plus sombre. Les gués sont de l'eau dans l'atlas ; le long du sentier, le shader dessine une eau peu profonde avec des pierres de gué.
- Plaine aride désaturée vers un ocre poussiéreux (couleurs retouchées dans `trias_atlas.png`, l'original RD est gardé dans les sources).
- Texture de roche : `assets/decor/falaise_roche.png` (Retro Diffusion). Éboulis, rochers et touffes posés au pied et sur le rebord par `DecorChunk._cliff_decor`.

## Journal de l'expédition et labo  [J]

Concept : le joueur est un biologiste qui voyage dans le temps pour documenter la faune et la flore de chaque ère. Le journal est commun à tout le groupe (l'hôte le tient, les clients en reçoivent une copie) et il est sauvegardé.

- **Faune**, deux niveaux :
  - *observée* : rester 3 s à moins de 120 px d'un dino sauvage. On obtient le nom et l'habitat.
  - *complète* : on obtient régime, stats, rôles et breuvage. Deux voies : l'apprivoiser, ou le tuer et analyser l'échantillon au labo.
- **Échantillon** : un dino sauvage tué donne `echantillon_<espèce>` tant que sa fiche n'est pas complète. Le boss en donne un à son tueur.
- **Labo** : il est dans le vaisseau, on l'utilise près de la console.
  - Il analyse un échantillon à la fois et prélève l'énergie du vaisseau au lancement : 15 pour une espèce, 40 pour un boss.
  - Une analyse dure 90 s, ou 300 s pour un boss. Elle continue hors ligne, avec le même plafond que les postes.
- **Spécimens de boss** : il faut installer le *module d'analyse avancée* (recette au four).
- **Flore** : documentée à la première récolte (conifère, buisson, fougère, prêle, cycas).
- Réglages : `data/codex.json`. Logique : `scripts/world/codex.gd`. Test : `tests/codex_test.sh`.

## Grande carte et océan

- Le Trias fait 33 280 x 24 960 px, 12 fois l'ancienne surface : 1 040 x 780 cellules. Il faut environ 17 min pour le traverser.
- Deux mers : l'une longe le bord est (côte en baies et caps), l'autre remplit l'angle inférieur gauche en grande baie en arc de cercle. Eau peu profonde puis profonde (plus sombre, avec de la houle), plage de sable sur 5 cellules autour de toute mer (biome « plage »).
- Les rivières, une par tranche de carte (deux sur le Trias), se jettent dans la mer. Les gués et les points d'intérêt sont plus nombreux en proportion. Les 3 campements et l'arène du boss restent uniques.
- Reptiles marins dans la mer (`ocean_species`, habitat OCEAN). Amphibiens dans les rivières et les étangs.
- **Échelle proche du réel** : environ 11 px par mètre de long (`tools/build_dino_sprites.py`, minimum de lisibilité pour les petits). Par exemple :
  - Plateosaurus 72 px ;
  - Fasolasuchus 88 px ;
  - Shonisaurus 165 px (régénéré en grand) ;
  - joueur environ 16 px.

  Les conifères sont affichés deux fois plus grands, et ils deviennent transparents quand ils cachent le joueur.
- Génération : environ 18 à 20 s, plus la construction des images. L'hôte affiche « Génération de la carte… ». La connexion réseau tolère cette pause : le client génère la même carte en rejoignant.
- Tests : `--map=small` garde l'ancienne taille, sur les mêmes règles, pour que les tests démarrent vite. Un test unitaire génère la vraie carte (mer à l'est, plage, vaisseau sur la terre).

## Faune du Trias (atlas, 50 animaux)

- Source : l'atlas « Les animaux du Trias » (`data/atlas/trias.json`, texte repris tel quel dans le journal : taille, régime, gisements, période, description). L'atlas précise que ses illustrations et ses chiffres ne sont pas validés scientifiquement.
- `tools/build_trias_species.py` génère `data/species/<id>.tres`. Les stats de jeu sont déduites de la taille et du régime. Les 6 espèces déjà réglées gardent leurs chiffres.
- **Sprites** : Retro Diffusion en image vers image, à partir de l'illustration de l'atlas, vue de profil, fond retiré. Ils sont réduits par vote de couleur et ont un contour d'1 px (`assets/dinos/`). Animation par le code :
  - sens de marche par miroir, rebond quand l'animal marche ;
  - battement d'ailes pour les volants, flottement pour les nageurs.
- **Habitats** :
  - terrestres par biome ;
  - nageurs dans la rivière et les étangs : ils ne quittent pas l'eau et ne s'apprivoisent pas, il faut passer par le labo ;
  - ptérosaures en survol, sans collision ;
  - petits mammaliaformes, nocturnes.
- **5 espèces cachées**, reliées aux indices des quêtes :
  - Tanystropheus à l'aube dans la rivière ;
  - Proganochelys sous la pluie sur les berges ;
  - Morganucodon la nuit en forêt dense ;
  - Lystrosaurus sur le plateau près des Résonants ;
  - Mastodonsaurus, rare, dans la rivière.

  Une seule de chaque à la fois. Elle repart quand son moment est passé.
- Les espèces connues par fragments (Adelobasileus, Caviramus, Kuehneotherium) sont signalées dans le journal comme d'apparence supposée.
- Debug : `--zoo`, une bête de chaque espèce autour du joueur. Tests : `tests/fauna_test.sh` et unitaires « atlas trias ».

## Jour, nuit et saisons

- Une journée dure 20 min de jeu : environ 13 min de jour, une aube et un crépuscule courts, 6 min de nuit. L'heure affichée va de 06:00 à 20:00 le jour et de 20:00 à 06:00 la nuit.
- Les saisons alternent tous les 3 jours, sèche puis humide. Il pleut par moments en saison humide, jamais en saison sèche.
- L'hôte tient l'horloge, les clients la suivent (resynchro toutes les 2 s). Elle est sauvegardée et ne tourne pas hors ligne.
- **Nuit réelle** : la carte s'assombrit, chaque joueur porte une lanterne. Le vaisseau, les feux des Égarés et des Sauriens et les monolithes des Résonants éclairent. Lumières chaudes à l'aube et au crépuscule, pluie visible.
- **Prédateurs la nuit** : ils repèrent de 1,6 fois plus loin et vont 15 % plus vite. Ils sont 2,5 fois plus nombreux à apparaître, les herbivores 0,4 fois moins, et ceux-ci restent surtout immobiles.
- **Espèces nocturnes** : `SpeciesData.activity` vaut toujours, jour ou nuit. Une espèce n'apparaît qu'à son heure (prévu pour les espèces cachées).
- HUD : jour, saison, moment, heure et pluie sous l'énergie.
- Réglages : `data/clock.json`. Debug : `--clock=JOUR,FRACTION` (0 = lever du soleil, 0,7 = tombée de la nuit), `--rain`, `--time-speed=N`. Tests : `tests/clock_test.sh` et unitaires.

## Les trois peuples

- Chaque carte structurée a 3 campements, reliés aux sentiers (`MapGen.settlements`) :
  - **Les Égarés**, sur les berges : naufragés du temps, camp d'épaves autour d'un feu ;
  - **Les Sauriens**, en forêt : peuple reptilien, huttes et totem ;
  - **Les Résonants**, sur le plateau aride : êtres nés des anomalies, autour de monolithes.
- Dans un campement (rayon de 6 cellules), aucune ressource n'est posée et aucun dino sauvage n'apparaît. Les huttes bloquent le passage comme des murs.
- 3 PNJ par peuple (`data/peoples.json` : nom, rôle, répliques). On leur parle avec [F], ce qui ouvre un dialogue avec « Suite » et « Au revoir ».
- Les PNJ sont locaux : ils flânent autour de leur place et rien ne passe par le réseau. Les quêtes viendront à l'étape suivante.
- Sprites Retro Diffusion dans `assets/peuples/` (fond détouré).
- Ajouter ces campements a décalé la génération : une graine donne une carte différente de celle d'avant cette version.

## Quêtes et réputation

- 9 quêtes, 3 par peuple (`data/quests.json`). Elles sont communes au groupe, comme le journal, et sauvegardées.
- On les accepte et on les rend dans le dialogue du PNJ qui les donne, en se tenant près de lui. L'hôte vérifie la place fixe du PNJ.
- Types d'objectifs :
  - `bring` : rapporter des objets, retirés de l'inventaire de celui qui rend la quête ;
  - `kill` : chasser N spécimens d'une espèce, compté après l'acceptation ;
  - `codex` et `codex_all` : atteindre un niveau dans le journal.
- Récompenses : réputation (paliers inconnu, toléré, ami, allié), objets, indice sur une espèce cachée.
  - Les dernières quêtes d'un peuple demandent un minimum de réputation.
  - « Silence au nid », des Résonants, fait perdre 15 de réputation chez les Sauriens.
- Le journal affiche la réputation, les quêtes en cours et les indices.
- Logique : `scripts/world/quests.gd`. Test : `tests/quest_test.sh`.

## Ponts

- Chaque gué rejoint par un sentier de l'arbre principal (les liaisons du vaisseau et des points d'intérêt, pas les raccourcis) devient un pont en bois sur pilotis (`MapGen._build_bridges`).
- Seul le tablier, la colonne du milieu, se traverse (`river = 3`). Le reste du gué redevient de l'eau bloquée : on passe en file.
- Le sentier est redressé sur le tablier et prolongé de deux cellules sur chaque rive, pour arriver de face sur le pont.
- Les dinos qui suivent leur maître passent par le pont si la rivière les sépare (`MapGen.bridge_waypoint`).
- Les gués sans sentier principal restent des gués.
- Sprite : `assets/decor/pont.png` (Retro Diffusion, fond détouré), avec une ombre portée sur l'eau.
- Test : `tests/bridge_test.sh` (traversée, impossible de sortir du tablier par le côté).

## Boss du Trias : Postosuchus géant
- Invocation : offrande (4 viandes, 2 cycas, 3 pierres), à poser en plaine aride avec F.
- Attaques annoncées au sol : charge (ligne rouge), morsure (cône rouge), temps de récupération après chaque attaque.
- Phase 2 sous 50 % : appelle 2 Coelophysis, attaques annoncées plus tard.
- PV multipliés selon le nombre de joueurs (+60 % par joueur supplémentaire, sans plafond).
- Impossible à apprivoiser ; les alliés le combattent sans retenue.
- Repart si personne n'est à portée pendant 15 s (offrande perdue). Un combat en cours n'est pas sauvegardé.
- Victoire : un Cœur de Postosuchus par joueur connecté, victoire enregistrée dans le monde (clé du futur saut vers le Jurassique).

La faune se renouvelle toutes les 20 s, loin des joueurs et hors de la zone sûre.

## Ères et saut temporel
- Ères : `data/eras/index.json` (ordre et déblocage). Trias toujours accessible, Jurassique débloqué par le Postosuchus.
- Jurassique (1800 × 1300, provisoire) : côte sableuse (Allosaurus, Dilophosaurus), plaine fluviale (Brachiosaurus, Allosaurus), forêt dense (Stegosaurus, Dilophosaurus). Pas encore de ressources ni de boss propres.
- Saut depuis la console du vaisseau (F) : coûte 20 d'énergie, se décide par vote (majorité ; égalité : l'hôte tranche ; seul : immédiat ; 20 s pour voter), puis compte à rebours de 5 s.
- Une seule ère chargée à la fois. L'ère quittée est sauvegardée telle quelle (ressources, faune, constructions, heure de départ) et retrouvée au retour.
- Les dinos apprivoisés sur le terrain montent dans le vaisseau et ressortent à l'arrivée à côté de leur propriétaire.
- Option de test : `--defeated=postosuchus` (debug) débloque le Jurassique.

## Sauvegarde
- Format v2 : une partie commune (vaisseau, champ, joueurs, stase, boss vaincus) et une partie par ère. Les sauvegardes v1 sont converties automatiquement.
- Une sauvegarde par monde, chez l'hôte : `user://saves/<monde>.json` (sous Windows : `%APPDATA%\Godot\app_userdata\Dino Survival (titre provisoire)\saves\`).
- Automatique toutes les 60 s et à la fermeture, manuelle avec F5. Écriture via un fichier temporaire, pour ne jamais laisser une sauvegarde à moitié écrite.
- Joueurs retrouvés par leur identifiant stable (plus tard le Steam ID) : position, vie, inventaire, ordre des alliés.
- Un joueur qui quitte : ses dinos passent en stase dans le vaisseau, et ressortent quand il revient.
- Ligne de commande : `--world=NOM` (monde à charger, « monde » par défaut), `--fresh` (repartir de zéro).

## Tests (sans écran)
```
GODOT=godot tests/run_all.sh    # tout
```
- `run_tests.gd` : tests unitaires
- `net_test.sh` : coop hôte + client (boucle complète jouée par un robot)
- `save_test.sh` : sauvegarde puis rechargement d'un monde
- `rejoin_test.sh` : un joueur part puis revient, ses dinos ressortent du vaisseau
- `weapons_test.sh` : gourdin sans tuer, apprivoisement d'un carnivore, tir à l'arc, combat des alliés
- `boss_test.sh` : invocation, phase 2, victoire, récompense, victoire conservée après rechargement
- `field_test.sh` : four, charbon, recharge du vaisseau, niveau 3, consommation et rayon
- `work_test.sh` : poste de travail, production en direct, récolte, rappel et réaffectation, ouvriers sauvegardés, production pendant l'absence
- `home_test.sh` : balise de renvoi, retour au vaisseau interrompu (coup, mouvement) puis réussi, soute prise et sauvegardée
- `struct_test.sh` : carte générée avec un client : ressources par zones des deux côtés, récolte transmise, l'eau bloque, faune autour des joueurs, récoltes sauvegardées
- `wall_test.sh` : pose sur la grille, enclos fermé détecté, portail (sauvage bloqué, apprivoisé et joueur passent), démontage
- `jump_test.sh` : vote et saut Trias -> Jurassique -> Trias avec un client, constructions propres à chaque ère, sauvegarde v2

Outil de capture (rendu logiciel, écran virtuel) : `GODOT=godot tests/shot.sh /tmp/capture.png 5 -- --fresh --host --ui=craft`.

Les autres tests tournent sur l'ancienne petite carte (`--map=classic`), plus stable pour les robots qui ne savent pas contourner les falaises.

Options de test (build debug seulement) : `--spawn-at=x,y` fait apparaître le premier joueur à cet endroit ; `--work-speed=N` multiplie la production des postes ; `--offline-skew=S` ajoute S secondes d'absence au chargement. `--give=objet:nombre,...` donne des objets aux joueurs à leur arrivée, `--godmode` rend les joueurs quasi invincibles.

## Structure
- `data/species/` : une espèce = un fichier `.tres` (aucun code à écrire)
- `data/items.json`, `data/recipes.json`, `data/resource_nodes.json` : objets, recettes, ressources (équilibrage sans code)
- `scripts/components/` : vie, capture
- `scripts/dino/` : créature, fiche autonome de dino (`DinoRecord`, identifiant stable du propriétaire)
- `scripts/net/` : réseau (autoload `Net`)
- `scripts/world/` : monde du prototype, bot de test
