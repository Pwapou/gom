# Fonctionnement de gom 4

L’application est écrite en Objective-C avec AppKit et IOKit. Le script de construction crée les ressources graphiques avec CoreGraphics. Il signe le paquet en mode ad hoc avec la sandbox et le runtime renforcé.

| Composant | Responsabilité |
| --- | --- |
| work/gom.m | Cycle de vie, panneau, assertions système et écran, tests compilés avec GOM_TEST |
| work/Automation.inc et Automation.h | Choix des applications, signaux locaux, catégories indépendantes |
| work/Engine.inc | Arbitrage entre actions manuelles, automatismes et alimentation |
| work/Rules.h | Alimentation, raccourcis et activité de téléchargement |
| work/Interface.inc et Panel.h | Anneau, animation, prolongation et dessin |
| work/Settings.inc et *.lproj | Réglages, durée et traductions |
| bin/gom-run | Outil facultatif exécuté dans le Terminal |

## Priorités

Une session utilisateur inactive ou une restriction d’alimentation bloque la demande de maintien en éveil. Sinon, une demande manuelle prime puis les applications ouvertes, les processus signalés et les transferts. Le panneau affiche une seule cause. Les applications sont réévaluées au lancement et à la fermeture, ainsi que toutes les dix secondes. Les lectures des marqueurs et des téléchargements sont asynchrones. Le moteur rejette les résultats reçus pour une configuration devenue obsolète.

Pour une durée finie, gom programme une minuterie locale et demande à macOS de libérer l’assertion à l’échéance. Quitter gom libère les assertions. Les préférences et compteurs sont locaux. Les dossiers sélectionnés sont conservés sous forme de signets de sécurité. Retirer un dossier supprime ce signet.

## Maintenance

Tester sur macOS avec les scripts du README. Les demandes de fusion et la branche main déclenchent les vérifications. Une étiquette v suivie de la version de Info.plist déclenche la publication après vérification. Vérifier la somme du DMG publié avant de mettre à jour le cask Homebrew. Ne jamais publier de clé privée, d’identifiants Apple ou de dossier de données utilisateur.
