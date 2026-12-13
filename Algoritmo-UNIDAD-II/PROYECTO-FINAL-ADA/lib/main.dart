import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'grafo.dart';
import 'login.dart';

const colorBase = Color(0xFF5B54D6);
const colorClaro = Color(0xFF9A7BEA);
const tinta = Color(0xFF26234A);
const tonos = [
  colorBase,
  Color(0xFFD9548C),
  Color(0xFF00897B),
  Color(0xFFEF6C00),
  Color(0xFF2F7DD1),
]; // cambia aquí el color de la app
const fondo = Color(0xFFF4F2FD);
const coloresRuta = [colorBase, Color(0xFFEF6C00), Color(0xFF00897B)];
const iconos = {
  'MIN': Icons.terrain,
  'MED': Icons.medical_services,
  'VET': Icons.pets,
  'HVET': Icons.pets,
  'CLI': Icons.local_hospital,
  'AGUA': Icons.water_drop,
  'GEO': Icons.park,
  'COL': Icons.school,
  'SIS': Icons.computer,
  'BIB': Icons.local_library,
  'EST': Icons.stadium,
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final datos = jsonDecode(await rootBundle.loadString('assets/campus.json'));
  runApp(MaterialApp(
    title: 'UNA SAFE',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: colorBase)
            .copyWith(primary: colorBase),
        scaffoldBackgroundColor: fondo),
    home: PuertaAcceso(Inicio(Grafo(datos))),
  ));
}

class Inicio extends StatefulWidget {
  final Grafo grafo;
  const Inicio(this.grafo, {super.key});
  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  Grafo get g => widget.grafo;
  final mapa = MapController();
  int pagina = 0, elegida = 0;
  String origen = 'P2', destino = 'BIB', clave = '', aviso = '';
  bool aEstrella = true, conServidor = false, verNombres = false;
  List<Ruta> rutas = [];
  Timer? reloj;

  @override
  void initState() {
    super.initState();
    sincronizar();
    reloj = Timer.periodic(const Duration(seconds: 10), (_) => sincronizar());
  }

  @override
  void dispose() {
    reloj?.cancel();
    super.dispose();
  }

  Future<void> sincronizar() async {
    final p = await leerIncidentes();
    if (!mounted) return;
    setState(() {
      conServidor = p != null;
      if (p != null &&
          !(p.length == g.peligro.length && p.containsAll(g.peligro))) {
        g.peligro = p;
        limpiar('Cambiaron los incidentes. Busca la ruta otra vez.');
      }
    });
  }

  void limpiar([String texto = '']) {
    rutas = [];
    elegida = 0;
    aviso = texto;
  }

  String nombre(String id) => g.lugares[id]?.nombre ?? id;
  LatLng punto(String id) => LatLng(g.lugares[id]!.lat, g.lugares[id]!.lng);

  String get usuario {
    final u = FirebaseAuth.instance.currentUser;
    for (final n in [
      u?.displayName,
      ...?u?.providerData.map((p) => p.displayName),
      u?.email?.split('@').first,
    ]) {
      if (n != null && n.isNotEmpty) return n;
    }
    return 'estudiante';
  }

  Widget avatar(double radio) {
    final foto = FirebaseAuth.instance.currentUser?.photoURL;
    return CircleAvatar(
        radius: radio,
        backgroundImage: foto == null ? null : NetworkImage(foto),
        child: foto == null ? const Icon(Icons.person) : null);
  }

  // ---------- Rutas ----------
  void encuadrar() {
    if (rutas.isEmpty || rutas[elegida].nodos.length < 2) return;
    mapa.fitCamera(CameraFit.coordinates(
        coordinates: rutas[elegida].nodos.map(punto).toList(),
        padding: const EdgeInsets.fromLTRB(50, 190, 50, 200)));
  }

  void buscarRutas([String? nuevoDestino]) {
    setState(() {
      destino = nuevoDestino ?? destino;
      pagina = 1;
      limpiar();
      final corta = g.buscar(origen, [destino], aEstrella: aEstrella);
      if (corta == null) {
        aviso = 'No hay ruta segura disponible.';
        return;
      }
      rutas = g.alternativas(origen, destino);
      aviso = rutas.length == 1
          ? '1 ruta disponible'
          : '${rutas.length} rutas disponibles';
    });
    encuadrar();
  }

