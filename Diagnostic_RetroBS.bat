<# :
@echo off
title Diagnostic RetroBS
rem ==================================================================
rem  Diagnostic_RetroBS.bat - a placer A LA RACINE de la cle RetroBS
rem  Cree Diagnostic_RetroBS.txt (aucune modification de la cle).
rem ==================================================================
set "RACINE=%~dp0"
if "%RACINE:~-1%"=="\" set "RACINE=%RACINE:~0,-1%"
echo Diagnostic en cours, patiente quelques secondes...
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ([IO.File]::ReadAllText('%~f0'))"
exit /b
#>

$ErrorActionPreference = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Racine = $env:RACINE
if (-not $Racine) { $Racine = (Get-Location).Path }
$RA      = Join-Path $Racine 'RetroArch'
$Sortie  = Join-Path $Racine 'Diagnostic_RetroBS.txt'
$R = New-Object System.Collections.Generic.List[string]
function L([string]$t = '') { $R.Add($t) }
function Titre([string]$t) { L ''; L ('=' * 70); L $t; L ('=' * 70) }

Titre 'GENERAL'
L ("Date            : {0}" -f (Get-Date))
L ("Windows         : {0}" -f [Environment]::OSVersion.VersionString)
L ("PowerShell      : {0}" -f $PSVersionTable.PSVersion)
L ("Racine de la cle: {0}" -f $Racine)
L ("retroarch.exe   : {0}" -f (Test-Path (Join-Path $RA 'retroarch.exe')))
$fv = Join-Path $RA 'VERSION_BS.txt'
if (Test-Path $fv) { L ("Version RetroBS : {0}" -f (Get-Content $fv -Raw).Trim()) }
try {
    $vi = (Get-Item (Join-Path $RA 'retroarch.exe')).VersionInfo
    L ("Version RetroArch : {0}" -f $vi.ProductVersion)
} catch { }

Titre 'REGLAGES (retroarch.cfg)'
$cfg = Join-Path $RA 'retroarch.cfg'
if (Test-Path $cfg) {
    Get-Content $cfg | Where-Object { $_ -match 'thumbnail|menu_driver|video_driver|xmb_theme|playlist_|menu_wallpaper|rgui_browser' } | ForEach-Object { L $_ }
} else { L 'retroarch.cfg ABSENT' }

Titre 'REGLAGES IMPOSES AU LANCEMENT (chemins_auto.cfg)'
$ca = Join-Path $RA 'chemins_auto.cfg'
if (Test-Path $ca) { Get-Content $ca | ForEach-Object { L $_ } } else { L 'chemins_auto.cfg ABSENT' }

Titre 'LISTES DE JEUX (playlists)'
$Listes = Join-Path $RA 'playlists'
$jeux = @()
foreach ($fl in (Get-ChildItem $Listes -Filter '*.lpl' -ErrorAction SilentlyContinue)) {
    try {
        $j = Get-Content -LiteralPath $fl.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
        $its = @($j.items)
        L ("{0} : {1} jeu(x)" -f $fl.Name, $its.Count)
        foreach ($it in ($its | Select-Object -First 5)) {
            L ("   label='{0}'  db_name='{1}'  fichier existe={2}" -f $it.label, $it.db_name, (Test-Path -LiteralPath $it.path))
            L ("   chemin : {0}" -f $it.path)
            $jeux += [pscustomobject]@{ Sys = $fl.BaseName; Db = $it.db_name; Label = $it.label }
        }
    } catch { L ("{0} : ILLISIBLE ({1})" -f $fl.Name, $_.Exception.Message) }
}
if (-not (Get-ChildItem $Listes -Filter '*.lpl' -ErrorAction SilentlyContinue)) { L 'Aucune liste de jeux trouvee' }

Titre 'DOSSIER DES POCHETTES (thumbnails)'
$Th = Join-Path $RA 'thumbnails'
if (Test-Path $Th) {
    foreach ($d in (Get-ChildItem $Th -Directory)) {
        foreach ($t in (Get-ChildItem $d.FullName -Directory)) {
            $png = @(Get-ChildItem $t.FullName -File -ErrorAction SilentlyContinue)
            L ("{0}\{1} : {2} fichier(s)" -f $d.Name, $t.Name, $png.Count)
            foreach ($p in ($png | Select-Object -First 5)) { L ("   {0}  ({1:N0} octets)" -f $p.Name, $p.Length) }
        }
    }
} else { L "Dossier ABSENT : $Th" }

Titre 'POCHETTES ATTENDUES POUR LES JEUX (5 premiers par console)'
foreach ($g in $jeux) {
    $sys = if ($g.Db) { $g.Db -replace '\.lpl$', '' } else { $g.Sys }
    $nom = ($g.Label -replace '[&\*/:`<>\?\\\|"]', '_') + '.png'
    $p = Join-Path $Th (Join-Path $sys (Join-Path 'Named_Boxarts' $nom))
    L ("{0}  ->  {1}" -f $(if (Test-Path -LiteralPath $p) { 'PRESENTE ' } else { 'ABSENTE  ' }), $p)
}

