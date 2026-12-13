# UNA SAFE

App Flutter con inicio de sesión de Google (Firebase) y mapa OpenStreetMap. Ver LEEME.txt.
Proyecto académico: no usar en emergencias reales.

## 3. Servidor PHP
Desde `backend/` (en Windows PowerShell usa `$env:UNASAFE_CLAVE="..."`):

    UNASAFE_CLAVE=cambia-esta-clave php -S 0.0.0.0:8000

Usa SQLite por defecto. Para MySQL define UNASAFE_DSN, UNASAFE_USER y UNASAFE_PASS.
`php -S` es solo para desarrollo.

## Datos del campus
`assets/campus.json`: caminos de OpenStreetMap (ODbL), sin verificar en campo.
