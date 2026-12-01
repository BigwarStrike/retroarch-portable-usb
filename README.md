# 🎮 RetroBS — Clé USB rétro portable en un double-clic

**RetroBS** transforme une simple clé USB en **console rétro portable** pour Windows, basée sur [RetroArch](https://www.retroarch.com/).
Un seul fichier s'occupe de tout : formatage, partitions, BIOS, émulateurs, manette Xbox, interface, listes de jeux et pochettes.

> **Version : v0.1-beta** — testée sous Windows 10/11. Retours bienvenus dans l'onglet [Issues](../../issues).

---

## ✨ Fonctionnalités

**Installation**
- **Un seul fichier** : `Installer_RetroArch.bat` (Batch + PowerShell, rien n'est installé sur le PC).
- **Sélection guidée des BIOS** : une fenêtre s'ouvre pour chaque console concernée ; les fichiers sont copiés et renommés au bon endroit selon ta région.
- **Clé en exFAT ou NTFS obligatoire** (jeux de plus de 4 Go) : formatage proposé, ou imposé si la clé est en FAT32.
- **Partage de la clé** au choix : 100 %, 50/50, 75/25 ou 25/75 entre `RetroBS` (jeux) et `Clef USB` (usage normal).
- **Installation rapide** : tout est préparé dans un dossier temporaire du PC, allégé, copié en une fois sur la clé, puis supprimé (aucune trace).
- **Barres de progression** globale et par étape, avec temps restant estimé.
- Téléchargement depuis les **sources officielles** Libretro (dernière version stable de RetroArch 64 bits + cœurs).

**Utilisation**
- **100 % portable** : fonctionne quelle que soit la lettre de la clé (`D:`, `E:`, `F:`…).
- **Listes de jeux automatiques** : dépose tes jeux dans `ROMs\<console>`, ils apparaissent au lancement suivant avec le bon émulateur déjà associé.
- **Pochettes automatiques**, même si le nom du fichier n'est pas exact (« Tomb Raider 3 » → « Tomb Raider III - Adventures of Lara Croft (Europe) »), avec priorité à ta région.
- **PS1 sans prise de tête** : Beetle PSX HW (upscaling HD) avec un BIOS SCPH-550x officiel, sinon bascule automatique sur PCSX ReARMed (accepte tout BIOS).
- **Jeux PS1 en `.bin` seul** : le fichier `.cue` manquant est créé automatiquement (jeux multi-pistes compris).
- Interface **XMB en français**, épurée, avec **icônes de consoles en couleur** remplaçables par tes propres photos.
- **Version affichée** sur le fond d'écran d'accueil, fond d'écran personnalisable.
- **Manette Xbox Series X** prête à l'emploi, en filaire comme en Bluetooth.
- **Outil de diagnostic** `Diagnostic_RetroBS.bat` en cas de souci.

## 🕹️ Consoles prises en charge

| Console | Émulateur (cœur) | Dossier des jeux | Formats |
|---|---|---|---|
| PlayStation 1 | Beetle PSX HW / PCSX ReARMed (auto) | `ROMs\PS1` | cue/bin, chd, pbp, m3u |
| PlayStation 2 | LRPS2 (PCSX2) | `ROMs\PS2` | iso, chd, cso |
| Dreamcast | Flycast | `ROMs\Dreamcast` | gdi, chd, cdi |
| Nintendo 64 | Mupen64Plus-Next | `ROMs\N64` | z64, n64, v64, zip |
| GameCube | Dolphin | `ROMs\GameCube` | iso, rvz, gcm |
| Wii | Dolphin | `ROMs\Wii` | iso, rvz, wbfs |
| Game Gear | Genesis Plus GX | `ROMs\GameGear` | gg, zip |
| NES | Mesen | `ROMs\NES` | nes, fds, zip |
| Super NES | Snes9x | `ROMs\SNES` | sfc, smc, zip |
| Mega Drive / Genesis | Genesis Plus GX | `ROMs\MegaDrive` | md, gen, bin, zip |
| Master System | Genesis Plus GX | `ROMs\MasterSystem` | sms, zip |
| Game Boy / Color | Gambatte | `ROMs\GameBoy` | gb, gbc, zip |

## 📋 Prérequis

- Windows 10 (version 1703 ou plus récente) ou Windows 11, 64 bits.
- Une clé **USB 3.0** ou plus récente : **128 Go minimum**, 256 Go conseillés.
- Une connexion Internet pendant l'installation (environ 1 Go) et au premier lancement (pochettes).
- Pour PS2 / GameCube / Wii : processeur 4 cœurs et carte graphique compatible Vulkan ou OpenGL 3.3.

## 🚀 Installation

1. Télécharge **`Installer_RetroArch.bat`** depuis la page [Releases](../../releases).
2. Place-le sur ton **Bureau** (pas sur la clé : elle peut être effacée).
3. Branche ta clé USB, **double-clique** sur l'installateur et accepte la demande de droits Administrateur.
4. Si Windows affiche *« Windows a protégé votre ordinateur »* : **Informations complémentaires → Exécuter quand même**.
5. Réponds aux questions :
   - tes **BIOS** (une fenêtre par console, bouton *Annuler* pour passer) et la **région** de tes jeux ;
   - le **numéro de ta clé** ;
   - **[F]** formater ou **[G]** garder le contenu (seulement si la clé est déjà en exFAT/NTFS) ;
   - le système de fichiers (**exFAT** recommandé, ou NTFS) et le **partage** de la clé (1 à 4) ;
   - tape **`EFFACER`** pour confirmer le formatage.
6. Laisse travailler (environ 5 à 20 minutes), puis double-clique sur **`Lancer_RetroArch.bat`** à la racine de la clé.

> ⚠️ **Le formatage efface définitivement tout le contenu de la clé**, y compris ses autres partitions. Sauvegarde tes fichiers avant.

**Mettre à jour une clé existante** : relance l'installateur, choisis la partition `RetroBS`, puis **[G]**. Jeux, BIOS, sauvegardes et pochettes sont conservés.

## 📁 Structure de la clé

```
RetroBS (X:)
├── Lancer_RetroArch.bat     ← double-clic pour jouer
├── RetroArch\               ← programme, cœurs, sauvegardes, pochettes, journaux (logs\)
├── ROMs\                    ← tes jeux, un dossier par console
├── BIOS\                    ← fichiers BIOS (voir docs/BIOS.md)
└── Assets_Perso\            ← fond_ecran.png et Icones_Consoles\ (optionnels)
```

## 🎮 Raccourcis manette Xbox

Le bouton **View** (deux petits carrés) sert de touche de raccourci.

| Combinaison | Action |
|---|---|
| View + Menu (☰) | Fermer le jeu |
| View + Y | Ouvrir le menu RetroArch |
| View + RB / View + LB | Sauvegarde / chargement rapide |
| View + croix ◀ ▶ | Changer d'emplacement de sauvegarde |
| View + X | Capture d'écran |
| L3 + R3 (clic des deux sticks) | Menu (secours) |

## 📚 Documentation

- [BIOS : quels fichiers et où les placer](docs/BIOS.md)
- [Pochettes de jeux et photos des consoles](docs/POCHETTES_ET_ICONES.md)
- [Manette Xbox : filaire et Bluetooth](docs/MANETTE.md)
- [Fond d'écran personnalisé](docs/FOND_ECRAN.md)
- [Dépannage et outil de diagnostic](docs/DEPANNAGE.md)
- [Journal des versions](CHANGELOG.md)

## ⚖️ Avertissement légal

Ce projet **ne contient et ne distribue aucun BIOS, aucun jeu (ROM) ni aucune image protégée**.
Il télécharge uniquement des logiciels libres et des ressources depuis leurs sources officielles (Libretro).
Les BIOS et jeux doivent provenir **de tes propres consoles et de tes propres jeux originaux**, conformément à la loi de ton pays.
Ce projet n'est affilié ni à Sony, ni à Nintendo, ni à Sega, ni à l'équipe Libretro/RetroArch.

## 🙏 Crédits

- [RetroArch / Libretro](https://www.retroarch.com/) (GPLv3) et les auteurs de chaque cœur.
- [libretro-database](https://github.com/libretro/libretro-database) et [libretro-thumbnails](https://github.com/libretro-thumbnails/libretro-thumbnails) pour les noms officiels et les pochettes.
- [7-Zip](https://www.7-zip.org/) (Igor Pavlov) pour l'extraction.

## 📄 Licence

Les scripts de ce dépôt sont publiés sous licence **MIT** (voir [LICENSE](LICENSE)).
Les logiciels et ressources téléchargés par l'installateur restent soumis à leurs propres licences.
