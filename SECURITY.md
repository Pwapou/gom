# Sécurité de gom

Signalez un problème de sécurité via [le formulaire privé GitHub](https://github.com/Pwapou/gom/security/advisories/new). Ne joignez ni secret, ni liste de processus, ni fichier personnel. Précisez la version de macOS, la version de gom et les conditions du problème.

## Limites de confiance

- L’application est compilée avec App Sandbox et Hardened Runtime. Les autorisations de fichiers concernent les emplacements choisis en lecture seule et leurs signets. Aucun accès réseau demandé.
- Une règle d’application compare un identifiant de bundle fourni par macOS. Ce signal sert au confort et ne prouve pas l’identité de l’éditeur.
- Le script facultatif `gom-run` s’exécute depuis le Terminal avec les droits de votre utilisateur, hors sandbox. Il ne fonctionne pas en service permanent. Le mode surveillance utilise le nom exact et l’UID, sans inspecter les arguments. Le mode commande exécute la commande que vous lui fournissez. Ne lancez que vos propres commandes de confiance.
- Une application locale pouvant écrire dans le dossier des signaux peut simuler une activité. gom lit les dates de modification et ne lance aucun contenu de ce dossier. Déconnectez-le pour révoquer la surveillance.
- Le maintien en éveil peut augmenter la consommation. Il ne désactive ni le verrouillage ni la mise en veille demandée manuellement.

## Publication

Les demandes de fusion n’ont qu’un accès en lecture. Seul le travail de publication d’une étiquette de version peut écrire dans les Releases. Les paquets sont signés localement, sans notarisation. Le SHA-256 vérifie les octets du téléchargement et ne remplace pas une signature d’éditeur.
