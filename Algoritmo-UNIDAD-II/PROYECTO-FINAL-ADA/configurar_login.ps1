$ErrorActionPreference = 'Stop'
$json = "$PSScriptRoot\android\app\google-services.json"
if (!(Test-Path $json)) { Write-Host "Falta android\app\google-services.json"; exit 1 }
if (!(Select-String -Path $json -Pattern '"com.example.una_safe"' -Quiet)) {
  Write-Host "Ese google-services.json no es de com.example.una_safe"; exit 1 }

function Agregar($ruta, $linea) {
  $t = [IO.File]::ReadAllText($ruta)
  if ($t.Contains('com.google.gms.google-services')) { return }
  $patron = '(?m)^([ \t]*id\("com\.android\.application"\)[^\r\n]*)'
  if ($t -notmatch $patron) { Write-Host "No se pudo editar $ruta"; exit 1 }
  $t = [regex]::Replace($t, $patron, "`$1`r`n    $linea", 1)
  [IO.File]::WriteAllText($ruta, $t)
}
Agregar "$PSScriptRoot\android\settings.gradle.kts" 'id("com.google.gms.google-services") version "4.4.2" apply false'
Agregar "$PSScriptRoot\android\app\build.gradle.kts" 'id("com.google.gms.google-services")'
# Kotlin 2.3.20 (requerido por Firebase)
$s = "$PSScriptRoot\android\settings.gradle.kts"
$t = [IO.File]::ReadAllText($s)
$t = $t -replace '(org\.jetbrains\.kotlin\.android"\) version ")(1\.[0-9.]+|2\.[0-2]\.[0-9]+)', '${1}2.3.20'
[IO.File]::WriteAllText($s, $t)

$b = "$PSScriptRoot\android\app\build.gradle.kts"
$t = [IO.File]::ReadAllText($b)
if ($t -match 'kotlinOptions') {
  $t = $t -replace 'kotlinOptions\s*\{[^}]*\}', ''
  $t += "`r`nkotlin { compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) } }`r`n"
  [IO.File]::WriteAllText($b, $t)
}
Write-Host "Gradle configurado."
