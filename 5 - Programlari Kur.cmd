@echo off
title Programlari Kur
where winget >nul 2>nul
if errorlevel 1 (
  echo.
  echo  winget bulunamadi. Microsoft Store'dan "Uygulama Yukleyicisi"ni guncelle,
  echo  sonra bu dosyayi tekrar ac.
  echo.
  pause
  exit /b 1
)
echo.
echo  Program secme sitesi tarayicida aciliyor.
echo.
echo  1. Istedigin programlari sec.
echo  2. "Copy commands" dugmesine bas. "Installer script"i secme.
echo  3. Bu pencereye don ve bir tusa bas. Kurulum penceresi acilir.
echo  4. O pencereye sag tikla ya da Ctrl+V yap, sonra Enter'a bas.
echo     Uyari cikarsa "Yine de yapistir" de.
echo.
start "" "https://fsamod.github.io/openwin/"
pause
start "Kurulum" /d "%USERPROFILE%" powershell.exe -NoProfile -NoExit
