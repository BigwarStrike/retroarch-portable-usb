<# :
@echo off
title Installation RetroArch BS v0.1-beta
rem ==================================================================
rem  Installer_RetroArch.bat  -  INSTALLATEUR UNIQUE
rem  Double-clic -> droits Admin -> choix de la cle USB -> formatage
rem  exFAT/NTFS + partitions (RetroBS / Clef USB) -> installation.
rem ==================================================================
net session >nul 2>&1
if errorlevel 1 (
  echo Demande des droits Administrateur : clique sur OUI dans la fenetre Windows...
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs" || (echo. & echo Droits Administrateur refuses ou indisponibles sur ce PC. & pause)
  exit /b
)
set "INSTALLEUR=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ([IO.File]::ReadAllText('%~f0'))"
exit /b
#>

# =====================================================================
#  PARTIE POWERSHELL (executee automatiquement par le bloc ci-dessus)
# =====================================================================
$VersionBS = 'RetroArch BS v0.1-beta'
$Host.UI.RawUI.WindowTitle = "Installation $VersionBS (Administrateur)"
$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
Set-Variable -Name Base -Value 'https://buildbot.libretro.com' -Option ReadOnly -Scope Global -Force

function Titre($t)  { Write-Host "`n==== $t ====" -ForegroundColor Cyan }
function OK($t)     { Write-Host "[OK] $t" -ForegroundColor Green }
function Info($t)   { Write-Host "     $t" -ForegroundColor DarkGray }
function Alerte($t) { Write-Host "[ATTENTION] $t" -ForegroundColor Yellow }

# ---------------------------------------------------------------------
#  BARRES DE PROGRESSION (globale + etape) avec temps restant estime
# ---------------------------------------------------------------------
# Poids estimes de chaque etape dans le total (index = numero d'etape)
$global:Poids      = @(0, 3, 1, 30, 15, 15, 1, 35)
$global:NbEtapes   = 7
$global:PoidsTotal = ($global:Poids | Measure-Object -Sum).Sum
$global:PoidsFaits = 0
$global:SwMaj      = [Diagnostics.Stopwatch]::StartNew()

function Fmt-Duree([double]$s) {
    if ($s -lt 0 -or [double]::IsNaN($s) -or [double]::IsInfinity($s)) { return 'calcul...' }
    $s = [math]::Round($s)
    $m = [math]::Floor($s / 60); $r = $s % 60
    if ($m -ge 60) { return ('{0}h{1:D2}m' -f [int][math]::Floor($m / 60), [int]($m % 60)) }
    return ('{0}m{1:D2}s' -f [int]$m, [int]$r)
}

function Maj-Progression([double]$f, [string]$detail = ' ', [switch]$Force) {
    if ($f -lt 0) { $f = 0 } elseif ($f -gt 1) { $f = 1 }
    if (-not $Force -and $global:SwMaj.ElapsedMilliseconds -lt 250) { return }
    $global:SwMaj.Restart()
    if (-not $detail) { $detail = ' ' }
    $elE  = $global:SwEtape.Elapsed.TotalSeconds
    $elG  = $global:SwGlobal.Elapsed.TotalSeconds
    $etaE = if ($f -ge 0.03) { $elE / $f - $elE } else { -1 }
    $g    = ($global:PoidsFaits + $global:PoidsEtape * $f) / $global:PoidsTotal
    $etaG = if ($g -ge 0.03) { $elG / $g - $elG } else { -1 }
    $pg = [int][math]::Floor($g * 100); $pe = [int][math]::Floor($f * 100)
    Write-Progress -Id 0 -Activity ("INSTALLATION GLOBALE : {0} %" -f $pg) `
        -Status ("Ecoule : {0}   |   Reste environ : {1}" -f (Fmt-Duree $elG), (Fmt-Duree $etaG)) `
        -PercentComplete $pg
    Write-Progress -Id 1 -ParentId 0 `
        -Activity ("Etape {0}/{1} : {2}  -  {3} %" -f $global:NumEtape, $global:NbEtapes, $global:NomEtape, $pe) `
        -Status ("Ecoule : {0}   |   Reste environ : {1}" -f (Fmt-Duree $elE), (Fmt-Duree $etaE)) `
        -CurrentOperation $detail -PercentComplete $pe
}

function Debut-Etape([int]$n, [string]$nom) {
    $global:NumEtape   = $n
    $global:NomEtape   = $nom
    $global:PoidsEtape = $global:Poids[$n]
    $global:SwEtape    = [Diagnostics.Stopwatch]::StartNew()
    Titre "ETAPE $n/$($global:NbEtapes) : $nom"
    Maj-Progression 0 'Demarrage...' -Force
}

function Fin-Etape {
    Maj-Progression 1 'Termine' -Force
    OK ("Etape {0} terminee en {1}" -f $global:NumEtape, (Fmt-Duree $global:SwEtape.Elapsed.TotalSeconds))
    $global:PoidsFaits += $global:PoidsEtape
}

# Telechargement avec progression reelle (Mo, vitesse) sur la plage [a..b] de l'etape
function Telecharger($url, $dest, [double]$a = 0, [double]$b = 1, [string]$label = 'Telechargement') {
    Info "telechargement : $url"
    $req = [Net.HttpWebRequest]::Create($url)
    $req.UserAgent = 'Mozilla/5.0 (RetroArch-Portable-Installer)'
    $req.Timeout = 30000; $req.ReadWriteTimeout = 60000
    $resp = $req.GetResponse()
    try {
        $total = [double]$resp.ContentLength
        $in  = $resp.GetResponseStream()
        $out = [IO.File]::Create($dest)
        try {
            $buf = New-Object byte[] 262144
            $lu = 0.0; $sw = [Diagnostics.Stopwatch]::StartNew()
            while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) {
                $out.Write($buf, 0, $n); $lu += $n
                $fr  = if ($total -gt 0) { $lu / $total } else { 0.5 }
                $vit = ($lu / 1MB) / [math]::Max($sw.Elapsed.TotalSeconds, 0.1)
                if ($total -gt 0) {
                    $det = "{0} : {1:N1} / {2:N1} Mo  ({3:N1} Mo/s)" -f $label, ($lu / 1MB), ($total / 1MB), $vit
                } else {
                    $det = "{0} : {1:N1} Mo  ({2:N1} Mo/s)" -f $label, ($lu / 1MB), $vit
                }
                Maj-Progression ($a + ($b - $a) * $fr) $det
            }
        } finally { $out.Close(); $in.Close() }
    } finally { $resp.Close() }
    Maj-Progression $b "$label : termine" -Force
}

# Extraction ZIP fichier par fichier avec progression
function Extraire-Zip($zip, $dest, [double]$a = 0, [double]$b = 1, [string]$label = 'Extraction') {
    $destFull = [IO.Path]::GetFullPath($dest)
    [IO.Directory]::CreateDirectory($destFull) | Out-Null
    $z = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        $nb = $z.Entries.Count; $i = 0
        foreach ($e in $z.Entries) {
            $i++
            $cible = [IO.Path]::GetFullPath([IO.Path]::Combine($destFull, $e.FullName))
            if (-not $cible.StartsWith($destFull, [StringComparison]::OrdinalIgnoreCase)) { continue }
            if ($e.FullName.EndsWith('/') -or $e.FullName.EndsWith('\')) {
                [IO.Directory]::CreateDirectory($cible) | Out-Null
            } else {
                [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($cible)) | Out-Null
                [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $cible, $true)
            }
            Maj-Progression ($a + ($b - $a) * $i / [math]::Max($nb, 1)) ("{0} : {1} / {2} fichiers" -f $label, $i, $nb)
        }
    } finally { $z.Dispose() }
    Maj-Progression $b "$label : termine" -Force
}

# Extraction 7z avec progression (taille deja extraite / taille totale)
function Extraire-7z($archive, $dest, [double]$a, [double]$b) {
    $total = 0.0
    $liste = (& $global:Outil7z l $archive) -join "`n"
    $m = [regex]::Matches($liste, '\s(\d+)\s+\d+\s+\d+ files')
    if ($m.Count -eq 0) { $m = [regex]::Matches($liste, '\s(\d+)\s+\d+ files') }
    if ($m.Count -gt 0) { $total = [double]$m[$m.Count - 1].Groups[1].Value }
    [IO.Directory]::CreateDirectory($dest) | Out-Null
    $p = Start-Process -FilePath $global:Outil7z -ArgumentList ('x "{0}" -o"{1}" -y' -f $archive, $dest) -WindowStyle Hidden -PassThru
    $null = $p.Handle
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not $p.HasExited) {
        Start-Sleep -Milliseconds 1200
        if ($total -gt 0) {
            $fait = [double](Get-ChildItem $dest -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
            $fr = [math]::Min(0.99, $fait / $total)
            $det = "Extraction de RetroArch : {0:N0} / {1:N0} Mo" -f ($fait / 1MB), ($total / 1MB)
        } else {
            $fr = [math]::Min(0.95, $sw.Elapsed.TotalSeconds / 180)
            $det = "Extraction de RetroArch en cours..."
        }
        Maj-Progression ($a + ($b - $a) * $fr) $det -Force
    }
    $p.WaitForExit()
    if ($p.ExitCode -ne 0) { throw "Echec de l'extraction de RetroArch (code $($p.ExitCode))." }
    Maj-Progression $b "Extraction terminee" -Force
}

