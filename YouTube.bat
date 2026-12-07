@echo off
setlocal EnableDelayedExpansion
title Portable Sandboxed YouTube Player ^& Downloader

:: ============================================================================
:: 100% RELATIVE PORTABLE PATHS (Moves cleanly anywhere on your PC or USB drive)
:: ============================================================================
set "ROOT_DIR=%~dp0"
if "%ROOT_DIR:~-1%"=="\" set "ROOT_DIR=%ROOT_DIR:~0,-1%"

set "BIN_DIR=%ROOT_DIR%\bin"
set "SANDBOX=%ROOT_DIR%\sandbox"
set "SCRIPTS_DIR=%SANDBOX%\scripts"
set "DL_DIR=%ROOT_DIR%\Downloads"

set "MPV_EXE=%BIN_DIR%\mpv.exe"
set "YTDLP_EXE=%BIN_DIR%\yt-dlp.exe"
set "LUA_SCRIPT=%SCRIPTS_DIR%\edit_properties.lua"

:: [NEW] Link to your dashboard (filled in for you when you download this file from it)
set "DASHBOARD_URL=none"
set "BAT_SELF=%~f0"

:: Create portable folder structure if missing
if not exist "%BIN_DIR%" mkdir "%BIN_DIR%"
if not exist "%SANDBOX%" mkdir "%SANDBOX%"
if not exist "%SCRIPTS_DIR%" mkdir "%SCRIPTS_DIR%"
if not exist "%DL_DIR%" mkdir "%DL_DIR%"

:: ============================================================================
:: [NEW] UNPACK THE HELPER SCRIPTS STORED AT THE BOTTOM OF THIS FILE
::       setup.ps1  = one-time download of mpv, yt-dlp and ffmpeg (no admin rights)
::       ytplay.ps1 = makes the dashboard's "Play in mpv" buttons open this player
:: ============================================================================
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:BAT_SELF); foreach($n in @('setup','ytplay')){ $b='#__'+$n+'_BEGIN__'; $e='#__'+$n+'_END__'; $i=$s.IndexOf($b); $j=$s.IndexOf($e); if($i -lt 0 -or $j -le $i){ exit 1 }; $c=$s.Substring($i+$b.Length, $j-$i-$b.Length).Trim(); [IO.File]::WriteAllText((Join-Path $env:SANDBOX ($n+'.ps1')), $c, (New-Object System.Text.UTF8Encoding($true))) }"
if errorlevel 1 (
    echo [!] Could not unpack the helper scripts. Put YouTube.bat in a normal folder
    echo     ^(not inside a .zip file^) and open it again.
    pause
    exit /b
)

:: ============================================================================
:: ONE-TIME SELF-BUNDLING (Copies binaries locally so future moves never break)
:: ============================================================================
if not exist "%MPV_EXE%" (
    if exist "C:\Program Files\MPV Player\mpv.exe" (
        echo [+] Bundling standalone mpv into local \bin folder...
        xcopy "C:\Program Files\MPV Player\*" "%BIN_DIR%\" /E /I /Q /Y >nul
    )
)

if not exist "%YTDLP_EXE%" (
    if exist "%APPDATA%\mpv\yt-dlp.exe" (
        copy "%APPDATA%\mpv\yt-dlp.exe" "%BIN_DIR%\" >nul
    ) else if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\yt-dlp.exe" (
        copy "%LOCALAPPDATA%\Microsoft\WinGet\Links\yt-dlp.exe" "%BIN_DIR%\" >nul
    )
)

if not exist "%BIN_DIR%\ffmpeg.exe" (
    if exist "%APPDATA%\mpv\ffmpeg.exe" (
        copy "%APPDATA%\mpv\ff*.exe" "%BIN_DIR%\" >nul
    ) else if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\ffmpeg.exe" (
        copy "%LOCALAPPDATA%\Microsoft\WinGet\Links\ff*.exe" "%BIN_DIR%\" >nul
    )
)

