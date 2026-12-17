# Gives UnrealWorld's look "Black" the colours of BoroUI.
# It replaces one colour table in UnrealWorld\Ui.lua and keeps a backup beside it.
# Run apply.cmd (double click) with the game closed; run it again after every UnrealWorld update.
# Undo: apply.cmd -Restore
param([string]$Path, [switch]$Restore)

$ErrorActionPreference = "Stop"
if (-not $Path) { $Path = Join-Path $PSScriptRoot "..\..\..\UnrealWorld\Ui.lua" }
if (-not (Test-Path -LiteralPath $Path)) {
    Write-Host "UnrealWorld\Ui.lua not found at: $Path"
    Write-Host "Start again with the file's place: apply.cmd -Path ""C:\...\Interface\AddOns\UnrealWorld\Ui.lua"""
    exit 1
}
$Path = (Resolve-Path -LiteralPath $Path).Path
$backup = "$Path.before-boroui"
$utf8 = New-Object System.Text.UTF8Encoding($false)

if ($Restore) {
    if (-not (Test-Path -LiteralPath $backup)) { Write-Host "No backup found: $backup"; exit 1 }
    Copy-Item -LiteralPath $backup -Destination $Path -Force
    Write-Host "UnrealWorld's own colours are back."
    exit 0
}

$text = [System.IO.File]::ReadAllText($Path, $utf8)
if ($text.Contains("BoroUI colours")) { Write-Host "Already done, nothing changed."; exit 0 }

# The table of the look "Black": UnrealWorld's warm colour on the left, BoroUI's on the right.
$table = @'
local BLACK = { -- BoroUI colours (BoroUI\Extras\UnrealWorldLook)
	["1d150d"] = "20170c", ["120d08"] = "17100a", ["0c0906"] = "0c0804", ["0a0805"] = "0a0703", ["17110a"] = "17100a",
	["070504"] = "070503", ["1a1208"] = "120c07",
	["7d5f2e"] = "33302d", ["d8b062"] = "4a4744", ["ffc86e"] = "4a4744",
	["9e7a3d"] = "3a3734", ["503c1e"] = "262321", ["2f2414"] = "2c1f0f", ["7a5d2d"] = "4f4b47",
	["5a1d12"] = "2c1f0f", ["2e0c07"] = "17100a", ["a27a37"] = "3a3734", ["73281a"] = "3d2c16", ["3c120b"] = "20170c",
	["54411f"] = "3d2c16", ["8a6a33"] = "5a4a36", ["3a2c16"] = "291d0f", ["2a2012"] = "20170c", ["4a391f"] = "3d2c16",
	["5a4628"] = "4f3a1c", ["3a2f20"] = "2c1f0f",
	["17120a"] = "17100a", ["7d5f2f"] = "4f4b47", ["d8b063"] = "e0a64a", ["4d3614"] = "3d2c16", ["ffd200"] = "e0a64a", ["8e0000"] = "2c1f0f",
	["f1e6cf"] = "f4ece1", ["b4a587"] = "b3a189", ["8d8069"] = "a08d74",
	["ffd36b"] = "e0a64a", ["c99a45"] = "c8791e", ["ffd278"] = "e0a64a", ["fff0c4"] = "efc078", ["9e8559"] = "8a5314",
}
'@
$table = $table.TrimEnd() -replace "`r", ""
if ($text.Contains("`r`n")) { $table = $table -replace "`n", "`r`n" }

$find = New-Object System.Text.RegularExpressions.Regex('local BLACK = \{.*?\n\}', [System.Text.RegularExpressions.RegexOptions]::Singleline)
if ($find.Matches($text).Count -ne 1) {
    Write-Host "This version of UnrealWorld is built differently; nothing changed."
    exit 1
}
Copy-Item -LiteralPath $Path -Destination $backup -Force
$new = $find.Replace($text, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $table }, 1)
[System.IO.File]::WriteAllText($Path, $new, $utf8)
Write-Host "Done. Backup: $backup"
Write-Host "In the game: /uw s, then pick the look ""Black"" (or /reload if it is picked already)."
