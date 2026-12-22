# Stash-Outfit installer: copies the mod into a VISE runner folder and, if needed, links the game folder for vise-textures.
# Works offline, needs no admin rights and changes no game file. Also: Install.ps1 -Runner <folder> -Game <folder>
param([string]$Runner, [string]$Game)
$ErrorActionPreference = 'Stop'
function Stop-Install($text) { Write-Host "`n$text" -ForegroundColor Red; exit 1 }
function Read-Folder($text) {
    Add-Type -AssemblyName System.Windows.Forms
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = $text
    if ($d.ShowDialog() -ne 'OK') { Stop-Install 'Cancelled. Nothing was installed.' }
    $d.SelectedPath
}
function Test-Game($folder) { $folder -and (Test-Path -LiteralPath (Join-Path $folder 'data\ttdb\props\ttdb_props_1_3.ttpf')) }

$here = $PSScriptRoot
if (-not $Runner) { $Runner = Read-Folder 'Choose your runner folder: the one with the game runner .exe, "plugins" and "scripts" (LarpMoreBetter: its "bin" folder).' }
$Runner = (Resolve-Path -LiteralPath $Runner).Path.TrimEnd('\')
foreach ($need in 'plugins\vise-luau.asi', 'plugins\vise-vfs.asi', 'plugins\vise-textures.asi', 'scripts\lib\body_prop.luau', 'scripts\lib\ui_kit.luau') {
    if (-not (Test-Path -LiteralPath (Join-Path $Runner $need))) { Stop-Install "$need is missing in $Runner. Install VISE 0.9.5 there first, or choose the right folder. Nothing was installed." }
}
$running = Get-Process | Where-Object { $_.Path -and $_.Path.StartsWith("$Runner\", [StringComparison]::OrdinalIgnoreCase) }
if ($running) { Stop-Install 'The game is running. Close it and start the installer again. Nothing was installed.' }

# vise-textures looks for the game beside the runner's .exe, or in a folder called "game" next to the runner folder
$link = Join-Path (Split-Path $Runner) 'game'
$makeLink = $false
if (-not (Test-Game $Runner) -and -not (Test-Game $link)) {
    if (Test-Path -LiteralPath $link) { Stop-Install "$link exists but is not the GTA VI folder. Rename it and start again. Nothing was installed." }
    if (-not $Game) { $Game = Read-Folder 'Choose your GTA VI game folder: the one with "data", "common.rpf" and "levels.rpf".' }
    if (-not (Test-Game $Game)) { Stop-Install "$Game is not the GTA VI folder (data\ttdb is missing). Nothing was installed." }
    $makeLink = $true
}

$script = Join-Path $Runner 'scripts\outfit_bag.luau'
if (Test-Path -LiteralPath $script) {
    if ((Get-FileHash -LiteralPath $script).Hash -ne (Get-FileHash -LiteralPath (Join-Path $here 'scripts\outfit_bag.luau')).Hash) {
        Copy-Item -LiteralPath $script "$script.old" -Force
        Write-Host 'Your previous script is kept as scripts\outfit_bag.luau.old'
    }
}
foreach ($part in 'mods\stream\addon', 'mods\textures\outfit_bag', 'scripts\outfit_bag') {
    $to = Join-Path $Runner $part
    New-Item -ItemType Directory -Force $to | Out-Null
    Copy-Item -Path (Join-Path $here "$part\*") -Destination $to -Force
}
Copy-Item -LiteralPath (Join-Path $here 'scripts\outfit_bag.luau') $script -Force
if ($makeLink) {
    New-Item -ItemType Junction -Path $link -Target (Resolve-Path -LiteralPath $Game).Path | Out-Null
    Write-Host "Linked $link to your game folder. To undo, delete only the link, not the files in it."
}
Write-Host "`nStash-Outfit 1.0.0 is installed. Start the game, open a car's trunk and press B." -ForegroundColor Green
