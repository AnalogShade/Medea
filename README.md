![Medea — Suture, Rempart et Vigie sur le parvis du sanatorium de Tskaltubo](docs/images/medea.jpg)

<p align="center">
  <strong>Un FPS tactique gratuit pour la communauté de <a href="https://louisconumerique.ca/">LouisCo Numérique</a></strong><br>
  <a href="#le-point-a">Le point A</a> · <a href="#les-quatre-rôles">Les quatre rôles</a> · <a href="#mode-pratique">Mode pratique</a> · <a href="#commandes">Commandes</a> · <a href="#le-projet">Le projet</a>
</p>

Sur le parvis du sanatorium de Tskaltubo, il reste sept mètres à parcourir jusqu’au point A. Rempart lève son bouclier. Suture a deux secondes pour le soigner. Pendant ce temps, qui surveille les escaliers ?

**Hors ligne**, joue sans compte en pratique, en duel, en 3 contre 3 ou en 15 contre 15 avec des robots. Le client Windows est jouable. Une version pour Mac Intel et Apple Silicon est en cours de test.

**Le service en ligne est en développement.** La connexion des membres au serveur de jeu reste à valider avant l’ouverture. L’inscription au site est gratuite.

## Le point A

| À la sortie du camp | À sept mètres du point A |
| :--- | :--- |
| ![Vue de Rempart au départ face au sanatorium](docs/images/parvis.webp) | ![Suture soigne Rempart derrière son bouclier](docs/images/point-a.webp) |
| Repère le marqueur **A** et choisis ton passage entre les conteneurs. | Entre dans le cercle avec ton équipe. La première à **100 points** gagne la manche. |

En **3 contre 3**, un seul adversaire dans le cercle suffit à bloquer le score. En **15 contre 15**, ton équipe continue à marquer plus lentement si elle compte au moins deux joueurs de plus que l’autre dans le cercle. En **duel**, il suffit de mettre ton adversaire à terre.

## Les quatre rôles

| Rôle | Équipement | À essayer en partie |
| :--- | :--- | :--- |
| **Suture** · Médecin · 125 PV | Carabine compacte et deux charges de ruée | Franchis 6 m pour rejoindre un allié, relève-le en 2 s, puis utilise ta seconde charge pour te mettre à couvert. |
| **Rempart** · Protection · 300 PV | Fusil de soutien et grenade à fragmentation | Ton bouclier personnel de 40 points absorbe 40 % des dégâts. Lève aussi le bouclier frontal de 250 points pour couvrir ton équipe pendant 5 s au maximum. |
| **Vigie** · DPS · 175 PV | Fusil à lunette et camouflage | Garde un ennemi dans ta lunette pendant 0,8 s pour le signaler. Profite de 5 s de camouflage pour changer d’angle. Tu redeviens visible 0,5 s avant de pouvoir tirer. |
| **Traverse** · Infiltration · 150 PV | Carabine silencieuse et couteau | Active les pas feutrés pendant 5 s ou franchis un obstacle bas. Dans le dos de ta cible, utilise **Corps à corps** et garde-la dans ta mire à moins de 1,45 m pendant 0,6 s. |

**En 3 contre 3**, chaque camp commence avec Suture, Rempart et Vigie. Si tu choisis Traverse, il remplace Vigie des deux côtés. En duel, le robot joue ton rôle par défaut. Clique sur **Adversaire en duel** pour en essayer un autre.

<details>
<summary><strong>Voir le menu de sélection et la fiche de Traverse</strong></summary>

![Menu de Medea avec les quatre rôles et le bouton Pratique sous Hors ligne](docs/images/menu.webp)

</details>

## Mode pratique

Dans le menu, choisis **Suture**, puis **Hors ligne → Pratique**. Tu as tout ton temps. Les trois ennemis ne ripostent pas et les cibles reviennent automatiquement. Il n’y a ni point à défendre ni fin de manche.

![Salle de pratique vue par Suture, avec l’allié blessé et le coffre à gauche, une cible au centre et deux au fond](docs/images/pratique.webp)

**Pour essayer le couteau**, choisis Traverse et contourne le Rempart à 10 m. Vise son dos. Quand « Égorger » apparaît, appuie sur **Corps à corps** (V par défaut). Si la cible se retourne, si tu perds le contact ou si tu subis des dégâts, la prise échoue. Une prise réussie met la cible à terre et permet à ses alliés de la relever selon les règles habituelles.

**Premier défi** — Depuis la ligne de départ, touche la cible à 10 m, suis celle qui se déplace sur la droite, puis vise la plus éloignée, au fond à gauche. Essaie ensuite de rendre 60 PV à ton allié.

| Soigner avec Suture | Faire le plein de munitions |
| :--- | :--- |
| ![Le soin a rendu 30 PV à l’allié, qui est maintenant à 70 PV](docs/images/soin.webp) | ![Coffre ouvert et lot de 30 munitions légères](docs/images/munitions.webp) |
| À gauche, vise l’allié à **40 PV** sans tirer. Maintiens **Capacité** pendant 2 secondes en le gardant en vue. Sa vie passe à 100 PV sur 175, puis revient à 40 PV pour le prochain essai. | Après quelques tirs, recharge et approche-toi du coffre à gauche. Appuie sur **Interagir / aider** pour l’ouvrir, puis une seconde fois pour prendre les munitions. |

Maintiens **Bilan** pour consulter tes résultats. Pour essayer un autre rôle, ouvre le menu avec **Échap**, choisis **Quitter la partie**, puis relance la pratique.

## Commandes

Les touches ci-dessous correspondent aux réglages par défaut sur clavier QWERTY. Le menu **Commandes** permet de les modifier. Les captures montrent une configuration personnalisée.

| Action | Touche | Action | Touche |
| :--- | :--- | :--- | :--- |
| Se déplacer | W A S D | Tirer / viser | Clic gauche / droit |
| Courir / s’accroupir | Ctrl (Option sur Mac) / Maj | Recharger | R |
| Sauter | Espace | Corps à corps | V |
| Capacité | Q | Capacité secondaire | G |
| Interagir / aider | E | Bilan | Tab |

## Le projet

Le dépôt contient le [jeu Godot](jeu), le [relais de connexion](en-ligne) et les [scripts du serveur dédié](serveur). Les modèles, les textures, les sons et la version jouable restent hors du dépôt. **Un clone du dépôt seul ne permet pas de lancer une partie complète.**

<details>
<summary><strong>Tester le code sans les ressources du jeu</strong></summary>

Depuis la racine du dépôt, lance le test des trajectoires de grenades avec Godot 4.6.1. La commande suppose que `godot` est dans ton chemin d’exécution.

```sh
godot --headless --path jeu --script res://tests/grenades.gd
```

Avec Node.js 24 et npm, teste le relais sur des comptes fictifs.

```sh
npm --prefix en-ligne ci
npm --prefix en-ligne test
```

Pour préparer une mise à jour, consulte le [guide de publication Git](docs/publication.md).

</details>

**Une idée ou un problème ?** [Ouvre un ticket](https://github.com/AnalogShade/Medea/issues) avec le mode, le rôle et les étapes pour reproduire le problème. Garde tes codes de connexion et tes renseignements de compte privés.

© 2026 LouisCo Numérique. La [licence](LICENSE) autorise le jeu gratuit, l’étude personnelle du code et l’exécution locale des tests dans les conditions prévues. La modification, la redistribution et l’exploitation commerciale restent soumises à autorisation.