Titre 'CONNEXION AU SERVEUR DES POCHETTES'
try {
    $proxy = [Net.WebRequest]::DefaultWebProxy.GetProxy([Uri]'https://thumbnails.libretro.com/')
    L ("Proxy utilise   : {0}" -f $proxy)
} catch { }
$systemes = @($jeux | ForEach-Object { if ($_.Db) { $_.Db -replace '\.lpl$', '' } else { $_.Sys } } | Select-Object -Unique)
if ($systemes.Count -eq 0) { $systemes = @('Sony - PlayStation') }
foreach ($sys in ($systemes | Select-Object -First 3)) {
    $noms = @()
    foreach ($src in @('redump', 'no-intro')) {
        $url = "https://raw.githubusercontent.com/libretro/libretro-database/master/metadat/$src/" + [Uri]::EscapeDataString($sys) + '.dat'
        try {
            $wc = New-Object Net.WebClient; $wc.Encoding = [Text.Encoding]::UTF8
            $wc.Headers.Add('User-Agent', 'Mozilla/5.0 (RetroBS)')
            $dat = $wc.DownloadString($url)
            $noms = @([regex]::Matches($dat, '(?m)^\s*game\s*\(\s*\r?\n\s*name\s+"([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
            L ("OK     liste officielle {0} ({1}) : {2} jeux" -f $sys, $src, $noms.Count)
            break
        } catch { L ("--     liste officielle {0} ({1}) : {2}" -f $sys, $src, $_.Exception.Message) }
    }
    foreach ($g in ($jeux | Where-Object { ($(if ($_.Db) { $_.Db -replace '\.lpl$', '' } else { $_.Sys })) -eq $sys } | Select-Object -First 3)) {
        $mot = ($g.Label -split '[\s\(\[\-_\.]+' | Where-Object { $_.Length -ge 3 } | Select-Object -First 1)
        if ($mot) {
            $prop = @($noms | Where-Object { $_ -like "*$mot*" } | Select-Object -First 6)
            L ("       '{0}' -> noms officiels proches : {1}" -f $g.Label, $(if ($prop) { $prop -join ' | ' } else { 'aucun' }))
        }
        $img = 'https://raw.githubusercontent.com/libretro-thumbnails/' + ($sys -replace ' ', '_') + '/master/Named_Boxarts/' + [Uri]::EscapeDataString(($g.Label -replace '[&\*/:`<>\?\\\|"]', '_') + '.png')
        try {
            $wc = New-Object Net.WebClient; $wc.Headers.Add('User-Agent', 'Mozilla/5.0 (RetroBS)')
            $b = $wc.DownloadData($img)
            $type = if ($b.Length -gt 4 -and $b[1] -eq 0x50 -and $b[2] -eq 0x4E) { 'image PNG' } else { 'lien vers : ' + [Text.Encoding]::UTF8.GetString($b).Trim() }
            L ("OK     pochette exacte '{0}' sur GitHub : {1:N0} octets ({2})" -f $g.Label, $b.Length, $type)
        } catch { L ("--     pochette exacte '{0}' sur GitHub : {1}" -f $g.Label, $_.Exception.Message) }
    }
}

Titre 'JOURNAUX'
foreach ($f in @('logs\diagnostic_pochettes.txt', 'logs\pochettes_manquantes.txt')) {
    $p = Join-Path $RA $f
    if (Test-Path $p) { L "--- $f"; Get-Content $p | Select-Object -First 40 | ForEach-Object { L $_ } } else { L "--- $f : absent" }
}
$p = Join-Path $RA 'logs\preparer_interface.log'
if (Test-Path $p) { L '--- logs\preparer_interface.log (30 dernieres lignes)'; Get-Content $p | Select-Object -Last 30 | ForEach-Object { L $_ } }
$p = Join-Path $RA 'logs\retroarch.log'
if (Test-Path $p) {
    L '--- logs\retroarch.log (lignes sur les vignettes, erreurs, 40 max)'
    Get-Content $p | Where-Object { $_ -match 'thumb|vignette|error|erreur|fail|warn' } | Select-Object -Last 40 | ForEach-Object { L $_ }
} else { L '--- logs\retroarch.log : absent' }

[IO.File]::WriteAllLines($Sortie, [string[]]$R)
Write-Host ""
Write-Host "Diagnostic termine : $Sortie" -ForegroundColor Green
Write-Host "Copie son contenu dans la conversation avec Claude." -ForegroundColor Yellow
try { Start-Process notepad.exe $Sortie } catch { }
Read-Host "Appuie sur Entree pour fermer"
