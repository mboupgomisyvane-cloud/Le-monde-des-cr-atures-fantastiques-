# Le monde des créatures fantastiques

Jeu d'aventure 3D de Yvane, prévu en 50 chapitres.

## Chapitre 1 — La forêt des murmures
Exploration, Eldrin, champignons lumineux, chat doré, Loup des ténèbres et portail de sortie. L'accueil utilise la maquette de Yvane et les réglages permettent de vérifier les mises à jour.

## Télécharger
Les APK Android ARM64 signés sont publiés dans [Releases](https://github.com/mboupgomisyvane-cloud/Le-monde-des-cr-atures-fantastiques-/releases/latest).

## Développement
Ouvrir le projet dans Godot 4. Les cinq GLB du chapitre 1 sont dans assets/glb. Clavier : ZQSD / WASD ou flèches, souris pour tourner, espace pour sauter, Maj pour sprinter, Ctrl pour fléchir, E pour interagir. Sur mobile : joystick analogique en bas à gauche ; saut jaune, sprint rouge et flexion violette en bas à droite. Le bouton vert contextuel permet d’interagir manuellement à proximité. Le glissement libre oriente la caméra.

## Versions et signature
Pour toute publication suivante, augmenter **version/code**, **version/name** dans export_presets.cfg et **application/config/version** dans project.godot. Maintenir le même identifiant Android. L'APK est signé en CI avec la clé permanente conservée dans un secret du dépôt. Ne jamais déposer la clé de signature dans GitHub ni changer de clé. Le prototype initial utilisait une clé de test temporaire ; les versions signées avec la nouvelle clé permanente sont compatibles entre elles.

### Version 1.1.2
- Cinq commandes: joystick, saut, sprint, flexion et interaction verte contextuelle.
- La boussole est orientée selon la caméra, avec la cible et sa distance; HUD à fond sombre contrasté.
- Le chat doré peut être apprivoisé et suit le héros; cette progression est enregistrée.
- Téléchargement APK via Android DownloadManager (pont Java compilé par CI), vérification de taille, empreinte, package, version et signature. L'installateur reçoit une URI content:// du DownloadManager. Le navigateur constitue une solution de secours. La confirmation Android reste nécessaire.
