# Passation : tout ce qu'il faut savoir pour reprendre le développement

À lire en premier par toute nouvelle conversation ou session de travail.
Mis à jour le 4 décembre 2026 (carte enregistrée, poignée de main réseau, serveur dédié).

## 1. Le projet en une phrase

Jeu 2D vu de dessus sous Godot 4.7.1 (GDScript). Survie et artisanat en monde ouvert, progression par boss façon Terraria, collection et apprivoisement de dinosaures. Coop jusqu'à 4 joueurs. Sortie visée sur Steam.

Concept actuel : un biologiste voyage dans le temps pour documenter la faune et la flore de chaque ère. Il rencontre trois peuples (Égarés, Sauriens, Résonants) dont les quêtes donnent des indices sur des espèces cachées.

## 2. Où sont les choses

| Quoi | Où |
| --- | --- |
| Code (dépôt public) | https://github.com/Mido509/dino-survival, branche `main` |
| Dossier de travail de Mido | `E:\Projets_Claude\Survival_Dino` (sources d'images, notes, Godot Windows) |
| Copie locale du dépôt chez Mido | `E:\Projets_Claude\Survival_Dino\dino-survival` (pas forcément à jour : faire `git pull`) |
| Images sources Retro Diffusion | `E:\Projets_Claude\Survival_Dino\art\sources\retro_diffusion\` (dont `faune_trias_sources.zip`) |
| Journal des séances | `E:\Projets_Claude\Survival_Dino\notes\journal.md` |
| Concept validé | doc du projet claude.ai « projet de jeu vidéo » : `claude/concept_biologiste.md` |
| Game design (GDD) | https://claude.ai/artifact/F4o7kV4iDg75uY8S1qYSvX |
| Cahier de test | https://claude.ai/artifact/E64hFnQEzcDn1iShQNZZJf (sections jusqu'aux postes de travail seulement ; les fonctions suivantes sont dans les issues #81 à #130) |
| Tests manuels à faire (issues GitHub) | Issues #1 à #178 du dépôt, label `test` plus un label par section. #1 à #80 : cahier de test (`test:menu`, `test:recolte`, `test:combat`, `test:boss-saut`, `test:coop`, `test:palissades`, `test:carte`, `test:soute`, `test:postes`, `test:ressenti`), #80 = questionnaire de ressenti. #81 à #130 : fonctions du 3 et 4 décembre (`test:ambiance` AMB, `test:carte` FAL, `test:ponts` PNT, `test:journal` JRN, `test:peuples` PPL, `test:quetes` QST, `test:temps` TPS, `test:faune` FAU, `test:grande-carte` MER). #131 à #149 : équilibrage et déplacements (`test:equilibrage` EQU, `test:deplacements` DEP). #150 à #167 : chargement et serveur dédié (`test:chargement` CHG, `test:serveur` SRV). #168 à #178 : carte [M], touches, bords (`test:carte-m` CRT). |
| Kanban des tests | https://github.com/users/Mido509/projects/1/views/2 (projet « Tests manuels - Dino Survival », privé, lié au dépôt). Colonnes : À tester, En cours, OK, KO, Bloqué. Toute issue avec le label `test` y entre seule, en « À tester ». Une issue fermée passe en « OK ». |
| Atlas des 50 animaux du Trias (source) | PDF fourni par Mido, données reprises dans `data/atlas/trias.json` |
| Tour ComfyUI (machine « m500 ») | `C:\Users\cyclo\Documents\.ComfyUI_windows_portable`, serveur sur http://127.0.0.1:8188 |

## 3. Règles de travail (demandées par Mido)

- Français, tutoiement, phrases courtes. Pas de tirets cadratin, pas de flatterie.
- Reformuler la demande, poser 1 à 3 questions si la réponse en dépend, annoncer le plan avant un gros travail.
- Ne jamais inventer un chiffre ou une source. Signaler les incertitudes et les erreurs de raisonnement de Mido.
- **Lancer tous les tests et attendre leurs résultats avant chaque commit.**
- Commits en français, avec les lignes d'attribution demandées par la session.
- Ne jamais écrire dans un dossier nommé `.claude` (refusé).
- Ne pas chercher à contourner un refus d'écriture (par exemple dans `custom_nodes` de ComfyUI) : demander à Mido de copier le fichier.
- **Règle du kanban : chaque fonction livrée donne une issue par test à faire en jeu**, pour qu'elle arrive dans « À tester ». Labels `test` + `test:<section>`. Titre `[PREFIXEn] étapes`. Corps : section, préparation (options de lancement), étapes, résultat attendu, cases OK / KO / Bloqué, commit concerné. Préfixes déjà pris : A B C F G H M P R T W, AMB FAL PNT JRN PPL QST TPS FAU MER EQU DEP CHG SRV CRT.
- GitHub depuis une session cloud : GraphQL est bloqué, donc `gh issue ...` échoue. Passer par l'API REST (`gh api repos/Mido509/dino-survival/issues ...`). Les Projects (Kanban) ne sont pas accessibles par l'API : passer par le navigateur intégré, où Mido est connecté à GitHub.

## 4. Retro Diffusion (génération des images)

- Mido a un forfait Retro Diffusion. **Règle absolue : rien de facturé hors forfait.** L'usage du forfait est autorisé.
- La clé API est dans `ComfyUI/.env` (`RD_API_KEY`). Elle ne doit jamais être lue ni manipulée.
- Le relais `tools/retro_diffusion/retro_diffusion_proxy.py` est installé dans `ComfyUI/custom_nodes`. Il ajoute deux routes au serveur ComfyUI :
  - `POST /rd/cost` : coût sans rien générer ;
  - `POST /rd/generate` : génère, et les images arrivent dans `ComfyUI/output/retro_diffusion/`.
- Accès depuis une session cloud : navigateur intégré du bureau Claude (outils `Claude_Browser`) sur http://127.0.0.1:8188/system_stats, puis `fetch` en JavaScript. Ça marche même quand Mido est sur son PC de travail, si la tour est allumée.
- Garde-fou à redéfinir après chaque rechargement de la page. Il refuse tout ce qui ne passe pas par le forfait et plafonne la séance :

```js
window.ledger=window.ledger||[]; window.spent=()=>window.ledger.reduce((a,b)=>a+(b.cost||0),0);
window.rd = async (body)=>{ const c=await fetch('/rd/cost',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)}).then(r=>r.json()); const est=c.balance_cost_if_balance??c.balance_cost; if(c.would_use!=='plan') return {refused:true,why:'hors forfait'}; if(window.spent()+est>5.0) return {refused:true,why:'plafond séance'}; const r=await fetch('/rd/generate',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)}).then(r=>r.json()); if(!r.error) window.ledger.push({name:body.name,cost:est,files:r.files}); return {...r,est}; };
```

- Images de référence pour l'image vers image : les déposer dans `ComfyUI/input/atlas/` (outil `device_commit_files`), puis les lire dans la page avec `fetch('/view?filename=NOM&subfolder=atlas&type=input')` et les passer en base64 dans `input_image`.
- Récupérer les résultats : `device_stage_files` sur `ComfyUI/output/retro_diffusion/<fichier>.png`.
- Styles utiles et limites constatées :
  - `rd_tile__single_tile` : tuiles raccordables.
  - `rd_tile__tileset_advanced` : transitions entre deux terrains, avec `input_image` et `extra_input_image`.
  - `rd_tile__tile_object` : petits objets de 16 à 96 px, fond transparent.
  - `rd_plus__topdown_asset` : bâtiments, 64 px minimum, fond blanc à retirer.
  - `rd_plus__default` en image vers image : animaux, avec `strength` autour de 0,62 et `remove_bg` à true. 64 px minimum sur chaque côté, sinon erreur 400.
- 2 tâches à la fois au maximum sur le forfait.
- Toujours archiver les sources dans `art/sources/retro_diffusion` chez Mido.
- Usage cumulé au 4 décembre : environ 9 à 10 $ de forfait sur la période, aucun dépassement.

## 5. Lancer et tester

- Godot (session cloud) : `/home/claude/tools/godot`. Chez Mido : `E:\Projets_Claude\Survival_Dino\godot\`.
- Après tout ajout d'image : `godot --headless --import --path .`
- Tous les tests : `GODOT=<godot> tests/run_all.sh`. Ce sont 18 suites d'intégration plus les tests unitaires `tests/run_tests.gd` (235 vérifications).
- `weapons_test` échoue parfois (environ une fois sur six) : le scénario dépend du hasard des combats. Le relancer avant de chercher une régression.
- Dans une session cloud, chaque commande est limitée à 600 s. Lancer les suites par lots de 4 ou 5, avec `timeout 170` par suite.
- Le test unitaire de la grande carte prend environ 20 s.
- Capture d'écran : `tests/shot.sh SORTIE.png SECONDES <arguments du jeu>` (Xvfb). Sur la grande carte, attendre au moins 45 s, le temps de la génération.
- Vue d'ensemble de la carte : `godot --headless --path . --script res://tests/map_preview.gd -- --seed=7 --out=/tmp/map.png`.
- Arguments de débogage utiles :

