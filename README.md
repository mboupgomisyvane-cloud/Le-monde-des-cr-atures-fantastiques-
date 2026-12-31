# Le monde des créatures fantastiques

## Version 2.0.0 · Android 32 · 31 décembre 2026

- Chapitre 3 : montée à cheval sur le côté en 0,94 s et descente sécurisée en 0,78 s ; selle asservie au dos animé, appuis mains/pieds par IK, genoux orientés, posture au pas, au trot, au galop et au saut. Si le GLB d'origine ne possède pas de harnachement nommé, selle, étriers et rênes (si os tête détecté) sont ajoutés sans modifier son fichier.
- Chapitre 9 : suppression de l'ancien traîneau en cubes ; `assets/ch9/CHK-Traineau-Noel-v1.0.glb` original (1 389 580 octets, cinq animations), présent dans l'exploration, le plan initial et le départ après la quête des cadeaux. Les lutins montent sur le châssis animé, le traîneau décolle et freine ; le contrôle de John revient ensuite.
- Recette : `tests/rider_pose.gd`, `tests/ch3_horse_ch5_quest.gd`, `tests/sleigh_glb.gd`, plus les tests existants de progression, sauvegardes, cinématiques et signature. Le test du cavalier exige le cheval original en CI ; la version locale utilisant un proxy est uniquement réservée aux contrôles de pose.
- Identifiant Android et certificat permanent inchangés ; versionCode 32.

## Version de test 1.7.0 · Android 29 · 31 décembre 2026

Depuis la cour du château, marche dans le portail ouvert ou touche **Portail**. Le jeu accepte les sauvegardes 1.6.8 déjà marquées comme terminées. Le passage est conditionné par la victoire sur le boss, les trois bonbons sont facultatifs. Les retours entre mondes restent possibles.

- Dans l’usine du Père Noël, délivre les cinq créatures et affronte l’ours en peluche. Les trois cadeaux permettent d’assister au départ du traîneau.
- Dans le sanctuaire de cristal, aide Sélian à réunir trois éclats d’aurore pour te protéger au début de chaque combat. Le dragon ouvre la voie vers les deux formes du Tisseur. Après la victoire, reviens au portail pour revoir la fin.
- Le prologue en seize plans et les introductions et conclusions sont intégrés aux scènes 3D. Les voix et sous-titres se règlent pendant les dialogues. Les 90 enregistrements français supplémentaires complètent les 92 d’origine. La synthèse vocale de l’appareil sert de secours.
- La sauvegarde des sept premiers mondes reste le registre des XP. Les trois dernières zones utilisent des fichiers indépendants. Démarrer une nouvelle partie confirmée archive les sauvegardes des trois dernières zones.

### Préparer une copie de travail

Exécuter `python3 tools/prepare_assets.py` puis `python3 tools/prepare_ch8_assets.py` avant d’ouvrir le projet. Le second script vérifie et installe aussi les 17 modèles des deux derniers chapitres et les 90 voix. La CI utilise Godot 4.4.1. Les essais locaux utilisent Godot 4.8 avec le moteur de rendu Compatibility.

Exécuter `godot --headless --editor --import --path .` puis `XDG_DATA_HOME=$(mktemp -d) godot --headless --audio-driver Dummy --fixed-fps 60 --path . --script res://tests/ch8_walk.gd`. Répéter avec un répertoire neuf pour ch9_walk, ch10_walk, late_travel, late_voice et ch10_campaign. Aucun test ne doit utiliser un profil de joueur.

La branche de test produit un APK ARM64 signé en artefact sans publier de version stable.


Jeu d'aventure 3D de Yvane, composé de 10 chapitres prévus exactement.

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

### Version 1.2.1 — Faune libre, double guidage et gardiens
- Toutes les créatures libérées (ainsi que le crabe) ont une IA locale : territoire indépendant, choix de destinations, repos, observation, recherche de nourriture, fuite si le héros court trop près. Le chat ne suit plus le héros. Les modèles animés sélectionnent les mouvements existants ; les modèles non riggés utilisent une animation simple.
- Les animaux aquatiques restent dans leur côté de rivière ; pingouin et crabe restent sur le pont. Évitement local des obstacles au sol, sans navmesh coûteux.
- Deux boussoles simultanées : la principale indique le prochain gardien, captif, boss ou portail ; la violette indique le donneur de quête, le prochain objet, le retour à Eldrin ou le crabe. Distance, nom et marqueur violet dans le monde.
- Un gardien obligatoire pour chaque captif (10 au total) : difficulté progressive, poursuite courte, libération verrouillée tant qu'il est vivant. Les gardiens vaincus sont sauvegardés ; les anciens sauvetages ne sont pas annulés. Les deux sentinelles ordinaires restent facultatives par chapitre.

