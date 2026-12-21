# Phase 0 : mise en place (guide clic par clic)

> Suis les étapes dans l'ordre. À la fin de chaque étape marquée 🛑, reviens dans Claude Code et dis « étape X faite » (ou colle le message d'erreur).
> Les libellés exacts des menus peuvent légèrement varier selon la version d'Xcode : si un nom ne correspond pas, cherche le plus proche ou envoie-moi une capture.

---

## Étape 1 : installer Xcode 🛑

Constat : Xcode n'est **pas installé** sur le Mac (seuls les « Command Line Tools » sont présents).

1. Ouvre l'**App Store** du Mac, cherche **Xcode**, clique **Obtenir / Installer** (≈ 10 à 15 Go, compte 30 min à 1 h).
2. Lance Xcode une première fois. Accepte la licence. Dans la fenêtre « Select the platforms you want to develop for », coche **iOS** et **watchOS**, puis **Download & Install**.
   - Si la fenêtre n'apparaît pas : menu **Xcode > Settings… > Components**, puis télécharge **iOS 27** et **watchOS 27**.
3. Ouvre l'app **Terminal** (pas Claude Code, car il faut ton mot de passe) et tape :
   ```bash
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   ```
   Entre ton mot de passe du Mac (rien ne s'affiche quand tu tapes, c'est normal).
   → Ça me permet de compiler et lancer les tests en ligne de commande depuis Claude Code.

## Étape 2 : connecter ton compte Apple à Xcode 🛑

1. Xcode > **Settings…** (⌘,) > onglet **Accounts**.
2. Clique **+** en bas à gauche > **Apple ID** > connecte-toi avec ton identifiant Apple habituel.
3. Une équipe « **Yann Le Flohic (Personal Team)** » doit apparaître. Ferme la fenêtre.

## Étape 3 : créer le projet 🛑

1. Xcode > **File > New > Project…** (⇧⌘N).
   - Xcode 27 affiche d'abord une liste rapide (App, Command Line Tool, Package…) : **ne choisis pas « App »** (pas de montre), clique **Choose Template…**.
2. En haut, onglet **watchOS**. Choisis **App**, puis **Next**.
3. Remplis :
   | Champ | Valeur |
   |---|---|
   | Product Name | `BetterLife` |
   | Team | `Yann Le Flohic (Personal Team)` |
   | Organization Identifier | `com.yannleflohic` |
   | Watch App type / option | **Watch App with New Companion iOS App** |
   | Interface | SwiftUI |
   | Language | Swift |
   | Storage | **None** (je gère SwiftData moi-même) |
   | Include Tests | **coché** |
   | Include Notification Scene | décoché |
