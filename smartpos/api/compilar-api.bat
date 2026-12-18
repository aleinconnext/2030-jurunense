@echo off
rem Compila a API do smart POS (Win32, console). Antes, rode "boss install" nesta pasta para baixar o Horse
rem (ou clone https://github.com/HashLoad/horse em modules\horse).
call "C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat"
cd /d "%~dp0"
if not exist bin mkdir bin
if not exist dcu mkdir dcu
dcc32 -B -Q -NSSystem;Xml;Data;Datasnap;Web;Soap;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;Winapi;System.Win;Data.Win;Bde -U"modules\horse\src;D:\Delphi\componentes-D11.3\unrxlib_275_u_1_0_23\units\dcu\D11;C:\Program Files (x86)\Embarcadero\Studio\22.0\lib\win32\release;C:\Program Files (x86)\Embarcadero\Studio\22.0\RBuilder\Lib\Win32;D:\Delphi\componentes\ACBrLib\Lib\Delphi\LibD28\Win32\Release" -I"D:\Delphi\componentes-D11.3\unrxlib_275_u_1_0_23\units" -Ebin -NUdcu PDV2030Api.dpr
exit /b %ERRORLEVEL%