### Version 1.2.2 — Originaux GLB, gardiens humains, attaque et caméra
- Les cinq fichiers d'origine du chapitre 2 ont été transférés directement depuis CHK : tortue, serpent, baleine, crabe et requin. Les sources restent dans assets/glb. Avant l'import Godot 4.4.1, exécuter `python3 tools/prepare_assets.py` dans une copie de travail (g++ requis) pour décoder EXT_meshopt_compression sans perte. La CI le fait automatiquement.
- Trois nouveaux GLB humains originaux (gardien forestier, garde de rivière et capitaine), six clips chacun. Tous les gardiens et sentinelles ordinaires sont humains, les deux boss fantastiques sont conservés.
- Six commandes : joystick, saut, sprint, flexion, interaction verte et attaque orange. L'attaque ne sélectionne que les ennemis proches, et ne déclenche jamais une quête ni un sauvetage. Clavier F = attaque.
- Glisser sur une zone libre de l'écran tourne la caméra horizontalement et verticalement, indépendamment du joystick et des boutons. Les six commandes et la caméra peuvent être utilisées simultanément avec plusieurs doigts.
- Les tests CI exigent désormais les cinq originaux aquatiques chargés avec leurs animations.


### Version 1.2.3 — Visibilité des quatre animaux aquatiques
- Hippopotame, tortue, serpent et baleine originaux : présentation sur les belvédères du pont, avant sauvetage, au-dessus du niveau du pont. Géométrie normalisée dans un parent indépendant des pistes d’animation ; dimensions adaptées au belvédère sans changer le GLB source.
- Après libération, ils vivent librement dans des zones proches, à la surface de l’eau. Les rambardes des belvédères sont ajourées avec collision continue ; les modèles et leurs animations restent visibles à proximité.
- La CI vérifie aussi le rendu des quatre originaux, avant et après sauvetage : comparaison de pixels avec/sans le modèle dans la même scène, sans modifier la caméra. Huit images de vérification sont jointes à la version. Le test doit réussir avant l’export signé.
- Le comportement autonome, le pont, la progression, les gardiens, les quêtes, la caméra tactile et les anciennes sauvegardes sont préservés.

## Version 1.3.0 — Chapitre 3

- Village abandonné, forêt hantée, vaste cimetière et château reliés dans un monde semi-ouvert.
- Cinq créatures originales fournies par Yvane, cinq gardiens humains, boss du château (nom définitif réservé à Yvane).
- Les âmes perdues : fantôme mystérieux, trois âmes à récupérer, retour au PNJ, mission facultative propre au chapitre.
- Portail du chapitre 2 vers le chapitre 3, sauvegarde 1.2.3 terminée migrée sans perte des créatures ni de l'XP. Le chapitre 4 reste à construire.
- Dix chapitres au total, chaque chapitre avec son univers, ses défis et son boss ; la machine de téléportation interchapitres est prévue pour une étape suivante.

## Version 1.3.1 — Cimetière secret
- Nouveau cimetière hanté facultatif, derrière le côté sud-est du cimetière principal (chapitre 3), sans nouveau marqueur ni modification de la quête des trois âmes. Portail ouvert, collisions des murs et tombes, lanternes animées.
- Trois modèles animés préparés pour le futur chapitre 4 : renard runique, cerf de cristal, caméléon enchanté. Cinq animations chacun. Le chapitre 4 n’est pas encore ouvert.
- Les quatre GLB Meshopt sont stockés sous 10 Mo et décodés sans perte à l’import. Le test secret_cemetery vérifie les collisions, le chemin et les animations.

