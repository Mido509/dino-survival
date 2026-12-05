# État des lieux du jeu (4 décembre 2026, commit 8009015)

Photo de ce qui existe, pour reprendre la conception. Le détail technique (architecture, commandes, règles de travail) est dans `passation.md`. Le concept est dans `concept_biologiste.md`.

## En une phrase

Jeu 2D vu de dessus (Godot 4.7.1), survie et artisanat en monde ouvert, coop jusqu'à 4. Un biologiste voyage dans le temps pour documenter la faune et la flore de chaque ère. Il apprivoise des dinosaures et bat un boss pour passer à l'ère suivante. Sortie visée sur Steam.

Le développement a démarré le 2 décembre 2026 : 48 commits en 3 jours.

## Ce qui est fait

### Monde du Trias
- **Carte générée** depuis une graine : 33 280 x 24 960 px, environ 6 min à pied d'ouest en est.
  - Deux mers : la côte est, et une baie en arc de cercle en bas à gauche. Plages, eau peu profonde, eau profonde.
  - Deux rivières, des gués, des ponts en bois sur les sentiers principaux.
  - Relief sur 3 niveaux : falaises organiques, rampes, mares.
  - Biomes : plaine aride, forêt de fougères et de conifères, berges, plage.
  - Sentiers lissés reliant le vaisseau aux lieux importants. Environ 258 000 ressources posées.
- **La carte est générée une seule fois, puis enregistrée** avec le monde : environ 24 s à la création, 4,5 s pour relire un monde.
- **Ambiance** : vent, plantes qui plient, eau vivante, poissons, éclaboussures.
- **Temps** :
  - journée de 20 min (13 de jour, 6 de nuit), vraie obscurité, lumières ;
  - saisons sèche et humide, de 3 jours chacune, avec la pluie en saison humide ;
  - la nuit, les prédateurs sont plus actifs et des espèces nocturnes sortent.

### Faune et flore
- **50 animaux** d'après l'atlas du Trias fourni par Mido : 26 terrestres, 9 marins, 5 amphibiens, 5 ptérosaures, 5 petits mammaliaformes nocturnes. Sprites Retro Diffusion à l'échelle réelle, animés par le code.
- **5 espèces cachées**, chacune avec ses conditions : Tanystropheus, Proganochelys, Morganucodon, Lystrosaurus, Mastodonsaurus.
- **Stats** calculées par une seule formule (taille, régime). Les grands carnivores sont mortels, mais plus lents que le joueur et rares près du vaisseau.
- **Flore** : arbres, conifères, fougères, prêles, cycas, documentés à la récolte.

### Le biologiste
- **Journal** [J] :
  - observer une espèce donne une fiche partielle ;
  - l'apprivoiser, ou analyser un échantillon au labo, donne la fiche complète. L'analyse coûte de l'énergie et du temps, et continue hors ligne ;
  - un module de labo est nécessaire pour analyser les boss.
- **Trois peuples** avec leur campement :
  - Égarés, naufragés du temps, sur les berges ;
  - Sauriens, reptiles intelligents, en forêt ;
  - Résonants, nés des anomalies, sur le plateau.
  - 9 PNJ, 9 quêtes, une réputation par peuple avec une rivalité, 5 indices menant aux espèces cachées.

