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


### Version 1.2.0 — Deux mondes
- Chapitre 1 : forêt de 288 × 496 m, chemin de départ à portail d'environ 460 m, cinq sauvetages, Eldrin et deux champignons, Loup des ténèbres.
- Chapitre 2 : rivière de 640 m avec pont antique longitudinal continu de 620 m, cinq belvédères accessibles, cascades, rochers, grottes visuelles et faune. Fée, trois orbes facultatives, crabe à libérer et boss requin.
- Sauvetage unique : 100 XP, un niveau tous les 200 XP, augmentation modérée des PV, vitesse et force. Les deux sentinelles par chapitre sont facultatives et suivent le niveau.
- Portail original à énergie animée : la traversée physique entraîne la transition réelle. Le troisième chapitre n’est pas construit ; sa porte termine la version actuelle.
- Les 18 GLB de faune et de décor sont réutilisables tout au long du jeu. Végétation statique instanciée par zones et LOD pour Android ; animations et trajectoires locales pour les animaux. 
- Les cinq fichiers utilisateur (tortue, serpent, baleine, crabe et requin) sont à importer dans assets/glb sous leurs noms d'origine ; en leur absence, des modèles provisoires stylisés permettent de tester le parcours. Le héros, Eldrin, chat et boss1 conservent leurs GLB existants.
- La compatibilité avec la sauvegarde v1.1.2 est assurée : sauvetage du chat et quête préservés, position réinitialisée à l'entrée de la nouvelle carte.
- Les tests Godot vérifient les commandes, les sauvetages, les XP sans doublon, les quêtes, le pont continu, les portails et les sauvegardes. L'export Android signé dépend de la CI GitHub.