## Version 1.4.0 — La cité magique (chapitre 4)
- Carte semi-ouverte de 288 × 520 m : place centrale et fontaine animée, marché et boutiques accessibles, quartier résidentiel, quartier des tours et château avec cour de combat ouverte.
- Les cinq animaux validés par Yvane : chien angélique, paon enchanté, renard runique, cerf de cristal, caméléon enchanté. GLB originaux animés, humains comme gardiens.
- Mission secondaire **Les plans disparus** : l’architecte lance la quête ; trois plans indépendants issus du GLB fourni (un sur la place, un au marché, un près des tours), retour à l’architecte ; +100 XP. Interactions avec fontaine, marché, quartiers et château.
- Transition jouable depuis le chapitre 3. Sauvegardes des versions antérieures et progression conservées ; quatre chapitres jouables sur dix.
- Le modèle véritable de l’architecte existe dans le gestionnaire CHK ; en attendant son import, un PNJ animé provisoire assure la mission. Le gardien de combat du château est également provisoire : identité et GLB définitifs à valider par Yvane.
- Architecture instanciée avec collisions structurelles et sol pavé ; les nouveaux GLB compressés restent sous 25 Mo et sont décodés sans modification des données avant import Godot.
- Test automatisé des quatre chapitres, de la mission des trois plans, des cinq sauvetages, de la victoire et de la sauvegarde ; preuve visuelle des 5 modèles, 3 objets et 5 districts en CI.

## Portails persistants et circulation de la cité
- Les mondes déjà déverrouillés sont accessibles à nouveau par les portes physiques : retour à l’entrée des chapitres 2, 3 et 4, puis retour vers l’avant par la porte du boss vaincu. La progression, les animaux libérés, les gardiens vaincus, l’expérience et les quêtes sont mémorisés par monde (schéma 3, même fichier de sauvegarde).
- Après le chapitre 4, « Continuer à explorer » laisse les portails utilisables. Aucune entrée anticipée dans le chapitre 5, encore non construit.
- Migration des anciennes sauvegardes : le chapitre courant et les sauvetages globaux restent conservés ; les anciens états de quêtes facultatives qui n’étaient pas enregistrés ne déclenchent pas une éventuelle récompense XP en double.
- Quatre voitures originales circulent sur les avenues du chapitre 4 uniquement. Elles roulent, tournent et freinent devant le héros ; circulation ambiante conservée. Une cinquième voiture violette et dorée, réservée au héros, est garée près de l’entrée de la cité.
- Rat guerrier : intégration automatique du GLB exact `assets/glb/rat guerrier boss du CH4 anime-compresse.glb` lorsqu’il est présent. Tant que le transfert depuis CHK n’a pas abouti, l’ancien gardien provisoire demeure explicitement identifié.

## Version 1.4.2 — Voiture personnelle
- Approcher puis CONDUIRE (E sur clavier). Joystick/ZQSD/flèches : accélérer, reculer, tourner ; FREIN (espace/Ctrl), BOOST (Maj), SORTIR (E), après arrêt. Caméra suiveuse, roues animées, collisions, vitesse affichée. Les quatre voitures autonomes cèdent aussi devant la voiture du joueur.
- Stationnement persistant dans le chapitre 4; retour à pied après rechargement. Portails, combats et interactions de quête à pied. Aucun véhicule ajouté aux autres chapitres. Sauvegardes antérieures et signature Android conservées.

## Version 1.4.3 — Le Rat guerrier
- GLB original transféré depuis CHK : `assets/glb/rat guerrier boss du CH4 anime-compresse.glb` (13 929 564 octets, 76 clips). Décodage Meshopt sans perte avant import ; taille d'affichage 3,4 m. Remplace le gardien provisoire du château.
- Le boss regarde le héros, marche vers lui, se met en garde puis attaque au corps à corps sans interruption prématurée du clip. Les cinq sauvetages, les PV, les portes et les sauvegardes restent inchangés.
- Import du véritable architecte toujours en attente. Versions précédentes et signature permanente conservées. Vérification du modèle et de ses animations obligatoire avant publication.

### Version 1.4.5 — Chapitre 5 : le désert mystique
- Cinquième monde jouable depuis le portail de la cité magique, y compris les sauvegardes 1.4.4 déjà terminées.
- Cinq modèles originaux optimisés : dromadaire mystique, lion des sables, scorpion de braise, renard à neuf queues du désert et phénix solaire. Chaque animal possède son propre gardien humain, puis reprend une vie indépendante après sa libération.
- Scarabée original animé de 1,66 Mo : deux attaques, défense, déplacement, aura ; accès au combat après cinq libérations et victoire nécessaire pour finir le chapitre.
- Portail retour vers la cité, conservation de l'XP et des états des mondes. Le chapitre 6 demeure verrouillé.
- La quête secondaire du chapitre 5 n'est pas activée : le PNJ exact est dans CHK, sa mission et ses conditions restent à confirmer par Yvane. Aucun scénario définitif inventé.
- Tests : progression réelle depuis une sauvegarde 1.4.4, cinq sauvetages, combat du Scarabée, fin du chapitre, retour et pixels des six GLB sur la scène jouable.


### Version 1.4.6 — Monture personnelle et quête du désert

