// Unidad 2: grafos, cola de prioridad, Dijkstra, A*, Backtracking y Monte Carlo.
import 'dart:math';

class Lugar {
  final String id, nombre;
  final double lat, lng;
  final bool salida, oculto; // oculto = punto intermedio de un camino
  Lugar(Map<String, dynamic> j)
      : id = j['id'],
        nombre = j['nombre'],
        lat = (j['lat'] as num).toDouble(),
        lng = (j['lng'] as num).toDouble(),
        salida = j['salida'] ?? false,
        oculto = j['oculto'] ?? false;
}

class Ruta {
  final List<String> nodos;
  final double metros;
  final int explorados;
  Ruta(this.nodos, this.metros, [this.explorados = 0]);
  int get minutos => (metros / 1.3 / 60).ceil(); // 1.3 m/s caminando
}

/// Heap binario (estructura de datos avanzada).
class ColaPrioridad {
  final List<MapEntry<double, String>> _h = [];
  bool get vacia => _h.isEmpty;

  void insertar(double p, String v) {
    _h.add(MapEntry(p, v));
    var i = _h.length - 1;
    while (i > 0) {
      final padre = (i - 1) ~/ 2;
      if (_h[padre].key <= _h[i].key) break;
      _cambiar(i, padre);
      i = padre;
    }
  }

  String extraer() {
    final tope = _h.first, ultimo = _h.removeLast();
    if (_h.isNotEmpty) {
      _h[0] = ultimo;
      var i = 0;
      while (true) {
        var m = i;
        for (final h in [2 * i + 1, 2 * i + 2]) {
          if (h < _h.length && _h[h].key < _h[m].key) m = h;
        }
        if (m == i) break;
        _cambiar(i, m);
        i = m;
      }
    }
    return tope.value;
  }

  void _cambiar(int a, int b) {
    final t = _h[a];
    _h[a] = _h[b];
    _h[b] = t;
  }
}

class Grafo {
  final Map<String, Lugar> lugares = {};
  final Map<String, List<String>> ady = {}; // lista de adyacencia
  Set<String> _peligro = {}, _bloqueados = {};

  /// Puntos con incidente. Se bloquea todo lo que esté a menos de 30 m.
  Set<String> get peligro => _peligro;
  set peligro(Set<String> nuevos) {
    _peligro = {...nuevos.where(lugares.containsKey)};
    _bloqueados = {
      for (final id in lugares.keys)
        if (_peligro.any((p) => distancia(p, id) <= 30)) id
    };
  }

  bool bloqueado(String id) => _bloqueados.contains(id);
  List<Lugar> get visibles => lugares.values.where((l) => !l.oculto).toList();

  /// Punto del camino más cercano a una coordenada.
  String masCercano(double lat, double lng) {
    double d(Lugar l) =>
        pow(l.lat - lat, 2) + pow((l.lng - lng) * cos(lat * pi / 180), 2).toDouble();
    return lugares.values.reduce((a, b) => d(a) <= d(b) ? a : b).id;
  }

  Grafo(Map<String, dynamic> j) {
    for (final l in j['lugares']) {
      final x = Lugar(l);
      lugares[x.id] = x;
      ady[x.id] = [];
    }
    for (final c in j['caminos']) {
      ady[c[0]]!.add(c[1]);
      ady[c[1]]!.add(c[0]);
    }
  }

  List<String> get salidas =>
      lugares.values.where((l) => l.salida).map((l) => l.id).toList();

  /// Haversine: distancia en metros. Nota: es en línea recta entre puntos.
  double distancia(String a, String b) {
    final p = lugares[a]!, q = lugares[b]!;
    const r = 6371000.0, k = pi / 180;
    final dLat = (q.lat - p.lat) * k, dLng = (q.lng - p.lng) * k;
    final h = pow(sin(dLat / 2), 2) +
        cos(p.lat * k) * cos(q.lat * k) * pow(sin(dLng / 2), 2);
    return 2 * r * asin(sqrt(h));
  }

  String _clave(String a, String b) => a.compareTo(b) < 0 ? '$a-$b' : '$b-$a';

