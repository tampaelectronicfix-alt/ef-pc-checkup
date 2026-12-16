@echo off
title Electronic Fix - Phone Clean-Up
powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0PhoneCleanUp.ps1"
