@echo off
rem Compila a API do smart POS (Win32, console). Antes, rode "boss install" nesta pasta para baixar o Horse
rem (ou clone https://github.com/HashLoad/horse em modules\horse).
call "C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat"
cd /d "%~dp0"
if not exist bin mkdir bin
if not exist dcu mkdir dcu
dcc32 -B -Q -NSSystem;Xml;Data;Datasnap;Web;Soap;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;Winapi;System.Win;Data.Win;Bde -U"modules\horse\src;D:\Delphi\componentes-D11.3\unrxlib_275_u_1_0_23\units\dcu\D11;C:\Program Files (x86)\Embarcadero\Studio\22.0\lib\win32\release;C:\Program Files (x86)\Embarcadero\Studio\22.0\RBuilder\Lib\Win32;D:\Delphi\componentes\ACBrLib\Lib\Delphi\LibD28\Win32\Release" -I"D:\Delphi\componentes-D11.3\unrxlib_275_u_1_0_23\units" -Ebin -NUdcu PDV2030Api.dpr
if errorlevel 1 exit /b %ERRORLEVEL%
rem Logos da tela de login e do cabecalho do /setup
if exist "jota.png" copy /y /b "jota.png" "bin\jota.png" >nul
if exist "logo.png" copy /y /b "logo.png" "bin\logo.png" >nul
if exist "logo-cor.png" copy /y /b "logo-cor.png" "bin\logo-cor.png" >nul
rem Bootstrap 6 + tema Jurunense + icones Lucide do painel /setup
if not exist "bin\www" mkdir "bin\www"
if exist "www\bootstrap.min.css" copy /y /b "www\bootstrap.min.css" "bin\www\bootstrap.min.css" >nul
if exist "www\tema.css" copy /y /b "www\tema.css" "bin\www\tema.css" >nul
if exist "www\lucide.min.js" copy /y /b "www\lucide.min.js" "bin\www\lucide.min.js" >nul
rem DLLs 32-bit (Instant Client, fbclient) do bin\ do PDV, preparado por tools\preparar-bin-deploy.ps1
if exist "..\..\bin\oci.dll" (
  xcopy /y /q "..\..\bin\*.dll" bin\ >nul
  if exist "..\..\bin\instantclient" xcopy /y /q /e /i "..\..\bin\instantclient" bin\instantclient >nul
) else (
  echo Aviso: ..\..\bin\oci.dll nao encontrado. Rode tools\preparar-bin-deploy.ps1 e copie as DLLs para smartpos\api\bin.
)
exit /b 0
