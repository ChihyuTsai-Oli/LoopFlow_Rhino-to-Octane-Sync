#Requires -Version 5.1
# R2O G02: rhproj -> rhp -> drop auto RUI -> stage product files -> yak
$ErrorActionPreference = "Stop"

$Spike = $PSScriptRoot
$RepoRoot = (Resolve-Path (Join-Path $Spike "..\..\..")).Path
$Toolbar = Join-Path $RepoRoot "wip\docs\toolbar"
$Rhproj = Join-Path $Spike "loopflow-rhino-to-octanerender-sync.rhproj"
$RhinoCode = "C:\Program Files\Rhino 8\System\RhinoCode.exe"
$Yak = "C:\Program Files\Rhino 8\System\yak.exe"

if (-not (Test-Path -LiteralPath $Rhproj)) {
    Write-Host "Missing $Rhproj"
    Write-Host "Save the Script Editor project as this filename. See README.md."
    exit 1
}
if (-not (Test-Path -LiteralPath $RhinoCode)) {
    Write-Host "RhinoCode.exe not found: $RhinoCode"
    exit 1
}

Write-Host "Building $Rhproj"
& $RhinoCode project build $Rhproj
if ($LASTEXITCODE -ne 0) {
    throw "RhinoCode project build failed: $LASTEXITCODE"
}

Get-ChildItem -LiteralPath $Spike -Filter "*.rui" -File -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host "Removing auto-generated RUI $($_.Name)"
    Remove-Item -LiteralPath $_.FullName -Force
}

$AutoRuiDir = Join-Path $Spike "build\rh8"
if (Test-Path -LiteralPath $AutoRuiDir) {
    Get-ChildItem -LiteralPath $AutoRuiDir -Filter "*.rui" -File -ErrorAction SilentlyContinue | ForEach-Object {
        Write-Host "Removing auto-generated RUI $($_.Name)"
        Remove-Item -LiteralPath $_.FullName -Force
    }
}

$Stage = Join-Path $Spike "build\yak-stage"
if (Test-Path -LiteralPath $Stage) {
    Remove-Item -LiteralPath $Stage -Recurse -Force
}
New-Item -ItemType Directory -Path $Stage | Out-Null
Copy-Item -LiteralPath (Join-Path $Spike "manifest.yml") -Destination (Join-Path $Stage "manifest.yml")

$Icon = Join-Path $Toolbar "icon.png"
if (Test-Path -LiteralPath $Icon) {
    Copy-Item -LiteralPath $Icon -Destination (Join-Path $Stage "icon.png") -Force
    Write-Host "Staged icon.png"
}

$StagedRhp = Get-ChildItem -LiteralPath (Join-Path $Spike "build\rh8") -Filter "*.rhp" -File -ErrorAction SilentlyContinue | Select-Object -First 1
if ($null -eq $StagedRhp) {
    throw "RhinoCode did not produce an .rhp"
}
Copy-Item -LiteralPath $StagedRhp.FullName -Destination (Join-Path $Stage $StagedRhp.Name) -Force
Write-Host "Staged $($StagedRhp.Name)"

$ProductRui = Get-ChildItem -LiteralPath $Toolbar -Filter "*.rui" -File -ErrorAction SilentlyContinue | Select-Object -First 1
if ($null -eq $ProductRui) {
    throw "Missing product RUI in wip/docs/toolbar"
}
# Rhino loads only the .rui whose name matches the .rhp.
$RuiName = "$($StagedRhp.Name)".Replace(".rhp", ".rui")
if ($RuiName -ne "LoopFlow R2O.rui") {
    throw "product RUI name is [$RuiName]"
}
$RuiDest = Join-Path $Stage $RuiName
Copy-Item -LiteralPath $ProductRui.FullName -Destination $RuiDest -Force
if (-not (Test-Path -LiteralPath $RuiDest)) {
    throw "product RUI was not staged as $RuiName"
}
Write-Host "Staged product RUI $RuiName (matches rhp)"