:: ============================================================================
:: [NEW] STILL MISSING SOMETHING? DOWNLOAD IT AUTOMATICALLY (one time, about 86 MB)
:: ============================================================================
set "NEED_SETUP="
if not exist "%MPV_EXE%" set "NEED_SETUP=1"
if not exist "%YTDLP_EXE%" set "NEED_SETUP=1"
if not exist "%BIN_DIR%\ffmpeg.exe" set "NEED_SETUP=1"
if defined NEED_SETUP (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%SANDBOX%\setup.ps1"
    if not exist "%MPV_EXE%" (
        echo.
        echo [!] Setup did not finish. Check your internet connection, then open YouTube.bat again.
        pause
        exit /b
    )
) else (
    rem Keep the dashboard's Play-in-mpv buttons pointing at this folder. No admin rights needed.
    powershell -NoProfile -ExecutionPolicy Bypass -File "%SANDBOX%\setup.ps1" -RegisterOnly >nul 2>&1
)

:: ============================================================================
:: AUTO-GENERATE EDITABLE PROPERTIES LUA SCRIPT INSIDE SANDBOX\SCRIPTS
:: ============================================================================
if not exist "%LUA_SCRIPT%" (
    echo [+] Generating sandboxed edit_properties.lua...
    (
        echo local mp = require 'mp'
        echo local input = require 'mp.input'
        echo local conf_path = mp.command_native^({"expand-path", "~~/mpv.conf"}^)
        echo.
        echo local function save_to_sandbox_conf^(prop, val^)
        echo     local lines = {}
        echo     local f = io.open^(conf_path, "r"^)
        echo     local updated = false
        echo     if f then
        echo         for line in f:lines^(^) do
        echo             if line:match^("^%%s*" .. prop:gsub^("%%-", "%%%%-"^) .. "%%s*="^) then
        echo                 table.insert^(lines, prop .. "=" .. tostring^(val^)^)
        echo                 updated = true
        echo             else
        echo                 table.insert^(lines, line^)
        echo             end
        echo         end
        echo         f:close^(^)
        echo     end
        echo     if not updated then
        echo         table.insert^(lines, prop .. "=" .. tostring^(val^)^)
        echo     end
        echo     local out = io.open^(conf_path, "w"^)
        echo     if out then
        echo         out:write^(table.concat^(lines, "\n"^) .. "\n"^)
        echo         out:close^(^)
        echo     end
        echo end
        echo.
        echo local function edit_property^(prop^)
        echo     local val = mp.get_property_native^(prop^)
        echo     if type^(val^) == "boolean" then
        echo         local new_val = not val
        echo         if mp.set_property_bool^(prop, new_val^) then
        echo             local s = new_val and "yes" or "no"
        echo             save_to_sandbox_conf^(prop, s^)
        echo             mp.osd_message^(prop .. ": " .. s .. " (Saved to sandbox)", 2.5^)
        echo         else
        echo             mp.osd_message^(prop .. " is a read-only status property.", 2^)
        echo         end
        echo         return
        echo     end
        echo     if type^(val^) == "number" or type^(val^) == "string" then
        echo         input.get^({
        echo             prompt = "Set " .. prop .. " (current: " .. tostring^(val^) .. "): ",
        echo             default_text = tostring^(val^),
        echo             submit = function^(text^)
        echo                 input.terminate^(^)
        echo                 if text ~= "" then
        echo                     if mp.set_property^(prop, text^) then
        echo                         save_to_sandbox_conf^(prop, text^)
        echo                         mp.osd_message^(prop .. " = " .. text .. " (Saved to sandbox)", 2.5^)
        echo                     else
        echo                         mp.osd_message^("Read-only or invalid value for: " .. prop, 2^)
        echo                     end
        echo                 end
        echo             end
        echo         }^)
        echo         return
        echo     end
        echo     mp.osd_message^(prop .. " is a read-only complex object.", 2^)
        echo end
        echo.
        echo local function open_editable_properties^(^)
        echo     local plist = mp.get_property_native^("property-list"^) or {}
        echo     table.sort^(plist^)
        echo     local items = {}
        echo     for _, name in ipairs^(plist^) do
        echo         local val = mp.get_property_native^(name^)
        echo         local d = type^(val^) == "table" and "[table]" or tostring^(val^)
        echo         if type^(val^) == "boolean" then d = val and "yes" or "no" end
        echo         if #d ^> 45 then d = d:sub^(1, 42^) .. "..." end
        echo         table.insert^(items, name .. ": " .. d^)
        echo     end
        echo     input.select^({
        echo         prompt = "Edit Property (Type to filter, Click/Enter to toggle/set): ",
        echo         items = items,
        echo         submit = function^(idx^)
        echo             if idx and plist[idx] then edit_property^(plist[idx]^) end
        echo         end
        echo     }^)
        echo end
        echo.
        echo mp.register_script_message^("open-editable-properties", open_editable_properties^)
        echo mp.add_key_binding^("F2", "open_editable_properties", open_editable_properties^)
    ) > "%LUA_SCRIPT%"
)