| Argument | Effet |
| --- | --- |
| `--seed=N --world=NOM --fresh --profile=P --host` | Nouvelle partie hébergée |
| `--map=small` | Carte structurée à l'ancienne taille, pour des tests rapides |
| `--map=classic` | Ancienne petite carte au bruit |
| `--spawn-at=x,y` | Position de départ |
| `--godmode` | Invincible |
| `--give=objet:n,...` | Objets au départ |
| `--zoo` | Un animal de chaque espèce autour du joueur |
| `--clock=JOUR,FRACTION` | Heure de départ (0 = lever, 0,7 = nuit) |
| `--rain` | Pluie (saison humide) |
| `--time-speed=N` | Accélère le temps |
| `--ui=codex\|talk\|ship\|craft` | Ouvre un panneau au départ |
| `--bot=...` | Scénarios de test automatiques |
| `--server` | Serveur dédié (voir section 9) |
| `--map-mode=off\|explored\|full` | Carte [M] : désactivée, découverte en explorant, ou entière (défaut : `full` dans l'éditeur, `explored` dans un jeu exporté) |
| `--ui=map\|keys` | Ouvre la carte ou le menu des touches au départ |
| `--join=IP:PORT --join-password=X` | Rejoindre un serveur sur un autre port, avec mot de passe |

## 6. Architecture (fichiers clés)

- `scripts/world/world.gd` : le gros fichier.
  - Session et réseau hôte/client.
  - Construction de la carte, faune autour des joueurs, espèces cachées.
  - Journal (codex), labo, quêtes, horloge, ponts, campements.
  - Sauvegarde et arguments de débogage.
- `scripts/world/map_gen.gd` : génération de la carte structurée depuis la graine.
  - Mers (est et baie en bas à gauche), rivières et gués, relief sur 3 niveaux.
  - Falaises et rampes, biomes (aride, forêt, berges, plage).
  - Points d'intérêt, sentiers (arbre couvrant et A*), ponts, campements, ressources.
- `scripts/world/biome_map.gd` : interface de la carte pour le jeu. Images pour le shader (index, grille double de l'atlas, sentiers), eau et mer, biome d'une position.
- `shaders/ground_structured.gdshader` : sol (atlas en grille double, falaises organiques, sentiers lissés, gués, mer, eau animée).
- `scripts/world/ambience.gd` : vent, ciel jour/nuit, pluie, lumières, poissons, éclaboussures.
- `shaders/sway.gdshader` : plantes au vent, arbres transparents devant le joueur.
- `scripts/dino/dino.gd` : IA (sauvage, apprivoisé, travail), habitats (terre, eau, mer, air), sprite et animation par le code. `boss.gd` pour le boss.
- `scripts/player/player.gd` : joueur. Les actions passent par l'hôte en RPC.
- `scripts/world/codex.gd`, `quests.gd`, `clock.gd` : logique pure du journal et du labo, des quêtes et de la réputation, de l'heure et des saisons.
- `scripts/ui/hud.gd` : HUD et panneaux (artisanat, inventaire, vaisseau, poste, journal [J], dialogue [F]).
- `scripts/world/save_game.gd` : sauvegarde JSON par monde, avec une partie commune et une partie par ère.
- Données :
  - `data/eras/trias.json` : taille de carte, biomes, espèces par biome, eau, mer, air, espèces cachées.
  - `data/species/*.tres` : 50 espèces, générées par `tools/build_trias_species.py` depuis `data/atlas/trias.json`.
  - `data/codex.json`, `data/quests.json`, `data/peoples.json`, `data/clock.json`, `data/items.json`, `data/recipes.json`, `data/structures.json`, `data/ship.json`, `data/work.json`.
- Sprites des animaux : `tools/build_dino_sprites.py <dossier des sorties RD brutes>`. Il les met à environ 11 px par mètre et les écrit dans `assets/dinos/`.

Principe réseau : l'hôte simule tout. Un joueur qui rejoint passe d'abord par une poignée de main (`Net._on_auth`) : version du jeu, mot de passe, place libre. Pendant cette poignée de main, l'hôte lui envoie la carte elle-même (2,2 Mo compressés pour le Trias), avant tout autre message.

Carte enregistrée : la carte structurée est générée une seule fois, dans un thread, avec un écran de chargement. Elle est enregistrée à côté de la sauvegarde (`saves/<monde>.<ère>.<graine>.map`, `MapGen.to_bytes()`). Relire un monde prend environ 4,5 s au lieu de 25 s. Un monde garde sa carte même si le générateur change ensuite. Si on change ce que le générateur produit, augmenter `MapGen.VERSION` (version 2 : bande de forêt infranchissable de 5 cases le long des bords terrestres, `MapGen.edge`). La caméra ne montre jamais au-delà des bords.

Ensuite les clients reçoivent les états (ressources épuisées, journal, quêtes, horloge, soute) par RPC. Les PNJ et l'ambiance sont purement locaux.

## 7. Où en est le jeu (4 décembre 2026)

Fait et testé :
- **Carte du Trias** : 33 280 x 24 960 px (12 fois l'ancienne), deux mers, deux rivières, ponts sur les gués des sentiers principaux, falaises organiques, sentiers lissés.
- **Ambiance** : vent, eau vivante, jour et nuit (20 min), saisons sèche et humide, pluie, lumières.
- **Faune** : les 50 animaux de l'atlas, à une échelle proche du réel. Nageurs, animaux marins, volants, petits nocturnes, 5 espèces cachées.
- **Journal et labo** : observation, puis fiche complète par apprivoisement ou par analyse d'échantillon (énergie et durée, continue hors ligne, module requis pour les boss).
- **Peuples et quêtes** : 3 peuples avec campements, 9 PNJ, 9 quêtes, réputation avec rivalité, indices.
- **Base et économie** : soute du vaisseau, balise de renvoi, postes de travail, palissades et portails.
- **Équilibrage** : une seule formule pour les 50 espèces (`tools/build_trias_species.py`, depuis la taille et le régime). Boss 600 PV, au-dessus de tous les sauvages. Les grands carnivores (`SpeciesData.is_apex()` : agressifs, attaque 12 ou plus) sont plus lents qu'un joueur qui marche, même la nuit. Ils n'apparaissent pas à moins de 2500 px du vaisseau et sont au complet à partir de 7000 px (`apex_near_ship` dans `data/eras/trias.json`).
- **Se déplacer** :
  - course avec Maj : 140 au lieu de 90, environ 5 s d'endurance (barre jaune sous la vie) ;
  - monture : F près de son herbivore apprivoisé de 3 m ou plus (rôle MONTURE : Plateosaurus, Desmatosuchus, Placerias), vitesse 150, F pour descendre, désarçonné par un coup de 12 ou plus ;
  - pierres de passage : une par village et une près de l'arène. Elles s'activent quand on s'en approche. F près d'une pierre active, ou la console du vaisseau, permet de voyager (4 d'énergie, 3 s sans bouger). Elles sont sauvegardées par ère ;
  - ancre de retour (établi : 4 pierre, 2 fibre, 2 charbon) : T, 20 s sans bouger, annulé si on bouge ou si on est frappé, puis retour au vaisseau (5 d'énergie). Sans ancre, T ne fait rien : ce n'est plus une échappatoire.

Limites connues :
- **Création d'un monde** : la génération prend encore environ 24 s (une seule fois, derrière l'écran de chargement). Le client fige quelques secondes en recevant la carte.
- **Équilibrage** : la formule des espèces est posée mais pas encore jouée. Les valeurs (PV, vitesses, coûts d'énergie, rayon des grands carnivores) se règlent dans les JSON et dans le script de formule, à ajuster après les tests en jeu.
- **Sauvegardes** : celles d'avant la grande carte se rechargent sur une carte différente (une seule fois : la carte est ensuite enregistrée).
- **Identité des joueurs** : un serveur croit l'identifiant envoyé par le client. N'importe qui peut se faire passer pour un autre. Le mot de passe limite l'accès. Il faudra les tickets d'authentification Steam avant la sortie.
- **Export Steam du serveur** : pas encore de préréglage d'export. Le jeu démarre en serveur tout seul quand il est exporté avec l'option « serveur dédié » de Godot (fonction `dedicated_server`), mais ça n'a pas été essayé.
- **Rendu** :
  - les petits mammaliaformes (9 px) sont durs à repérer ;
  - les sprites reprennent les erreurs des illustrations de l'atlas.
- **Cahier de test** : il n'a pas de sections pour le journal, les peuples, les quêtes, le temps, la faune et la grande carte (ces cas sont dans les issues #81 à #130). La section « Carte du Trias générée » date de l'ancienne carte (9600 x 7200) : coordonnées `--spawn-at` à revoir.

Pistes suivantes évoquées : modules du vaisseau, animations du joueur et des dinos façon Necesse, ère jurassique (nouvel atlas, nouveau boss, évolution des Sauriens), équilibrage, génération de carte en arrière-plan.

## 8. Travailler à plusieurs conversations en parallèle

- Une branche par conversation (`git checkout -b sujet`), fusionnée dans `main` à la fin, tests verts.
- `world.gd`, `map_gen.gd` et `hud.gd` sont touchés par presque tout. Éviter que deux sessions les modifient en même temps, ou fusionner souvent.
- Le forfait Retro Diffusion est partagé : chaque session garde son propre plafond de séance.
- Mettre à jour ce fichier et `notes/journal.md` à la fin de chaque séance.

## 9. Carte [M] et touches

- Carte : image dessinée depuis la carte générée (`BiomeMap.map_image()`, une case = un pixel), vaisseau, campements, arène, repaires des mini-boss (gris une fois vaincus), avant-postes, pierres actives, joueurs.
- Brouillard (`Exploration`) : grille de carrés de 128 px, levée à 420 px autour de chaque joueur par l'hôte, envoyée aux clients, sauvegardée par ère (`explored`).
- Touches : `user://controls.cfg`, section `[keys]`, une ligne par action changée. Menu Pause → Touches pour les changer en jeu (`Controls`).

### Options, habillage, manette (chantier 10, 6 décembre 2026)

- Options : `Settings`, fichier `user://settings.cfg`, section `[options]`. Fenêtre `OptionsPanel` (Pause > Options et écran titre). Volumes sur les bus `Master`, `Musique`, `Effets`, `Ambiance` (créés au lancement s'ils manquent) : chaque son du chantier 09 doit choisir son bus.
- Habillage : `UiTheme.apply()` écrit les pièces de `assets/ui/` dans le thème par défaut de Godot. Pour changer les couleurs : modifier la palette de `tools/build_ui_theme.py`, le relancer, puis `godot --headless --import`. Ne pas remettre de `StyleBoxFlat` sur les fenêtres, sinon elles perdent l'habillage.
- Manette : liaisons dans `Controls.PAD_BUTTONS` et `Controls.PAD_AXES`. `Controls.pad_active` suit l'appareil utilisé. Avec la manette, la fenêtre ouverte prend le focus (`Hud._pad_focus`) et le joueur ne bouge plus. Les boutons du HUD sont en `FOCUS_NONE` au clavier : c'est voulu (Espace et les flèches servent au jeu). Test : `tests/pad_test.sh`.

### Langues (chantier 10, 6 décembre 2026)

- Le français est le texte source : on écrit le code et les JSON en français, comme avant. L'anglais est dans `locale/en.po` (la clé est le texte français).
- Godot traduit seul un Label ou un Button dont tout le texte est une clé. Pour un texte formaté : `Lang.t("Texte %d") % n`. Pour une donnée affichée (nom de quête, de peuple...) : `Lang.t(q["title"])`. `GameData.item_name()` renvoie déjà le nom traduit.
- Messages de l'hôte : `notify.rpc("Texte %s", [args])`. Le format et les arguments sont traduits chez chaque joueur (`Lang.fmt`).
- Après un ajout de texte : `python3 tools/i18n.py check` liste ce qui n'a pas d'anglais (le test `tests/i18n_test.sh` échoue tant qu'il en manque). Ajouter l'entrée dans `locale/en.po`. Un texte à ne pas traduire va dans `locale/ignore.txt` ; un mot seul que l'outil ne voit pas va dans `locale/extra.txt`.
- Langue : Options > Langue (`Settings` clé `langue`). Par défaut celle du système. Sans fenêtre (tests, serveur dédié) : français. `--lang=en` pour une capture en anglais.
- Limite : en coop, si l'hôte et un joueur n'ont pas la même langue, quelques noms (objets, raisons d'un refus) arrivent dans la langue de l'hôte.

## 10. Serveur dédié

- Lancement : `godot --headless --path . -- --server --data-dir=DOSSIER`. Sans `--data-dir`, la config est à côté de l'exécutable exporté, ou dans `user://` depuis l'éditeur.
- Le serveur n'a pas de joueur : toutes les places (`max_players`) sont pour les joueurs qui rejoignent.
- `server.cfg` (créé au premier lancement, section `[server]`) :
  - `port`, `world` (nom de la sauvegarde), `seed` (0 = au hasard, seulement à la création) ;
  - `password`, `max_players` ;
  - `pause_when_empty` : si vrai, tout s'arrête quand personne n'est connecté (horloge, labo, postes, faune). Le monde est sauvegardé au départ du dernier joueur et repart dès qu'un joueur se connecte ;
  - `autosave_minutes` ;
  - `map_mode` : `off`, `explored` (par défaut : brouillard levé par le groupe, partagé, sauvegardé par ère) ou `full`.
- Chaque valeur peut être donnée en ligne de commande et passe avant le fichier : `--port=24680 --password=abc --pause-when-empty=false`.
- Commandes : écrire une ligne dans `server_commands.txt`, dans le dossier de la config : `save`, `stop` (sauvegarde puis arrêt), `status`, `players`. Le fichier est lu chaque seconde, même en pause.
- Le journal de la console est horodaté.
- Docker (`docker/`) :
  - `compose.yaml` publie le port 24680/udp et met les données dans `docker/data` ;
  - `entrypoint.sh` écrit `stop` dans le fichier de commandes quand le conteneur reçoit l'ordre de s'arrêter, puis attend la sauvegarde. Testé hors Docker ;
  - l'image télécharge Godot 4.7.1 et lance le projet tel quel. Elle n'a pas encore été construite : la session cloud n'a pas accès à Docker Hub.
- Test : `tests/server_test.sh` (mauvais mot de passe refusé, bon mot de passe accepté, pause et reprise, horloge figée en pause, commandes `save` et `stop`, monde qui tourne quand la pause est désactivée).