### Survie et artisanat
- **Récolte et artisanat** : bois, pierre, fibre, plantes, viande, charbon. 38 objets, 19 recettes, 3 postes (établi, table d'alchimie, four).
- **Armes** : poing, gourdin (n'achève pas), lance, épée, arc et flèches.
- **Apprivoisement par breuvage** :
  - les herbivores s'apprivoisent sans combat ;
  - les carnivores doivent d'abord être affaiblis ;
  - un dino sauvage mis K.O. meurt.
- **Alliés** : suivre, rester, attaquer. Ils défendent le joueur, se replient blessés et retournent au vaisseau s'ils sont K.O.

### Vaisseau et base
- **Vaisseau** :
  - énergie alimentée au charbon ;
  - champ de force sur 4 niveaux (zone sûre où les alliés se soignent) ;
  - soute, balise de renvoi des objets, stase des dinos.
- **Base** : palissades, portails, détection d'enclos, démontage.
- **Postes de travail** : les dinos produisent selon leur rôle, même en ton absence.
- **Saut temporel** vers l'ère suivante, voté par le groupe. Il est débloqué par le boss.

### Combat et progression
- **Boss du Trias** : Postosuchus géant (600 PV), avec une charge et une morsure, dans une arène en plaine aride. Il donne un échantillon pour le labo.
- Le **Jurassique** n'existe qu'en ébauche : petite carte de l'ancien générateur, 3 biomes, 4 espèces (Allosaurus, Brachiosaurus, Dilophosaurus, Stegosaurus). Pas de boss, pas d'atlas, pas de peuple adapté.

### Déplacements
- Course (Maj) avec endurance.
- Monture : herbivores apprivoisés de 3 m et plus.
- Pierres de passage aux villages et à l'arène, activées en y allant.
- Ancre de retour au vaisseau (objet, 20 s sans bouger). Ce n'est plus une échappatoire.

### Multijoueur
- Coop jusqu'à 4. L'hôte simule tout, les joueurs sont identifiés de façon stable : Steam ID prévu, identifiant local pour l'instant.
- À la connexion, l'hôte vérifie la version du jeu, le mot de passe et la place libre, puis envoie sa carte.
- **Serveur dédié** :
  - `server.cfg` ;
  - pause réglable quand personne n'est connecté ;
  - commandes par fichier ;
  - fichiers Docker, image pas encore construite.

### Outils et suivi
- 18 suites de test automatiques et 226 vérifications unitaires. Un test (les armes) échoue environ une fois sur six.
- Graphismes : Retro Diffusion sur le forfait de Mido, avec un relais ComfyUI et un garde-fou anti-dépassement.
- **167 cartes de test en jeu** dans le kanban GitHub, toutes en « À tester ». Aucune n'est encore validée.

## Ce qui n'existe pas encore

- **Son et musique** : rien, aucun fichier audio.
- **Animations** : le joueur est un rectangle de couleur dessiné par le code. Les dinos sont des sprites fixes animés par le code (rebond, battement d'ailes). Pas d'animation de marche ni d'attaque.
- **Progression du Trias** : la boucle est conçue (chantier 07, 5 décembre), pas encore codée. 4 paliers sur 8 à 10 h, tiers bois, pierre, cuivre, fer, faim, offrande en 3 composants. Tâches : issues #219 à #227 et #234 à #236.
- **Modules du vaisseau** : évoqués, pas conçus. Seul le module de labo existe.
- **Ères suivantes** : le Jurassique est à concevoir (atlas, boss, carte structurée, évolution des Sauriens). Les ères au-delà ne sont pas définies.
- **Histoire** : la prémisse existe (biologiste temporel, trois peuples). Il n'y a ni scénario, ni introduction, ni fin, ni raison donnée au voyage.
- **Interface** : menus et panneaux fonctionnels, mais bruts. Ni réglages, ni options de touches, ni manette.
- **Steam** : ni authentification, ni export, ni page de magasin. Titre encore provisoire.

## Questions de conception ouvertes

1. **Boucle de progression du Trias** : tranchée le 5 décembre (voir `chantiers/07_progression-equilibrage.md`, section Décisions). Le journal compte : 30 à 35 fiches complètes pour l'essence de l'offrande.
2. **Modules du vaisseau** : lesquels, à quel prix, que débloquent-ils ?
3. **But du biologiste** : que rapporte un journal complet ? Une récompense par ère ? Une fin ?
4. **Rôle des peuples à long terme** : réputation alliée, commerce, aide contre le boss, suite des quêtes d'une ère à l'autre.
5. **Jurassique** : liste des espèces (un nouvel atlas fourni par Mido ?), boss, nouvelles mécaniques (grands sauropodes, vol, mer).
6. **Identité visuelle et sonore** : style des animations (référence Necesse), musique, sons.
7. **Ce que fait le monde quand personne n'est là** (serveur sans pause) : les dinos sauvages, l'usure, les attaques de base ?

## Liens

- Code : https://github.com/Mido509/dino-survival
- Kanban des tests : https://github.com/users/Mido509/projects/1/views/2
- Game design (GDD) : https://claude.ai/artifact/F4o7kV4iDg75uY8S1qYSvX
- Cahier de test : https://claude.ai/artifact/E64hFnQEzcDn1iShQNZZJf
