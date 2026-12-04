# Concept : le biologiste temporel (validé le 4 décembre 2026)

## Pitch
Le joueur est un biologiste envoyé dans le passé pour documenter la faune et la flore de chaque période. La capsule-laboratoire temporelle (l'ancien vaisseau) garde sa soute, son énergie et le saut entre ères. Le boss de chaque ère reste le gardien qui ouvre la suivante. On garde la survie, le craft, l'apprivoisement et la coop à 4.

## Journal (fait, commit 637625b)
- Faune *observée* : rester quelques secondes près d'un dino sauvage. On obtient le nom et l'habitat.
- Faune *complète*, par deux voies ouvertes pour toutes les espèces :
  - apprivoiser l'espèce ;
  - la tuer et analyser l'échantillon au labo de la capsule. Il coûte beaucoup d'énergie et prend du temps (un échantillon à la fois, progression hors ligne).
- Les échantillons de boss demandent une amélioration du labo (module d'analyse avancée).
- Flore : documentée à la première récolte.

## Trois civilisations (campements faits, commit 11a4de7)
Ce sont trois origines différentes : il n'y a pas d'humains au Trias, il faut une justification dans l'histoire.
- **Les Égarés** : des humains naufragés du temps, venus d'expéditions ratées. Camp fait d'épaves sur les berges. Quêtes : pièces, secours, carnets perdus. Indices précis (zone, heure, appât).
- **Les Sauriens** : peuple reptilien intelligent, village en forêt. Quêtes : chasses, rites, nid. Indices sur les prédateurs.
- **Les Résonants** : êtres nés des anomalies temporelles, autour de monolithes sur le plateau aride. Quêtes : énigmes. Indices vagues sur les espèces rares ou venues d'autres ères.

Chaque peuple a 3 PNJ qui parlent avec [F]. Les Égarés et les Résonants reviennent à chaque ère. Les Sauriens évoluent d'une ère à l'autre.

## Quêtes et réputation (fait, commit 96c832a)
- 3 quêtes par peuple, communes au groupe.
- Objectifs : rapporter des objets, chasser une espèce, documenter une espèce dans le journal.
- Réputation par peuple (inconnu, toléré, ami, allié). Les dernières quêtes d'un peuple la demandent.
- Une quête des Résonants (tuer deux herbivores protégés) fait baisser la réputation chez les Sauriens.
- 5 quêtes donnent un indice sur une espèce cachée.

## Jour, nuit et saisons (fait, commit e545205)
- Journée de 20 minutes : environ 13 min de jour, aube et crépuscule courts, 6 min de nuit.
- Saisons sèche et humide, 3 jours chacune. Pluie par moments en saison humide.
- Nuit réelle : obscurité, lanterne du joueur, lumières du vaisseau et des campements.
- Prédateurs plus nombreux, plus vifs et repérant de plus loin la nuit. Herbivores au repos.

## Faune du Trias : 50 animaux (fait, commit a7c68d7)
- Source : l'atlas « Les animaux du Trias » (50 taxons) fourni par Mido. Ses fiches (taille, régime, gisements, période, description) remplissent le journal. L'atlas signale que ses illustrations et ses données ne sont pas validées.
- Sprites générés avec Retro Diffusion en image vers image, d'après les illustrations de l'atlas. Animation par le code.
- Pas de nouvelle mécanique :
  - les 9 marins vivent en mer, les 5 amphibiens dans la rivière et les étangs ;
  - les 5 ptérosaures survolent la carte ;
  - les 5 mammaliaformes sont petits et nocturnes.
- Nageurs et volants ne s'apprivoisent pas : leur fiche se complète au labo.
- Espèces cachées, reliées aux indices :
  - Tanystropheus, cou immense, à l'aube dans la rivière ;
  - Proganochelys, cuirassé, sous la pluie sur les berges ;
  - Morganucodon, traces sans griffes, la nuit en forêt dense ;
  - Lystrosaurus, venu d'un autre temps, sur le plateau des Résonants ;
  - Mastodonsaurus, nageur, rare, dans la rivière.

## Grande carte, équilibrage et déplacements (fait, commits 645bb11 à e284ce6)
- Carte 12 fois plus grande, deux mers, faune à l'échelle proche du réel pour souligner le gigantisme.
- Une seule formule de stats pour les 50 espèces. Face aux grands carnivores, la bonne réponse au début est de fuir : ils sont plus lents que le joueur et rares près du vaisseau.
- Course avec endurance, monture (herbivores apprivoisés de 3 m et plus).
- Pierres de passage aux endroits clés, à activer en y allant. Ancre de retour à déployer (20 s, annulée si on bouge ou si on est frappé) : la téléportation n'est pas une échappatoire.

## Multijoueur et serveur (fait, commits 8b7c0f4 et 3119960)
- Carte générée une fois, enregistrée avec le monde, envoyée aux joueurs qui rejoignent.
- Serveur dédié prévu pour la sortie Steam. La pause du monde quand personne n'est connecté est un paramètre réglable.

## Suite
Voir `etat_des_lieux.md`, sections « Ce qui n'existe pas encore » et « Questions de conception ouvertes ».
