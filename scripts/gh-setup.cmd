@echo off
setlocal enabledelayedexpansion
rem Creates the private repo, labels and all issues from issues\*.md, then pushes main.
rem Run once, from the repository root, after `gh auth status` shows the workflow scope.

cd /d "%~dp0.."

where gh >nul 2>nul || (echo FAIL: GitHub CLI not found & exit /b 1)
gh auth status >nul 2>nul || (echo FAIL: run `gh auth login` first & exit /b 1)

for /f "tokens=2" %%i in ('git remote get-url origin 2^>nul') do set "HAS_REMOTE=1"
if defined HAS_REMOTE goto :labels

echo Creating private repo saferoute ...
gh repo create saferoute --private --source . --remote origin
if errorlevel 1 (echo FAIL: repo creation failed & exit /b 1)

:labels
echo Creating labels ...
gh label create epic    --color 6f42c1 --description "Large multi-issue feature" 2>nul
gh label create feature --color 0e8a16 --description "User-visible capability"   2>nul
gh label create backend --color 1d76db --description "Flask API / admin"         2>nul
gh label create mobile  --color 5319e7 --description "Flutter app"               2>nul
gh label create admin   --color fbca04 --description "Jinja admin panel"          2>nul
gh label create ai      --color d93f0b --description "ML / OpenRouter"             2>nul
gh label create test    --color c2e0c6 --description "Tests and coverage"          2>nul
gh label create docs    --color 0075ca --description "Documentation"               2>nul
gh label create chore   --color e4e669 --description "Scaffold, tooling, config"   2>nul

echo Creating issues ...
for %%f in (issues\*.md) do (
  set "TITLE="
  for /f "usebackq delims=" %%t in ("%%f") do (
    if not defined TITLE (
      if not "%%t"=="" set "TITLE=%%t"
    )
  )
  set "TITLE=!TITLE:# =!"
  echo   %%f  ^(!TITLE!^)
  gh issue create --title "!TITLE!" --body-file "%%f"
)

echo Pushing main ...
git add -A
git commit -m "chore: initialize SafeRoute with rules, skills, docs and issue map" 2>nul
git push -u origin main
if errorlevel 1 (echo FAIL: push rejected - check the workflow scope: gh auth refresh -s workflow & exit /b 1)

echo.
echo DONE. Repo, labels and issues created.
echo Next: open the epic issue and start with #2 (backend scaffold).
exit /b 0
