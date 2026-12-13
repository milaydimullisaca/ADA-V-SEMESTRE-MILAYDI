import 'dart:convert';
import 'package:http/http.dart' as http;

/// 10.0.2.2 = tu PC vista desde el emulador Android.
/// En un celular real usa la IP de tu PC, por ejemplo http://192.168.1.20:8000
const apiUrl = String.fromEnvironment('API_URL',
    defaultValue: 'http://10.0.2.2:8000');

Future<Set<String>?> leerIncidentes() async {
  try {
    final r = await http
        .get(Uri.parse('$apiUrl/incidentes.php'))
        .timeout(const Duration(seconds: 4));
    if (r.statusCode != 200) return null;
    return {for (final i in jsonDecode(r.body)) i['lugar_id'] as String};
  } catch (_) {
    return null; // sin servidor: la app sigue en modo local
  }
}

Future<bool> enviarIncidente(String lugar, bool activo, String clave) async {
  try {
    final r = await http
        .post(Uri.parse('$apiUrl/incidentes.php'),
            headers: {'Content-Type': 'application/json', 'X-Clave': clave},
            body: jsonEncode({'lugar_id': lugar, 'activo': activo}))
        .timeout(const Duration(seconds: 4));
    return r.statusCode == 200;
  } catch (_) {
    return false;
  }
}