  void evacuar() {
    setState(() {
      pagina = 1;
      limpiar();
      final r = g.buscar(origen, g.salidas, aEstrella: aEstrella);
      if (r == null) {
        aviso = 'No hay salida segura disponible.';
      } else {
        rutas = [r];
        aviso = 'Evacuación hacia ${nombre(r.nodos.last)}';
      }
    });
    encuadrar();
  }

  Future<void> abrirGoogleMaps() async {
    final a = punto(origen), b = punto(rutas[elegida].nodos.last);
    await launchUrl(
        Uri.parse('https://www.google.com/maps/dir/?api=1&travelmode=walking'
            '&origin=${a.latitude},${a.longitude}'
            '&destination=${b.latitude},${b.longitude}'),
        mode: LaunchMode.externalApplication);
  }

  // ---------- Piezas comunes ----------
  Widget caja({required Widget child, EdgeInsets? padding, Color? color}) =>
      Container(
          padding: padding ?? const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: color ?? Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x145B54D6),
                    blurRadius: 18,
                    offset: Offset(0, 6))
              ]),
          child: child);

  Widget circulo(IconData icono, Color color, [double lado = 46]) => Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
          color: color.withAlpha(32),
          borderRadius: BorderRadius.circular(lado * 0.34)),
      child: Icon(icono, color: color, size: lado * 0.52));

  Widget titulo(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 12),
      child: Text(t,
          style: const TextStyle(
              fontSize: 18, fontWeight: FontWeight.w800, color: tinta)));

  Widget selector(String etiqueta, String valor, ValueChanged<String> cambiar,
          [IconData icono = Icons.place]) =>
      DropdownButtonFormField<String>(
        key: ValueKey('$etiqueta$valor'),
        value: valor, // ignore: deprecated_member_use
        isExpanded: true,
        borderRadius: BorderRadius.circular(18),
        decoration: InputDecoration(
            labelText: etiqueta,
            prefixIcon: Icon(icono, color: colorBase, size: 20),
            border: InputBorder.none,
            isDense: true),
        items: [
          for (final l in g.visibles)
            DropdownMenuItem(value: l.id, child: Text(l.nombre))
        ],
        onChanged: (v) => setState(() {
          cambiar(v!);
          limpiar();
        }),
      );

  // ---------- Pantalla de inicio ----------
  Widget accion(IconData i, String t, Color color, VoidCallback f) => Expanded(
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: InkWell(
              onTap: f,
              borderRadius: BorderRadius.circular(24),
              child: caja(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(children: [
                    circulo(i, color),
                    const SizedBox(height: 8),
                    Text(t,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ])))));

  Widget inicio() {
    final destinos = g.visibles.where((l) => !l.salida).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
      Row(children: [
        avatar(24),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Hola, ${usuario.split(' ').first} 👋',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800, color: tinta)),
          const Text('Universidad Nacional del Altiplano',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
        ])),
        Badge(
            isLabelVisible: g.peligro.isNotEmpty,
            label: Text('${g.peligro.length}'),
            child: IconButton.filledTonal(
                onPressed: () => setState(() => pagina = 2),
                icon: const Icon(Icons.notifications_none))),
      ]),
      const SizedBox(height: 18),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [colorBase, colorClaro]),
            borderRadius: BorderRadius.circular(28)),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('¿A dónde vamos hoy?',
                    style: TextStyle(
                        fontSize: 22,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
                const SizedBox(height: 14),
                FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: colorBase),
                    onPressed: () => setState(() => pagina = 1),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Abrir mapa')),
              ])),
          const Icon(Icons.explore_outlined, size: 84, color: Colors.white38),
        ]),
      ),
      const SizedBox(height: 14),
      Row(children: [
        accion(Icons.alt_route, 'Rutas', colorBase, buscarRutas),
        accion(Icons.directions_run, 'Evacuar', const Color(0xFFE5484D), evacuar),
        accion(Icons.warning_amber_rounded, 'Reportar', const Color(0xFFEF6C00),
            () => setState(() => pagina = 2)),
      ]),
      titulo('Lugares del campus'),
      GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 148),
          itemCount: destinos.length,
          itemBuilder: (_, i) {
            final l = destinos[i];
            final alerta = g.peligro.contains(l.id);
            return InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => buscarRutas(l.id),
                child: caja(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      circulo(iconos[l.id] ?? Icons.place,
                          alerta ? Colors.red : tonos[i % tonos.length]),
                      const Spacer(),
                      Text(l.nombre,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: tinta)),
                      Text(alerta ? 'Incidente activo' : 'Ver rutas →',
                          style: TextStyle(
                              fontSize: 12,
                              color: alerta ? Colors.red : colorBase)),
                    ])));
          }),
    ]);
  }

  // ---------- Mapa ----------
  Widget marcador(Lugar l) {
    final color = g.peligro.contains(l.id)
        ? Colors.red
        : l.salida
            ? const Color(0xFF2E9E5B)
            : colorBase;
    final conNombre = verNombres || l.id == origen || l.id == destino;
    return Stack(alignment: Alignment.center, children: [
      GestureDetector(
          onTap: () => buscarRutas(l.id),
          child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Color(0x40000000), blurRadius: 6)
                  ]),
              child: Icon(
                  l.salida ? Icons.exit_to_app : iconos[l.id] ?? Icons.place,
                  size: 17,
                  color: Colors.white))),
      if (conNombre)
        Positioned(
            bottom: 0,
            child: IgnorePointer(
                child: Container(
                    constraints: const BoxConstraints(maxWidth: 110),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8)),
                    child: Text(l.salida ? 'Salida' : l.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: tinta))))),
    ]);
  }

  Widget vistaMapa() {
    final orden = [
      for (var i = 0; i < rutas.length; i++)
        if (i != elegida) i,
      if (rutas.isNotEmpty) elegida
    ];
    return Stack(children: [
      FlutterMap(
        mapController: mapa,
        options: MapOptions(
          initialCenter: const LatLng(-15.8244, -70.0162),
          initialZoom: 16.4,
          onPositionChanged: (camara, _) {
            final cerca = camara.zoom >= 16.8;
            if (cerca != verNombres) setState(() => verNombres = cerca);
          },
          // Mantén pulsado el mapa para poner o quitar un incidente.
          onLongPress: (_, p) => incidenteEn(p),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.una_safe',
            maxNativeZoom: 19,
          ),
          PolylineLayer(polylines: [
            for (final i in orden)
              if (rutas[i].nodos.length > 1)
                Polyline(
                    points: rutas[i].nodos.map(punto).toList(),
                    color: i == elegida
                        ? coloresRuta[i]
                        : coloresRuta[i].withAlpha(110),
                    strokeWidth: i == elegida ? 7 : 4,
                    borderColor: Colors.white,
                    borderStrokeWidth: i == elegida ? 2 : 0)
          ]),
          CircleLayer(circles: [
            for (final id in g.peligro)
              CircleMarker(
                  point: punto(id),
                  radius: 30,
                  useRadiusInMeter: true,
                  color: Colors.red.withAlpha(70))
          ]),
          MarkerLayer(markers: [
            for (final l in g.visibles)
              Marker(
                  point: punto(l.id),
                  width: 112,
                  height: 76,
                  child: marcador(l))
          ]),
          // Crédito que exige OpenStreetMap.
          const Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                  padding: EdgeInsets.all(2),
                  child: Text('© OpenStreetMap',
                      style: TextStyle(fontSize: 9, color: Colors.black45)))),
        ],
      ),
      Positioned(
          top: 8,
          left: 12,
          right: 12,
          child: Column(children: [
            caja(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Column(children: [
                  selector('Desde', origen, (v) => origen = v,
                      Icons.my_location),
                  const Divider(height: 1, indent: 48),
                  selector('Hasta', destino, (v) => destino = v, Icons.flag),
                ])),
            const SizedBox(height: 6),
            SizedBox(
                height: 44,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final l in g.visibles.where((l) => !l.salida))
                    Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                            avatar: Icon(iconos[l.id] ?? Icons.place,
                                size: 16, color: colorBase),
                            showCheckmark: false,
                            backgroundColor: Colors.white,
                            shape: const StadiumBorder(),
                            label: Text(l.nombre),
                            selected: destino == l.id,
                            onSelected: (_) => buscarRutas(l.id))),
                ])),
          ])),
      Positioned(left: 12, right: 12, bottom: 18, child: tarjetaRutas()),
    ]);
  }

  Widget tarjetaRutas() => caja(
      padding: const EdgeInsets.all(12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (aviso.isNotEmpty)
          Text(aviso,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, color: tinta)),
        if (rutas.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < rutas.length; i++)
              Expanded(
                  child: InkWell(
                      onTap: () {
                        setState(() => elegida = i);
                        encuadrar();
                      },
                      child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                              color: i == elegida
                                  ? coloresRuta[i]
                                  : coloresRuta[i].withAlpha(24),
                              borderRadius: BorderRadius.circular(16)),
                          child: Column(children: [
                            Text('${rutas[i].minutos} min',
                                style: TextStyle(
                                    fontSize: 16,
                                    color: i == elegida
                                        ? Colors.white
                                        : coloresRuta[i],
                                    fontWeight: FontWeight.w800)),
                            Text('${rutas[i].metros.round()} m',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: i == elegida
                                        ? Colors.white70
                                        : Colors.black54)),
                          ])))),
          ]),
          TextButton.icon(
              onPressed: abrirGoogleMaps,
              icon: const Icon(Icons.navigation),
              label: const Text('Abrir en Google Maps')),
        ] else
          FilledButton.icon(
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
              onPressed: buscarRutas,
              icon: const Icon(Icons.alt_route),
              label: const Text('Buscar rutas')),
      ]));

  // ---------- Emergencias ----------
  Future<void> cambiarIncidente(String id) async {
    final activo = !g.peligro.contains(id);
    // Primero se actualiza la pantalla; el servidor se avisa después.
    setState(() {
      g.peligro = activo ? {...g.peligro, id} : ({...g.peligro}..remove(id));
      limpiar();
    });
    await enviarIncidente(id, activo, clave);
  }

  void incidenteEn(LatLng p) {
    final n = g.masCercano(p.latitude, p.longitude);
    for (final id in g.peligro) {
      if (g.distancia(id, n) <= 30) {
        cambiarIncidente(id); // quita el incidente existente
        return;
      }
    }
    cambiarIncidente(n);
  }

  void simularRiesgo() {
    final p = g.probabilidadEvacuacion(origen);
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
            icon: circulo(Icons.analytics_outlined, colorBase, 56),
            title: Text('${(p * 100).toStringAsFixed(1)}% con salida',
                textAlign: TextAlign.center),
            content: Text(
                'Simulación Monte Carlo: 500 escenarios desde ${nombre(origen)}.',
                textAlign: TextAlign.center)));
  }

  Widget emergencias() =>
      ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Emergencias',
            style: TextStyle(
                fontSize: 26, fontWeight: FontWeight.w800, color: tinta)),
        const Text('Modo simulación',
            style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 14),
        caja(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: selector('Mi ubicación', origen, (v) => origen = v,
                Icons.my_location)),
        const SizedBox(height: 14),
        FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE5484D),
                minimumSize: const Size.fromHeight(60)),
            onPressed: evacuar,
            icon: const Icon(Icons.directions_run),
            label: const Text('EVACUAR AHORA',
                style: TextStyle(fontWeight: FontWeight.w800))),
        const SizedBox(height: 10),
        OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52)),
            onPressed: simularRiesgo,
            icon: const Icon(Icons.analytics_outlined),
            label: const Text('Simular riesgo')),
        if (conServidor)
          TextFormField(
              initialValue: clave,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Clave de responsable'),
              onChanged: (v) => clave = v),
        titulo('Reportar incidente'),
        for (final l in g.visibles)
          Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: caja(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(children: [
                    circulo(
                        l.salida
                            ? Icons.exit_to_app
                            : iconos[l.id] ?? Icons.place,
                        g.peligro.contains(l.id) ? Colors.red : colorBase,
                        40),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(l.nombre,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600))),
                    Switch(
                        value: g.peligro.contains(l.id),
                        activeTrackColor: Colors.red,
                        onChanged: (_) => cambiarIncidente(l.id)),
                  ]))),
      ]);

  // ---------- Perfil ----------
  void informar(String encabezado, String texto) => showDialog(
      context: context,
      builder: (c) => AlertDialog(
              title: Text(encabezado),
              content: Text(texto),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Entendido'))
              ]));

  Future<void> cambiarClave(String correo) async {
    var texto = 'Te enviamos un enlace a $correo.';
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: correo);
    } on FirebaseAuthException catch (e) {
      texto = 'No se pudo enviar (${e.code}).';
    }
    if (mounted) informar('Cambiar contraseña', texto);
  }

  Widget opcion(IconData icono, String t, String sub, [VoidCallback? f]) =>
      ListTile(
          leading: circulo(icono, colorBase, 40),
          title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(sub),
          trailing: f == null ? null : const Icon(Icons.chevron_right),
          onTap: f);

  Widget perfil() {
    final u = FirebaseAuth.instance.currentUser;
    final correo = u?.email ?? '';
    final conGoogle =
        u?.providerData.any((p) => p.providerId == 'google.com') ?? false;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
          padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
          decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [colorBase, colorClaro]),
              borderRadius: BorderRadius.circular(28)),
          child: Column(children: [
            CircleAvatar(
                radius: 50, backgroundColor: Colors.white, child: avatar(46)),
            const SizedBox(height: 12),
            Text(usuario,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
            Text(correo, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 10),
            const Chip(
                avatar: Icon(Icons.school, size: 16, color: colorBase),
                label: Text('Estudiante'),
                backgroundColor: Colors.white,
                shape: StadiumBorder()),
          ])),
      titulo('Mi cuenta'),
      caja(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            opcion(Icons.account_balance, 'Universidad',
                'Nacional del Altiplano · Puno'),
            opcion(Icons.verified_user_outlined, 'Acceso',
                conGoogle ? 'Cuenta de Google' : 'Correo y contraseña'),
          ])),
      titulo('Configuración'),
      caja(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            if (!conGoogle)
              opcion(Icons.lock_reset, 'Cambiar contraseña',
                  'Recibe un enlace por correo', () => cambiarClave(correo)),
            opcion(
                Icons.help_outline,
                'Cómo usar la app',
                'Rutas, incidentes y evacuación',
                () => informar(
                    'Cómo usar la app',
                    'Toca un lugar para ver rutas.\n\n'
                        'Mantén pulsado el mapa para reportar o quitar un incidente.\n\n'
                        'En Emergencias, elige dónde estás y pulsa Evacuar.')),
            opcion(
                Icons.info_outline,
                'Acerca de UNA SAFE',
                'Versión 1.0',
                () => informar(
                    'UNA SAFE',
                    'Proyecto académico de Análisis y Diseño de Algoritmos. '
                        'No usar en emergencias reales.\n\n'
                        'Mapa © colaboradores de OpenStreetMap.')),
          ])),
      const SizedBox(height: 18),
      OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFE5484D),
              minimumSize: const Size.fromHeight(52)),
          onPressed: () => FirebaseAuth.instance.signOut(),
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión')),
    ]);
  }

  // ---------- Navegación ----------
  Widget boton(int i, IconData icono, IconData lleno, String texto) {
    final activo = pagina == i;
    return Expanded(
        child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => setState(() => pagina = i),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                  decoration: BoxDecoration(
                      color: activo ? colorBase : Colors.transparent,
                      borderRadius: BorderRadius.circular(20)),
                  child: Icon(activo ? lleno : icono,
                      color: activo ? Colors.white : Colors.black45)),
              const SizedBox(height: 2),
              Text(texto,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: activo ? FontWeight.w800 : FontWeight.w500,
                      color: activo ? colorBase : Colors.black45)),
            ])));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        body: SafeArea(
            child: IndexedStack(
                index: pagina,
                children: [inicio(), vistaMapa(), emergencias(), perfil()])),
        bottomNavigationBar: SafeArea(
          child: Container(
            margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: caja(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  boton(0, Icons.home_outlined, Icons.home, 'Inicio'),
                  boton(1, Icons.map_outlined, Icons.map, 'Mapa'),
                  boton(2, Icons.warning_amber_outlined, Icons.warning,
                      'Alertas'),
                  boton(3, Icons.person_outline, Icons.person, 'Perfil'),
                ])),
          ),
        ),
      );
}
