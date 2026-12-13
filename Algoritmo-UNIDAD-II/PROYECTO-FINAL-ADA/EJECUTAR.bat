@echo off
cd /d "%~dp0"
where flutter >nul 2>nul || (echo No se encontro Flutter en el PATH. & goto fin)

echo [1/4] Preparando Android...
if not exist android call flutter create --platforms=android --project-name una_safe . || goto error
copy /Y config\AndroidManifest.xml android\app\src\main\AndroidManifest.xml >nul || goto error
if exist test rmdir /S /Q test
if exist config\google-services.json copy /Y config\google-services.json android\app\google-services.json >nul
powershell -NoProfile -ExecutionPolicy Bypass -File configurar_login.ps1 || goto error

echo [2/4] Descargando paquetes...
call flutter pub get || goto error

echo [3/4] Compilando. La primera vez tarda varios minutos...
call flutter build apk --debug > registro.txt 2>&1 || goto error

echo [4/4] Instalando en el celular...
call flutter run
goto fin

:error
echo.
echo HUBO UN ERROR. Envia el archivo registro.txt o una foto de esta ventana.
:fin
pause
