# Builds AstroBoy.exe and the release zip: dist\AstroBoy-OmegaFactor-Recomp-v<version>-windows-x64.zip
# <version> is launcher\release-version.txt. kit\kit-version.txt is separate: changing it makes every
# player rebuild the game (15-40 minutes), so only bump it when the built game changes.
# Releases are built by .github\workflows\release.yml. Needs llvm-mingw's clang and llvm-windres.
# Usage: powershell -File tools\package.ps1 [-Clang C:\llvm-mingw\bin\clang.exe]
param([string]$Clang = 'clang.exe')
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$kitVersion = (Get-Content -LiteralPath "$repo\kit\kit-version.txt" -Raw).Trim()
$version = (Get-Content -LiteralPath "$repo\launcher\release-version.txt" -Raw).Trim()
if ($version -notmatch '^(\d+)\.(\d+)\.(\d+)$') { throw "bad version in launcher\release-version.txt: $version" }
$major, $minor, $patch = $Matches[1], $Matches[2], $Matches[3]
$stage = "$repo\dist\stage"
$zip = "$repo\dist\AstroBoy-OmegaFactor-Recomp-v$version-windows-x64.zip"

if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stage | Out-Null
$res = "$repo\dist\astroboy_launcher.res"
$windres = Join-Path (Split-Path -Parent (Get-Command $Clang).Source) 'llvm-windres.exe'
& $windres "-DREL_MAJOR=$major" "-DREL_MINOR=$minor" "-DREL_PATCH=$patch" "$repo\launcher\astroboy_launcher.rc" -O coff -o $res
if ($LASTEXITCODE -ne 0) { throw 'launcher resources failed' }
# -s leaves out debug info; the source is public and the build is not packed.
& $Clang -O2 -s -std=c11 -Wall -Wextra -municode -mwindows -static "-DKIT_VER=$kitVersion" `
    "$repo\launcher\astroboy_launcher.c" $res -o "$stage\AstroBoy.exe"
if ($LASTEXITCODE -ne 0) { throw 'launcher build failed' }

Copy-Item -LiteralPath "$repo\kit" -Destination "$stage\kit" -Recurse
Copy-Item -LiteralPath "$repo\README.md", "$repo\LICENSE" -Destination $stage

if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }
# Windows' tar writes forward-slash zip paths (PowerShell 5.1's Compress-Archive writes backslashes).
& "$env:SystemRoot\System32\tar.exe" -a -c -f $zip -C $stage AstroBoy.exe kit README.md LICENSE
if ($LASTEXITCODE -ne 0) { throw 'zip failed' }
Get-Item -LiteralPath $zip | Select-Object Name, Length
