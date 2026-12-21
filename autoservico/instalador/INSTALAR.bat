@echo off
cd /d "%~dp0"
title Instalar Totem Jurunense
powershell -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0Instalar-Totem.ps1"
if errorlevel 1 pause
