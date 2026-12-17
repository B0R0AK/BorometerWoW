# Gives UnrealWorld's look "Black" the colours of BoroUI.
# It changes a few lines in UnrealWorld\Ui.lua and Window.lua and keeps a backup beside each file.
# Run apply.cmd (double click) with the game closed; run it again after every UnrealWorld update.
# Undo: apply.cmd -Restore
param([string]$Path, [switch]$Restore)

$ErrorActionPreference = "Stop"
if (-not $Path) { $Path = Join-Path $PSScriptRoot "..\..\..\UnrealWorld" }
if (-not (Test-Path -LiteralPath (Join-Path $Path "Ui.lua"))) {
    Write-Host "UnrealWorld not found at: $Path"
    Write-Host "Start again with its folder: apply.cmd -Path ""C:\...\Interface\AddOns\UnrealWorld"""
    exit 1
}
$utf8 = New-Object System.Text.UTF8Encoding($false)
$mark = "BoroUI colours"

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
	["ffd36b"] = "e0a64a", ["c99a45"] = "d9cdbb", ["ffd278"] = "e0a64a", ["fff0c4"] = "efc078", ["9e8559"] = "8a5314",
}
'@
$table = $table.TrimEnd() -replace "`r", ""

# Each change: file, what it is, the text to find (a pattern when "regex" is set), the new text.
$changes = @(
    @{ file = "Ui.lua"; what = "colour table"; regex = $true; find = 'local BLACK = \{.*?\n\}'; put = $table },
    @{ file = "Ui.lua"; what = "title and foot bar"
       find = 'return { 0.02, 0.02, 0.02 }, { 0.05, 0.05, 0.05 } end'
       put = 'return { 0.09, 0.063, 0.039 }, { 0.125, 0.09, 0.047 } end' },
    @{ file = "Window.lua"; what = "map title"
       find = 'if Black() then local c = ns.U.MAP_SIGN t:SetTextColor'
       put = 'if Black() then local c = ns.U.C.ink t:SetTextColor' }
)

$files = @{}
foreach ($c in $changes) { $files[$c.file] = $true }
foreach ($name in @($files.Keys)) {
    $file = Join-Path $Path $name
    $backup = "$file.before-boroui"
    if ($Restore) {
        if (Test-Path -LiteralPath $backup) { Copy-Item -LiteralPath $backup -Destination $file -Force; Write-Host "${name}: back to UnrealWorld's own." }
        continue
    }
    $text = [System.IO.File]::ReadAllText($file, $utf8)
    if ($text.Contains($mark)) {
        # Changed by an earlier run: start again from the backup.
        if (-not (Test-Path -LiteralPath $backup)) { Write-Host "${name}: changed before, but its backup is gone. Reinstall UnrealWorld, then run this again."; exit 1 }
        $text = [System.IO.File]::ReadAllText($backup, $utf8)
    } else {
        Copy-Item -LiteralPath $file -Destination $backup -Force
    }
    $crlf = $text.Contains("`r`n")
    $done = 0
    foreach ($c in $changes) {
        if ($c.file -ne $name) { continue }
        $pattern = $c.find
        if (-not $c.regex) { $pattern = [System.Text.RegularExpressions.Regex]::Escape($pattern) }
        $find = New-Object System.Text.RegularExpressions.Regex($pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)
        if ($find.Matches($text).Count -ne 1) { Write-Host "${name}: $($c.what) not found in this version, left as it is."; continue }
        $put = $c.put
        if ($crlf) { $put = $put -replace "`n", "`r`n" }
        $text = $find.Replace($text, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $put }, 1)
        $done++
    }
    if ($done -eq 0) { continue }
    # The mark tells the next run that this file is changed.
    if (-not $text.Contains($mark)) { $text = $text.TrimEnd() + $(if ($crlf) { "`r`n" } else { "`n" }) + "-- $mark" + $(if ($crlf) { "`r`n" } else { "`n" }) }
    [System.IO.File]::WriteAllText($file, $text, $utf8)
    Write-Host "${name}: $done change(s) written. Backup: $backup"
}
if (-not $Restore) { Write-Host "In the game: /uw s, then pick the look ""Black"" (or /reload if it is picked already)." }
