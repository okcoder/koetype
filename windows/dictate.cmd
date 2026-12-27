@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "app=%LOCALAPPDATA%\HandyPortable"
set "setup=Handy_0.10.3_x64-setup.exe"
set "model=SenseVoiceSmall-Q8_0.gguf"
set "modelHash=6c759ee4c9748c9b3f7a5a60ca74f0f7e685fb9d45d1378fce7cfd62f59adf29"
set "setupHash=aefe94ed92b2caa89813827fbc08e230b2809edda9c381a0f7e576353d7d437a"
set "modelUrl=https://huggingface.co/handy-computer/SenseVoiceSmall-gguf/resolve/4a08b8e900b38a977e32eb08d5d0697d6e72ba04/%model%"
set "setupUrl=https://github.com/cjpais/Handy/releases/download/v0.10.3/%setup%"
set "models=%app%\Data\models"
set "work=%TEMP%\handy-%RANDOM%-%RANDOM%"

if exist "%app%\Handy.exe" if not exist "%app%\portable" goto failed
mkdir "%work%" || goto failed
if exist "%app%\Handy.exe" goto prepareModel
call :fetch "%setup%" "%setupUrl%" "%setupHash%" || goto cleanupError
echo Installing Handy in portable mode...
rem NSIS requires the unquoted /D argument last.
setlocal EnableDelayedExpansion
start "" /wait "!work!\!setup!" /S /PORTABLE /D=!app!
if errorlevel 1 (
    endlocal
    goto cleanupError
)
endlocal

:prepareModel
if not exist "%app%\Handy.exe" goto cleanupError
if not exist "%app%\portable" goto cleanupError
if not exist "%models%\" mkdir "%models%"
if not exist "%models%\" goto cleanupError
if exist "%models%\%model%" (
    call :verify "%models%\%model%" "%modelHash%" || goto cleanupError
    goto launch
)
call :fetch "%model%" "%modelUrl%" "%modelHash%" || goto cleanupError
move /y "%work%\%model%" "%models%\%model%" >nul || goto cleanupError

:launch
rmdir /s /q "%work%"
echo Select SenseVoice Small Q8_0, Auto language, translation and post-processing off.
start "" "%app%\Handy.exe"
exit /b 0

:fetch
if exist "%~dp0%~1" (
    copy /y "%~dp0%~1" "%work%\%~1" >nul || exit /b 1
) else (
    echo Downloading %~1 ...
    curl.exe -fL --retry 2 -o "%work%\%~1" "%~2" || exit /b 1
)
call :verify "%work%\%~1" "%~3"
exit /b %errorlevel%

:verify
certutil.exe -hashfile "%~1" SHA256 | findstr.exe /i /x /c:"%~2" >nul
if not errorlevel 1 exit /b 0
echo SHA-256 verification failed: "%~1"
exit /b 1

:cleanupError
rmdir /s /q "%work%"
:failed
echo Handy setup failed. See the Windows section in README.md.
pause
exit /b 1
