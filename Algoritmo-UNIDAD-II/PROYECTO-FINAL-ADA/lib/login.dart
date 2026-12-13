import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Muestra la bienvenida o la app según haya sesión iniciada.
class PuertaAcceso extends StatelessWidget {
  final Widget app;
  const PuertaAcceso(this.app, {super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (_, s) {
          if (s.connectionState == ConnectionState.waiting) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          return s.hasData ? app : const Bienvenida();
        },
      );
}

const _morado = Color(0xFF5B54D6);
const _estiloTitulo = TextStyle(
    fontSize: 30, fontWeight: FontWeight.w900, color: Color(0xFF3F3AA8));
final _botonPrincipal = FilledButton.styleFrom(
    backgroundColor: _morado,
    minimumSize: const Size.fromHeight(54),
    elevation: 6,
    shape: const StadiumBorder());

Widget logo(double lado) => Container(
      width: lado,
      height: lado,
      padding: const EdgeInsets.all(6),
      decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color(0x335B54D6), blurRadius: 24)]),
      child: ClipOval(
          child: Image.asset('assets/logo.png', fit: BoxFit.cover)),
    );

/// Fondo lavanda con adornos suaves.
class _Fondo extends StatelessWidget {
  final List<Widget> children;
  final bool atras;
  const _Fondo({required this.children, this.atras = false});

  Widget burbuja(double lado) => Container(
      width: lado,
      height: lado,
      decoration: const BoxDecoration(
          color: Color(0x66FFFFFF), shape: BoxShape.circle));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFCFC6F7), Color(0xFFEDE9FD)])),
          child: Stack(children: [
            Positioned(top: -40, right: -30, child: burbuja(160)),
            Positioned(top: 150, left: -50, child: burbuja(110)),
            Positioned(bottom: -60, left: -20, child: burbuja(180)),
            SafeArea(
                child: Center(
                    child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 40, 22, 24),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: children)))),
            if (atras)
              const SafeArea(child: BackButton(color: Color(0xFF3F3AA8))),
          ]),
        ),
      );
}

/// Tarjeta con el logo asomando por el borde superior.
class _ConInsignia extends StatelessWidget {
  final Widget child;
  const _ConInsignia(this.child);

  @override
  Widget build(BuildContext context) =>
      Stack(alignment: Alignment.topCenter, children: [
        Container(
            margin: const EdgeInsets.only(top: 56),
            padding: const EdgeInsets.fromLTRB(18, 72, 18, 14),
            decoration: BoxDecoration(
                color: const Color(0xFFFDFBFF),
                borderRadius: BorderRadius.circular(34),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x335B54D6),
                      blurRadius: 30,
                      offset: Offset(0, 14))
                ]),
            child: child),
        logo(112),
      ]);
}

class Bienvenida extends StatelessWidget {
  const Bienvenida({super.key});

