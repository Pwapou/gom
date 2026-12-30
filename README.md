<img src="docs/icon.png" width="92" alt="Ourson à la mandarine">

# gom

**Gardez votre Mac éveillé le temps d’une tâche.** gom se loge dans la barre des menus et indique pourquoi le Mac reste éveillé. Interface en français, anglais et coréen, selon la langue de macOS.

[Site](https://pwapou.github.io/gom/) · [Versions et sommes de contrôle](https://github.com/Pwapou/gom/releases) · [Sécurité](SECURITY.md) · [Feuille de route](ROADMAP.md)

![Panneau de gom, actif grâce à Finder](docs/panel.png)

## Installation et premier lancement

macOS 13 ou ultérieur. Les DMG publiés visent les Mac Apple Silicon. Ils sont signés localement, sans notarisation Apple. Si macOS refuse une copie téléchargée, compilez le code sur votre Mac. Ne désactivez pas Gatekeeper.

Après téléchargement de `gom.dmg` et de `SHA256SUMS` depuis la même version, vérifiez les deux fichiers dans leur dossier avec `shasum -a 256 -c SHA256SUMS`. Quittez toute version précédente, ouvrez le DMG et glissez gom dans Applications. Lancez gom depuis Applications.

Au premier lancement, gom empêche la veille automatique sans limite. Le maintien de l’écran est facultatif. **Option + clic** inverse l’état. Le clic droit ouvre toujours le panneau. Une session minutée peut être prolongée de 15 minutes. L’anneau autour de l’ours indique le temps restant.

### Installer avec Homebrew

Le dépôt sert aussi de tap tiers. Vérifiez le [cask](Casks/gom.rb) avant installation. Si gom est déjà dans Applications, évitez une seconde installation.

```sh
brew tap pwapou/gom https://github.com/Pwapou/gom.git
brew install --cask pwapou/gom/gom
```

Le cask installe aussi `gom-run`. L’alias ci-dessous est alors inutile. Le même DMG signé localement est utilisé.

### Compiler depuis les sources

Sur un Mac avec les outils de développement Apple et Python 3, lancez ces commandes depuis la racine du dépôt.

```sh
sh work/test.sh
sh work/build.sh
sh work/disk.sh
sh work/verify.sh
open outputs
```

Le script ne remplace pas un paquet existant. Déplacez les anciens fichiers du dossier outputs avant de recommencer. Pour mesurer la consommation d’une instance ouverte, utilisez `sh work/bench.sh`.

## Régler les automatismes

![Onglet Automatismes avec une application et un processus de démonstration](docs/settings.png)

Dans **Réglages → Automatismes**, cochez une catégorie et ajoutez vos règles. Chaque catégorie peut être désactivée sans effacer sa liste. Les exemples ci-dessus ne sont pas préconfigurés.

- **Applications ouvertes** suit les identifiants des applications choisies, même en arrière-plan. Une fenêtre fermée ne suffit pas si l’application est toujours ouverte. Évitez Finder qui reste généralement ouvert.
- **Processus en cours** nécessite le petit outil facultatif gom-run décrit ci-dessous. Le nom de l’exécutable est sensible à la casse.
- **Téléchargements**, dans Général, utilise un dossier autorisé en lecture seule. Les éléments .crdownload, .part, .opdownload et .download modifiés dans les deux dernières minutes indiquent une activité probable. Un transfert lent, interrompu ou sans extension reconnue peut échapper à la détection.

La première règle active remplace le maintien manuel illimité. Une seule correspondance suffit. Un arrêt manuel ou la fin d’une minuterie suspend la détection jusqu’à ce que toutes les activités aient cessé. Les restrictions d’alimentation priment sur les règles. Le maintien de l’écran se désactive à la fin de la session.

### Utiliser gom-run dans le Terminal

L’application n’énumère pas les processus du Terminal. Pour signaler uniquement vos tâches, initialisez le dossier local privé et définissez cet alias dans votre session de terminal.

```sh
alias gom-run='/Applications/gom.app/Contents/Resources/gom-run'
gom-run --init
```

Dans Automatismes, cliquez sur **Connecter gom-jobs…**, choisissez le dossier gom-jobs de votre dossier personnel, ajoutez `python3` puis cochez **Processus en cours**. Choisissez ensuite un des modes suivants.

```sh
# Une commande précise
gom-run python3 mon_script.py

# Ou toutes les instances de ce nom pour votre utilisateur, jusqu’à Ctrl+C
gom-run --watch python3
```

Le mode surveillance utilise le nom exact rapporté par pgrep, qui peut différer du nom de la commande. Il doit rester lancé. L’alias est à redéfinir dans un nouveau terminal. Les tâches très courtes peuvent finir entre deux contrôles. Un signal périmé est ignoré après 18 secondes, au prochain contrôle. Le dossier contient des marqueurs locaux temporaires, sans arguments de commande. Pour une veille bloquée dès la première seconde, commencez une minuterie manuelle.

## Projet

[Architecture et limites](ARCHITECTURE.md) · [Tests macOS](https://github.com/Pwapou/gom/actions) · [Signaler un problème](https://github.com/Pwapou/gom/issues)

Le code, la documentation et les illustrations sont placés sous [CC0 1.0 universel](LICENSE).
