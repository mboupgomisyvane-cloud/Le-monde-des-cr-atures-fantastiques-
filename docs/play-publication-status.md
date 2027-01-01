# Google Play — préparation (1er janvier 2027)

Fiche créée dans Sync 30 Numérique : application 4975853526917392298.
Package conservé : org.godotengine.creatures.
Le titre français de la fiche en brouillon est « Créatures Fantastiques » (22 caractères).
La fiche française et les visuels sont enregistrés dans Play Console : icône 512×512, bannière 1024×500, huit captures de jeu (six captures réelles de test et deux captures utilisateur). Les autres textes sont dans play-store-listing.draft.json.

## Distribution
- APK direct 2.0.0 (versionCode 32) : CI validée, clé permanente ; aucune restriction d'achat.
- AAB interne 2.0.1 (versionCode 33) : candidat séparé, Godot 4.8, SDK 36, ARM64. Compilation et signature réussies (run GitHub Actions 53143829612, artefact `creatures-play-internal-candidate`, ID 18403332519). Base compressée : 30 171 790 octets ; pack install-time : 972 192 551 octets. L’archive CI mesure 1 003 009 123 octets. Le candidat doit encore être transféré et installé via un canal de test Play.
- Tests locaux : réception signée et restauration simulées, migration des sauvegardes, cinématiques débloquées, chapitres 1 à 4, chemin 8 → 9 → 10 et retours. Le test des scènes en mode headless a signalé un matériau nul et deux objets résiduels à la fermeture du test de migration ; vérifier les graphismes sur appareil.
- Ne pas publier le candidat interne en production tant que les tests Play réels ne sont pas validés.
- Achat unique non consommable : unlock_full_adventure, 1,99 € TTC en France. Le produit a été créé et activé dans Google Play Console ; la présence de BILLING a été reconnue après import du bundle 34. La clé publique RSA officielle de cette application a été récupérée depuis Monetization setup et intégrée sur la branche Play. Aucune clé privée en clair.
- Le candidat initial 2.0.1 est uniquement technique, achat désactivé. **Le candidat 2.0.2 (versionCode 34) a compilé avec succès** : clé publique Play réelle, signature permanente vérifiée, validation bundletool, manifeste et bibliothèques ELF 16 Kio réussies. Run 53146136098 (commit 8fa0fff1148637b4f88a333b06d80e9e1a4ed9e9) ; artefact brut `Creatures-Play-Internal-2.0.2-vc34.aab`, ID 18404139705, 1 003 011 112 octets, SHA-256 a1a05f8b582414f46453f99b3dce9007eaace824a80dd9d5069beb8ac1e7e0f8. Les essais locaux utilisent uniquement une clé artificielle. Le test Play de bout en bout, prix local, remboursement et restauration restent obligatoires.
- Le prix demandé par le propriétaire est 1,99 € TTC en France, achat unique mondial, conversions locales Google Play. Ne pas facturer de nouveau les joueurs déjà titulaires du droit. Détails et neuf libellés de produit dans `play-one-time-product.draft.json`.
- Le canal Google Play ne comporte pas le mécanisme de mise à jour APK directe.
- Candidat 2.0.3 (versionCode 35) : accès d'évaluation Google approuvé par le propriétaire. Code privé à forte entropie, vérifié uniquement par son empreinte SHA-256 ; accès réutilisable limité à la session, distinct du reçu Play, sans modification des prix ni de l'achat public. Tests locaux du code valide/invalide, session, isolation de la facturation et lancement du menu réussis. L'AAB doit encore être compilé, signé, importé et essayé en conditions Play.

## Restant avant examen Google
- Le bundle 2.0.2 (34) a été accepté par Play Console, associé au brouillon de test fermé et enregistré avec les notes françaises. La console affiche API min 24, cible 36, arm64-v8a. Aucun déploiement, aucun pays de test ni testeur activés ; le test réel reste à effectuer.
- Produit `unlock_full_adventure` / `full-adventure-buy` actif, achat unique Buy, quantité multiple désactivée, 174 pays/régions, prix France 1,99 € TTC vérifié. Conversions locales conservées. Tester le cycle de paiement et la restauration sur Google Play.
- Intégrer/valider neuf langues DANS LE JEU, pas seulement la fiche : français, anglais, espagnol, japonais, chinois, coréen, portugais, allemand, arabe (RTL).
- Vérifier tablette, manette et Android TV/Google TV. La distribution TV reste désactivée sur le candidat tant que navigation D-pad et qualité TV n'ont pas été validées.
- Les déclarations sans publicité et application non gouvernementale ont été enregistrées. Les visuels requis de la fiche ont été importés et enregistrés ; compléter la politique de confidentialité (brouillon `privacy-policy.draft.md`), les données, la catégorie, l’âge, l’IARC, l’accès évaluateur et les déclarations sur données réelles.
- Soumettre seulement après validation du propriétaire et des contrôles ci-dessus.