:: Isolated mpv flags (forces mpv to use local \bin for yt-dlp and local \sandbox for config)
set "MPV_FLAGS=--config-dir="%SANDBOX%" --script-opts=ytdl_hook-ytdl_path="%YTDLP_EXE%" --hwdec=auto --save-watch-history --save-position-on-quit"

:: [NEW] Dragged a .txt file (or a folder) onto YouTube.bat? Stream it right away.
if not "%~1"=="" (
    set "MODE=STREAM_VIDEO"
    set "RAW_INPUT=%~1"
    goto HAVE_INPUT
)

:MENU
cls
echo ============================================================
echo   PORTABLE SANDBOXED YOUTUBE PLAYER ^& DOWNLOADER
echo   Folder: %ROOT_DIR%
echo ============================================================
echo  1. Stream 1080p Video  (Single URL, Playlist URL, or .txt)
echo  2. Stream Audio Only  (Single URL, Playlist URL, or .txt)
echo  3. Download 480p Video (.mp4) to Local \Downloads
echo  4. Download Audio Only (.m4a) to Local \Downloads
echo  5. Update Local \bin\yt-dlp.exe
echo  6. Open Local \sandbox Config Folder
echo  7. Reset Sandbox Settings (Delete sandbox\mpv.conf)
echo  8. Open My YouTube Dashboard
echo ============================================================
echo  Inside mpv: Press [F2] to search ^& click-toggle ANY setting!
echo              Press [`]  to type/autocomplete raw commands.
echo  Tip: drag your youtube-links.txt onto YouTube.bat to play it.
echo.
choice /c 12345678 /n /m "Select option (1-8): "

if errorlevel 8 goto OPEN_DASHBOARD
if errorlevel 7 goto RESET_SANDBOX
if errorlevel 6 goto OPEN_SANDBOX
if errorlevel 5 goto UPDATE_YTDLP
if errorlevel 4 set "MODE=DL_AUDIO" & goto GET_INPUT
if errorlevel 3 set "MODE=DL_VIDEO" & goto GET_INPUT
if errorlevel 2 set "MODE=STREAM_AUDIO" & goto GET_INPUT
if errorlevel 1 set "MODE=STREAM_VIDEO" & goto GET_INPUT

:GET_INPUT
echo.
echo Paste a YouTube Video/Playlist URL, OR drag-and-drop a .txt file / folder:
set "RAW_INPUT="
set /p "RAW_INPUT=> "
if not defined RAW_INPUT goto MENU

:HAVE_INPUT
set "CLEAN_INPUT=%RAW_INPUT:"=%"

if exist "%CLEAN_INPUT%\*" goto HANDLE_FOLDER
if exist "%CLEAN_INPUT%" (
    set "BATCH_FILE=%CLEAN_INPUT%"
    goto EXEC_BATCH
)
goto EXEC_URL

:HANDLE_FOLDER
set "BATCH_FILE="
for %%F in ("%CLEAN_INPUT%\*.txt") do (
    set "BATCH_FILE=%%~fF"
    goto EXEC_BATCH
)
echo [!] No .txt file found inside "%CLEAN_INPUT%".
pause
goto MENU

:EXEC_URL
if "%MODE%"=="STREAM_VIDEO" (
    start "" "%MPV_EXE%" %MPV_FLAGS% --ytdl-format="bestvideo[height<=1080]+bestaudio/best[height<=1080]" "%CLEAN_INPUT%"
    exit /b
)
if "%MODE%"=="STREAM_AUDIO" (
    start "" "%MPV_EXE%" %MPV_FLAGS% --no-video --ytdl-format="bestaudio/best" "%CLEAN_INPUT%"
    exit /b
)
if "%MODE%"=="DL_VIDEO" (
    "%YTDLP_EXE%" --ffmpeg-location "%BIN_DIR%" --yes-playlist -f "bestvideo[height<=480]+bestaudio/best[height<=480]" --merge-output-format mp4 -o "%DL_DIR%\%%(playlist_title&{}/|)s%%(title)s.%%(ext)s" "%CLEAN_INPUT%"
    pause
    exit /b
)
if "%MODE%"=="DL_AUDIO" (
    "%YTDLP_EXE%" --ffmpeg-location "%BIN_DIR%" --yes-playlist -x --audio-format m4a -o "%DL_DIR%\%%(playlist_title&{}/|)s%%(title)s.%%(ext)s" "%CLEAN_INPUT%"
    pause
    exit /b
)

:EXEC_BATCH
echo [+] Loaded batch list: "%BATCH_FILE%"
if "%MODE%"=="STREAM_VIDEO" (
    start "" "%MPV_EXE%" %MPV_FLAGS% --ytdl-format="bestvideo[height<=1080]+bestaudio/best[height<=1080]" --playlist="%BATCH_FILE%"
    exit /b
)
if "%MODE%"=="STREAM_AUDIO" (
    start "" "%MPV_EXE%" %MPV_FLAGS% --no-video --ytdl-format="bestaudio/best" --playlist="%BATCH_FILE%"
    exit /b
)
if "%MODE%"=="DL_VIDEO" (
    "%YTDLP_EXE%" --ffmpeg-location "%BIN_DIR%" -a "%BATCH_FILE%" -f "bestvideo[height<=480]+bestaudio/best[height<=480]" --merge-output-format mp4 -o "%DL_DIR%\%%(playlist_title&{}/|)s%%(title)s.%%(ext)s"
    pause
    exit /b
)
if "%MODE%"=="DL_AUDIO" (
    "%YTDLP_EXE%" --ffmpeg-location "%BIN_DIR%" -a "%BATCH_FILE%" -x --audio-format m4a -o "%DL_DIR%\%%(playlist_title&{}/|)s%%(title)s.%%(ext)s"
    pause
    exit /b
)

:UPDATE_YTDLP
echo.
echo Updating isolated yt-dlp at: "%YTDLP_EXE%"
"%YTDLP_EXE%" -U
echo.
pause
goto MENU

:OPEN_SANDBOX
start "" explorer "%SANDBOX%"
goto MENU

:RESET_SANDBOX
if exist "%SANDBOX%\mpv.conf" del "%SANDBOX%\mpv.conf"
echo.
echo [+] Sandbox settings reset! (sandbox\mpv.conf deleted)
pause
goto MENU

:OPEN_DASHBOARD
if /i "%DASHBOARD_URL:~0,8%"=="https://" (
    start "" "%DASHBOARD_URL%"
    goto MENU
)
echo.
echo [i] This copy of YouTube.bat does not know your dashboard link yet.
echo     Download YouTube.bat again from your dashboard (Watch on your PC) and it will.
pause
goto MENU

:: ============================================================================
:: HELPER SCRIPTS (PowerShell). cmd never runs the lines below: YouTube.bat copies
:: them into \sandbox every time it starts. Please don't edit the marker lines.
:: ============================================================================
#__setup_BEGIN__
param([switch]$RegisterOnly)
# One-time setup for YouTube.bat. Downloads mpv, yt-dlp and ffmpeg into .\bin (portable, no
# admin rights) and connects the dashboard's "Play in mpv" buttons to this folder.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }

$Sandbox = Split-Path -Parent $MyInvocation.MyCommand.Path
$Root    = Split-Path -Parent $Sandbox
$Bin     = Join-Path $Root 'bin'
$Bat     = if ($env:BAT_SELF) { $env:BAT_SELF } else { Join-Path $Root 'YouTube.bat' }

function Say([string]$Text, [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color }

function Initialize-Key([string]$Path) {
    if (Test-Path $Path) { return }
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path $parent)) { Initialize-Key $parent }
    New-Item -Path $Path | Out-Null
}

function Register-PlayerLinks {
    $handler = Join-Path $Sandbox 'ytplay.ps1'
    $key = 'HKCU:\Software\Classes\ytplay'
    Initialize-Key $key
    Set-Item -Path $key -Value 'URL:YouTube Player (mpv)'
    New-ItemProperty -Path $key -Name 'URL Protocol' -Value '' -PropertyType String -Force | Out-Null
    Initialize-Key "$key\DefaultIcon"
    Set-Item -Path "$key\DefaultIcon" -Value ('"' + (Join-Path $Bin 'mpv.exe') + '",0')
    Initialize-Key "$key\shell\open\command"
    Set-Item -Path "$key\shell\open\command" -Value ('powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $handler + '" "%1"')
}

function New-DesktopShortcut {
    try {
        $desk = [Environment]::GetFolderPath('Desktop')
        $lnk = Join-Path $desk 'YouTube Player.lnk'
        if (Test-Path $lnk) { return }
        $shell = New-Object -ComObject WScript.Shell
        $s = $shell.CreateShortcut($lnk)
        $s.TargetPath = $Bat
        $s.WorkingDirectory = $Root
        $ico = Get-ChildItem -Path $Root -Filter '*.ico' -File -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($ico) { $s.IconLocation = $ico.FullName } else { $s.IconLocation = (Join-Path $Bin 'mpv.exe') + ',0' }
        $s.Save()
        Say '  [+] Added a "YouTube Player" shortcut to your desktop.' 'Green'
    } catch { }
}

function Get-Download([string]$Url, [string]$OutFile, [string]$Label) {
    Say ('  [+] Downloading ' + $Label + ' ...') 'Cyan'
    $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
    if (Test-Path $curl) {
        & $curl -L --fail --retry 3 --progress-bar -o $OutFile $Url
        if ($LASTEXITCODE -ne 0) { throw ('Download failed: ' + $Label) }
    } else {
        Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing
    }
    if (-not (Test-Path $OutFile) -or (Get-Item $OutFile).Length -lt 1000) { throw ('Download failed: ' + $Label) }
}

function Get-LatestRelease([string]$Repo) {
    Invoke-RestMethod -Uri ('https://api.github.com/repos/' + $Repo + '/releases/latest') -Headers @{ 'User-Agent' = 'YouTube.bat' } -UseBasicParsing
}

function Select-Asset($Release, [string]$Pattern) {
    $a = $Release.assets | Where-Object { $_.name -match $Pattern } | Select-Object -First 1
    if (-not $a) { throw ('Could not find a download matching ' + $Pattern) }
    return $a
}

function Install-7zPackage([string]$Archive, [string]$ExeName, [string]$SevenZr, [string]$Work) {
    $x = Join-Path $Work ('x-' + [guid]::NewGuid().ToString('N'))
    & $SevenZr x $Archive ('-o' + $x) -y -bso0 -bsp1
    if ($LASTEXITCODE -ne 0) { throw ('Could not unpack ' + (Split-Path -Leaf $Archive)) }
    $exe = Get-ChildItem -Path $x -Recurse -Filter $ExeName -File | Select-Object -First 1
    if (-not $exe) { throw ($ExeName + ' was not found inside the download.') }
    Copy-Item -Path (Join-Path $exe.DirectoryName '*') -Destination $Bin -Recurse -Force
}

function Get-ArchInfo {
    $arch = $env:PROCESSOR_ARCHITECTURE
    if ($env:PROCESSOR_ARCHITEW6432) { $arch = $env:PROCESSOR_ARCHITEW6432 }
    switch ($arch) {
        'ARM64' { return @{ Mpv = 'aarch64'; YtDlp = 'yt-dlp_arm64.exe' } }
        'x86'   { return @{ Mpv = 'i686';    YtDlp = 'yt-dlp_x86.exe' } }
        default { return @{ Mpv = 'x86_64';  YtDlp = 'yt-dlp.exe' } }
    }
}

if ($env:YTSETUP_TEST) { return }
if ($RegisterOnly) { try { Register-PlayerLinks } catch { } ; exit 0 }

$A = Get-ArchInfo
Say ''
Say '  ==========================================================' 'White'
Say '   One-time setup: getting your free video player' 'White'
Say '  ==========================================================' 'White'
Say '   Downloads mpv (the player), yt-dlp (talks to YouTube) and'
Say '   ffmpeg (for saving files) into this folder: about 86 MB, once.'
Say '   Nothing is installed into Windows. Delete the folder to remove it.'
Say ''

$tmp = Join-Path $env:TEMP ('yt-setup-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null
New-Item -ItemType Directory -Path $Bin -Force | Out-Null
try {
    $mpvExe    = Join-Path $Bin 'mpv.exe'
    $ytdlpExe  = Join-Path $Bin 'yt-dlp.exe'
    $ffmpegExe = Join-Path $Bin 'ffmpeg.exe'
    $sevenZr   = Join-Path $Bin '7zr.exe'
    $needMpv    = -not (Test-Path $mpvExe)
    $needFfmpeg = -not (Test-Path $ffmpegExe)
    if ($needMpv -or $needFfmpeg) {
        if (-not (Test-Path $sevenZr)) { Get-Download 'https://www.7-zip.org/a/7zr.exe' $sevenZr '7-Zip unpacker (0.6 MB)' }
        $rel = Get-LatestRelease 'shinchiro/mpv-winbuild-cmake'
        if ($needMpv) {
            $a = Select-Asset $rel ('^mpv-' + $A.Mpv + '-\d{8}-git-[0-9a-f]+\.7z$')
            $f = Join-Path $tmp $a.name
            Get-Download $a.browser_download_url $f ('the mpv player ({0:N0} MB)' -f ($a.size / 1MB))
            Install-7zPackage $f 'mpv.exe' $sevenZr $tmp
        }
        if ($needFfmpeg) {
            $a = Select-Asset $rel ('^ffmpeg-' + $A.Mpv + '-git-[0-9a-f]+\.7z$')
            $f = Join-Path $tmp $a.name
            Get-Download $a.browser_download_url $f ('ffmpeg ({0:N0} MB)' -f ($a.size / 1MB))
            Install-7zPackage $f 'ffmpeg.exe' $sevenZr $tmp
        }
    }
    if (-not (Test-Path $ytdlpExe)) {
        Get-Download ('https://github.com/yt-dlp/yt-dlp/releases/latest/download/' + $A.YtDlp) $ytdlpExe 'yt-dlp (about 24 MB)'
    }
    if (-not (Test-Path $mpvExe)) { throw 'mpv.exe is still missing after unpacking.' }
    Register-PlayerLinks
    New-DesktopShortcut
    Say ''
    Say '  [OK] All set! Your player is ready.' 'Green'
    if ($env:DASHBOARD_URL -match '^https://') {
        Say '  Opening your dashboard. Its "Play in mpv" buttons are now switched on.' 'Green'
        Start-Process ($env:DASHBOARD_URL + '#mpv=1')
    }
    Start-Sleep -Seconds 2
    exit 0
} catch {
    Say ''
    Say ('  [!] Setup problem: ' + $_.Exception.Message) 'Red'
    Say '      Check your internet connection, then open YouTube.bat again.' 'Yellow'
    exit 1
} finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
#__setup_END__
#__ytplay_BEGIN__
param([string]$Url = '')
# Opens videos from your dashboard in mpv (the "Play in mpv" buttons). Only plain YouTube video
# IDs are accepted, so a web page can never make this script run anything else.
$ErrorActionPreference = 'Stop'
$Sandbox = Split-Path -Parent $MyInvocation.MyCommand.Path
$Root    = Split-Path -Parent $Sandbox
$Bin     = Join-Path $Root 'bin'
$Mpv     = Join-Path $Bin 'mpv.exe'
$Ytdlp   = Join-Path $Bin 'yt-dlp.exe'
$Dl      = Join-Path $Root 'Downloads'
$DryRun  = [bool]$env:YTPLAY_DRYRUN

function Notify([string]$Text) {
    if ($DryRun) { Write-Output ('NOTIFY: ' + $Text); return }
    try { (New-Object -ComObject WScript.Shell).Popup($Text, 0, 'YouTube Player', 48) | Out-Null } catch { }
}
function Q([string]$s) { '"' + $s + '"' }
function SQ([string]$s) { "'" + ($s -replace "'", "''") + "'" }
function Start-App([string]$Exe, [string]$ArgLine) {
    if ($DryRun) { Write-Output ('RUN: ' + $Exe + ' ' + $ArgLine); return }
    Start-Process -FilePath $Exe -ArgumentList $ArgLine -WorkingDirectory $Root
}

$u = ($Url -replace '%2[Cc]', ',').Trim()
$m = [regex]::Match($u, '^ytplay:/{0,3}(play|audio|dlvideo|dlaudio)/([A-Za-z0-9_-]{11}(?:,[A-Za-z0-9_-]{11}){0,199})/?\z', 'IgnoreCase')
if (-not $m.Success) { Notify 'That link is not a YouTube video this player can open.'; exit 1 }
$action = $m.Groups[1].Value.ToLowerInvariant()
$ids    = $m.Groups[2].Value -split ','
$urls   = @($ids | ForEach-Object { 'https://www.youtube.com/watch?v=' + $_ })

if (-not $DryRun -and -not (Test-Path $Mpv)) {
    Notify 'The player is not set up yet. Open YouTube.bat once to finish the setup, then try again.'
    exit 1
}

$common = @(('--config-dir=' + (Q $Sandbox)), ('--script-opts=ytdl_hook-ytdl_path=' + (Q $Ytdlp)), '--hwdec=auto', '--save-watch-history', '--save-position-on-quit')
$quoted = @($urls | ForEach-Object { Q $_ })

if ($action -eq 'play') {
    Start-App $Mpv ((@($common) + @('--force-window=immediate', (Q '--ytdl-format=bestvideo[height<=1080]+bestaudio/best[height<=1080]')) + $quoted) -join ' ')
    exit 0
}
if ($action -eq 'audio') {
    Start-App $Mpv ((@($common) + @('--no-video', '--force-window=yes', '--ytdl-format=bestaudio/best') + $quoted) -join ' ')
    exit 0
}

# dlvideo / dlaudio: save into .\Downloads in a window that shows progress
if (-not $DryRun) { New-Item -ItemType Directory -Force -Path $Dl | Out-Null }
if ($action -eq 'dlvideo') { $fmtArgs = "-f 'bestvideo[height<=480]+bestaudio/best[height<=480]' --merge-output-format mp4" }
else { $fmtArgs = '-x --audio-format m4a' }
$out = Join-Path $Dl '%(title)s.%(ext)s'
$cmd = '& ' + (SQ $Ytdlp) + ' --ffmpeg-location ' + (SQ $Bin) + ' ' + $fmtArgs + ' -o ' + (SQ $out) + ' ' + (($urls | ForEach-Object { SQ $_ }) -join ' ') +
       "; Write-Host ''; if (`$LASTEXITCODE -eq 0) { Write-Host 'Done! Saved to the Downloads folder next to YouTube.bat.' -ForegroundColor Green; Invoke-Item " + (SQ $Dl) +
       " } else { Write-Host 'Something went wrong (see above). Try option 5 in YouTube.bat to update yt-dlp.' -ForegroundColor Red }; Read-Host 'Press Enter to close'"
if ($DryRun) { Write-Output ('DL: ' + $cmd); exit 0 }
$enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
Start-Process -FilePath 'powershell.exe' -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -EncodedCommand ' + $enc)
exit 0
#__ytplay_END__
