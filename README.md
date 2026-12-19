# Medea

**Medea est un jeu de tir multijoueur gratuit pour la communauté de [LouisCo Numérique](https://louisconumerique.ca/).** L’inscription au site est gratuite. Dès l’ouverture du service en ligne, les membres pourront accéder directement au jeu depuis le site avec leur compte, sans abonnement payant.

Le projet est en développement. Il reste à valider la connexion des membres sur le serveur de jeu avant d’ouvrir les parties en ligne.

## Une partie à Medea

Sur le parvis du sanatorium de Tskaltubo, deux équipes se disputent le point A. Choisis ton rôle pour aider ton équipe à prendre la place et à la garder.

- **Suture** soigne ses coéquipiers et déploie un écran de fumée.
- **Rempart** avance derrière son bouclier pour protéger ses alliés.
- **Vigie** observe les flancs et signale les positions ennemies.

Le mode en ligne est prévu pour deux équipes de 15. Les robots occupent les places libres. Dans la version Windows, tu peux aussi t’entraîner hors ligne sans compte, en duel, en 3 contre 3 ou en 15 contre 15.

## Embarque dans l’aventure

Tu as une idée pour une prochaine partie ou tu as repéré un problème ? [Ouvre une discussion dans les tickets du projet](https://github.com/AnalogShade/Medea/issues). Pour un problème en jeu, indique le mode, ton rôle et ce qui s’est passé. Garde tes codes de connexion et tes renseignements de compte privés.

## Code et droits

Le code est public pour que chacun puisse suivre le développement et comprendre le fonctionnement du jeu. **Medea est gratuit et reste protégé par le droit d’auteur.** La [licence](LICENSE) permet l’étude personnelle du code et l’exécution locale des tests. Elle réserve notamment les droits de modification, de redistribution et d’exploitation commerciale.

Le dépôt contient le [projet Godot](jeu), le [relais de connexion](en-ligne) et les [scripts du serveur dédié](serveur). Les modèles 3D, les textures, les sons et les versions jouables restent hors du dépôt. Le code seul ne permet donc pas de lancer une partie complète.

## Essais locaux

Deux tests fonctionnent sans les ressources du jeu, sans compte membre et sans serveur distant. Lance les commandes depuis la racine du dépôt.

Pour vérifier les trajectoires des trois types de grenades avec Godot 4.6.1, utilise la commande suivante avec `godot` dans ton chemin d’exécution.

```sh
godot --headless --path jeu --script res://tests/grenades.gd
```

Pour tester le relais avec des comptes fictifs, utilise Node.js 24 et npm.

```sh
cd en-ligne
npm ci
npm test
```