# Copie d'une arborescence avec progression (fichiers + octets)
function Copier-Arbo([string]$src, [string]$dst, [double]$a, [double]$b, [string[]]$garderSiExiste = @()) {
    $srcFull = [IO.Path]::GetFullPath($src).TrimEnd('\')
    $fichiers = @(Get-ChildItem -LiteralPath $srcFull -Recurse -File -Force)
    $nb = [math]::Max($fichiers.Count, 1)
    $total = [double]($fichiers | Measure-Object Length -Sum).Sum
    if ($total -le 0) { $total = 1 }
    $fait = 0.0; $i = 0; $sw = [Diagnostics.Stopwatch]::StartNew()
    foreach ($fi in $fichiers) {
        $i++
        $rel = $fi.FullName.Substring($srcFull.Length + 1)
        $cible = Join-Path $dst $rel
        if (-not (($garderSiExiste -contains $rel) -and (Test-Path -LiteralPath $cible))) {
            [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($cible)) | Out-Null
            [IO.File]::Copy($fi.FullName, $cible, $true)
        }
        $fait += $fi.Length
        $fr  = 0.5 * ($i / $nb) + 0.5 * ($fait / $total)
        $vit = ($fait / 1MB) / [math]::Max($sw.Elapsed.TotalSeconds, 0.1)
        Maj-Progression ($a + ($b - $a) * $fr) ("Copie sur la cle : {0} / {1} fichiers  -  {2:N0} / {3:N0} Mo  ({4:N1} Mo/s)" -f $i, $nb, ($fait / 1MB), ($total / 1MB), $vit)
    }
    Maj-Progression $b "Copie terminee" -Force
}

# ---------------------------------------------------------------------
#  SELECTION DES BIOS (fenetres de choix de fichier)
# ---------------------------------------------------------------------
Add-Type -AssemblyName System.Windows.Forms
$global:BiosChoisis   = @()
$global:RegionBS      = 'Europe'
$global:BiosManquants = @()
$global:DernierDossierBios = [Environment]::GetFolderPath('Desktop')

function Choisir-Fichier([string]$titre) {
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title  = $titre
    $dlg.Filter = 'Fichiers BIOS (*.bin;*.rom;*.sms;*.gg)|*.bin;*.rom;*.sms;*.gg|Tous les fichiers (*.*)|*.*'
    $dlg.Multiselect = $false
    if (Test-Path $global:DernierDossierBios) { $dlg.InitialDirectory = $global:DernierDossierBios }
    $res = $dlg.ShowDialog($owner)
    $owner.Dispose()
    if ($res -eq [System.Windows.Forms.DialogResult]::OK) {
        $global:DernierDossierBios = Split-Path -Parent $dlg.FileName
        return $dlg.FileName
    }
    return $null
}

# Lit le fichier en memoire (il peut se trouver sur la cle qui sera formatee)
function Ajouter-Bios([string]$src, [string]$destRel, [long]$taille = 0) {
    $fi = Get-Item -LiteralPath $src
    if ($taille -gt 0 -and $fi.Length -ne $taille) {
        Alerte ("Taille inattendue : {0:N0} octets au lieu de {1:N0}. Ce n'est peut-etre pas le bon fichier." -f $fi.Length, $taille)
        $r = Read-Host "Le garder quand meme ? (O = oui / N = choisir un autre fichier)"
        if ($r -notmatch '^[Oo]') { return $false }
    }
    $global:BiosChoisis += [pscustomobject]@{ Dest = $destRel; Octets = [IO.File]::ReadAllBytes($fi.FullName); Source = $fi.Name }
    OK ("{0}  ->  {1}" -f $fi.Name, $destRel)
    return $true
}

function Demander-Bios([string]$console, [string]$destRel, [long]$taille, [string]$aide, [string]$statut) {
    Write-Host ""
    Write-Host ("  >> {0}  ({1})" -f $console, $statut) -ForegroundColor White
    Info $aide
    Info "Une fenetre s'ouvre : selectionne le fichier, ou clique sur ANNULER pour passer."
    while ($true) {
        $f = Choisir-Fichier "BIOS $console ($statut) - Annuler = passer"
        if (-not $f) {
            Alerte "$console : passe. Tu pourras le deposer plus tard dans  <cle>\$destRel"
            $global:BiosManquants += [pscustomobject]@{ Console = $console; Dest = $destRel; Statut = $statut }
            return
        }
        if (Ajouter-Bios $f $destRel $taille) { return }
    }
}

function Demander-BiosPS2 {
    $dossier = 'BIOS\pcsx2\bios'
    Write-Host ""
    Write-Host "  >> PlayStation 2  (obligatoire)" -ForegroundColor White
    Info "Fichier .BIN de 4 Mo (ex. SCPH-70004_BIOS_V12_PAL_200.BIN pour l'Europe)."
    Info "Les fichiers associes (.NVM, .MEC, .EROM, .ROM1, .ROM2) du meme nom seront ajoutes automatiquement."
    Info "Une fenetre s'ouvre : selectionne le fichier, ou clique sur ANNULER pour passer."
    while ($true) {
        $f = Choisir-Fichier "BIOS PlayStation 2 (obligatoire) - Annuler = passer"
        if (-not $f) {
            Alerte "PlayStation 2 : passe. Tu pourras deposer le BIOS plus tard dans  <cle>\$dossier\"
            $global:BiosManquants += [pscustomobject]@{ Console = 'PlayStation 2'; Dest = "$dossier\ (fichier .BIN de 4 Mo)"; Statut = 'obligatoire' }
            return
        }
        $nom = [IO.Path]::GetFileName($f)
        if (Ajouter-Bios $f "$dossier\$nom" 4194304) {
            $baseNom = [IO.Path]::GetFileNameWithoutExtension($f)
            Get-ChildItem -LiteralPath (Split-Path -Parent $f) -File |
                Where-Object { $_.BaseName -ieq $baseNom -and $_.FullName -ne $f } |
                ForEach-Object { $null = Ajouter-Bios $_.FullName "$dossier\$($_.Name)" 0 }
            return
        }
    }
}

function Etape-Bios {
    Titre "BIOS DES CONSOLES"
    Write-Host "  Certaines consoles ont besoin d'un BIOS (a extraire de TA propre console)."
    Write-Host "  Je vais te demander de les selectionner un par un : ils seront copies"
    Write-Host "  au bon endroit et renommes automatiquement."
    Info "Aucun BIOS necessaire pour : Nintendo 64, GameCube, Wii, NES, Super NES."
    $rep = Read-Host "`nAs-tu des fichiers BIOS a installer maintenant ? (O/N)"
    if ($rep -notmatch '^[Oo]') {
        $global:BiosManquants += [pscustomobject]@{ Console = 'PlayStation 1'; Dest = 'BIOS\scph5502.bin (Europe), scph5501.bin (USA) ou scph5500.bin (Japon)'; Statut = 'obligatoire' }
        $global:BiosManquants += [pscustomobject]@{ Console = 'PlayStation 2'; Dest = 'BIOS\pcsx2\bios\ (fichier .BIN de 4 Mo)'; Statut = 'obligatoire' }
        $global:BiosManquants += [pscustomobject]@{ Console = 'Dreamcast'; Dest = 'BIOS\dc\dc_boot.bin et dc_flash.bin'; Statut = 'recommande' }
        Alerte "BIOS passes : la liste des emplacements sera rappelee a la fin de l'installation."
        return
    }

    Write-Host "`n  Region de tes jeux :"
    Write-Host "  [1]  Europe (PAL)"
    Write-Host "  [2]  USA"
    Write-Host "  [3]  Japon"
    do { $r = (Read-Host "Ton choix (1, 2 ou 3)").Trim() } while ($r -notmatch '^[1-3]$')
    $nomPS1 = @('', 'scph5502.bin', 'scph5501.bin', 'scph5500.bin')[[int]$r]
    $nomSMS = @('', 'bios_E.sms', 'bios_U.sms', 'bios_J.sms')[[int]$r]
    $global:RegionBS = @('', 'Europe', 'USA', 'Japon')[[int]$r]

    Demander-Bios 'PlayStation 1' "BIOS\$nomPS1" 524288 "Fichier de 512 Ko (ex. SCPH-5502, SCPH-1002...). Il sera renomme $nomPS1." 'obligatoire'
    Demander-BiosPS2
    Demander-Bios 'Dreamcast (dc_boot)'  'BIOS\dc\dc_boot.bin'  2097152 'Fichier dc_boot.bin de 2 Mo.'   'recommande'
    Demander-Bios 'Dreamcast (dc_flash)' 'BIOS\dc\dc_flash.bin' 131072  'Fichier dc_flash.bin de 128 Ko.' 'recommande'

    $opt = Read-Host "`nAjouter aussi les BIOS FACULTATIFS (Mega Drive, Master System, Game Gear, Game Boy) ? (O/N)"
    if ($opt -match '^[Oo]') {
        Demander-Bios 'Mega Drive'       'BIOS\bios_MD.bin'  0 'Ecran de demarrage SEGA (bios_MD.bin).'        'facultatif'
        Demander-Bios 'Master System'    "BIOS\$nomSMS"      0 "Il sera renomme $nomSMS."                     'facultatif'
        Demander-Bios 'Game Gear'        'BIOS\bios.gg'      0 'Il sera renomme bios.gg.'                     'facultatif'
        Demander-Bios 'Game Boy'         'BIOS\gb_bios.bin'  0 'Il sera renomme gb_bios.bin.'                 'facultatif'
        Demander-Bios 'Game Boy Color'   'BIOS\gbc_bios.bin' 0 'Il sera renomme gbc_bios.bin.'                'facultatif'
    }
    OK ("{0} fichier(s) BIOS prets a etre installes." -f $global:BiosChoisis.Count)
}

# ---------------------------------------------------------------------
#  CHOIX DE LA CLE USB
# ---------------------------------------------------------------------
function Choisir-Cle {
    while ($true) {
        Titre "CHOIX DE LA CLE USB"
        $disques = @(Get-CimInstance Win32_LogicalDisk | Where-Object {
            ($_.DriveType -eq 2 -or $_.DriveType -eq 3) -and $_.Size -gt 0 -and $_.DeviceID -ne $env:SystemDrive })
        if ($disques.Count -eq 0) {
            Alerte "Aucune cle USB detectee. Branche-la, attends 5 secondes."
        } else {
            $i = 1
            foreach ($d in $disques) {
                $type  = if ($d.DriveType -eq 2) { 'CLE USB' } else { 'disque' }
                $libre = [math]::Round($d.FreeSpace / 1GB, 1)
                $total = [math]::Round($d.Size / 1GB, 1)
                $nom   = if ($d.VolumeName) { $d.VolumeName } else { '(sans nom)' }
                Write-Host ("  [{0}]  {1}\   {2}   {3}   {4} Go libres / {5} Go   format {6}" -f $i, $d.DeviceID, $nom, $type, $libre, $total, $d.FileSystem)
                $i++
            }
        }
        Write-Host "  [R]  Rafraichir la liste"
        Write-Host "  [Q]  Quitter"
        $choix = (Read-Host "`nTape le numero de ta cle USB puis Entree").Trim()

        if ($choix -match '^[Qq]$') { exit }
        if ($choix -match '^[Rr]$' -or $choix -eq '') { continue }
        if ($choix -match '^\d+$' -and [int]$choix -ge 1 -and [int]$choix -le $disques.Count) {
            $d = $disques[[int]$choix - 1]
            if (@('exFAT','NTFS') -notcontains [string]$d.FileSystem) {
                Alerte "Cette cle est en $($d.FileSystem) : RetroBS exige exFAT ou NTFS, le formatage sera obligatoire."
            }
            if ($d.Size -lt 8GB) { Alerte "Cle tres petite (moins de 8 Go) : l'installation risque d'echouer." }
            $conf = Read-Host "Installer sur $($d.DeviceID)\ ? (O = oui / N = non)"
            if ($conf -match '^[Oo]') { return ($d.DeviceID + '\') }
        } else {
            Alerte "Choix invalide."
        }
    }
}

try {
    Write-Host ""
    Write-Host "  ######################################################" -ForegroundColor Magenta
    Write-Host "  #   INSTALLATION RETROARCH BS v0.1-beta - 12 CONSOLES  #" -ForegroundColor Magenta
    Write-Host "  ######################################################" -ForegroundColor Magenta

    Etape-Bios
    $Racine = Choisir-Cle
    $Lettre = $Racine.Substring(0,1)
    $NomCle = 'RetroBS'
    $RA     = Join-Path $Racine 'RetroArch'
    $Temp   = Join-Path $Racine '_temp_installation'

    # -----------------------------------------------------------------
    #  QUESTIONS AVANT DEMARRAGE (formatage ou non)
    # -----------------------------------------------------------------
    Titre "PREPARATION DE LA CLE $Racine"
    $part = Get-Partition -DriveLetter $Lettre -ErrorAction SilentlyContinue
    $disk = if ($part) { $part | Get-Disk } else { $null }
    if ($disk -and ($disk.IsSystem -or $disk.IsBoot)) {
        throw "Ce lecteur fait partie du disque de Windows : operation annulee par securite."
    }
    if ($disk -and (@('USB','SD','MMC') -notcontains [string]$disk.BusType)) {
        Alerte "Ce lecteur n'est pas reconnu comme une cle USB (type : $($disk.BusType)). Verifie bien la lettre !"
    }
    $peutPartitionner = [bool]($disk -and (@('USB','SD','MMC') -contains [string]$disk.BusType))
    $fsActuel = ''
    try { $fsActuel = [string](Get-Volume -DriveLetter $Lettre -ErrorAction Stop).FileSystem } catch { }
    Info "Systeme de fichiers actuel : $(if ($fsActuel) { $fsActuel } else { 'inconnu' })"
    if (@('exFAT','NTFS') -notcontains $fsActuel) {
        Alerte "RetroBS exige une cle en exFAT ou NTFS (le FAT32 bloque les jeux de plus de 4 Go)."
        Alerte "Le formatage est OBLIGATOIRE : tout le contenu de la cle sera efface."
        $c = Read-Host "Continuer avec le formatage ? (O = oui / N = quitter)"
        if ($c -notmatch '^[Oo]') { throw "Installation annulee : la cle doit etre en exFAT ou NTFS. Rien n'a ete modifie." }
        $mode = 'F'
    } else {
        Write-Host "  [F]  FORMATER la cle (exFAT ou NTFS, avec choix des partitions)  - EFFACE TOUT"
        Write-Host "  [G]  GARDER le contenu actuel ($fsActuel) et seulement renommer la cle '$NomCle'"
        do { $mode = (Read-Host "`nTon choix (F ou G)").Trim().ToUpper() } while ($mode -ne 'F' -and $mode -ne 'G')
    }

    $FS = 'exFAT'
    if ($mode -eq 'F') {
        Titre "SYSTEME DE FICHIERS"
        Write-Host "  [1]  exFAT  (recommande : rapide, lisible aussi sur Mac, TV, autoradio...)"
        Write-Host "  [2]  NTFS   (Windows uniquement, plus robuste en cas de debranchement brutal)"
        do { $c = (Read-Host "`nTon choix (1 ou 2)").Trim() } while ($c -ne '1' -and $c -ne '2')
        $FS = if ($c -eq '2') { 'NTFS' } else { 'exFAT' }
        OK "La cle sera formatee en $FS"
    }

    $pctRA = 100
    $NomUSB = 'Clef USB'
    if ($mode -eq 'F') {
        if ($peutPartitionner) {
            $tGo = $disk.Size / 1GB
            Titre "PARTAGE DE LA CLE ($([math]::Round($tGo,1)) Go)"
            Write-Host "  RetroBS = tes jeux    |    Clef USB = usage normal (documents, photos...)`n"
            $options = @(100, 50, 75, 25)
            for ($x = 0; $x -lt $options.Count; $x++) {
                $p = $options[$x]
                if ($p -eq 100) {
                    Write-Host ("  [{0}]  100 % RetroBS ({1:N1} Go)   - une seule partition" -f ($x + 1), $tGo)
                } else {
                    Write-Host ("  [{0}]  {1,3} % RetroBS ({2:N1} Go)   /   {3,3} % Clef USB ({4:N1} Go)" -f ($x + 1), $p, ($tGo * $p / 100), (100 - $p), ($tGo * (100 - $p) / 100))
                }
            }
            do { $c = (Read-Host "`nTon choix (1, 2, 3 ou 4)").Trim() } while ($c -notmatch '^[1-4]$')
            $pctRA = $options[[int]$c - 1]
            if ($disk.Size * $pctRA / 100 -lt 16GB) {
                Alerte "La partie RetroBS fera moins de 16 Go : peu de place pour les jeux PS2 / GameCube / Wii."
            }
        } else {
            Alerte "Ce lecteur n'est pas reconnu comme une cle USB : le partage en 2 partitions est desactive (formatage simple)."
        }

        # Toutes les lettres de cette cle seront effacees
        $lettresDisque = @($Lettre.ToUpper())
        if ($peutPartitionner) {
            $lettresDisque = @(Get-Partition -DiskNumber $disk.Number | Where-Object { [int][char]$_.DriveLetter -ne 0 } |
                               ForEach-Object { ([string]$_.DriveLetter).ToUpper() })
            if ($lettresDisque.Count -eq 0) { $lettresDisque = @($Lettre.ToUpper()) }
        }
        if ($env:INSTALLEUR -and ($lettresDisque -contains $env:INSTALLEUR.Substring(0,1).ToUpper())) {
            throw "L'installateur est sur cette cle et serait efface. Copie Installer_RetroArch.bat sur ton Bureau et relance-le depuis le Bureau."
        }
        $listeLettres = ($lettresDisque | ForEach-Object { "$($_):" }) -join ', '
        Write-Host ""
        Write-Host "  !!! TOUT LE CONTENU DE LA CLE ($listeLettres) VA ETRE DEFINITIVEMENT EFFACE !!!" -ForegroundColor Red
        Write-Host "  (photos, documents, anciens jeux... tout ce qui est sur cette cle)" -ForegroundColor Red
        $mot = Read-Host "Pour confirmer, tape EFFACER en majuscules (autre chose = annuler)"
        if ($mot -cne 'EFFACER') { throw "Formatage annule par l'utilisateur : rien n'a ete modifie." }
    }

    Write-Host "`nC'est parti ! Tu n'as plus rien a faire, laisse la fenetre ouverte." -ForegroundColor Magenta
    $global:SwGlobal = [Diagnostics.Stopwatch]::StartNew()

    # -----------------------------------------------------------------
    #  ETAPE 1 : formatage / renommage
    # -----------------------------------------------------------------
    Debut-Etape 1 "Preparation de la cle (formatage / partitions / nom)"
    $LettreUSB = $null
    if ($mode -eq 'F' -and $peutPartitionner) {
        $n = $disk.Number
        $style = if ($disk.Size -lt 2TB) { 'MBR' } else { 'GPT' }

        Maj-Progression 0.05 "Effacement complet de la cle, ne la debranche pas..." -Force
        Clear-Disk -Number $n -RemoveData -RemoveOEM -Confirm:$false -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
        if ((Get-Disk -Number $n).PartitionStyle -eq 'RAW') {
            Initialize-Disk -Number $n -PartitionStyle $style
        }
        Maj-Progression 0.20 "Cle effacee, creation des partitions..." -Force

        # Plan : "Clef USB" en premier (mieux reconnue par TV, autoradio...), RetroBS ensuite
        $libre = [double](Get-Disk -Number $n).LargestFreeExtent
        $plan = @()
        if ($pctRA -lt 100) {
            $tailleUSB = [math]::Floor($libre * (100 - $pctRA) / 100 / 1MB) * 1MB
            $plan += ,@($NomUSB, $tailleUSB)
        }
        $plan += ,@($NomCle, 0)   # 0 = tout l'espace restant

        $numRA = $null; $numUSB = $null; $k = 0
        foreach ($pl in $plan) {
            $k++
            $debutPart = 0.20 + 0.70 * ($k - 1) / $plan.Count
            $pasPart   = 0.70 / $plan.Count
            Maj-Progression $debutPart "Creation de la partition '$($pl[0])'..." -Force
            if ($pl[1] -gt 0) { $p = New-Partition -DiskNumber $n -Size $pl[1] }
            else              { $p = New-Partition -DiskNumber $n -UseMaximumSize }
            Maj-Progression ($debutPart + $pasPart * 0.3) "Formatage $FS de '$($pl[0])'..." -Force
            Format-Volume -Partition $p -FileSystem $FS -NewFileSystemLabel $pl[0] -Confirm:$false -Force | Out-Null
            Maj-Progression ($debutPart + $pasPart * 0.8) "Attribution d'une lettre a '$($pl[0])'..." -Force
            $p = Get-Partition -DiskNumber $n -PartitionNumber $p.PartitionNumber
            if ([int][char]$p.DriveLetter -eq 0) {
                $prises = @((Get-PSDrive -PSProvider FileSystem).Name)
                $voulue = $null
                if ($pl[0] -eq $NomCle -and $prises -notcontains $Lettre) { $voulue = $Lettre }
                if (-not $voulue) {
                    foreach ($code in 68..90) { $l = [string][char]$code; if ($prises -notcontains $l) { $voulue = $l; break } }
                }
                Set-Partition -DiskNumber $n -PartitionNumber $p.PartitionNumber -NewDriveLetter $voulue
                $p = Get-Partition -DiskNumber $n -PartitionNumber $p.PartitionNumber
            }
            if ($pl[0] -eq $NomCle) { $numRA = $p.PartitionNumber } else { $numUSB = $p.PartitionNumber; $LettreUSB = [string]$p.DriveLetter }
            OK ("Partition '{0}' : {1:N1} Go -> lecteur {2}:" -f $pl[0], ($p.Size / 1GB), $p.DriveLetter)
        }
        Start-Sleep -Seconds 2
        $pRA = Get-Partition -DiskNumber $n -PartitionNumber $numRA
        if ([int][char]$pRA.DriveLetter -eq 0) { throw "Aucune lettre attribuee a la partition RetroBS. Debranche/rebranche la cle et relance avec le choix G." }
        $Lettre = [string]$pRA.DriveLetter
        $Racine = "$($Lettre):\"
        if (-not (Test-Path $Racine)) { throw "La partition RetroBS ($Racine) n'est pas accessible. Debranche/rebranche la cle et relance avec le choix G." }
    }
    elseif ($mode -eq 'F') {
        Maj-Progression 0.10 "Formatage en $FS en cours, ne debranche pas la cle..." -Force
        Format-Volume -DriveLetter $Lettre -FileSystem $FS -NewFileSystemLabel $NomCle -Force -Confirm:$false | Out-Null
        Maj-Progression 0.85 "Attente de la cle..." -Force
        Start-Sleep -Seconds 3
        if (-not (Test-Path $Racine)) { throw "La cle n'est plus accessible apres formatage. Debranche-la, rebranche-la et relance l'installateur avec le choix G." }
        OK "Cle formatee en $FS et nommee $NomCle"
    }
    else {
        try {
            Set-Volume -DriveLetter $Lettre -NewFileSystemLabel $NomCle -ErrorAction Stop
            OK "Cle renommee $NomCle"
        } catch {
            Alerte "Renommage impossible : renomme la cle a la main (clic droit sur la cle > Renommer > RetroBS)."
        }
    }
    # Chemins definitifs (la lettre a pu changer avec les partitions)
    $RAcle = Join-Path $Racine 'RetroArch'
    # Dossier de travail sur le disque de Windows (bien plus rapide que la cle)
    $Stage = Join-Path ([IO.Path]::GetTempPath()) 'RetroArchBS_install'
    try {
        $libreSys = (Get-PSDrive -Name ($Stage.Substring(0,1))).Free
        if ($libreSys -lt 4GB) {
            Alerte "Moins de 4 Go libres sur le disque Windows : le travail se fera directement sur la cle (plus lent)."
            $Stage = Join-Path $Racine '_temp_installation'
        }
    } catch { }
    if (Test-Path $Stage) { Remove-Item $Stage -Recurse -Force -ErrorAction SilentlyContinue }
    $RA        = Join-Path $Stage 'RetroArch'
    $Temp      = Join-Path $Stage '_telechargements'
    $BiosStage = Join-Path $Stage 'BIOS'
    foreach ($d in @($RA, $Temp, $BiosStage)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
    Info "RetroArch sera installe sur $Racine"
    Info "Dossier de travail temporaire : $Stage (supprime a la fin)"
    Fin-Etape

    # -----------------------------------------------------------------
    #  ETAPE 2 : arborescence
    # -----------------------------------------------------------------
    Debut-Etape 2 "Creation des dossiers et installation des BIOS"
    $dossiers = @(
      'RetroArch','BIOS','BIOS\dc','BIOS\pcsx2\bios','Assets_Perso','Assets_Perso\Icones_Consoles',
      'ROMs\PS1','ROMs\PS2','ROMs\Dreamcast','ROMs\N64','ROMs\GameCube','ROMs\Wii',
      'ROMs\GameGear','ROMs\NES','ROMs\SNES','ROMs\MegaDrive','ROMs\MasterSystem',
      'ROMs\GameBoy'
    )
    $k = 0
    foreach ($d in $dossiers) {
        $k++
        New-Item -ItemType Directory -Force -Path (Join-Path $Racine $d) | Out-Null
        Maj-Progression (0.5 * $k / $dossiers.Count) "Dossier : $d"
    }
    $k = 0
    foreach ($b in $global:BiosChoisis) {
        $k++
        $dest = Join-Path $Racine $b.Dest
        [IO.Directory]::CreateDirectory((Split-Path -Parent $dest)) | Out-Null
        [IO.File]::WriteAllBytes($dest, $b.Octets)
        OK ("BIOS installe : {0}" -f $b.Dest)
        Maj-Progression (0.5 + 0.5 * $k / [math]::Max($global:BiosChoisis.Count, 1)) ("BIOS : {0}" -f $b.Dest)
    }
    Fin-Etape

    # -----------------------------------------------------------------
    #  ETAPE 3 : RetroArch
    # -----------------------------------------------------------------
    Debut-Etape 3 "Telechargement et extraction de RetroArch"
    $global:Outil7z = Join-Path $Temp '7zr.exe'
    Telecharger 'https://www.7-zip.org/a/7zr.exe' $global:Outil7z 0 0.02 'Outil 7-Zip'

    Maj-Progression 0.02 "Recherche de la derniere version stable..." -Force
    $archive = Join-Path $Temp 'RetroArch.7z'
    $telechargeOK = $false
    try {
        $wc = New-Object Net.WebClient
        $wc.Headers.Add('User-Agent', 'Mozilla/5.0 (RetroArch-Portable-Installer)')
        $page = $wc.DownloadString("$Base/stable/")
        $versions = [regex]::Matches($page, '(\d+\.\d+\.\d+)/') |
                    ForEach-Object { [version]$_.Groups[1].Value } |
                    Sort-Object -Unique -Descending
        foreach ($v in ($versions | Select-Object -First 3)) {
            try {
                Telecharger "$Base/stable/$v/windows/x86_64/RetroArch.7z" $archive 0.02 0.60 "RetroArch $v"
                OK "RetroArch $v (version stable) telecharge"
                $telechargeOK = $true; break
            } catch { }
        }
    } catch { }
    if (-not $telechargeOK) {
        Telecharger "$Base/nightly/windows/x86_64/RetroArch.7z" $archive 0.02 0.60 "RetroArch (nightly)"
        OK "RetroArch (version nightly) telecharge"
    }

    $extrait = Join-Path $Temp 'ra'
    Extraire-7z $archive $extrait 0.60 0.96
    $exe = Get-ChildItem $extrait -Recurse -Filter 'retroarch.exe' | Select-Object -First 1
    if (-not $exe) { throw "retroarch.exe introuvable dans l'archive telechargee." }
    $elements = @(Get-ChildItem $exe.DirectoryName -Force)
    $k = 0
    foreach ($it in $elements) {
        $k++
        $cible = Join-Path $RA $it.Name
        if (Test-Path $cible) { Copy-Item $it.FullName $RA -Recurse -Force }
        else { Move-Item $it.FullName $cible -Force }
        Maj-Progression (0.96 + 0.04 * $k / [math]::Max($elements.Count, 1)) ("Mise en place : {0}" -f $it.Name)
    }
    OK "RetroArch installe"
    Fin-Etape

    # -----------------------------------------------------------------
    #  ETAPE 4 : coeurs
    # -----------------------------------------------------------------
    Debut-Etape 4 "Telechargement des coeurs (emulateurs)"
    $cores = [ordered]@{
      'PS1'                          = @('mednafen_psx_hw','swanstation','pcsx_rearmed')
      'PS1 (secours, tout BIOS)'     = @('pcsx_rearmed')
      'PS2'                          = @('pcsx2')
      'Dreamcast'                    = @('flycast')
      'N64'                          = @('mupen64plus_next')
      'GameCube + Wii'               = @('dolphin')
      'Mega Drive + Master S. + GG'  = @('genesis_plus_gx')
      'NES'                          = @('mesen','nestopia')
      'SNES'                         = @('snes9x')
      'Game Boy + Color'             = @('gambatte','sameboy')
    }
    $coresDir = Join-Path $RA 'cores'
    New-Item -ItemType Directory -Force $coresDir | Out-Null
    $coresInstalles = @()
    $echecs = @()
    $nbSys = $cores.Count; $iSys = 0
    foreach ($sys in $cores.Keys) {
        $a = $iSys / $nbSys; $b = ($iSys + 1) / $nbSys; $milieu = $a + ($b - $a) * 0.85
        $ok = $false
        foreach ($c in $cores[$sys]) {
            $zip = Join-Path $Temp "$c.zip"
            try {
                Telecharger "$Base/nightly/windows/x86_64/latest/${c}_libretro.dll.zip" $zip $a $milieu "$sys ($c)"
                Extraire-Zip $zip $coresDir $milieu $b "$sys ($c)"
                OK "$sys : $c"
                $coresInstalles += "${c}_libretro.dll"; $ok = $true; break
            } catch { Alerte "$c indisponible, essai du suivant" }
        }
        if (-not $ok) { $echecs += $sys; Write-Host "[ECHEC] $sys : aucun coeur trouve" -ForegroundColor Red }
        $iSys++
    }
    Get-ChildItem $coresDir -Filter '*.dll' | Where-Object { $coresInstalles -notcontains $_.Name } | Remove-Item -Force
    Fin-Etape

    # -----------------------------------------------------------------
    #  ETAPE 5 : ressources officielles
    # -----------------------------------------------------------------
    Debut-Etape 5 "Ressources (profils manette, infos, graphismes)"
    $besoinAssets = -not (Test-Path (Join-Path $RA 'assets\xmb'))
    # url, dossier de destination, part de l'etape
    $ressources = @(
      @("$Base/assets/frontend/info.zip",         (Join-Path $RA 'info'),         0.05, 'Infos des coeurs'),
      @("$Base/assets/frontend/autoconfig.zip",   (Join-Path $RA 'autoconfig'),   0.05, 'Profils manettes'),
      @("$Base/assets/frontend/database-rdb.zip", (Join-Path $RA 'database\rdb'), 0.45, 'Base de donnees des jeux'),
      @("$Base/assets/system/Dolphin.zip",        $BiosStage,                     0.15, 'Fichiers GameCube/Wii')
    )
    if ($besoinAssets) { $ressources += ,@("$Base/assets/frontend/assets.zip", (Join-Path $RA 'assets'), 0.30, 'Graphismes interface') }
    $sommeParts = ($ressources | ForEach-Object { $_[2] } | Measure-Object -Sum).Sum
    $pos = 0.0
    foreach ($r in $ressources) {
        $part = $r[2] / $sommeParts
        $a = $pos; $milieu = $pos + $part * 0.6; $b = $pos + $part
        $zip = Join-Path $Temp ([IO.Path]::GetFileName($r[0]))
        try {
            Telecharger $r[0] $zip $a $milieu $r[3]
            Extraire-Zip $zip $r[1] $milieu $b $r[3]
            OK $r[3]
        } catch { Alerte "Non telecharge : $($r[3])" }
        $pos = $b
    }
    # Allegement : on retire ce qui ne sert pas (beaucoup de petits fichiers lents a copier)
    Maj-Progression 0.98 "Allegement : suppression des fichiers inutiles..." -Force
    $avant = @(Get-ChildItem $RA -Recurse -File -Force).Count
    # (les graphismes de l'interface "assets" sont conserves en entier)
    foreach ($s in @('overlays','shaders\shaders_cg','shaders\shaders_glsl','shaders_cg','shaders_glsl','database\cursors')) {
        $p = Join-Path $RA $s
        if (Test-Path $p) { Remove-Item $p -Recurse -Force -ErrorAction SilentlyContinue }
    }
    $pa = Join-Path $RA 'autoconfig'
    if (Test-Path $pa) { Get-ChildItem $pa -Directory | Where-Object { @('xinput','dinput','sdl2') -notcontains $_.Name } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
    $garderRdb = @('Sony - PlayStation.rdb','Sony - PlayStation 2.rdb','Sega - Dreamcast.rdb','Nintendo - Nintendo 64.rdb',
                   'Nintendo - GameCube.rdb','Nintendo - Wii.rdb','Sega - Game Gear.rdb','Nintendo - Nintendo Entertainment System.rdb',
                   'Nintendo - Super Nintendo Entertainment System.rdb','Sega - Mega Drive - Genesis.rdb',
                   'Sega - Master System - Mark III.rdb','Nintendo - Game Boy.rdb','Nintendo - Game Boy Color.rdb')
    $pr = Join-Path $RA 'database\rdb'
    if (Test-Path $pr) { Get-ChildItem $pr -Recurse -File -Filter '*.rdb' | Where-Object { $garderRdb -notcontains $_.Name } | Remove-Item -Force -ErrorAction SilentlyContinue }
    $pi = Join-Path $RA 'info'
    if (Test-Path $pi) { Get-ChildItem $pi -File -Filter '*.info' | Where-Object { $coresInstalles -notcontains ($_.BaseName + '.dll') } | Remove-Item -Force -ErrorAction SilentlyContinue }
    $apres = @(Get-ChildItem $RA -Recurse -File -Force).Count
    OK ("Allegement : {0} fichiers inutiles retires ({1} fichiers a copier)" -f ($avant - $apres), $apres)
    Fin-Etape

    # -----------------------------------------------------------------
    #  ETAPE 6 : configuration RetroArch
    # -----------------------------------------------------------------
    Debut-Etape 6 "Configuration (portable, interface, manette Xbox)"
    $SansBOM = New-Object System.Text.UTF8Encoding($false)
    $cfgPath = Join-Path $RA 'retroarch.cfg'
    if (Test-Path $cfgPath) { Copy-Item $cfgPath "$cfgPath.sauvegarde" -Force }

    $cfg = @'
# ===== Langue et interface XMB epuree =====
user_language = "2"
menu_driver = "xmb"
# Theme "Monochrome" (valeur sure) : le lanceur y ajoute des icones de consoles en couleur
xmb_theme = "0"
xmb_shadows_enable = "true"
xmb_alpha_factor = "80"
menu_wallpaper_opacity = "0.400000"

# ===== Pochettes de jeux (telechargees automatiquement en naviguant) =====
menu_thumbnails = "3"
menu_left_thumbnails = "0"
network_on_demand_thumbnails = "true"
xmb_vertical_thumbnails = "false"
menu_icon_thumbnails = "0"
menu_thumbnail_upscale_threshold = "0"
menu_show_advanced_settings = "false"

# ===== Masquer les menus et onglets inutiles =====
menu_show_core_updater = "false"
menu_show_load_disc = "false"
menu_show_dump_disc = "false"
menu_show_eject_disc = "false"
menu_show_help = "false"
menu_show_restart_retroarch = "false"
menu_show_configurations = "false"
content_show_images = "false"
content_show_music = "false"
content_show_video = "false"
content_show_netplay = "false"
content_show_explore = "false"
content_show_favorites = "true"
content_show_history = "true"
content_show_playlists = "true"
content_show_add = "true"
content_show_settings = "true"

# ===== Mode 100 % portable (":" = dossier de retroarch.exe) =====
libretro_directory = ":\cores"
libretro_info_path = ":\info"
assets_directory = ":\assets"
joypad_autoconfig_dir = ":\autoconfig"
content_database_path = ":\database\rdb"
savefile_directory = ":\saves"
savestate_directory = ":\states"
screenshot_directory = ":\screenshots"
playlist_directory = ":\playlists"
thumbnails_directory = ":\thumbnails"
rgui_config_directory = ":\config"
input_remapping_directory = ":\config\remaps"
cache_directory = ":\cache"
log_dir = ":\logs"
global_core_options = "true"
core_options_path = ":\retroarch-core-options.cfg"
playlist_portable_paths = "true"
sort_savefiles_by_content_enable = "true"
sort_savestates_by_content_enable = "true"

# ===== Video =====
# Si ecran noir au demarrage : remplacer "vulkan" par "glcore"
video_driver = "vulkan"
driver_switch_enable = "true"
video_fullscreen = "true"
video_windowed_fullscreen = "true"
video_vsync = "true"

# ===== Comportement general =====
config_save_on_exit = "true"
# Journal RetroArch (RetroArch\logs) pour diagnostiquer un probleme
log_to_file = "true"
log_to_file_timestamp = "false"
pause_nonactive = "true"
quit_press_twice = "true"
savestate_thumbnail_enable = "true"

# ===== Manette Xbox Series X (filaire ET Bluetooth = XInput) =====
input_joypad_driver = "xinput"
input_autodetect_enable = "true"
input_max_users = "4"
# Touche "View" (2 petits carres) = touche de raccourci
input_enable_hotkey_btn = "6"
# View + Y = ouvrir le menu RetroArch
input_menu_toggle_btn = "3"
# View + Menu (3 traits) = fermer le jeu
input_close_content_btn = "7"
# View + RB = sauvegarde rapide / View + LB = chargement rapide
input_save_state_btn = "5"
input_load_state_btn = "4"
# View + croix droite/gauche = changer d'emplacement de sauvegarde
input_state_slot_increase_btn = "h0right"
input_state_slot_decrease_btn = "h0left"
# View + X = capture d'ecran
input_screenshot_btn = "2"
# Secours : appuyer sur les 2 sticks (L3 + R3) = menu
input_menu_toggle_gamepad_combo = "2"
'@
    [IO.File]::WriteAllText($cfgPath, $cfg, $SansBOM)
    OK "retroarch.cfg ecrit"
    New-Item -ItemType Directory -Force (Join-Path $RA 'config') | Out-Null
    [IO.File]::WriteAllText((Join-Path $RA 'config\region_bs.txt'), $global:RegionBS, [Text.Encoding]::ASCII)
    Maj-Progression 0.6 "Reglages HD des coeurs..." -Force

    $coreOpt = @'
beetle_psx_hw_internal_resolution = "4x"
reicast_internal_resolution = "1920x1440"
mupen64plus-rdp-plugin = "gliden64"
mupen64plus-EnableNativeResFactor = "4"
'@
    $coreOptPath = Join-Path $RA 'retroarch-core-options.cfg'
    if (-not (Test-Path $coreOptPath)) {
        [IO.File]::WriteAllText($coreOptPath, $coreOpt, $SansBOM)
        OK "Reglages HD PS1 / Dreamcast / N64"
    }
    Fin-Etape

    # -----------------------------------------------------------------
    #  ETAPE 7 : lanceur + nettoyage
    # -----------------------------------------------------------------
    Debut-Etape 7 "Copie sur la cle, lanceur et nettoyage"
    $prep = @'
# =====================================================================
#  preparer_interface.ps1  -  lance par Lancer_RetroArch.bat
#  1) Fond d'ecran : appose la version (ou cree un fond par defaut)
#  2) Photos des consoles : appliquees aux onglets du menu (theme Retroactive)
#  3) PS1 : choisit le coeur selon le BIOS (Beetle si SCPH-550x officiel)
#  4) Cree les listes de jeux (nom officiel + bon coeur) a chaque lancement
#  5) Ecrit chemins_auto.cfg (chemins portables)
#  Avec -Pochettes : telecharge les pochettes manquantes (en arriere-plan)
# =====================================================================
param([string]$Racine, [switch]$Pochettes)
$ErrorActionPreference = 'Stop'
$Version = '__VERSION__'
if (-not $Racine) { $Racine = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSCommandPath)) }
$Racine  = $Racine.TrimEnd('\')
$RA      = Join-Path $Racine 'RetroArch'
$Perso   = Join-Path $Racine 'Assets_Perso'
$DossCfg = Join-Path $RA 'config'
$Journal = Join-Path $RA 'logs\preparer_interface.log'
[IO.Directory]::CreateDirectory($DossCfg) | Out-Null
[IO.Directory]::CreateDirectory((Split-Path $Journal)) | Out-Null
function Noter($m) { try { Add-Content -Path $Journal -Value ("{0}  {1}" -f (Get-Date), $m) -Encoding ASCII } catch { } }
function Trouver($dossier, $nom) {
    foreach ($ext in @('png','jpg','jpeg')) { $p = Join-Path $dossier "$nom.$ext"; if (Test-Path $p) { return $p } }
    return $null
}
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$PNG = [System.Drawing.Imaging.ImageFormat]::Png

function Preparer-Graphique($bmp) {
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode     = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    return $g
}

# =====================================================================
# MODE POCHETTES (lance en arriere-plan apres le demarrage de RetroArch)
#  - lit les listes de jeux, cherche la pochette officielle la plus proche
#    du nom du fichier (meme si le nom n'est pas exact), la telecharge et
#    l'enregistre exactement la ou RetroArch la cherche.
#  - une image placee a cote du jeu (meme nom, .png ou .jpg) est prioritaire.
# =====================================================================
if ($Pochettes) {
    $verrou = Join-Path $DossCfg 'pochettes.lock'
    if ((Test-Path $verrou) -and (((Get-Date) - (Get-Item $verrou).LastWriteTime).TotalMinutes -lt 30)) { exit }
    Set-Content -Path $verrou -Value (Get-Date) -Encoding ASCII
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        # Le serveur thumbnails.libretro.com ne fournit plus la liste de ses fichiers (erreur 404) :
        #  - les NOMS officiels viennent des bases libretro-database (Redump / No-Intro)
        #  - les IMAGES viennent du depot officiel libretro-thumbnails (GitHub), serveur libretro en secours
        $SourcesNoms = @('https://raw.githubusercontent.com/libretro/libretro-database/master/metadat/redump/',
                         'https://raw.githubusercontent.com/libretro/libretro-database/master/metadat/no-intro/')
        $DossThumbs = Join-Path $RA 'thumbnails'
        $Cache      = Join-Path $RA 'cache\pochettes'
        $Listes     = Join-Path $RA 'playlists'
        [IO.Directory]::CreateDirectory($Cache) | Out-Null
        $region = 'Europe'
        $fReg = Join-Path $DossCfg 'region_bs.txt'
        if (Test-Path $fReg) { $region = (Get-Content $fReg -Raw).Trim() }
        $prefs = switch ($region) {
            'USA'   { @('usa','world','europe','canada','japan') }
            'Japon' { @('japan','world','asia','usa','europe') }
            default { @('europe','france','world','uk','germany','usa','japan') }
        }
        $romains = @{ 'ii'='2';'iii'='3';'iv'='4';'v'='5';'vi'='6';'vii'='7';'viii'='8';'ix'='9';'xi'='11';'xii'='12';'xiii'='13';'xiv'='14';'xv'='15' }

        function Normaliser([string]$s) {
            $s = $s.ToLowerInvariant()
            $s = [regex]::Replace($s, '\([^)]*\)|\[[^\]]*\]', ' ')
            $d = $s.Normalize([Text.NormalizationForm]::FormD)
            $sb = New-Object Text.StringBuilder
            foreach ($ch in $d.ToCharArray()) {
                if ([Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch) -ne [Globalization.UnicodeCategory]::NonSpacingMark) { [void]$sb.Append($ch) }
            }
            $s = $sb.ToString() -replace '&', ' and '
            $s = $s -replace '[^a-z0-9]+', ' '
            $mots = @()
            foreach ($m in ($s.Trim() -split '\s+')) {
                if (-not $m -or $m -eq 'the') { continue }
                if ($romains.ContainsKey($m)) { $m = $romains[$m] }
                $mots += $m
            }
            return ,$mots
        }
        # La pochette est aussi copiee en "titre" et "capture" : elle s'affiche
        # quel que soit le type de vignette choisi dans les reglages de RetroArch.
        function Dupliquer-Types([string]$dest) {
            foreach ($type in @('Named_Titles', 'Named_Snaps')) {
                $autre = $dest.Replace('\Named_Boxarts\', "\$type\")
                try {
                    if (-not (Test-Path -LiteralPath $autre) -or (Get-Item -LiteralPath $dest).LastWriteTime -gt (Get-Item -LiteralPath $autre).LastWriteTime) {
                        [IO.Directory]::CreateDirectory((Split-Path -Parent $autre)) | Out-Null
                        Copy-Item -LiteralPath $dest -Destination $autre -Force
                    }
                } catch { }
            }
        }
        function Nom-Vignette([string]$label) { return ($label -replace '[&\*/:`<>\?\\\|"]', '_') }
        function Url-Seg([string]$s) { return [Uri]::EscapeDataString($s) }

        function Telecharger-Texte([string]$url) {
            try {
                $wc = New-Object Net.WebClient
                $wc.Encoding = [Text.Encoding]::UTF8
                $wc.Headers.Add('User-Agent', 'Mozilla/5.0 (RetroBS)')
                return $wc.DownloadString($url)
            } catch { return $null }
        }
        function Telecharger-Png([string]$sys, [string]$nom, [string]$dest) {
            $fichier = (Url-Seg (Nom-Vignette $nom)) + '.png'
            $urls = @(
              ('https://raw.githubusercontent.com/libretro-thumbnails/{0}/master/Named_Boxarts/{1}' -f ($sys -replace ' ', '_'), $fichier),
              ('https://thumbnails.libretro.com/{0}/Named_Boxarts/{1}' -f (Url-Seg $sys), $fichier),
              ('http://thumbnails.libretro.com/{0}/Named_Boxarts/{1}' -f (Url-Seg $sys), $fichier)
            )
            foreach ($u0 in $urls) {
                $u = $u0
                # Le depot GitHub utilise des "liens" (petit texte contenant le vrai nom) : on les suit
                for ($saut = 0; $saut -lt 4; $saut++) {
                    try {
                        $wc = New-Object Net.WebClient
                        $wc.Headers.Add('User-Agent', 'Mozilla/5.0 (RetroBS)')
                        $octets = $wc.DownloadData($u)
                    } catch { break }
                    if ($octets.Length -gt 8 -and $octets[0] -eq 0x89 -and $octets[1] -eq 0x50 -and $octets[2] -eq 0x4E -and $octets[3] -eq 0x47) {
                        [IO.Directory]::CreateDirectory((Split-Path -Parent $dest)) | Out-Null
                        [IO.File]::WriteAllBytes($dest, $octets)
                        return $true
                    }
                    if ($octets.Length -lt 1024) {
                        $lien = [Text.Encoding]::UTF8.GetString($octets).Trim()
                        if ($lien -match '\.png$' -and $lien -notmatch '[\r\n]') {
                            $rel = ($lien -split '/' | ForEach-Object { if ($_ -eq '..' -or $_ -eq '.') { $_ } else { [Uri]::EscapeDataString($_) } }) -join '/'
                            $u = (New-Object Uri ((New-Object Uri $u), $rel)).AbsoluteUri
                            continue
                        }
                    }
                    break
                }
            }
            return $false
        }

        # Index des pochettes officielles d'un systeme (mis en cache 30 jours)
        $indexes = @{}
        function Index-Systeme([string]$sys) {
            if ($indexes.ContainsKey($sys)) { return $indexes[$sys] }
            $fc = Join-Path $Cache "$sys.noms.txt"
            if (-not (Test-Path $fc) -or ((Get-Date) - (Get-Item $fc).LastWriteTime).TotalDays -gt 30) {
                Write-Host "  Telechargement de la liste officielle des jeux : $sys..." -ForegroundColor DarkGray
                foreach ($src in $SourcesNoms) {
                    $dat = Telecharger-Texte ($src + (Url-Seg $sys) + '.dat')
                    if (-not $dat) { continue }
                    $noms = @([regex]::Matches($dat, '(?m)^\s*game\s*\(\s*\r?\n\s*name\s+"([^"]+)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
                    if ($noms.Count -gt 0) {
                        [IO.File]::WriteAllLines($fc, [string[]]$noms, (New-Object System.Text.UTF8Encoding($false)))
                        Noter ("Liste officielle {0} : {1} jeux" -f $sys, $noms.Count)
                        break
                    }
                }
            }
            $idx = @{ Exact = @{}; ParMot = @{} }
            if (Test-Path $fc) {
                foreach ($nom in [IO.File]::ReadAllLines($fc)) {
                    $mots = Normaliser $nom
                    if ($mots.Count -eq 0) { continue }
                    $tags = ([regex]::Matches($nom.ToLowerInvariant(), '\(([^)]*)\)') | ForEach-Object { $_.Groups[1].Value }) -join ','
                    $bonus = 0.0
                    for ($p = 0; $p -lt $prefs.Count; $p++) { if ($tags -match "\b$($prefs[$p])\b") { $bonus = 0.05 - 0.006 * $p; break } }
                    if ($tags -match 'beta|demo|proto|sample|kiosk|promo') { $bonus -= 0.08 }
                    $c = [pscustomobject]@{ Nom = $nom; Mots = $mots; Cle = ($mots -join ' '); Bonus = $bonus }
                    if (-not $idx.Exact.ContainsKey($c.Cle)) { $idx.Exact[$c.Cle] = New-Object System.Collections.ArrayList }
                    [void]$idx.Exact[$c.Cle].Add($c)
                    foreach ($mot in ($mots | Select-Object -Unique)) {
                        if ($mot.Length -lt 2) { continue }
                        if (-not $idx.ParMot.ContainsKey($mot)) { $idx.ParMot[$mot] = New-Object System.Collections.ArrayList }
                        [void]$idx.ParMot[$mot].Add($c)
                    }
                }
            }
            $indexes[$sys] = $idx
            return $idx
        }

        function Trouver-Pochettes([string]$label, $idx) {
            $m = Normaliser $label
            if ($m.Count -eq 0) { return @() }
            $cle = $m -join ' '
            $abrev = @{ 'e' = 'europe'; 'f' = 'france'; 'u' = 'usa'; 'j' = 'japan'; 'g' = 'germany'; 'fr' = 'france'; 'eu' = 'europe'; 'us' = 'usa'; 'jp' = 'japan'; 'pal' = 'europe' }
            $tagsLabel = @([regex]::Matches($label.ToLowerInvariant(), '\(([^)]*)\)') | ForEach-Object { $_.Groups[1].Value -split '\s*,\s*' } | Where-Object { $_ } |
                           ForEach-Object { if ($abrev.ContainsKey($_)) { $abrev[$_] } else { $_ } })
            $set = New-Object 'System.Collections.Generic.HashSet[string]'
            foreach ($x in $m) { [void]$set.Add($x) }
            $res = @()
            $vus = @{}
            $candidats = @()
            if ($idx.Exact.ContainsKey($cle)) { $candidats += @($idx.Exact[$cle]) }
            $rares = @($m | Select-Object -Unique | Where-Object { $_.Length -ge 2 -and $idx.ParMot.ContainsKey($_) } |
                       Sort-Object { $idx.ParMot[$_].Count } | Select-Object -First 2)
            foreach ($r in $rares) { $candidats += @($idx.ParMot[$r]) }
            foreach ($c in $candidats) {
                if ($vus.ContainsKey($c.Nom)) { continue }
                $vus[$c.Nom] = $true
                if ($c.Nom -ieq $label) { $s = 3.0 }
                elseif ($c.Cle -eq $cle) { $s = 1.0 }
                elseif ($m.Count -ge 2 -and $c.Cle.StartsWith($cle + ' ')) { $s = 0.92 - 0.01 * ($c.Mots.Count - $m.Count) }
                elseif ($c.Mots.Count -ge 2 -and $cle.StartsWith($c.Cle + ' ')) { $s = 0.86 - 0.01 * ($m.Count - $c.Mots.Count) }
                elseif ($set.Count -ge 2 -and @($set | Where-Object { $c.Mots -notcontains $_ }).Count -eq 0) { $s = 0.84 - 0.01 * ($c.Mots.Count - $set.Count) }
                else {
                    $inter = 0
                    foreach ($x in ($c.Mots | Select-Object -Unique)) { if ($set.Contains($x)) { $inter++ } }
                    $s = 0.85 * (2.0 * $inter / ($set.Count + $c.Mots.Count))
                }
                $s += $c.Bonus
                # Meme region / langue que ton fichier (ex. "France") : prioritaire
                $tc = $c.Nom.ToLowerInvariant()
                foreach ($tg in $tagsLabel) { if ($tg.Length -ge 2 -and $tc.Contains("($tg") -or $tc.Contains(" $tg)") -or $tc.Contains(", $tg")) { $s += 0.06; break } }
                if ($s -ge 0.72) { $res += [pscustomobject]@{ Nom = $c.Nom; Score = $s } }
            }
            return @($res | Sort-Object Score -Descending | Select-Object -First 6 | ForEach-Object { $_.Nom })
        }

        $trouvees = 0; $perso = 0; $manquantes = @()
        Write-Host "Verification des pochettes de jeux..." -ForegroundColor Cyan
        foreach ($fl in (Get-ChildItem $Listes -Filter '*.lpl' -ErrorAction SilentlyContinue)) {
            $sys = $fl.BaseName
            try { $liste = Get-Content -LiteralPath $fl.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { continue }
            foreach ($it in @($liste.items)) {
                if (-not $it.label) { continue }
                $dest = Join-Path $DossThumbs ("{0}\Named_Boxarts\{1}.png" -f $sys, (Nom-Vignette $it.label))
                # 1) Image personnelle a cote du jeu (prioritaire)
                $baseJeu = [IO.Path]::Combine([IO.Path]::GetDirectoryName($it.path), [IO.Path]::GetFileNameWithoutExtension($it.path))
                $imgPerso = $null
                foreach ($ext in @('.png', '.jpg', '.jpeg')) { if (Test-Path -LiteralPath ($baseJeu + $ext)) { $imgPerso = $baseJeu + $ext; break } }
                if ($imgPerso) {
                    if (-not (Test-Path -LiteralPath $dest) -or (Get-Item -LiteralPath $imgPerso).LastWriteTime -gt (Get-Item -LiteralPath $dest).LastWriteTime) {
                        try {
                            [IO.Directory]::CreateDirectory((Split-Path -Parent $dest)) | Out-Null
                            $img = [System.Drawing.Image]::FromFile($imgPerso)
                            try { $img.Save($dest, $PNG) } finally { $img.Dispose() }
                            $perso++
                            Write-Host ("  [OK] {0} (pochette perso)" -f $it.label) -ForegroundColor Green
                        } catch { Noter "Pochette perso $imgPerso : $($_.Exception.Message)" }
                    }
                    if (Test-Path -LiteralPath $dest) { Dupliquer-Types $dest }
                    continue
                }
                if (Test-Path -LiteralPath $dest) { Dupliquer-Types $dest; continue }
                # 2) Pochette officielle la plus proche
                $soeurs = @{ 'Nintendo - Game Boy' = 'Nintendo - Game Boy Color'; 'Nintendo - Game Boy Color' = 'Nintendo - Game Boy';
                             'Nintendo - GameCube' = 'Nintendo - Wii'; 'Nintendo - Wii' = 'Nintendo - GameCube' }
                $nom = $null
                foreach ($sysRech in (@($sys) + @($soeurs[$sys]) | Where-Object { $_ })) {
                    $idx = Index-Systeme $sysRech
                    foreach ($cand in (@($it.label) + @(Trouver-Pochettes $it.label $idx) | Select-Object -Unique)) {
                        if (Telecharger-Png $sysRech $cand $dest) { $nom = $cand; break }
                    }
                    if ($nom) { break }
                }
                if ($nom) {
                    $trouvees++
                    Dupliquer-Types $dest
                    Noter ("Pochette : {0}  <=  {1}" -f $it.label, $nom)
                    Write-Host ("  [OK] {0}" -f $it.label) -ForegroundColor Green
                } else {
                    $manquantes += ("{0} | {1}" -f $sys, $it.label)
                    Write-Host ("  [--] {0} : introuvable" -f $it.label) -ForegroundColor Yellow
                }
            }
        }
        $fm = Join-Path $RA 'logs\pochettes_manquantes.txt'
        if ($manquantes.Count -gt 0) {
            $entete = @(
              'POCHETTES INTROUVABLES',
              'Solution : place une image (png ou jpg) A COTE du jeu, avec EXACTEMENT le meme nom.',
              'Exemple : ROMs\PS1\Mon Jeu.cue  ->  ROMs\PS1\Mon Jeu.png',
              'Ou renomme le jeu avec son titre complet (ex. "Tomb Raider III - Adventures of Lara Croft (Europe)").',
              '')
            [IO.File]::WriteAllLines($fm, [string[]]($entete + $manquantes))
        } elseif (Test-Path $fm) { Remove-Item $fm -Force }
        Noter ("Pochettes : {0} telechargee(s), {1} perso, {2} introuvable(s)" -f $trouvees, $perso, $manquantes.Count)

        # Rapport : pour chaque console, nombre de jeux et de pochettes presentes
        $rapport = @("DIAGNOSTIC DES POCHETTES  -  $(Get-Date)", "Dossier des pochettes : $DossThumbs", '')
        foreach ($fl in (Get-ChildItem $Listes -Filter '*.lpl' -ErrorAction SilentlyContinue)) {
            try { $liste = Get-Content -LiteralPath $fl.FullName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $rapport += "$($fl.Name) : liste illisible"; continue }
            $its = @($liste.items); $ok = 0; $exemple = $null
            foreach ($it in $its) {
                $p = Join-Path $DossThumbs ("{0}\Named_Boxarts\{1}.png" -f $fl.BaseName, (Nom-Vignette $it.label))
                if (Test-Path -LiteralPath $p) { $ok++ } elseif (-not $exemple) { $exemple = $p }
            }
            $rapport += ("{0} : {1} jeu(x), {2} pochette(s) presente(s)" -f $fl.BaseName, $its.Count, $ok)
            if ($exemple) { $rapport += "   manquante attendue ici : $exemple" }
        }
        [IO.File]::WriteAllLines((Join-Path $RA 'logs\diagnostic_pochettes.txt'), [string[]]$rapport)
        Write-Host ("Pochettes : {0} nouvelle(s), {1} perso, {2} introuvable(s)" -f $trouvees, $perso, $manquantes.Count) -ForegroundColor Cyan
    } catch { Noter "Pochettes : $($_.Exception.Message)" }
    finally { Remove-Item $verrou -Force -ErrorAction SilentlyContinue }
    exit
}

# ---------------------------------------------------------------------
# 1) FOND D'ECRAN AVEC VERSION
# ---------------------------------------------------------------------
$src  = Trouver $Perso 'fond_ecran'
$dst  = Join-Path $DossCfg 'fond_ecran_bs.png'
$marq = Join-Path $DossCfg 'fond_ecran_bs.txt'
$wall = $src
try {
    $signature = "$Version|$src|" + $(if ($src) { (Get-Item $src).LastWriteTimeUtc.Ticks } else { 'defaut' })
    $aJour = (Test-Path $dst) -and (Test-Path $marq) -and ((Get-Content $marq -Raw).Trim() -eq $signature)
    if (-not $aJour) {
        $W = 1920; $H = 1080
        $bmp = New-Object System.Drawing.Bitmap $W, $H
        $g = Preparer-Graphique $bmp
        if ($src) {
            $img = [System.Drawing.Image]::FromFile($src)
            try {
                $ech = [math]::Max($W / $img.Width, $H / $img.Height)
                $w2 = [single]($img.Width * $ech); $h2 = [single]($img.Height * $ech)
                $g.DrawImage($img, [single](($W - $w2) / 2), [single](($H - $h2) / 2), $w2, $h2)
            } finally { $img.Dispose() }
        } else {
            $rect = New-Object System.Drawing.Rectangle 0, 0, $W, $H
            $c1 = [System.Drawing.Color]::FromArgb(255, 8, 12, 28)
            $c2 = [System.Drawing.Color]::FromArgb(255, 38, 16, 58)
            $grad = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $c1, $c2, ([single]35)
            $g.FillRectangle($grad, $rect); $grad.Dispose()
            $fG = New-Object System.Drawing.Font 'Segoe UI', ([single]120), ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
            $bG = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(35, 255, 255, 255))
            $tG = $g.MeasureString('RetroArch BS', $fG)
            $g.DrawString('RetroArch BS', $fG, $bG, [single]($W - $tG.Width - 60), [single]($H - $tG.Height - 120))
            $fG.Dispose(); $bG.Dispose()
        }
        # Cartouche de version en bas a droite
        $f  = New-Object System.Drawing.Font 'Segoe UI', ([single]34), ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
        $tt = $g.MeasureString($Version, $f)
        $x  = [single]($W - $tt.Width - 50); $y = [single]($H - $tt.Height - 40)
        $bF = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(150, 0, 0, 0))
        $g.FillRectangle($bF, [single]($x - 18), [single]($y - 8), [single]($tt.Width + 36), [single]($tt.Height + 16))
        $g.DrawString($Version, $f, [System.Drawing.Brushes]::White, $x, $y)
        $f.Dispose(); $bF.Dispose(); $g.Dispose()
        $bmp.Save($dst, $PNG); $bmp.Dispose()
        [IO.File]::WriteAllText($marq, $signature)
        Noter "Fond d'ecran genere : $dst"
    }
    $wall = $dst
} catch { Noter "Fond d'ecran : $($_.Exception.Message)" }

# ---------------------------------------------------------------------
# 2) PHOTOS DES CONSOLES SUR LES ONGLETS
# ---------------------------------------------------------------------
$map = [ordered]@{
  'PS1'          = @('Sony - PlayStation')
  'PS2'          = @('Sony - PlayStation 2')
  'Dreamcast'    = @('Sega - Dreamcast')
  'N64'          = @('Nintendo - Nintendo 64')
  'GameCube'     = @('Nintendo - GameCube')
  'Wii'          = @('Nintendo - Wii')
  'GameGear'     = @('Sega - Game Gear')
  'NES'          = @('Nintendo - Nintendo Entertainment System')
  'SNES'         = @('Nintendo - Super Nintendo Entertainment System')
  'MegaDrive'    = @('Sega - Mega Drive - Genesis')
  'MasterSystem' = @('Sega - Master System - Mark III')
  'GameBoy'      = @('Nintendo - Game Boy', 'Nintendo - Game Boy Color')
}
$Icones = Join-Path $Perso 'Icones_Consoles'
$Theme  = Join-Path $RA 'assets\xmb\monochrome\png'
$Coul   = Join-Path $RA 'assets\xmb\retroactive\png'
$Sauv   = Join-Path $Theme '_origine'
if (Test-Path $Theme) {
    foreach ($k in $map.Keys) {
        $photo = Trouver $Icones $k
        foreach ($nom in $map[$k]) {
            try {
                $cible  = Join-Path $Theme "$nom.png"
                $orig   = Join-Path $Sauv  "$nom.png"
                $repere = Join-Path $Sauv  "$nom.applique"
                # Source : ta photo en priorite, sinon l'icone en couleur du theme Retroactive
                $source = $photo
                if (-not $source) { $c = Join-Path $Coul "$nom.png"; if (Test-Path $c) { $source = $c } }
                if ($source) {
                    [IO.Directory]::CreateDirectory($Sauv) | Out-Null
                    if ((Test-Path $cible) -and -not (Test-Path $orig)) { Copy-Item $cible $orig -Force }
                    $sig = "$source|" + (Get-Item $source).LastWriteTimeUtc.Ticks
                    $etat = if (Test-Path $cible) { "$sig|" + (Get-Item $cible).Length } else { '' }
                    if (-not (Test-Path $repere) -or -not (Test-Path $cible) -or ((Get-Content $repere -Raw).Trim() -ne $etat)) {
                        $img = [System.Drawing.Image]::FromFile($source)
                        try {
                            $bmp = New-Object System.Drawing.Bitmap 256, 256
                            $g = Preparer-Graphique $bmp
                            $g.Clear([System.Drawing.Color]::Transparent)
                            $ech = [math]::Min(244 / $img.Width, 244 / $img.Height)
                            $w2 = [single]($img.Width * $ech); $h2 = [single]($img.Height * $ech)
                            $g.DrawImage($img, [single]((256 - $w2) / 2), [single]((256 - $h2) / 2), $w2, $h2)
                            $g.Dispose(); $bmp.Save($cible, $PNG); $bmp.Dispose()
                        } finally { $img.Dispose() }
                        [IO.File]::WriteAllText($repere, ("$sig|" + (Get-Item $cible).Length))
                        Noter "Icone d'onglet : $nom <= $source"
                    }
                } elseif (Test-Path $repere) {
                    if (Test-Path $orig) { Copy-Item $orig $cible -Force }
                    Remove-Item $repere -Force
                    Noter "Icone d'origine restauree : $nom"
                }
            } catch { Noter "Icone $nom : $($_.Exception.Message)" }
        }
    }
} else {
    Noter "ATTENTION : dossier assets\xmb\monochrome absent : relance l'installateur avec le choix G"
}

# ---------------------------------------------------------------------
# 3) PS1 : BEETLE PSX HW si BIOS officiel reconnu, sinon PCSX REARMED
# ---------------------------------------------------------------------
$Cores = Join-Path $RA 'cores'
$region = 'Europe'
$fReg = Join-Path $DossCfg 'region_bs.txt'
if (Test-Path $fReg) { $region = (Get-Content $fReg -Raw).Trim() }
$biosRef = @{
  'Europe' = @('scph5502.bin', '32736f17079d0b2b7024407c39bd3050')
  'USA'    = @('scph5501.bin', '490f666e1afb15b7362b406ed1cea246')
  'Japon'  = @('scph5500.bin', '8dd7d5296a650fac7319bce665a6a53c')
}
$ref = $biosRef[$region]; if (-not $ref) { $ref = $biosRef['Europe'] }
$fPS1 = Join-Path $Racine "BIOS\$($ref[0])"
$biosOfficiel = $false
try {
    if (Test-Path $fPS1) { $biosOfficiel = ((Get-FileHash -LiteralPath $fPS1 -Algorithm MD5).Hash.ToLower() -eq $ref[1]) }
    # PCSX ReARMed cherche scph1001.bin : on lui fournit le BIOS present
    $fRe = Join-Path $Racine 'BIOS\scph1001.bin'
    if (-not $biosOfficiel -and (Test-Path $fPS1) -and -not (Test-Path $fRe)) { Copy-Item $fPS1 $fRe -Force }
} catch { Noter "BIOS PS1 : $($_.Exception.Message)" }
$ordrePS1 = if ($biosOfficiel) { @('mednafen_psx_hw', 'pcsx_rearmed', 'swanstation') } else { @('pcsx_rearmed', 'swanstation', 'mednafen_psx_hw') }
Noter ("PS1 : BIOS {0} officiel = {1} -> coeur prefere {2}" -f $ref[0], $biosOfficiel, $ordrePS1[0])

# ---------------------------------------------------------------------
# 4) LISTES DE JEUX AUTOMATIQUES
# ---------------------------------------------------------------------
function Chemin-Coeur([string[]]$noms) {
    foreach ($n in $noms) { $p = Join-Path $Cores "${n}_libretro.dll"; if (Test-Path $p) { return $p } }
    return $null
}
function Nom-Coeur([string]$dll) {
    if (-not $dll) { return 'DETECT' }
    $base = [IO.Path]::GetFileNameWithoutExtension($dll)
    $inf = Join-Path $RA "info\$base.info"
    try {
        if (Test-Path $inf) {
            $l = Get-Content $inf | Where-Object { $_ -match '^\s*display_name\s*=' } | Select-Object -First 1
            if ($l) { return ($l -replace '^\s*display_name\s*=\s*"?', '' -replace '"\s*$', '') }
        }
    } catch { }
    return $base
}
# PS1 : un jeu en .bin sans son .cue n'est pas lisible par les emulateurs.
# On cree automatiquement le .cue manquant (y compris pour les jeux en plusieurs pistes).
function Creer-CueManquants([string]$dir) {
    $bins = @(Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -ieq '.bin' })
    if ($bins.Count -eq 0) { return }
    $refs = @{}
    foreach ($c in (Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -ieq '.cue' })) {
        foreach ($l in (Get-Content -LiteralPath $c.FullName -ErrorAction SilentlyContinue)) {
            if ($l -match '^\s*FILE\s+"([^"]+)"' -or $l -match '^\s*FILE\s+(\S+)') {
                $refs[[IO.Path]::Combine($c.DirectoryName, $matches[1]).ToLower()] = $true
            }
        }
    }
    $groupes = @{}
    foreach ($b in $bins) {
        if ($refs.ContainsKey($b.FullName.ToLower())) { continue }
        if ($b.Length % 2352 -ne 0) { Noter "BIN ignore (taille non standard) : $($b.Name)"; continue }
        $base = [IO.Path]::GetFileNameWithoutExtension($b.Name)
        $piste = 1
        if ($base -match '^(.*?)\s*\(Track\s*(\d+)\)\s*$') { $base = $matches[1]; $piste = [int]$matches[2] }
        $cle = [IO.Path]::Combine($b.DirectoryName, $base).ToLower()
        if (-not $groupes.ContainsKey($cle)) { $groupes[$cle] = @{ Dossier = $b.DirectoryName; Base = $base; Pistes = @() } }
        $groupes[$cle].Pistes += [pscustomobject]@{ N = $piste; Nom = $b.Name }
    }
    foreach ($g in $groupes.Values) {
        $cue = Join-Path $g.Dossier ($g.Base + '.cue')
        if (Test-Path -LiteralPath $cue) { continue }
        $lignes = @()
        $num = 0
        foreach ($p in ($g.Pistes | Sort-Object N)) {
            $num++
            $lignes += ('FILE "{0}" BINARY' -f $p.Nom)
            if ($num -eq 1) {
                $lignes += ('  TRACK {0:D2} MODE2/2352' -f $num)
                $lignes += '    INDEX 01 00:00:00'
            } else {
                $lignes += ('  TRACK {0:D2} AUDIO' -f $num)
                $lignes += '    INDEX 00 00:00:00'
                $lignes += '    INDEX 01 00:02:00'
            }
        }
        try {
            [IO.File]::WriteAllText($cue, (($lignes -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
            Noter ("Fichier .cue cree automatiquement : {0} ({1} piste(s))" -f $cue, $num)
        } catch { Noter "Creation du .cue impossible : $cue : $($_.Exception.Message)" }
    }
}
try {
    $ROMs   = Join-Path $Racine 'ROMs'
    $Listes = Join-Path $RA 'playlists'
    [IO.Directory]::CreateDirectory($Listes) | Out-Null
    $systemes = @(
      @{ D = 'PS1';          L = 'Sony - PlayStation';                             E = @('cue','chd','pbp','m3u','ccd','toc');          C = $ordrePS1 },
      @{ D = 'PS2';          L = 'Sony - PlayStation 2';                           E = @('iso','chd','cso','cue');                      C = @('pcsx2') },
      @{ D = 'Dreamcast';    L = 'Sega - Dreamcast';                               E = @('gdi','chd','cdi','cue','m3u');                C = @('flycast') },
      @{ D = 'N64';          L = 'Nintendo - Nintendo 64';                         E = @('z64','n64','v64','zip','7z');                 C = @('mupen64plus_next') },
      @{ D = 'GameCube';     L = 'Nintendo - GameCube';                            E = @('iso','rvz','gcm','ciso','gcz','wia');         C = @('dolphin') },
      @{ D = 'Wii';          L = 'Nintendo - Wii';                                 E = @('iso','rvz','wbfs','wad','ciso','gcz','wia');  C = @('dolphin') },
      @{ D = 'GameGear';     L = 'Sega - Game Gear';                               E = @('gg','zip','7z');                              C = @('genesis_plus_gx') },
      @{ D = 'NES';          L = 'Nintendo - Nintendo Entertainment System';       E = @('nes','fds','unf','unif','zip','7z');          C = @('mesen','nestopia') },
      @{ D = 'SNES';         L = 'Nintendo - Super Nintendo Entertainment System'; E = @('sfc','smc','fig','swc','bs','zip','7z');      C = @('snes9x') },
      @{ D = 'MegaDrive';    L = 'Sega - Mega Drive - Genesis';                    E = @('md','gen','smd','bin','zip','7z');            C = @('genesis_plus_gx') },
      @{ D = 'MasterSystem'; L = 'Sega - Master System - Mark III';                E = @('sms','zip','7z');                             C = @('genesis_plus_gx') },
      @{ D = 'GameBoy';      L = 'Nintendo - Game Boy';                            E = @('gb','gbc','zip','7z');                        C = @('gambatte','sameboy');
         X = @{ 'gbc' = 'Nintendo - Game Boy Color' } }
    )
    $parListe = @{}; $coeurListe = @{}; $toutes = @()
    foreach ($s in $systemes) {
        $coeur = Chemin-Coeur $s.C
        $noms = @($s.L); if ($s.X) { $noms += @($s.X.Values) }
        foreach ($n in $noms) { $coeurListe[$n] = $coeur; $toutes += $n }
        $dir = Join-Path $ROMs $s.D
        if (-not (Test-Path $dir)) { continue }
        if ($s.D -eq 'PS1') { Creer-CueManquants $dir }
        $fichiers = @(Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue |
                      Where-Object { $s.E -contains $_.Extension.TrimStart('.').ToLower() })
        # Jeux multi-disques : les .cue cites dans un .m3u ne sont pas listes en double
        $exclus = @{}
        foreach ($m in ($fichiers | Where-Object { $_.Extension -ieq '.m3u' })) {
            foreach ($ligne in (Get-Content -LiteralPath $m.FullName -ErrorAction SilentlyContinue)) {
                $ligne = $ligne.Trim()
                if ($ligne -and -not $ligne.StartsWith('#')) {
                    try { $exclus[[IO.Path]::GetFullPath((Join-Path $m.DirectoryName $ligne)).ToLower()] = $true } catch { }
                }
            }
        }
        foreach ($fi in $fichiers) {
            if ($exclus.ContainsKey($fi.FullName.ToLower())) { continue }
            $ext = $fi.Extension.TrimStart('.').ToLower()
            $liste = $s.L
            if ($s.X -and $s.X.ContainsKey($ext)) { $liste = $s.X[$ext] }
            if ($s.D -eq 'GameBoy' -and $ext -eq 'zip') {
                try {
                    $z = [IO.Compression.ZipFile]::OpenRead($fi.FullName)
                    try { if (@($z.Entries | Where-Object { $_.Name -like '*.gbc' }).Count -gt 0) { $liste = 'Nintendo - Game Boy Color' } } finally { $z.Dispose() }
                } catch { }
            }
            if (-not $parListe.ContainsKey($liste)) { $parListe[$liste] = New-Object System.Collections.ArrayList }
            $cp = $coeurListe[$liste]
            [void]$parListe[$liste].Add([ordered]@{
                path      = $fi.FullName
                label     = [IO.Path]::GetFileNameWithoutExtension($fi.Name)
                core_path = $(if ($cp) { $cp } else { 'DETECT' })
                core_name = (Nom-Coeur $cp)
                crc32     = 'DETECT'
                db_name   = "$liste.lpl"
            })
        }
    }
    $nbJeux = 0
    foreach ($l in ($toutes | Select-Object -Unique)) {
        $fl = Join-Path $Listes "$l.lpl"
        $items = $parListe[$l]
        if (-not $items -or $items.Count -eq 0) {
            if (Test-Path $fl) { Remove-Item $fl -Force }
            continue
        }
        $tri = @($items | Sort-Object { $_.label })
        $cp = $coeurListe[$l]
        $obj = [ordered]@{
            version                = '1.5'
            default_core_path      = $(if ($cp) { $cp } else { '' })
            default_core_name      = $(if ($cp) { Nom-Coeur $cp } else { '' })
            label_display_mode     = 0
            right_thumbnail_mode   = 0
            left_thumbnail_mode    = 0
            sort_mode              = 0
            base_content_directory = ''
            items                  = $tri
        }
        $json = ConvertTo-Json -InputObject $obj -Depth 6
        [IO.File]::WriteAllText($fl, $json, (New-Object System.Text.UTF8Encoding($false)))
        $nbJeux += $tri.Count
        Noter ("Liste '{0}' : {1} jeu(x)" -f $l, $tri.Count)
    }
    Noter "Listes de jeux generees : $nbJeux jeu(x) au total"
} catch { Noter "Listes de jeux : $($_.Exception.Message)" }

# ---------------------------------------------------------------------
# 5) CHEMINS PORTABLES
# ---------------------------------------------------------------------
$videoOK = $true
try {
    $vl = Get-Content (Join-Path $RA 'retroarch.cfg') | Where-Object { $_ -match '^\s*video_driver\s*=' } | Select-Object -First 1
    if ($vl -and ($vl -notmatch '"(vulkan|glcore|gl|d3d11|d3d12)"')) { $videoOK = $false; Noter "Pilote video incompatible detecte ($vl) : retour a glcore" }
} catch { }
$lignes = @(
  'menu_driver = "xmb"',
  'xmb_theme = "0"',
  ('system_directory = "{0}"'       -f (Join-Path $Racine 'BIOS')),
  ('rgui_browser_directory = "{0}"' -f (Join-Path $Racine 'ROMs')),
  ('thumbnails_directory = "{0}"'   -f (Join-Path $RA 'thumbnails')),
  'menu_thumbnails = "3"',
  'menu_left_thumbnails = "0"',
  ('menu_wallpaper = "{0}"'         -f $(if ($wall) { $wall } else { '' }))
)
if (-not $videoOK) { $lignes += 'video_driver = "glcore"' }
[IO.File]::WriteAllText((Join-Path $RA 'chemins_auto.cfg'), (($lignes -join "`r`n") + "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
'@
    $dossOutils = Join-Path $RA 'outils'
    New-Item -ItemType Directory -Force $dossOutils | Out-Null
    [IO.File]::WriteAllText((Join-Path $dossOutils 'preparer_interface.ps1'), $prep.Replace('__VERSION__', $VersionBS), [Text.Encoding]::ASCII)
    OK "Script d'interface (version, fond d'ecran, photos des consoles)"
    Maj-Progression 0.02 "Lanceur..." -Force

    $lisez = @'
PHOTOS DES CONSOLES (affichees sur les onglets du menu RetroArch)
==================================================================
Depose ici UNE image par console (PNG ou JPG) avec EXACTEMENT ces noms :

  PS1.png        PS2.png         Dreamcast.png    N64.png
  GameCube.png   Wii.png         GameGear.png     NES.png
  SNES.png       MegaDrive.png   MasterSystem.png GameBoy.png

- GameBoy.png sert aussi pour la Game Boy Color.
- Conseil : une photo detouree (PNG a fond transparent) rend bien mieux.
- Les photos sont appliquees automatiquement au prochain lancement
  de Lancer_RetroArch.bat.
- Pour revenir a l'icone d'origine : supprime simplement la photo.
- N'utilise que des images que tu as le droit d'utiliser.
'@
    [IO.File]::WriteAllText((Join-Path $Racine 'Assets_Perso\Icones_Consoles\LISEZMOI.txt'), $lisez.Replace("`n", "`r`n").Replace("`r`r", "`r"), [Text.Encoding]::ASCII)
    [IO.File]::WriteAllText((Join-Path $RA 'VERSION_BS.txt'), $VersionBS, [Text.Encoding]::ASCII)


    $bat = @'
@echo off
title __VERSION__
set "RACINE=%~dp0"
if "%RACINE:~-1%"=="\" set "RACINE=%RACINE:~0,-1%"
set "RA=%RACINE%\RetroArch"
rem Chemins de secours (remplaces par preparer_interface.ps1 s'il fonctionne)
> "%RA%\chemins_auto.cfg" (
  echo menu_driver = "xmb"
  echo system_directory = "%RACINE%\BIOS"
  echo rgui_browser_directory = "%RACINE%\ROMs"
  echo menu_wallpaper = "%RACINE%\Assets_Perso\fond_ecran.png"
)
echo Demarrage de __VERSION__...
if exist "%RA%\outils\preparer_interface.ps1" powershell -NoProfile -ExecutionPolicy Bypass -File "%RA%\outils\preparer_interface.ps1" -Racine "%RACINE%" >nul 2>&1
rem Pochettes manquantes : telechargees AVANT le demarrage (seulement les nouvelles)
if exist "%RA%\outils\preparer_interface.ps1" powershell -NoProfile -ExecutionPolicy Bypass -File "%RA%\outils\preparer_interface.ps1" -Racine "%RACINE%" -Pochettes
start "" "%RA%\retroarch.exe" --config "%RA%\retroarch.cfg" --appendconfig "%RA%\chemins_auto.cfg"
'@
    $bat = $bat.Replace('__VERSION__', $VersionBS)
    [IO.File]::WriteAllText((Join-Path $Racine 'Lancer_RetroArch.bat'), $bat, [Text.Encoding]::ASCII)
    OK "Lancer_RetroArch.bat cree a la racine de la cle"
    # Sauvegarde de l'ancienne configuration presente sur la cle
    $cfgCle = Join-Path $RAcle 'retroarch.cfg'
    if (Test-Path $cfgCle) { Copy-Item $cfgCle "$cfgCle.sauvegarde" -Force }

    # Verification de la place disponible sur la cle
    $besoin = [double](Get-ChildItem $RA, $BiosStage -Recurse -File -Force | Measure-Object Length -Sum).Sum
    $libreCle = [double](Get-PSDrive -Name $Lettre).Free
    if ($libreCle -lt $besoin) { throw ("Pas assez de place sur la cle : {0:N0} Mo necessaires, {1:N0} Mo libres." -f ($besoin / 1MB), ($libreCle / 1MB)) }

    Info ("Copie de {0:N0} Mo vers la cle..." -f ($besoin / 1MB))
    Copier-Arbo $RA $RAcle 0.05 0.92 @('retroarch-core-options.cfg')
    Copier-Arbo $BiosStage (Join-Path $Racine 'BIOS') 0.92 0.95
    # Coeurs en trop d'une ancienne installation
    $cc = Join-Path $RAcle 'cores'
    if (Test-Path $cc) { Get-ChildItem $cc -Filter '*.dll' | Where-Object { $coresInstalles -notcontains $_.Name } | Remove-Item -Force -ErrorAction SilentlyContinue }
    # Les photos de consoles seront reappliquees au prochain lancement
    foreach ($th in @('monochrome', 'retroactive')) {
        $po = Join-Path $RAcle "assets\xmb\$th\png\_origine"
        if (Test-Path $po) { Get-ChildItem $po -Filter '*.applique' | Remove-Item -Force -ErrorAction SilentlyContinue }
    }
    $RA = $RAcle
    OK "RetroArch copie sur la cle"

    Maj-Progression 0.97 "Suppression du dossier temporaire du PC..." -Force
    Remove-Item $Stage -Recurse -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path $Stage)) { OK "Dossier temporaire supprime : aucune trace laissee sur le PC" }
    Fin-Etape

    # -----------------------------------------------------------------
    #  FIN
    # -----------------------------------------------------------------
    Write-Progress -Id 1 -Activity 'Etape' -Completed
    Write-Progress -Id 0 -Activity 'Installation' -Completed
    Write-Host ""
    Write-Host "  ######################################################" -ForegroundColor Green
    Write-Host "  #      RETROARCH BS v0.1-beta : INSTALLATION OK       #" -ForegroundColor Green
    Write-Host "  ######################################################" -ForegroundColor Green
    Write-Host ("  Duree totale : {0}" -f (Fmt-Duree $global:SwGlobal.Elapsed.TotalSeconds)) -ForegroundColor Green
    if ($echecs.Count -gt 0) { Alerte "Coeurs non installes : $($echecs -join ', ')" }
    Write-Host ""
    Write-Host ("  Partition jeux   : {0}  ({1})" -f $Racine, $NomCle) -ForegroundColor Green
    if ($LettreUSB) { Write-Host ("  Partition perso  : {0}:\  ({1}) - pour tes fichiers personnels" -f $LettreUSB, $NomUSB) -ForegroundColor Green }
    Write-Host ""
    Write-Host "  BIOS :" -ForegroundColor Cyan
    if ($global:BiosChoisis.Count -gt 0) { foreach ($b in $global:BiosChoisis) { OK ("{0}{1}" -f $Racine, $b.Dest) } }
    else { Info "Aucun BIOS installe par l'installateur." }
    foreach ($m in $global:BiosManquants) {
        Alerte ("{0} ({1}) : a deposer dans {2}{3}" -f $m.Console, $m.Statut, $Racine, $m.Dest)
    }
    Write-Host ""
    Write-Host "  Prochaines etapes :"
    Write-Host "   1. Mets tes jeux dans  $($Racine)ROMs\<console>"
    Write-Host "   2. Mets tes BIOS dans  $($Racine)BIOS"
    Write-Host "   3. (Option) fond d'ecran : $($Racine)Assets_Perso\fond_ecran.png"
    Write-Host "   4. (Option) photos des consoles : $($Racine)Assets_Perso\Icones_Consoles\"
    Write-Host "   5. Tes jeux apparaissent tout seuls a chaque lancement, pochettes telechargees en arriere-plan"
    Write-Host "      (pochette perso : une image png/jpg du MEME NOM a cote du jeu)"
    Write-Host "   6. Double-clic sur      $($Racine)Lancer_RetroArch.bat"
    Write-Host ""
    $go = Read-Host "Ouvrir la cle USB dans l'Explorateur maintenant ? (O/N)"
    if ($go -match '^[Oo]') { Start-Process explorer.exe $Racine }
}
catch {
    Write-Progress -Id 1 -Activity 'Etape' -Completed
    Write-Progress -Id 0 -Activity 'Installation' -Completed
    Write-Host "`n[ERREUR] $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Copie ce message dans la conversation avec Claude (ne le colle pas dans PowerShell)." -ForegroundColor Yellow
}
finally {
    if ($Stage -and (Test-Path $Stage)) {
        Remove-Item $Stage -Recurse -Force -ErrorAction SilentlyContinue
        Info "Dossier temporaire nettoye : $Stage"
    }
}
Read-Host "`nAppuie sur Entree pour fermer"
