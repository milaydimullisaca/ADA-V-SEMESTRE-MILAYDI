<?php
// GET: incidentes activos. POST: activar o desactivar (requiere clave).
header('Content-Type: application/json; charset=utf-8');
$clave = getenv('UNASAFE_CLAVE') ?: '';
$db = new PDO(getenv('UNASAFE_DSN') ?: 'sqlite:' . __DIR__ . '/unasafe.db',
    getenv('UNASAFE_USER') ?: null, getenv('UNASAFE_PASS') ?: null,
    [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]);
$db->exec('CREATE TABLE IF NOT EXISTS incidentes (lugar_id VARCHAR(20) PRIMARY KEY, creado VARCHAR(30) NOT NULL)');

function responder($codigo, $datos) { http_response_code($codigo); echo json_encode($datos); exit; }

if ($_SERVER['REQUEST_METHOD'] === 'GET') {
    responder(200, $db->query('SELECT lugar_id, creado FROM incidentes')->fetchAll());
}
if ($_SERVER['REQUEST_METHOD'] !== 'POST') responder(405, ['error' => 'Método no permitido']);
if ($clave === '' || !hash_equals($clave, $_SERVER['HTTP_X_CLAVE'] ?? '')) responder(401, ['error' => 'Clave incorrecta']);

$d = json_decode(file_get_contents('php://input'), true);
$id = $d['lugar_id'] ?? '';
if (!is_string($id) || !preg_match('/^[A-Z0-9]{1,20}$/', $id) || !is_bool($d['activo'] ?? null)) {
    responder(400, ['error' => 'Datos inválidos']);
}
$db->prepare('DELETE FROM incidentes WHERE lugar_id = ?')->execute([$id]);
if ($d['activo']) {
    $db->prepare('INSERT INTO incidentes VALUES (?, ?)')->execute([$id, date('c')]);
}
responder(200, ['ok' => true]);
