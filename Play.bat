@echo off
setlocal
set "ROOT=%~dp0"
set "EXE=%ROOT%godot\Godot_v4.8-stable_win64.exe"
set "URL=https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip"
set "SHA=77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a"
set "ZIP=%ROOT%godot\engine.zip"
set "SYS=%SystemRoot%\System32"

if not exist "%ROOT%game\project.godot" (
  echo The game's files are missing. Right-click the zip, choose Extract All, then run Play.bat from the new folder.
  goto stop
)
if exist "%EXE%" goto import

echo First run: downloading the Godot 4.8 game engine from its official GitHub page, 67 MB.
if not exist "%ROOT%godot" mkdir "%ROOT%godot"
"%SYS%\curl.exe" -fL --progress-bar -o "%ZIP%" "%URL%"
if errorlevel 1 goto failed
echo Checking the download...
"%SYS%\certutil.exe" -hashfile "%ZIP%" SHA512 | "%SYS%\findstr.exe" /i /c:"%SHA%" >nul
if errorlevel 1 goto failed
"%SYS%\tar.exe" -xf "%ZIP%" -C "%ROOT%godot"
if errorlevel 1 goto failed
del "%ZIP%"
if not exist "%EXE%" goto failed

:import
rem In a Git clone, get the other computers' updates first. An extracted zip has no .git folder and skips this.
rem Everything from here to "exit" is one block: git pull may replace this file, and cmd reads a running batch
rem file as it goes, so it must not read any more of it after the pull.
set "OLD=%ROOT%godot\head-before.txt"
set "NEW=%ROOT%godot\head-after.txt"
set "UPDATED="
set "DIRTY="
if not defined GIT_SSH_COMMAND set "GIT_SSH_COMMAND=ssh -o BatchMode=yes -o ConnectTimeout=10"
set "GIT_TERMINAL_PROMPT=0"
(
  if exist "%ROOT%.git" (
    where git >nul 2>nul
    if not errorlevel 1 (
      for /f "delims=" %%s in ('git -C "%ROOT%." status --porcelain --untracked-files^=no 2^>nul') do set "DIRTY=1"
      if defined DIRTY (
        echo This folder has unsaved changes to the game, so updates were not downloaded.
      ) else (
        echo Checking for updates...
        git -C "%ROOT%." rev-parse HEAD > "%OLD%" 2>nul
        git -C "%ROOT%." pull --ff-only --quiet
        if errorlevel 1 echo Updates could not be downloaded. Playing the version already here.
        git -C "%ROOT%." rev-parse HEAD > "%NEW%" 2>nul
        "%SYS%\fc.exe" /b "%OLD%" "%NEW%" >nul 2>nul
        if errorlevel 1 set "UPDATED=1"
        del "%OLD%" "%NEW%" 2>nul
      )
    )
  )
  if defined UPDATED (
    echo Updated. Getting the game ready...
    start "" /wait "%EXE%" --headless --path "%ROOT%game" --import
  ) else if not exist "%ROOT%game\.godot\imported" (
    echo Getting the game ready...
    start "" /wait "%EXE%" --headless --path "%ROOT%game" --import
  )
  start "" "%EXE%" --path "%ROOT%game"
  exit /b 0
)

:failed
if exist "%ZIP%" del "%ZIP%"
echo The game engine could not be downloaded or did not pass its check. Check the internet connection and run Play.bat again.
:stop
pause
exit /b 1
