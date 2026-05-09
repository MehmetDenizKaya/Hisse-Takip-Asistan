@echo off
title Borsa Takip - Backend
echo.
echo  ========================================
echo   Borsa Takip Backend Baslatiliyor...
echo  ========================================
echo.
echo  API Adresi: http://localhost:8000
echo  Dokumantasyon: http://localhost:8000/docs
echo.
python -m uvicorn main:app --host 0.0.0.0 --port 8000 --reload
pause
