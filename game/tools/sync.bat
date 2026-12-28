@echo off
rem Copy Person 2's content and voices into the game before a build.
setlocal
set "ROOT=%~dp0..\.."
set "GAME=%~dp0.."

if not exist "%ROOT%\content" (
  echo No content folder at "%ROOT%\content"
  exit /b 1
)
if not exist "%GAME%\content" mkdir "%GAME%\content"
xcopy "%ROOT%\content\*" "%GAME%\content\" /E /Y /I >nul
echo Copied content to game\content

if exist "%ROOT%\voices" (
  if not exist "%GAME%\audio\voices" mkdir "%GAME%\audio\voices"
  xcopy "%ROOT%\voices\*" "%GAME%\audio\voices\" /E /Y /I >nul
  echo Copied voices to game\audio\voices
) else (
  echo No voices folder at "%ROOT%\voices" - skipped voices
)
endlocal
