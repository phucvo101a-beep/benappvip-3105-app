@echo off
title Ben App Vip - Build IPA Tool
cd /d "%~dp0"

python build_ipa.py
if %errorlevel% neq 0 (
    echo.
    echo [Loi] Chuong trinh bi dung dot ngot voi ma loi: %errorlevel%
)
pause