- Chapitre 3 : le cheval animé fourni par Yvane est une monture réservée au héros, distincte des cinq créatures à libérer. Monter/descendre, joystick, frein/galop et sauvegarde de la position. Portails uniquement à pied.
- Chapitre 5 : guide original animé, clé magique originale et mission secondaire facultative complète, flèche dédiée, retour au guide et récompense unique de 100 XP.
- Version Android 17 ; signature permanente et format de sauvegarde conservés.
- Publication conditionnée aux tests automatiques de la monture et de la quête, en plus de la suite existante.


### Version 1.4.7 — Des mondes vivants

- 45 GLB d’ambiance originaux : 16 humains, 29 animaux/insectes/créatures, 10 espèces de flore adaptées. Forêt, rivière, village hanté, cité magique, désert ; aucune créature supplémentaire à sauver.
- Habitants autonomes (promenade, travail, conversation, salutation), petits animaux terrestres, aquatiques et volants avec territoires propres et réaction à proximité du héros. Collisions des humains, végétation souple réactive au passage.
- Peuplement réparti par zones ; maximum cinq humains et 24 nouveaux animaux actifs près du joueur, chargement échelonné. Les textures des humains sont optimisées pour le mobile ; géométrie, squelettes et animations des GLB originaux préservés.
- Pas de modification des objectifs, des sauvegardes, de la monture ni du guide ; version Android 18, même signature permanente.
- Test automatique des cinq biomes, des 45 GLB, de la flore, des animations, des déplacements et du déchargement à distance avant export signé.


### Version 1.5.0 — Le domaine des dieux

Chapitre 6 : cinq créatures originales, Théon, quatre reliques animées, gardiens humains, boss divin, cinq nouveaux GLB de décor instanciés 24 fois. Six cours progressives, temples doriques et palais, statues de marbre, îles flottantes et massifs montagneux. Voir docs/CH6-preversion.md et tools/CH6-decor-registre.json.

### Version 1.6.0 — La gare gigantesque

Le chapitre 7 suit Le domaine des dieux. Le portail du sommet reste accessible aux parties déjà terminées en 1.5.0. Les quais abritent cinq créatures protégées par des gardes humains. Le lynx, le bison, la loutre, la mante et le blaireau doivent être libérés pour affronter le rhinocéros de la rotonde. Un cercle rouge annonce son attaque au sol.

Le levier perdu est une mission facultative. Parler au conducteur près de l'Express, récupérer l'unique levier dans l'atelier ouest et le rapporter pour recevoir 140 XP une seule fois. L'Express démarre après le geste du conducteur. Les cinq autres trains restent garés. La sauvegarde distingue la collecte de la remise et conserve la mise en circulation de l'Express.

Les huit sources animées sont dans `assets/glb/CH7-*`. Le registre dans `tools/CH7-registre-optimisation.json` contient les empreintes des fichiers. Exécuter `python3 tools/prepare_assets.py` dans une copie de travail fraîche avant l'import Godot, comme dans la compilation Android. Le test `tests/chapter7_gare.gd` couvre la progression et les rechargements. Le test `tests/visual_chapter7.gd` produit dix images en jeu.

### Version 1.6.1 — Cinématiques et train du quai 2

Après la remise du levier au conducteur, le train rouge du quai 2 circule en sens inverse de l’Express. Les quatre autres trains restent garés. Une partie qui avait déjà validé la mission en 1.6.0 active les deux trains dès son chargement.

Les sept chapitres ont une ouverture à la première visite, une scène au premier dialogue de mission, des échanges entre le héros et chaque animal libéré et un bilan au portail. Ce bilan distingue la quête facultative accomplie de la quête laissée en attente. L’action Revoir sur un portail de sortie déjà terminé permet de revoir ce bilan. Passer rend les commandes sans perdre la progression.

Les plans sont calculés dans la scène 3D. Le jeu inclut trois bruitages et appelle la synthèse vocale de Godot en français. Si le téléphone ne propose aucune voix française utilisable, le texte reste visible. Le bouton des voix mémorise le choix du joueur. Pour jouer hors connexion avec la voix, télécharger une voix française hors connexion dans les réglages de synthèse vocale Android.

Les tests de régression historiques isolent les commandes avec CHK_SKIP_FILMS=1. Les tests de cinématiques activent le parcours normal et utilisent une sauvegarde indépendante. Le contrôle visuel du chapitre 7 produit onze images de la gare et trois images de cinématiques.


### Version 1.6.2 — Voix françaises intégrées

