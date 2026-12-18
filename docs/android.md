# Version Android

État au 18/12 : l'export Android de Godot 4.4.1 produit un APK de test installable à la main
(hors Play Store). Le Play Store demande un paquet AAB, préparé ci-dessous mais pas encore produit.

## Ce qui est réglé

- `export_presets.cfg`, préréglage « Android » : identifiant `com.aubedesages.jeu`, version 0.1
  (code 1), arm64-v8a + armeabi-v7a (téléphones 64 et 32 bits), plein écran immersif, toutes
  tailles d'écran, signé.
- `project.godot` : orientation paysage par capteur (`window/handheld/orientation=4`), rendu
  Compatibilité (OpenGL ES 3), textures ETC2/ASTC, icône `assets/ui/icone_app.png`.
- Icône adaptative (le téléphone la découpe en rond, carré ou goutte) : fond et premier plan à
  part, dessinés par `outils/assets_icone.py` à partir du sprite du feu de la tribu.
- Touche retour : `config/quit_on_go_back=false` ; `hud._notification` ferme la fenêtre ouverte
  ou ouvre les Réglages (tuile Quitter), comme Échap sur PC. La partie est sauvée quand
  l'application passe en arrière-plan (`partie._notification`, `NOTIFICATION_APPLICATION_PAUSED`).
- Contrôles au doigt déjà présents (joystick à l'écran, toucher un objet, pincement pour zoomer).

## Produire l'APK de test

Outils (session cloud, sans accès à dl.google.com) :

1. Godot 4.4.1 et ses modèles d'export depuis les versions GitHub de Godot
   (`~/.local/share/godot/export_templates/4.4.1.stable/android_*.apk`).
2. `apt-get install apksigner zipalign adb`, puis un SDK minimal que Godot accepte :
   `/opt/android-sdk/platform-tools/adb`, `/opt/android-sdk/build-tools/35.0.0/{apksigner,zipalign}`
   (liens vers /usr/bin) et un `cmdline-tools/latest/bin/sdkmanager` factice.
3. Réglages de l'éditeur (`~/.config/godot/editor_settings-4.4.tres`) :
   `export/android/android_sdk_path`, `java_sdk_path`, `debug_keystore` (+ utilisateur/mot de passe).
4. Export signé avec la clé de test (jamais dans le dépôt) :

```
GODOT_ANDROID_KEYSTORE_RELEASE_PATH=…/aube-test.keystore \
GODOT_ANDROID_KEYSTORE_RELEASE_USER=aube GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=… \
godot --headless --path . --export-release "Android" build/android/LAubeDesAges.apk
```

L'APK et la clé de test sont rangés dans le dossier partagé du projet, `builds/android/`.
À chaque nouvel APK : augmenter `version/code` (entier) et `version/name`.

## Pour le Play Store (à faire, demande des actions d'Axel)

1. **Compte développeur Google Play** : 25 $ une seule fois, pièce d'identité. C'est une dépense :
   seul Axel peut décider de la faire.
2. **Test fermé obligatoire** pour un compte personnel récent : au moins 12 testeurs inscrits
   pendant 14 jours d'affilée avant de pouvoir publier en production.
3. **Paquet AAB** (le Play Store n'accepte plus d'APK pour une nouvelle appli) : il faut
   l'export « Gradle » de Godot, donc le vrai SDK Android (dl.google.com, non autorisé dans
   l'environnement cloud aujourd'hui) ou un export fait sur le PC d'Axel avec Android Studio.
   Le build Gradle permet aussi de viser le niveau d'API Android demandé par Google en 2026
   (l'APK actuel vise l'API 35, celle du modèle de Godot 4.4.1).
4. **Clé d'envoi** définitive : créée une fois, gardée par Axel (Google garde la clé de
   signature finale via « Play App Signing », la clé d'envoi peut être remplacée si perdue).
5. **Fiche** : icône 512x512, image de présentation 1024x500, au moins 2 captures en paysage,
   description courte et longue, classification du contenu (questionnaire), règles de
   confidentialité (une page web, même si le jeu ne collecte rien), déclaration « sécurité des
   données ».
