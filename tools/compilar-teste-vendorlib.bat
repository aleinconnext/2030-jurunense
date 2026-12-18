@echo off
call "%~dp0..\tools\compilar-pdv.bat" 2>nul
call "C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat"
cd /d "%~dp0..\src"
dcc32 -B -Q -NSSystem;Xml;Data;Datasnap;Web;Soap;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;Winapi;System.Win;Data.Win;Bde -U"C:\Program Files (x86)\Embarcadero\Studio\22.0\lib\win32\release" -E..\bin -NU..\dcu TesteVendorLib.dpr
if errorlevel 1 exit /b 1
cd /d "%~dp0..\bin"
TesteVendorLib.exe
exit /b %ERRORLEVEL%