Le jeu incorpore 92 dialogues français enregistrés, au format Ogg Vorbis mono, dont 21 répliques d’ouverture, 28 de bilan (y compris les variantes selon la mission secondaire), 35 remerciements, 5 réponses du héros et 3 répliques du départ en gare. La synthèse vocale reste utilisée pour les rendez-vous de quête. Le pack réparti dans les fichiers `tools/dialogues-fr.part-*` et le registre SHA-256 sont vérifiés et déployés dans `assets/dialogues` par `tools/prepare_assets.py`. Le test `tests/qa_audio.gd` vérifie le décodage de chaque fichier, les 19 transitions du chapitre 7, le mode muet et la reprise.

### Version 1.6.3 — Finition des plans cinématiques

Pose du héros sur le sol devant le portail et caméra depuis le côté accessible pour le bilan. Retour à la position exacte du joueur à la fin de la scène. Fragments du sceau translucides, éclairage réduit et orientation trois-quarts du premier plan de libération. Les 92 voix et leur pack restent inchangés.


### Version 1.6.4 — Héros Yvane V4 et prologue

Le GLB original Hero-Yvane-V4-Open3D.glb remplace le héros des sept chapitres et de leurs cinématiques. Les clips natifs, dont les variantes de repos, la course et les poses équestres, restent pilotés par les commandes du jeu. Le nouveau prologue de Yvane est lancé uniquement pour une nouvelle partie ; Continuer préserve les sauvegardes. Sous-titres français et synthèse vocale si disponible. La clé permanente, le package Android et la mise à jour automatique restent inchangés.

### Version 1.6.5 — Royaume des Bonbons (aperçu jouable)

Les cinq créatures animées et le pâtissier originaux de Yvane, trois bonbons et seize décors sont intégrés dans une carte jouable accessible dans le menu et au terme du chapitre 7. Le héros V4 utilise les contrôles existants. Cinq gardiens humains réutilisent le GLB déjà intégré au jeu ; la libération des créatures et la mission secondaire ont une sauvegarde indépendante. La mission des trois bonbons a une sauvegarde indépendante ; le boss du chapitre et le passage au monde 9 restent à définir. Aucun progrès des chapitres 1 à 7 n’est modifié.


### Version 1.6.6 — Refonte visuelle et garde-robe par chapitre

- Huit tenues basées sur le visuel validé : vestes forestière, aquatique, manteau sombre, uniforme urbain, tenue désertique avec écharpe, armure dorée, veste gare et blouson bordeaux. Deux profils distincts réservés aux chapitres 9 et 10 ; aucun chapitre supplémentaire débloqué.
- Projection de la référence sur l'avant des vêtements, avec matériaux détaillés sur les côtés et le dos, pièces de manche adaptées au rig, accessoires à l'échelle. Visage reconstruit V4, 57 os, clips, hitbox et sauvegardes préservés.
- Changement à chaque apparition du joueur, y compris chargement d'une sauvegarde, retour par portail et aperçu CH8. Le prologue conserve la tenue originale avant le premier chapitre.
- Éclairage, brouillard et palette propres aux huit mondes, ombres rééquilibrées, nouveaux détails de sol, eau animée et matériaux PBR partagés, filtrage anisotrope des GLB et finition du HUD. Le moteur Compatibility et les limites de visibilité des décors restent conservés pour Android.
- Tests locaux Godot 4.8 : 10 profils, 57 os, face originale, animations et retour ; 8 palettes, matériaux partagés et surfaces ; 25 GLB, 6 acteurs, quête et sauvegarde CH8. La CI Android conserve la clé, l'identifiant et toutes ses vérifications historiques.

### Version 1.6.7 — John et le chapitre 8 complet
- John est le nom officiel du héros; le GLB et sa tenue bordeaux/blanche du chapitre 8 sont conservés.
- Boss original fourni par le créateur (76 clips, 33 os), rendu compatible Godot sans modifier les maillages, textures, armature ni clips.
- Combat en deux phases, 18 PV, attaques annoncées et zones d'impact esquivables. Les cinq sauvetages déverrouillent le combat. Les trois bonbons restent une mission secondaire.
- Portail et écran de réussite après victoire. Le chapitre 9 n'est pas encore implémenté.
- Sauvegarde précédente compatible : état des sauvetages, de la mission et de la victoire. Depuis la fin du chapitre 7, le bouton Continuer reprend le chapitre 8.
- Le test CH8 couvre les cinq sauvetages, la mission, les deux phases, l'attaque du boss, la victoire, le portail et la restauration.
