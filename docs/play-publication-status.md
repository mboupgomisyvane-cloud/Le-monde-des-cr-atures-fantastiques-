# Google Play — préparation (1er janvier 2027)

Fiche créée dans Sync 30 Numérique : application 4975853526917392298.
Package conservé : org.godotengine.creatures.
Le titre français de la fiche en brouillon est « Créatures Fantastiques » (22 caractères).
La fiche française est enregistrée ; les autres textes sont dans play-store-listing.draft.json.

## Distribution
- APK direct 2.0.0 (versionCode 32) : CI validée, clé permanente ; aucune restriction d'achat.
- AAB interne 2.0.1 (versionCode 33) : candidat séparé, Godot 4.8, SDK 36, ARM64. Compilation et signature réussies (run GitHub Actions 53143829612, artefact `creatures-play-internal-candidate`, ID 18403332519). Base compressée : 30 171 790 octets ; pack install-time : 972 192 551 octets. L’archive CI mesure 1 003 009 123 octets. Le candidat doit encore être transféré et installé via un canal de test Play.
- Tests locaux : réception signée et restauration simulées, migration des sauvegardes, cinématiques débloquées, chapitres 1 à 4, chemin 8 → 9 → 10 et retours. Le test des scènes en mode headless a signalé un matériau nul et deux objets résiduels à la fermeture du test de migration ; vérifier les graphismes sur appareil.
- Ne pas publier le candidat interne en production tant que les tests Play réels ne sont pas validés.
- Achat unique non consommable : unlock_full_adventure, 1,99 € TTC en France. Le produit doit être créé et activé dans Google Play Console, et la variable du dépôt PLAY_BILLING_PUBLIC_KEY doit contenir la clé publique de licence de cette application. Aucune clé privée en clair.
- Le candidat bloque les achats si la clé publique est absente, et vérifie les reçus RSA signés avant déblocage. Les essais locaux utilisent uniquement une clé artificielle. Le test Play de bout en bout, prix local, remboursement et restauration restent obligatoires.
- Le canal Google Play ne comporte pas le mécanisme de mise à jour APK directe.

## Restant avant examen Google
- La vérification JAR, la correspondance de la clé permanente, la présence ARM64 et la taille préliminaire des modules ont réussi. Restent le manifeste, les bibliothèques 16 Ko, la validation bundletool et l’installation interne réelle.
- Ajouter le vrai produit d'achat et la clé publique, valider le cycle de paiement et restauration sur Google Play.
- Intégrer/valider neuf langues DANS LE JEU, pas seulement la fiche : français, anglais, espagnol, japonais, chinois, coréen, portugais, allemand, arabe (RTL).
- Vérifier tablette, manette et Android TV/Google TV. La distribution TV reste désactivée sur le candidat tant que navigation D-pad et qualité TV n'ont pas été validées.
- Importer icône, bannière et captures authentiques ; compléter la politique de confidentialité (brouillon `privacy-policy.draft.md`), les données, la catégorie, l’âge, l’IARC, l’accès évaluateur et les déclarations sur données réelles.
- Soumettre seulement après validation du propriétaire et des contrôles ci-dessus.
