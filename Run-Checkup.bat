@echo off
:: Electronic Fix PC Checkup - launches the tool as Administrator
powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"%~dp0EF-PC-Checkup.ps1\"'"
