@echo off
call "C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat"
cd /d "%~dp0..\src"
dcc32 -B -Q -NSSystem;Xml;Data;Datasnap;Web;Soap;Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;Winapi;System.Win;Data.Win;Bde -U"D:\Delphi\componentes-D11.3\unrxlib_275_u_1_0_23\units\dcu\D11;C:\Program Files (x86)\Embarcadero\Studio\22.0\lib\win32\release;C:\Program Files (x86)\Embarcadero\Studio\22.0\RBuilder\Lib\Win32;D:\Delphi\componentes\ACBrLib\Lib\Delphi\LibD28\Win32\Release" -I"D:\Delphi\componentes-D11.3\unrxlib_275_u_1_0_23\units" -E..\bin -NU..\dcu TesteHomologF5VA.dpr
exit /b %ERRORLEVEL%
