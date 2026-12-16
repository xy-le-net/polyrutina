$ErrorActionPreference = "Stop"

$pubspec = Join-Path $PSScriptRoot "pubspec.yaml"
$content = Get-Content $pubspec -Raw

if ($content -notmatch '(?m)^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$') {
    throw "pubspec.yaml: version count not found."
}
$major = $Matches[1]; $minor = $Matches[2]; $patch = $Matches[3]; $build = [int]$Matches[4] + 1
$newVersion = "version: $major.$minor.$patch+$build"

$updated = [regex]::Replace($content, '(?m)^version:.*$', $newVersion)
Set-Content -Path $pubspec -Value $updated -Encoding utf8 -NoNewline
Write-Host "`n`n--[ version: $major.$minor.$patch+($build - 1) -> +$build."

Write-Host "`n`n--[ >> flutter clean`n`n"
flutter clean

Write-Host "`n`n--[ >> flutter pub get`n`n"
flutter pub get

Write-Host "`n--[ >> flutter build windows --release (build_win.log)"
flutter build windows --release 2>&1 | Tee-Object -FilePath (Join-Path $PSScriptRoot "build_win.log")
if ($LASTEXITCODE -ne 0) { throw "`n`nwin build fall, take a look at build_win.log" }

Write-Host "`n--[ >> flutter build apl --release (build_apk.log)"
flutter build apk --release 2>&1 | Tee-Object -FilePath (Join-Path $PSScriptRoot "build_apk.log")
if ($LASTEXITCODE -ne 0) { throw "`n`n--[ apk build fall, take a look at build_apk.log" }

Write-Host "`n`n--[ made version $major.$minor.$patch+$build, both done."

Write-Host "`n`n--[ copying to droppable file."

$apkSource = Join-Path $PSScriptRoot "build\app\outputs\flutter-apk\app-release.apk"
$apkDest   = Join-Path $PSScriptRoot ("polyx-$major.$minor.$patch+$build.apk")

if (-not (Test-Path $apkSource)) { throw "`n`n--[ not found: $apkSource" }

Copy-Item $apkSource $apkDest -Force
if (-not $?) { throw "`n`n--[ error at command Copy-Item $$apkSource $$apkDest -Force" }

Write-Host "`n`n--[ done: $apkDest ($([math]::Round($size/1MB, 1)) MB.)"
