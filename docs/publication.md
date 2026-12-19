# Publier une mise à jour de Medea

Pour les personnes autorisées à publier sur `AnalogShade/Medea`. Les commandes s’exécutent à la racine du dépôt. Elles mettent à jour le code et la documentation sur GitHub. Le déploiement du relais et du serveur de jeu est une opération distincte.

## 1. Comparer les branches

```sh
git fetch origin
git status -sb
git log --oneline --left-right main...origin/main
```

Vérifie que tu es sur `main`. Si la branche est seulement en retard, mets ton travail local à l’abri avant de lancer `git pull --ff-only origin main`. En cas de divergence, examine les deux historiques avant de les réunir. Évite tout envoi forcé sur la branche partagée.

## 2. Séparer les fichiers publics et les données privées

| Composant | Dans Git | À garder hors du dépôt |
| :--- | :--- | :--- |
| Godot | Scripts, identifiants `.uid`, scènes du projet, préréglages d’export relus | Identifiants d’export, clés de signature, ressources de production et exécutables |
| Relais | Code, configuration publique de Wrangler, verrou npm, comptes fictifs des tests | Fichiers d’environnement, jetons Cloudflare, clés privilégiées Supabase, cookies et billets de connexion |
| Serveur | Scripts d’installation, configuration générique du service | Clé TLS, accès SSH, données des membres, sauvegardes, journaux et captures réseau |
| Présentation | Captures vérifiées dans `docs/images/` | Codes de jumelage, identifiants de compte et notifications personnelles visibles à l’écran |

Garde les secrets côté serveur, hors du client exporté. Le [fichier d’exclusion](../.gitignore) filtre les chemins non suivis. Il ne protège ni les fichiers déjà suivis ni les valeurs copiées dans le code. [Fonctionnement de gitignore](https://git-scm.com/docs/gitignore/fr)

```sh
git check-ignore -v serveur/server.key en-ligne/.dev.vars jeu/.godot/export_credentials.cfg
git ls-files -ci --exclude-standard
```

La première commande doit afficher une règle pour chaque exemple. La seconde doit rester vide. Si un fichier privé est déjà suivi, vérifie son historique avant de poursuivre.

## 3. Relire et tester

Exemple pour une modification de la fiche. Adapte la liste aux chemins relus. Ouvre aussi chaque image avant de la publier.

```sh
git add -- README.md docs/images/medea.jpg
git diff --cached --stat
git diff --cached --check
git diff --cached
gitleaks git --pre-commit --staged --redact
```

La dernière commande utilise [Gitleaks](https://github.com/gitleaks/gitleaks) installé localement. En cas d’alerte, arrête la publication et examine le fichier. Pour retirer un fichier de la sélection sans perdre sa copie locale, utilise `git restore --staged -- chemin`.

Lance les [tests disponibles depuis un clone](../README.md#le-projet). Avec les ressources de production locales, vérifie aussi la pratique et le combat. Le test réseau utilise un serveur local, des comptes fictifs et un certificat temporaire. Il nécessite les dépendances npm, Python avec `cryptography` et le chemin de l’exécutable Godot.

```sh
godot --headless --path jeu --script res://tests/pratique.gd
godot --headless --path jeu --script res://tests/melee.gd
node en-ligne/integration.cjs godot
```

### Tester le menu et préparer le client macOS

Avec les ressources locales et les modèles d’export de Godot 4.6.1, lance le test graphique, puis crée l’archive universelle pour Intel et Apple Silicon.

```sh
godot --headless --path jeu --import
godot --path jeu --fixed-fps 60 --script res://tests/menu.gd -- visuel
godot --headless --path jeu --export-release macOS
```

Le test doit afficher `MENU erreurs 0`. Le préréglage produit `Medea-macOS.zip` à la racine. Ajoute le guide adapté au Mac et les licences à côté de `Medea.app` sans modifier le contenu signé de l’application. Le préréglage utilise la [signature ad hoc de Godot](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_for_macos.html). Cette version de test ne bénéficie pas de la notarisation Apple.

Sur un Mac, décompresse l’archive et vérifie le binaire et la signature depuis le dossier obtenu.

```sh
lipo -archs Medea.app/Contents/MacOS/Medea
codesign --verify --deep --strict --verbose=2 Medea.app
```

Vérifie la présence de `arm64` et de `x86_64`. Ouvre l’application, choisis un rôle et lance **Pratique**. Essaie le tir en courant avec **Option** et le clic gauche, puis le clic droit pour viser. Vérifie le retour au menu avec **Échap** et le lancement d’un duel.

## 4. Publier et vérifier

```sh
git commit -m "Actualiser la présentation de Medea"
git fetch origin
git status -sb
gitleaks git --redact --log-opts="origin/main..HEAD"
```

Si l’analyse est propre et que la branche locale est uniquement en avance, envoie les commits.

```sh
git push origin main
git rev-parse HEAD
git ls-remote origin refs/heads/main
git status -sb
```

Les deux identifiants doivent être identiques. Vérifie enfin les images et les liens sur [la page GitHub](https://github.com/AnalogShade/Medea).

## Si un secret a déjà été partagé

Révoque le secret exposé, remplace-le auprès des services concernés et vérifie les accès récents. Supprimer le fichier du dernier commit laisse les versions antérieures accessibles. Suis la [procédure GitHub de traitement d’une fuite](https://docs.github.com/en/code-security/tutorials/remediate-leaked-secrets/remediating-a-leaked-secret) avant toute intervention sur l’historique partagé.