  void abrir(BuildContext context, bool registro) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => PantallaLogin(registro: registro)));

  @override
  Widget build(BuildContext context) => _Fondo(children: [
        const Text('UNA SAFE',
            textAlign: TextAlign.center, style: _estiloTitulo),
        const SizedBox(height: 4),
        const Text('Muévete seguro por tu campus',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 24),
        _ConInsignia(Column(children: [
          const Text('Encuentra tu facultad, compara rutas y '
              'conoce por dónde evacuar.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, height: 1.5)),
          const SizedBox(height: 28),
          FilledButton(
              style: _botonPrincipal,
              onPressed: () => abrir(context, false),
              child: const Text('Iniciar sesión',
                  style:
                      TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          const SizedBox(height: 12),
          OutlinedButton(
              style: OutlinedButton.styleFrom(
                  foregroundColor: _morado,
                  side: const BorderSide(color: _morado, width: 1.5),
                  minimumSize: const Size.fromHeight(54),
                  shape: const StadiumBorder()),
              onPressed: () => abrir(context, true),
              child: const Text('Crear cuenta',
                  style: TextStyle(fontSize: 17))),
          const SizedBox(height: 8),
        ])),
      ]);
}

class PantallaLogin extends StatefulWidget {
  final bool registro;
  const PantallaLogin({super.key, required this.registro});
  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final nombre = TextEditingController();
  final correo = TextEditingController();
  final clave = TextEditingController();
  bool cargando = false, oculta = true;

  @override
  void dispose() {
    nombre.dispose();
    correo.dispose();
    clave.dispose();
    super.dispose();
  }

  void avisar(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(texto)));
  }

  String explicar(String codigo) => switch (codigo) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' =>
          'Correo o contraseña incorrectos.',
        'email-already-in-use' => 'Ese correo ya tiene una cuenta.',
        'weak-password' => 'La contraseña debe tener al menos 6 caracteres.',
        'invalid-email' => 'El correo no es válido.',
        'operation-not-allowed' =>
          'Activa este método de acceso en Firebase.',
        _ => 'No se pudo entrar ($codigo).',
      };

  Future<void> intentar(Future<void> Function() accion) async {
    setState(() => cargando = true);
    try {
      await accion();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on FirebaseAuthException catch (e) {
      debugPrint('Login: ${e.code} ${e.message}');
      avisar(explicar(e.code));
    }
    if (mounted) setState(() => cargando = false);
  }

  Future<void> conCorreo() async {
    if (correo.text.trim().isEmpty || clave.text.isEmpty) {
      avisar('Escribe tu correo y contraseña.');
      return;
    }
    await intentar(() async {
      final auth = FirebaseAuth.instance;
      if (widget.registro) {
        final c = await auth.createUserWithEmailAndPassword(
            email: correo.text.trim(), password: clave.text);
        await c.user?.updateDisplayName(nombre.text.trim());
      } else {
        await auth.signInWithEmailAndPassword(
            email: correo.text.trim(), password: clave.text);
      }
    });
  }

  Future<void> conGoogle() => intentar(() async {
        await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
      });

  Future<void> recuperar() async {
    if (correo.text.trim().isEmpty) {
      avisar('Escribe primero tu correo.');
      return;
    }
    try {
      await FirebaseAuth.instance
          .sendPasswordResetEmail(email: correo.text.trim());
      avisar('Si el correo está registrado, recibirás un enlace.');
    } on FirebaseAuthException catch (e) {
      avisar(explicar(e.code));
    }
  }

  Widget campo(TextEditingController c, IconData icono, String ayuda,
          {bool secreto = false, TextInputType? teclado}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          keyboardType: teclado,
          obscureText: secreto && oculta,
          decoration: InputDecoration(
            hintText: ayuda,
            prefixIcon: Padding(
                padding: const EdgeInsets.all(6),
                child: CircleAvatar(
                    radius: 18,
                    backgroundColor: _morado,
                    child: Icon(icono, size: 18, color: Colors.white))),
            suffixIcon: secreto
                ? IconButton(
                    icon: Icon(oculta
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                    onPressed: () => setState(() => oculta = !oculta))
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: const BorderSide(color: Color(0xFFE6E3F6))),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: const BorderSide(color: _morado, width: 2)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => _Fondo(
        atras: true,
        children: [
          Text(widget.registro ? 'Crear cuenta' : '¡Hola de nuevo!',
              textAlign: TextAlign.center, style: _estiloTitulo),
          const SizedBox(height: 4),
          Text(
              widget.registro
                  ? 'Únete y muévete seguro por tu campus'
                  : 'Inicia sesión para continuar tu camino',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 18),
          _ConInsignia(Column(children: [
            if (widget.registro)
              campo(nombre, Icons.person, 'Tu nombre'),
            campo(correo, Icons.mail, 'Correo electrónico',
                teclado: TextInputType.emailAddress),
            campo(clave, Icons.lock, 'Contraseña', secreto: true),
            if (!widget.registro)
              Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                      onPressed: recuperar,
                      child: const Text('¿Olvidaste tu contraseña?'))),
            const SizedBox(height: 4),
            FilledButton(
                style: _botonPrincipal,
                onPressed: cargando ? null : conCorreo,
                child: Text(
                    cargando
                        ? 'Espera...'
                        : widget.registro
                            ? 'Registrarme'
                            : 'Iniciar sesión',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700))),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Row(children: [
                Expanded(child: Divider()),
                Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('o continúa con',
                        style:
                            TextStyle(fontSize: 12, color: Colors.black45))),
                Expanded(child: Divider()),
              ]),
            ),
            OutlinedButton(
                style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black87,
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder()),
                onPressed: cargando ? null : conGoogle,
                child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('G',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFEA4335))),
                      SizedBox(width: 12),
                      Text('Google'),
                    ])),
            const SizedBox(height: 8),
            TextButton(
                onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            PantallaLogin(registro: !widget.registro))),
                child: Text(widget.registro
                    ? '¿Ya tienes cuenta? Inicia sesión'
                    : '¿No tienes cuenta? Regístrate')),
          ])),
        ],
      );
}
