<#
.SYNOPSIS
    Move Flutter's pub cache and Gradle's user home off C: and onto D:.

.DESCRIPTION
    This project lives on D:, but Flutter and Gradle default to caches under
    C:\Users\<user>. Gradle 9 then fails plugin subprojects with:

        this and base files have different roots:
        D:\POS\...\build\flutter_plugin_android_lifecycle and
        C:\Users\...\AppData\Local\Pub\Cache\hosted\...\flutter_plugin_android_lifecycle

    Keeping both caches on the same drive as the project fixes that, and stops
    the caches from filling the nearly-full C: drive.

    The script:
      1. creates D:\FlutterCache\pub and D:\FlutterCache\gradle,
      2. optionally moves the existing caches there and leaves junctions at
         the old C: paths (so tools that still use the default path work),
      3. sets PUB_CACHE and GRADLE_USER_HOME for the current Windows user.

    Close VS Code and Android Studio before using -MoveExisting so their
    Gradle/Dart processes do not hold files open.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tool\setup-flutter-cache.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tool\setup-flutter-cache.ps1 -MoveExisting
#>
[CmdletBinding()]
param(
    [string]$CacheRoot = "D:\FlutterCache",
    [switch]$MoveExisting
)

$ErrorActionPreference = "Stop"

$pubTarget = Join-Path $CacheRoot "pub"
$gradleTarget = Join-Path $CacheRoot "gradle"
New-Item -ItemType Directory -Force -Path $pubTarget, $gradleTarget | Out-Null

$pubSource = Join-Path $env:LOCALAPPDATA "Pub\Cache"
$gradleSource = Join-Path $env:USERPROFILE ".gradle"

function Move-Cache {
    param(
        [string]$Source,
        [string]$Target
    )

    if (-not (Test-Path -LiteralPath $Source)) {
        return
    }

    $item = Get-Item -LiteralPath $Source -Force
    if ($item.LinkType) {
        Write-Host "Already a link: $Source -> $($item.Target)"
        return
    }

    Write-Host "Moving $Source"
    Write-Host "     -> $Target"
    $roboArgs = @(
        $Source, $Target,
        "/E", "/MOVE", "/XJ",
        "/R:1", "/W:1", "/MT:16",
        "/NFL", "/NDL", "/NJH", "/NJS", "/NP"
    )
    & robocopy @roboArgs | Out-Null
    if ($LASTEXITCODE -ge 8) {
        throw "robocopy failed with exit code $LASTEXITCODE while moving $Source"
    }

    if (Test-Path -LiteralPath $Source) {
        # Files held open by VS Code/Android Studio can survive robocopy /MOVE.
        Remove-Item -LiteralPath $Source -Recurse -Force -ErrorAction SilentlyContinue
    }

    if (-not (Test-Path -LiteralPath $Source)) {
        cmd /c "mklink /J `"$Source`" `"$Target`"" | Out-Null
    } else {
        Write-Warning "Some files in $Source are still in use. Close VS Code/Android Studio and run this script again to finish the junction."
    }
}

if ($MoveExisting) {
    $gradlew = Join-Path $PSScriptRoot "..\android\gradlew.bat"
    if (Test-Path -LiteralPath $gradlew) {
        Write-Host "Stopping Gradle daemons..."
        & $gradlew --stop 2>$null | Out-Null
    }

    Move-Cache -Source $pubSource -Target $pubTarget
    Move-Cache -Source $gradleSource -Target $gradleTarget
}

[Environment]::SetEnvironmentVariable("PUB_CACHE", $pubTarget, "User")
[Environment]::SetEnvironmentVariable("GRADLE_USER_HOME", $gradleTarget, "User")

# Make the values usable in the current PowerShell window too.
$env:PUB_CACHE = $pubTarget
$env:GRADLE_USER_HOME = $gradleTarget

Write-Host ""
Write-Host "PUB_CACHE          = $pubTarget"
Write-Host "GRADLE_USER_HOME   = $gradleTarget"
Write-Host ""
Write-Host "Restart VS Code / Android Studio so they inherit the new variables."
Write-Host "Then run 'flutter pub get' once to rewrite .dart_tool/package_config.json"
Write-Host "with paths under $pubTarget."
