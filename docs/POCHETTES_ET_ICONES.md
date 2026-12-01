# Pochettes de jeux et photos des consoles

## Où s'affichent les pochettes ?
Dans l'interface XMB, chaque jeu de la liste garde une **petite icône** (un CD ou une cartouche) : c'est normal.
La **pochette** s'affiche en grand **à droite de l'écran** quand le jeu est sélectionné.

## Comment elles sont trouvées
À chaque lancement de `Lancer_RetroArch.bat` :
1. les listes de jeux sont recréées à partir de tes dossiers `ROMs\<console>` ;
2. RetroArch démarre, puis un programme discret travaille **en arrière-plan** : pour chaque jeu sans pochette, il cherche sur le serveur officiel Libretro le titre **le plus proche** du nom de ton fichier, en tolérant les chiffres romains, la ponctuation, les sous-titres manquants, et en privilégiant ta région ;
3. la pochette est enregistrée exactement là où RetroArch la cherche.

Exemples reconnus : `Tomb Raider 3.cue`, `Final Fantasy 7 (Disc 1).cue`, `crash bandicoot 2.chd`.
La première fois, comptez quelques secondes à quelques minutes selon le nombre de jeux. Si une pochette n'est pas encore là, reviens sur le jeu un peu plus tard.

## Vérifier que tout va bien
- Au lancement, la fenêtre noire affiche les pochettes trouvées (`[OK]`) ou introuvables (`[--]`) avant l'ouverture de RetroArch.
- Le fichier `RetroArch\logs\diagnostic_pochettes.txt` indique, pour chaque console, le nombre de jeux et de pochettes présentes, et où une pochette manquante est attendue.
- Les réglages d'affichage (pochettes à droite, type « boîte de jeu ») sont réimposés à chaque lancement. La pochette est aussi copiée en « titre » et « capture », pour s'afficher quel que soit le type de vignette choisi.

## Pochette introuvable ?
La liste des jeux sans pochette est dans `RetroArch\logs\pochettes_manquantes.txt`. Deux solutions :
- **Pochette personnelle** : place une image `.png` ou `.jpg` **à côté du jeu**, avec **exactement le même nom**.
  Exemple : `ROMs\PS1\Mon Jeu.cue` → `ROMs\PS1\Mon Jeu.png`. Elle est prioritaire sur la pochette officielle.
- **Renommer le jeu** avec un titre plus complet (évite les abréviations comme « TR3 »). Pour un jeu `.cue`/`.bin`, renomme seulement le `.cue` : renommer le `.bin` casserait le jeu.

## Icônes et photos des consoles (onglets)
Par défaut, le lanceur affiche une icône **en couleur** pour chaque console (reprise du thème Retroactive).
Pour mettre **tes propres photos** :
1. Dépose une image par console dans `Assets_Perso\Icones_Consoles\` (PNG ou JPG) avec exactement ces noms :
   `PS1`, `PS2`, `Dreamcast`, `N64`, `GameCube`, `Wii`, `GameGear`, `NES`, `SNES`, `MegaDrive`, `MasterSystem`, `GameBoy` (sert aussi pour la Game Boy Color).
2. Relance `Lancer_RetroArch.bat` : les photos sont redimensionnées et appliquées automatiquement.
3. Pour revenir à l'icône d'origine, supprime la photo.

Conseil : une photo **détourée** (PNG à fond transparent) rend bien mieux. N'utilise que des images que tu as le droit d'utiliser.
Le thème d'icônes doit rester sur **Monochrome** : c'est lui que le lanceur enrichit.
