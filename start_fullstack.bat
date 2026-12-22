@echo off
TITLE RescueNow Fullstack Launcher (Maven)
echo ========================================
echo   Starting RescueNow Spring Boot Backend (Maven)...
echo ========================================
cd backend
start "RescueNow Backend" cmd /k "mvn spring-boot:run"
cd ..
echo Waiting for backend to initialize...
timeout /t 4 /nobreak > nul
echo ========================================
echo   Starting RescueNow Flutter App...
echo ========================================
flutter run
pause
