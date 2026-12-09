@echo off
rem Keep Flutter's pub cache and Gradle's user home on the same drive as this
rem project.
rem
rem The project lives on D:, but the default caches live under
rem C:\Users\<user>\AppData\Local\Pub\Cache and C:\Users\<user>\.gradle.
rem Gradle 9 refuses to build plugin subprojects in that layout because the
rem project build dir and the plugin sources have different roots:
rem
rem   this and base files have different roots:
rem   D:\POS\...\build\flutter_plugin_android_lifecycle and
rem   C:\Users\...\AppData\Local\Pub\Cache\hosted\...\flutter_plugin_android_lifecycle
rem
rem Keeping the caches on D: also stops them from filling the small C: drive.
rem
rem These are only defaults. A value already set by the user/system environment
rem (or by the caller) wins, so this still works on machines with another
rem layout.
if not defined FLUTTER_CACHE_ROOT set "FLUTTER_CACHE_ROOT=D:\FlutterCache"
if not defined PUB_CACHE set "PUB_CACHE=%FLUTTER_CACHE_ROOT%\pub"
if not defined GRADLE_USER_HOME set "GRADLE_USER_HOME=%FLUTTER_CACHE_ROOT%\gradle"

if not exist "%PUB_CACHE%" mkdir "%PUB_CACHE%" >nul 2>&1
if not exist "%GRADLE_USER_HOME%" mkdir "%GRADLE_USER_HOME%" >nul 2>&1

exit /b 0