4. **Next**. Dans la fenêtre d'enregistrement, va dans `Documents/BetterLife-appleWatch`.
   - **Décoche** « Create Git repository on my Mac » (je m'occupe de Git).
   - Clique **Create**.
5. Résultat attendu : un dossier `Documents/BetterLife-appleWatch/BetterLife/` contenant `BetterLife.xcodeproj`.

## Étape 4 : ajouter les deux widgets 🛑

### 4a. Widget iPhone
1. **File > New > Target…**
2. Onglet **iOS** > **Widget Extension** > **Next**.
3. Product Name : `BetterLifeWidgets`. **Décoche** tout ce qui est proposé en plus (Live Activity, Control, Configuration App Intent).
4. « Embed in Application » : **BetterLife** (l'app iPhone). **Finish**.
5. Si Xcode demande « Activate scheme ? » : **Activate**.

### 4b. Complication montre
1. **File > New > Target…**
2. Onglet **watchOS** > **Widget Extension** > **Next**.
3. Product Name : `BetterLifeWatchWidgets`. Décoche les options en plus.
4. « Embed in Application » : **BetterLife Watch App**. **Finish**, puis **Activate**.

## Étape 5 : capabilities (HealthKit + App Groups) 🛑

Dans la colonne de gauche, clique sur l'icône bleue **BetterLife** tout en haut (le projet). Au centre, la liste **TARGETS** s'affiche.

Pour **chacune** de ces cibles, fais les manipulations indiquées :

| Cible | HealthKit | App Groups |
|---|---|---|
| BetterLife (iOS) | ✅ (+ coche **Background Delivery**) | ✅ |
| BetterLife Watch App | ✅ | ✅ |
| BetterLifeWidgets | ❌ | ✅ |
| BetterLifeWatchWidgets | ❌ | ✅ |

Manipulation pour une cible :
1. Sélectionne la cible dans TARGETS > onglet **Signing & Capabilities**.
2. Vérifie : **Automatically manage signing** coché, **Team** = Personal Team.
3. Clique **+ Capability** (en haut à gauche de l'onglet) > tape `HealthKit` > double-clic (si coché ✅ dans le tableau).
4. **+ Capability** > `App Groups` > double-clic. Dans la section App Groups qui apparaît, clique **+** et saisis :
   ```
   group.com.yannleflohic.BetterLife
   ```
   Pour les cibles suivantes, il suffit de **cocher** ce groupe déjà créé.

⚠️ Si un message rouge apparaît (ex. « Personal development teams do not support the App Groups capability ») : **copie-le-moi tel quel**, on adaptera.

## Étape 6 : brancher le package partagé `BetterLifeKit` 🛑

Je crée le package sur le disque (dossier `Packages/BetterLifeKit`). Ensuite :
1. Dans Xcode : **File > Add Package Dependencies…** > bouton **Add Local…** (en bas) > sélectionne le dossier `Packages/BetterLifeKit` > **Add Package**.
2. Dans la fenêtre « Choose Package Products », pour la ligne `BetterLifeKit`, choisis la cible **BetterLife**. **Add Package**.
3. Puis, pour **chacune des 3 autres cibles** (Watch App, BetterLifeWidgets, BetterLifeWatchWidgets) : sélectionne la cible > onglet **General** > section **Frameworks and Libraries** (ou « Frameworks, Libraries, and Embedded Content ») > **+** > choisis **BetterLifeKit** > **Add**.

## Étape 7 : préparer les appareils et premier build 🛑

### iPhone
1. Branche l'iPhone au Mac en USB-C. Déverrouille-le, réponds **Se fier à cet ordinateur**.
2. Dans Xcode, en haut au centre, clique sur le sélecteur d'appareil et choisis ton **iPhone**.
3. Sur l'iPhone : **Réglages > Confidentialité et sécurité > Mode développeur** > activer > l'iPhone redémarre > confirme **Activer**.
   (L'option n'apparaît qu'après que l'iPhone a été vu par Xcode.)

### Apple Watch
1. Montre au poignet, déverrouillée, iPhone et Mac sur le **même Wi-Fi**, Bluetooth activé.
2. Xcode > **Window > Devices and Simulators** : la montre doit apparaître sous l'iPhone (patiente, ça peut prendre quelques minutes la première fois, Xcode prépare la montre).
3. Sur la montre : **Réglages > Confidentialité et sécurité > Mode développeur** > activer > redémarrage > confirmer.

### Premier build
1. En haut à gauche, sélecteur de **schéma** : choisis **BetterLife**, appareil : ton **iPhone**. Clique ▶︎ (⌘R).
2. Premier lancement : l'iPhone affiche « Développeur non approuvé ». Va dans **Réglages > Général > VPN et gestion de l'appareil** > ton identifiant Apple > **Faire confiance**. Relance ▶︎.
3. Ensuite schéma **BetterLife Watch App**, appareil : ta **montre**. ▶︎. Même confiance à donner sur la montre si demandé.
4. Envoie-moi le résultat (OK, ou le message d'erreur exact).

---

### Rappels compte gratuit
- L'app expire au bout de **7 jours** : il suffit de rebrancher et refaire ▶︎ dans Xcode. Les données ne sont pas perdues tant que tu ne **supprimes** pas l'app.
- Limite Apple : peu d'identifiants d'app créés par semaine. Évite de renommer les cibles ou les bundle IDs après coup.
