# Dépannage

| Problème | Solution |
|---|---|
| La fenêtre s'ouvre puis se ferme aussitôt | Clique sur **Oui** à la demande de droits Administrateur (elle peut clignoter dans la barre des tâches). Sur un PC professionnel, les scripts ou les droits admin peuvent être bloqués : demande au service informatique. |
| « Windows a protégé votre ordinateur » | *Informations complémentaires → Exécuter quand même*. |
| « L'installateur est sur cette clé et serait effacé » | Copie `Installer_RetroArch.bat` sur le Bureau et relance-le depuis le Bureau. |
| Un cœur est marqué `[ECHEC]` | Serveur momentanément indisponible : relance l'installateur avec le choix **[G]** (garde le contenu). |
| Écran noir au lancement de RetroArch | Ouvre `RetroArch\retroarch.cfg` avec le Bloc-notes et remplace `video_driver = "vulkan"` par `video_driver = "glcore"`. |
| Un jeu PS1 ne démarre pas | Vérifie qu'un BIOS PS1 est présent dans `BIOS\` (ex. `scph5502.bin` pour l'Europe). Sans BIOS officiel, PCSX ReARMed est utilisé automatiquement. |
| Un jeu PS2 ne démarre pas | Vérifie qu'un BIOS `.BIN` est bien dans `BIOS\pcsx2\bios\`. |
| La partition « Clef USB » n'apparaît pas | Windows 10 antérieur à la version 1703 n'affiche que la première partition d'une clé USB : mets Windows à jour. |
| Aucune pochette ne s'affiche | La pochette apparaît **à droite** quand le jeu est sélectionné (l'icône CD de la liste est normale). Vérifie la connexion Internet et regarde la fenêtre noire au lancement (`[OK]` / `[--]`), puis consulte `RetroArch\logs\pochettes_manquantes.txt`. Voir [POCHETTES_ET_ICONES.md](POCHETTES_ET_ICONES.md). |
| Les photos de consoles ne s'appliquent pas | Vérifie les noms exacts des fichiers, relance le lanceur, et consulte `RetroArch\logs\preparer_interface.log`. |
| Interface pixelisée, sans icônes | RetroArch est passé sur son menu de secours (RGUI). Relance simplement `Lancer_RetroArch.bat` : le menu XMB est réimposé. Si le problème persiste, relance l'installateur avec le choix **[G]** pour réinstaller les graphismes, et consulte `RetroArch\logs\retroarch.log`. |
| Un jeu PS1 en .bin n'apparaît pas | Le lanceur crée automatiquement le fichier `.cue` manquant à côté du `.bin`. Relance `Lancer_RetroArch.bat`. |
| Les jeux n'apparaissent pas dans le menu | Vérifie qu'ils sont dans le bon dossier `ROMs\<console>` avec une extension reconnue, puis relance `Lancer_RetroArch.bat`. Détails dans `RetroArch\logs\preparer_interface.log`. |

**Outil de diagnostic** : copie `Diagnostic_RetroBS.bat` à la racine de la clé et double-clique dessus. Il crée `Diagnostic_RetroBS.txt` (réglages, listes de jeux, pochettes présentes et attendues, test des sources de pochettes, journaux) sans rien modifier.

En cas d'erreur rouge dans l'installateur, ouvre une *Issue* en copiant le message complet.
