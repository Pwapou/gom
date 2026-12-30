<img src="docs/icon.png" width="92" alt="Ourson à la mandarine">

# gom

[English](README.md) · Français · [한국어](README.ko.md)

**Gardez votre Mac éveillé le temps d’une tâche.** `gom` se loge dans la barre des menus et indique *pourquoi* le Mac reste éveillé — sans dépendance externe, sous App Sandbox stricte, en Objective-C pur. Interface en français, anglais et coréen, selon la langue de macOS.

[Site](https://pwapou.github.io/gom/fr/) · [Versions](https://github.com/Pwapou/gom/releases) · [Changelog](CHANGELOG.md) · [Architecture](ARCHITECTURE.md) · [Sécurité](SECURITY.md) · [Contribuer](CONTRIBUTING.md)

![Panneau de gom, actif grâce à Finder](docs/panel.png)

## Pourquoi gom ?

| | gom | `caffeinate` | Utilitaires complets |
| --- | --- | --- | --- |
| **Empreinte** | Objective-C pur, zéro dépendance, DMG universel ~380 Ko | CLI intégré | Souvent 15–50+ Mo |
| **Sandbox et vie privée** | App Sandbox + Hardened Runtime, zéro réseau, signaux Terminal opt-in | CLI uniquement | Souvent hors sandbox / scan des processus |
| **Clarté** | Affiche la cause exacte du maintien en éveil | Terminal uniquement | Variable |
| **Automatismes** | Applications ouvertes, tâches Terminal (`gom-run`), téléchargements, minuteries, alimentation | Options en ligne de commande | Plus riches (plages horaires, profils) |
| **Licence** | CC0 1.0 (domaine public) | Propriétaire | Propriétaire / mixte |

## Installation et premier lancement

macOS 13 ou ultérieur (**binaire universel : Apple Silicon et Intel**). Sans certificat Developer ID configuré, les paquets sont signés localement, sans notarisation Apple. Si macOS refuse une copie téléchargée, compilez le code sur votre Mac. Ne désactivez pas Gatekeeper.

Après téléchargement de `gom.dmg` et de `SHA256SUMS` depuis la même version, vérifiez les deux fichiers dans leur dossier avec `shasum -a 256 -c SHA256SUMS`. Quittez toute version précédente, ouvrez le DMG et glissez gom dans Applications. Lancez gom depuis Applications.

Au premier lancement, gom empêche la veille automatique sans limite. Le maintien de l’écran est facultatif. **Option + clic** inverse l’état. Le clic droit ouvre toujours le panneau. Une session minutée peut être prolongée de 15 minutes. L’anneau autour de l’ours indique le temps restant.

Sur les MacBook avec encoche caméra, la position de l’icône déplacée avec **⌘ + glisser** est mémorisée. Si la barre des menus est pleine et masque l’icône derrière l’encoche, gom ouvre automatiquement une fenêtre de contrôle — également accessible à tout moment en relançant gom depuis Applications ou Spotlight.

### Installer avec Homebrew

Le dépôt sert aussi de tap tiers. Vérifiez le [cask](Casks/gom.rb) avant installation. Si gom est déjà dans Applications, évitez une seconde installation.

```sh
brew tap pwapou/gom https://github.com/Pwapou/gom.git
brew install --cask pwapou/gom/gom
```

Le cask installe aussi `gom-run`. L’alias ci-dessous est alors inutile. Homebrew vérifie la somme SHA-256 de `gom.zip`, qui contient la même application que le DMG. Pour mettre à jour une installation Homebrew, quittez gom puis lancez `brew upgrade --cask pwapou/gom/gom`.

### Compiler depuis les sources

Sur un Mac avec les outils de développement Apple et Python 3, lancez ces commandes depuis la racine du dépôt.

```sh
sh work/test.sh
sh work/build.sh
sh work/disk.sh
sh work/verify.sh
open outputs
```

Par défaut, `build.sh` et `disk.sh` ne remplacent pas un paquet existant dans `outputs/` ; passez `GOM_OVERWRITE=1` pour écraser une compilation précédente. Pour signer et notariser avec un certificat Developer ID, définissez `GOM_SIGN_IDENTITY` puis utilisez `sh work/notarize.sh` (voir [ARCHITECTURE.md](ARCHITECTURE.md)). Pour mesurer la consommation d’une instance ouverte, utilisez `sh work/bench.sh`.

## Régler les automatismes

![Onglet Automatismes avec une application et un processus de démonstration](docs/settings.png)

Dans **Réglages → Automatismes**, cochez une catégorie et ajoutez vos règles. Les règles actives s’affichent en liste et peuvent être retirées avec le bouton **Retirer** ou la touche Suppr. Chaque catégorie peut être désactivée sans effacer sa liste. Les exemples ci-dessus ne sont pas préconfigurés.

- **Applications ouvertes** suit les identifiants des applications choisies, même en arrière-plan. Une fenêtre fermée ne suffit pas si l’application est toujours ouverte. Évitez Finder qui reste généralement ouvert.
- **Processus en cours** nécessite le petit outil facultatif `gom-run` décrit ci-dessous. Le nom de l’exécutable est sensible à la casse.
- **Téléchargements**, dans Général, utilise un dossier autorisé en lecture seule. Les éléments `.crdownload`, `.part`, `.opdownload` et `.download` modifiés dans les deux dernières minutes indiquent une activité probable. Un transfert lent, interrompu ou sans extension reconnue peut échapper à la détection.

La première règle active remplace le maintien manuel illimité. Une seule correspondance suffit. Un arrêt manuel ou la fin d’une minuterie suspend la détection jusqu’à ce que toutes les activités aient cessé. Les restrictions d’alimentation priment : elles annulent toute session manuelle en cours, tandis que les automatismes reprennent dès que l’alimentation redevient conforme. Le maintien de l’écran se désactive à la fin de la session.

### Utiliser gom-run dans le Terminal

L’application n’énumère pas les processus du Terminal. Pour signaler uniquement vos tâches, initialisez le dossier local privé et définissez cet alias dans votre session de terminal.

```sh
alias gom-run='/Applications/gom.app/Contents/Resources/gom-run'
gom-run --init
```

Dans Automatismes, cliquez sur **Connecter gom-jobs…**, choisissez le dossier `gom-jobs` de votre dossier personnel, ajoutez `python3` puis cochez **Processus en cours**. Choisissez ensuite un des modes suivants.

```sh
# Une commande précise
gom-run python3 mon_script.py

# Ou toutes les instances de ce nom pour votre utilisateur, jusqu’à Ctrl+C
gom-run --watch python3
```

Le mode surveillance utilise le nom exact rapporté par `pgrep`, qui peut différer du nom de la commande. Il doit rester lancé. L’alias est à redéfinir dans un nouveau terminal. Les tâches très courtes peuvent finir entre deux contrôles. Un signal périmé est ignoré après 18 secondes, au prochain contrôle, et `gom-run` purge automatiquement au démarrage les marqueurs et dossiers abandonnés depuis plus de 60 secondes. Le dossier contient des marqueurs locaux temporaires, sans arguments de commande. Pour une veille bloquée dès la première seconde, commencez une minuterie manuelle.

## Projet

[Architecture et limites](ARCHITECTURE.md) · [Tests macOS](https://github.com/Pwapou/gom/actions) · [Signaler un problème](https://github.com/Pwapou/gom/issues)

Le code, la documentation et les illustrations sont placés sous [CC0 1.0 universel](LICENSE).
