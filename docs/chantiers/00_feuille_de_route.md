# Feuille de route : organisation du développement

Le jeu est découpé en 13 chantiers. **Une conversation par chantier**, dans le projet claude.ai. On avance un élément à la fois.

## Les chantiers

| N° | Chantier | Fiche |
| --- | --- | --- |
| 01 | Carte et monde | `claude/chantiers/01_carte-monde.md` |
| 02 | Faune et IA | `claude/chantiers/02_faune-ia.md` |
| 03 | Journal et labo | `claude/chantiers/03_journal-labo.md` |
| 04 | Peuples, quêtes et histoire | `claude/chantiers/04_peuples-quetes-histoire.md` |
| 05 | Survie, artisanat, combat et déplacements | `claude/chantiers/05_survie-craft-combat.md` |
| 06 | Vaisseau et base | `claude/chantiers/06_vaisseau-base.md` |
| 07 | Progression et équilibrage | `claude/chantiers/07_progression-equilibrage.md` |
| 08 | Graphismes et animations | `claude/chantiers/08_graphismes-animations.md` |
| 09 | Son et musique | `claude/chantiers/09_son-musique.md` |
| 10 | Interface | `claude/chantiers/10_interface.md` |
| 11 | Multijoueur, serveur et Steam | `claude/chantiers/11_multijoueur-serveur-steam.md` |
| 12 | Ères suivantes | `claude/chantiers/12_eres-suivantes.md` |
| 13 | Outillage et tests (transverse) | `claude/chantiers/13_outillage-tests.md` |

## Ordre proposé

1. **Valider l'existant** (Mido, en jeu) : les 178 cartes de test. Les KO deviennent des tâches dans le chantier concerné.
2. **07 Progression et équilibrage** : écrire la boucle du Trias. Elle décide de l'ordre des chantiers 05, 06, 03 et 04.
3. **05 Survie, artisanat, combat** (tiers bois, pierre, cuivre, fer ; faim), puis **06 Vaisseau et base** (modules), **04 Peuples, quêtes et histoire**, **03 Journal et labo**, **02 Faune et IA** (élites, mini-boss, boss de faction). Ordre décidé le 2026-12-05 à partir de la boucle du chantier 07.
4. **08 Graphismes et animations**, **09 Son et musique**, **10 Interface**.
5. **11 Multijoueur, serveur et Steam**, puis **12 Ères suivantes**.
6. **13 Outillage et tests** : au fil de l'eau.

Les chantiers 01 (carte) et 02 (faune) ont été très avancés le 3 et le 4 décembre. Ils attendent surtout les retours des tests.

## Règles de travail

- **Une conversation = un chantier.** Si un sujet d'un autre chantier apparaît, il est noté dans la fiche de ce chantier, pas traité sur place.
- **Une branche git par conversation** : `chantier/NN-nom`. Fusion dans `main` à la fin, tous les tests verts. `world.gd`, `map_gen.gd` et `hud.gd` sont partagés : fusionner souvent.
- **Début de conversation** : lire la fiche, proposer la prochaine tâche.
- **Fin de conversation** : mettre à jour la fiche (Fait, À faire, Décisions), l'état des lieux si besoin, et la passation.
- **Décisions** : chaque choix validé par Mido est noté dans la section Décisions de la fiche, avec sa date.
- **Tâches** : une issue GitHub par tâche, et nulle part ailleurs. Les fiches gardent le périmètre, les questions et les décisions. Une issue fermée = fait.
- **Suivi** (mis en place le 2026-12-05) :
  - Jalons : J1 Trias jouable, J2 Trias présentable, J3 Prêt pour Steam, J4 Jurassique. Chaque issue est dans un jalon.
  - Labels de rôle : `dev` (codable sans Mido), `décision` (attend un choix de Mido), `test:auto` (Codex en headless), `test:humain` (Mido), `bloqué` (attend une autre issue).
  - Priorité : `P1` (dans les 2 semaines), `P2` (ensuite), sans label = plus tard.
  - Test OK : on ferme la carte. Codex ferme lui-même les cartes `test:auto` qu'il valide, avec un commentaire. Test KO : commentaire et issue `dev` liée, la carte reste ouverte jusqu'au correctif.
  - Fin de conversation de chantier : fermer les issues faites, créer celles qui naissent des décisions.
- **Tests** : chaque fonction livrée donne des cartes de test en jeu (label `test`).
- **ChatGPT** (connecteur claude.ai) : sert à challenger une décision de conception, relire un plan, ou vérifier un raisonnement. Son avis est un second regard, pas une décision : il est présenté à Mido avec les points d'accord et de désaccord.

## Liens

- Jalons (avancement) : https://github.com/Mido509/dino-survival/milestones
- Ce qui attend Mido : https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22d%C3%A9cision%22
- Code : https://github.com/Mido509/dino-survival
- Tableau des tests : https://github.com/users/Mido509/projects/1/views/2
- Tableau du développement : https://github.com/users/Mido509/projects/3 (« Développement - Dino Survival » : toute issue avec le label `dev` y entre seule, en « Todo » ; #179 à #218 au départ)
- État des lieux : `claude/etat_des_lieux.md`. Passation technique : `claude/passation.md`. Concept : `claude/concept_biologiste.md`.
