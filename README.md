![Medea — Suture, Rempart et Vigie sur le parvis du sanatorium de Tskaltubo](docs/images/medea.jpg)

<p align="center">
  <strong>Un FPS tactique gratuit pour la communauté de <a href="https://louisconumerique.ca/">LouisCo Numérique</a></strong><br>
  <a href="#le-point-a">Le point A</a> · <a href="#les-trois-rôles">Les trois rôles</a> · <a href="#mode-pratique">Mode pratique</a> · <a href="#commandes">Commandes</a> · <a href="#le-projet">Le projet</a>
</p>

Sur le parvis du sanatorium de Tskaltubo, il reste sept mètres à parcourir jusqu’au point A. Rempart lève son bouclier. Suture a deux secondes pour le soigner. Pendant ce temps, qui surveille les escaliers ?

**Hors ligne sur Windows**, joue sans compte en pratique, en duel, en 3 contre 3 ou en 15 contre 15 avec des robots. **Le service en ligne est en développement.** La connexion des membres au serveur de jeu reste à valider avant l’ouverture. L’inscription au site est gratuite.

## Le point A

| À la sortie du camp | À sept mètres du point A |
| :--- | :--- |
| ![Vue de Rempart au départ, entre deux conteneurs bleus face au sanatorium](docs/images/parvis.webp) | ![Suture soigne Rempart derrière son bouclier pendant qu’un fumigène couvre la droite](docs/images/point-a.webp) |
| Repère le marqueur **A** et choisis ton passage entre les conteneurs. | Entre dans le cercle avec ton équipe. La première à **100 points** gagne la manche. |

En **3 contre 3**, un seul adversaire dans le cercle suffit à bloquer le score. En **15 contre 15**, ton équipe continue à marquer plus lentement si elle compte au moins deux joueurs de plus que l’autre dans le cercle. En **duel**, il suffit de mettre ton adversaire à terre.

## Les trois rôles

| Rôle | Équipement | À essayer en partie |
| :--- | :--- | :--- |
| **Suture** · Médecin | Carabine compacte et fumigène | Masque une ligne de tir, puis relève un allié en 2 secondes. En duel, tu peux te rendre jusqu’à 30 PV. |
| **Rempart** · Protection | Fusil de soutien et grenade à fragmentation | Avance devant ton équipe. Ton bouclier absorbe jusqu’à 250 points de dégâts pendant 5 secondes. Range-le pour tirer. |
| **Vigie** · Reconnaissance | Fusil à lunette et détecteur | Garde un ennemi dans ta lunette pendant 0,8 seconde pour le signaler. Utilise le repli pour changer de poste. |

<details>
<summary><strong>Voir le menu de sélection et la fiche de Suture</strong></summary>

![Menu de Medea avec les trois rôles et le bouton Pratique sous Hors ligne](docs/images/menu.webp)

</details>

## Mode pratique

Dans le menu, choisis **Suture**, puis **Hors ligne → Pratique**. Tu as tout ton temps. Les trois ennemis ne ripostent pas et les cibles reviennent automatiquement. Il n’y a ni point à défendre ni fin de manche.

![Salle de pratique vue par Suture, avec l’allié blessé et le coffre à gauche, une cible au centre et deux au fond](docs/images/pratique.webp)

**Premier défi** — Depuis la ligne de départ, touche la cible à 10 m, suis celle qui se déplace sur la droite, puis vise la plus éloignée, au fond à gauche. Essaie ensuite de rendre 60 PV à ton allié.

| Soigner avec Suture | Faire le plein de munitions |
| :--- | :--- |
| ![Le soin a rendu 30 PV à l’allié, qui est maintenant à 70 PV](docs/images/soin.webp) | ![Coffre ouvert et lot de 30 munitions légères](docs/images/munitions.webp) |
| À gauche, vise l’allié à **40 PV** sans tirer. Maintiens **Capacité** pendant 2 secondes en le gardant en vue. Il retrouve ses 100 PV, puis revient à 40 PV pour le prochain essai. | Après quelques tirs, recharge et approche-toi du coffre à gauche. Appuie sur **Interagir / aider** pour l’ouvrir, puis une seconde fois pour prendre les munitions. |

Maintiens **Bilan** pour consulter tes résultats. Pour essayer un autre rôle, ouvre le menu avec **Échap**, choisis **Quitter la partie**, puis relance la pratique.

## Commandes

Les touches ci-dessous correspondent aux réglages par défaut sur clavier QWERTY. Le menu **Commandes** permet de les modifier. Les captures montrent une configuration personnalisée.

| Action | Touche | Action | Touche |
| :--- | :--- | :--- | :--- |
| Se déplacer | W A S D | Tirer / viser | Clic gauche / droit |
| Courir / s’accroupir | Ctrl / Maj | Recharger | R |
| Sauter | Espace | Corps à corps | V |
| Capacité | Q | Grenade | G |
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