  /// Dijkstra; con aEstrella=true usa la heurística de distancia recta.
  Ruta? buscar(String origen, List<String> metas,
      {bool aEstrella = false, Set<String> cortados = const {}}) {
    double h(String u) =>
        aEstrella ? metas.map((m) => distancia(u, m)).reduce(min) : 0;
    final g = <String, double>{origen: 0};
    final previo = <String, String>{};
    final listos = <String>{};
    final cola = ColaPrioridad()..insertar(h(origen), origen);
    while (!cola.vacia) {
      final u = cola.extraer();
      if (!listos.add(u)) continue;
      if (metas.contains(u) && !bloqueado(u)) {
        final camino = [u];
        while (camino.first != origen) {
          camino.insert(0, previo[camino.first]!);
        }
        return Ruta(camino, g[u]!, listos.length);
      }
      for (final v in ady[u]!) {
        // No se entra a una zona bloqueada; si ya estás dentro, puedes salir.
        if ((bloqueado(v) && !bloqueado(u)) ||
            cortados.contains(_clave(u, v))) {
          continue;
        }
        final nuevo = g[u]! + distancia(u, v);
        if (nuevo < (g[v] ?? double.infinity)) {
          g[v] = nuevo;
          previo[v] = u;
          cola.insertar(nuevo + h(v), v);
        }
      }
    }
    return null;
  }

  /// Distancia mínima desde cada punto hasta el destino (Dijkstra inverso).
  Map<String, double> _restante(String destino) {
    final d = <String, double>{destino: 0};
    final listos = <String>{};
    final cola = ColaPrioridad()..insertar(0, destino);
    while (!cola.vacia) {
      final u = cola.extraer();
      if (!listos.add(u)) continue;
      for (final v in ady[u]!) {
        final nuevo = d[u]! + distancia(u, v);
        if (!bloqueado(v) && nuevo < (d[v] ?? double.infinity)) {
          d[v] = nuevo;
          cola.insertar(nuevo, v);
        }
      }
    }
    return d;
  }

  /// Backtracking con poda: hasta 3 rutas sin ciclos, máximo 1.6 veces la más
  /// corta y que no compartan más del 75 % del recorrido entre sí.
  List<Ruta> alternativas(String origen, String destino) {
    final mejor = buscar(origen, [destino]);
    if (mejor == null) return [];
    final resto = _restante(destino);
    final maximo = mejor.metros * 1.6;
    final halladas = <Ruta>[];
    final camino = [origen];
    final visitados = {origen};
    var pasos = 0;
    void explorar(String u, double d) {
      if (++pasos > 150000 || halladas.length >= 400) return; // límite
      if (u == destino) {
        halladas.add(Ruta(List.of(camino), d));
        return;
      }
      // Primero los vecinos que prometen un camino más corto.
      final vecinos = [...ady[u]!]..sort((a, b) =>
          (distancia(u, a) + (resto[a] ?? 1e9))
              .compareTo(distancia(u, b) + (resto[b] ?? 1e9)));
      for (final v in vecinos) {
        final nuevo = d + distancia(u, v);
        if (visitados.contains(v) ||
            (bloqueado(v) && !bloqueado(u)) ||
            nuevo + (resto[v] ?? double.infinity) > maximo) {
          continue; // poda
        }
        camino.add(v);
        visitados.add(v);
        explorar(v, nuevo);
        camino.removeLast(); // retroceso
        visitados.remove(v);
      }
    }

    explorar(origen, 0);
    halladas.sort((a, b) => a.metros.compareTo(b.metros));
    final res = <Ruta>[mejor];
    for (final r in halladas) {
      if (res.length == 3) break;
      if (res.every((o) => _comun(r, o) < 0.75)) res.add(r);
    }
    return res;
  }

  /// Fracción de la ruta a que también está en la ruta b.
  double _comun(Ruta a, Ruta b) {
    final tramos = {
      for (var i = 1; i < b.nodos.length; i++)
        _clave(b.nodos[i - 1], b.nodos[i])
    };
    var igual = 0.0;
    for (var i = 1; i < a.nodos.length; i++) {
      if (tramos.contains(_clave(a.nodos[i - 1], a.nodos[i]))) {
        igual += distancia(a.nodos[i - 1], a.nodos[i]);
      }
    }
    return a.metros == 0 ? 1 : igual / a.metros;
  }

  /// Monte Carlo: probabilidad de hallar salida con bloqueos al azar.
  /// Supuesto del proyecto: por cada 50 m de camino, 5 % de bloqueo
  /// (40 % si está a menos de 60 m de un incidente).
  double probabilidadEvacuacion(String origen, {int n = 500, Random? azar}) {
    final r = azar ?? Random();
    final tramos = <String, double>{};
    for (final a in ady.keys) {
      for (final b in ady[a]!) {
        if (a.compareTo(b) >= 0) continue;
        final cerca = peligro.any((p) => distancia(p, a) <= 60);
        tramos[_clave(a, b)] = 1 -
            pow(cerca ? 0.60 : 0.95, distancia(a, b) / 50).toDouble();
      }
    }
    var exitos = 0;
    for (var i = 0; i < n; i++) {
      final cortados = {
        for (final t in tramos.entries)
          if (r.nextDouble() < t.value) t.key
      };
      if (buscar(origen, salidas, cortados: cortados) != null) exitos++;
    }
    return exitos / n;
  }
}
