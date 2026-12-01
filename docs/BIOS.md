# BIOS : quels fichiers et où les placer

Les chemins sont relatifs à la racine de la partition **RetroBS**.
Les BIOS doivent provenir de **tes propres consoles** : ce projet n'en fournit aucun.

| Console | Fichier(s) | Dossier | Obligatoire ? |
|---|---|---|---|
| PlayStation 1 | `scph5502.bin` (Europe), `scph5501.bin` (US), `scph5500.bin` (Japon) | `BIOS\` | Oui |
| PlayStation 2 | Un BIOS de ta région, ex. `SCPH-70004_BIOS_V12_PAL_200.BIN` + son `.NVM` | `BIOS\pcsx2\bios\` | Oui |
| Dreamcast | `dc_boot.bin`, `dc_flash.bin` | `BIOS\dc\` | Recommandé |
| GameCube / Wii | Aucun (fichiers système installés automatiquement) | `BIOS\dolphin-emu\` | Non |
| Mega Drive | `bios_MD.bin` | `BIOS\` | Non |
| Master System | `bios_E.sms` (Europe) | `BIOS\` | Non |
| Game Gear | `bios.gg` | `BIOS\` | Non |
| Game Boy / Color | `gb_bios.bin`, `gbc_bios.bin` | `BIOS\` | Non |
| NES, SNES, N64 | Aucun | — | Non |

## Installation automatique
Au début de l'installation, l'installateur te propose de sélectionner tes BIOS un par un. Il les copie et les renomme tout seul selon la région choisie (Europe, USA, Japon). Les fichiers associés au BIOS PS2 (.NVM, .MEC…) sont ajoutés automatiquement. Si tu passes une console, son emplacement est rappelé à la fin.

## PlayStation 1 : choix automatique du cœur
À chaque lancement, le BIOS PS1 de ta région est vérifié. Si c'est un SCPH-550x officiel, le cœur **Beetle PSX HW** (meilleure image, upscaling HD) est utilisé. Sinon (ex. SCPH-1002, SCPH-7502…), c'est **PCSX ReARMed** qui est utilisé : il accepte n'importe quel BIOS, et fonctionne même sans. Pour profiter de l'upscaling HD de Beetle, utilise un BIOS SCPH-5502 (Europe), SCPH-5501 (USA) ou SCPH-5500 (Japon).

## Conseils
- Respecte **exactement** les noms de fichiers (minuscules comprises) pour la PS1.
- Pour des jeux européens, privilégie les BIOS **PAL**.
- Le BIOS PS2 n'a pas besoin d'être renommé : il est détecté automatiquement.