$ManifestPath = Join-Path $Spike "manifest.yml"
$ManifestText = Get-Content -LiteralPath $ManifestPath -Raw
if ($ManifestText -notmatch '(?m)^version:\s*(\S+)') {
    throw "manifest.yml missing version"
}
$YakVersion = $Matches[1].Trim()
if ([string]::IsNullOrWhiteSpace($YakVersion)) {
    throw "manifest.yml version is empty"
}

$Templates = Join-Path $Stage "templates"
$LuaDest = Join-Path $Templates "lua"
New-Item -ItemType Directory -Force -Path $LuaDest | Out-Null
$LuaSrc = Join-Path $RepoRoot "wip\src\octane\entrypoints"
if (-not (Test-Path -LiteralPath $LuaSrc)) {
    throw "Missing Octane Lua: $LuaSrc"
}
Get-ChildItem -LiteralPath $LuaSrc -File | Where-Object {
    $_.Extension -in @(".lua", ".txt")
} | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $LuaDest $_.Name) -Force
}
Set-Content -LiteralPath (Join-Path $Templates ".loopflow_yak_version") -Value $YakVersion -Encoding ascii -NoNewline
# Loaded by every script when an AI runs it. Kept outside lua so it stays out of the Octane menu.
Copy-Item -LiteralPath (Join-Path $RepoRoot "wip\src\octane\ai_guide.lua") -Destination $Templates -Force
Write-Host "Staged Octane lua templates (stamp $YakVersion)"

# AI guides and public help. ai.guide() reads them from templates.
$Guides = Get-ChildItem -LiteralPath (Join-Path $RepoRoot "wip\docs\ai") -Filter "AI_GUIDE*.md" -File
if (@($Guides).Count -ne 2) {
    throw "Expected AI_GUIDE.md and AI_GUIDE_TW.md in wip/docs/ai"
}
$Guides | Copy-Item -Destination $Templates -Force
$Help = Join-Path $Templates "help"
New-Item -ItemType Directory -Force -Path $Help | Out-Null
Get-ChildItem -LiteralPath (Join-Path $RepoRoot "docs") -Filter "*.md" -File | Copy-Item -Destination $Help -Force
Write-Host "Staged AI guides and help"

# Plain copy of the product code. Rhino unpacks libs only after the first command runs,
# so an AI could not connect right after installation without this.
$Lib = Join-Path $Stage "lib"
foreach ($Part in @("foundation", "rhino")) {
    & robocopy (Join-Path $RepoRoot "wip\src\$Part") (Join-Path $Lib $Part) /E /XD __pycache__ /XF *.pyc /NFL /NDL /NJH /NJS /nc /ns | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "robocopy lib\$Part failed: $LASTEXITCODE"
    }
}
$LASTEXITCODE = 0
if (-not (Test-Path -LiteralPath (Join-Path $Lib "rhino\ai_connect.py"))) {
    throw "Missing AI entry in lib"
}
Write-Host "Staged lib"

if (-not (Test-Path -LiteralPath $Yak)) {
    Write-Host "yak.exe not found: $Yak"
    exit 1
}

Get-ChildItem -LiteralPath $Spike -Filter "*.yak" -File -ErrorAction SilentlyContinue | Remove-Item -Force

Push-Location $Stage
try {
    & $Yak build
    if ($LASTEXITCODE -ne 0) {
        throw "yak build failed: $LASTEXITCODE"
    }
    Get-ChildItem -LiteralPath $Stage -Filter "*.yak" -File | ForEach-Object {
        $DestYak = Join-Path $Spike $_.Name
        Copy-Item -LiteralPath $_.FullName -Destination $DestYak -Force
        Write-Host "Wrote $DestYak"
    }
} finally {
    Pop-Location
}

Write-Host "Done. Install the .yak locally, then fully quit Rhino before testing."
