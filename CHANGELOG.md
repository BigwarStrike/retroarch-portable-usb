# Journal des versions

## v0.1-beta — Première version publique

### Installation
- Installateur unique `Installer_RetroArch.bat` (Batch + PowerShell 5.1), élévation automatique en Administrateur.
- Sélection guidée des BIOS (PS1, PS2, Dreamcast + facultatifs), copie et renommage selon la région, rappel des emplacements manquants.
- Choix de la clé dans une liste, sécurités (disque système refusé, confirmation `EFFACER`).
- Clé obligatoirement en exFAT ou NTFS ; partage optionnel 100 / 50-50 / 75-25 / 25-75 (`RetroBS` + `Clef USB`).
- Préparation dans un dossier temporaire du PC, allègement, copie unique sur la clé, nettoyage garanti.
- Barres de progression globale et par étape avec temps restant estimé.
- RetroArch (dernière stable, repli nightly), cœurs pour 12 consoles, ressources officielles.

### Utilisation
- Lanceur `Lancer_RetroArch.bat` 100 % portable (toute lettre de lecteur).
- Listes de jeux générées automatiquement à chaque lancement, bon cœur associé, jeux multi-disques `.m3u` gérés.
- Création automatique des `.cue` manquants pour les jeux PS1 en `.bin` (multi-pistes compris).
- PS1 : Beetle PSX HW avec un BIOS SCPH-550x officiel, sinon PCSX ReARMed automatiquement.
- Pochettes : noms officiels libretro-database + images libretro-thumbnails, recherche approximative (chiffres romains, mots dans le désordre, sous-titres, régions abrégées), région préférée, recherche croisée GB/GBC et GameCube/Wii, pochettes personnelles prioritaires.
- Interface XMB française épurée, protégée (menu et pilote vidéo réimposés), icônes de consoles en couleur ou photos personnelles.
- Version « RetroArch BS v0.1-beta » affichée sur le fond d'écran.
- Manette Xbox Series X (XInput) en filaire et Bluetooth.
- Outil `Diagnostic_RetroBS.bat` et journaux dans `RetroArch\logs`.
