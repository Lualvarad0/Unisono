import 'package:flutter/material.dart';
import '../../models/miembro.dart';
import '../../widgets/estilo/franja_ondas.dart';
import '../../widgets/visor_foto.dart';

void abrirPerfil(BuildContext context, Widget pagina) {
  Navigator.push<void>(
      context,
      MediaQuery.disableAnimationsOf(context)
          ? PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
              pageBuilder: (_, a, b) => pagina)
          : MaterialPageRoute<void>(builder: (_) => pagina));
}

Future<T?> hojaPerfil<T>(BuildContext context, Widget contenido) =>
    showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    20, 24, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
                child: contenido)));

class PaginaPerfil extends StatelessWidget {
  const PaginaPerfil(this.titulo, this.hijos, {super.key});
  final String titulo;
  final List<Widget> hijos;
  @override
  Widget build(BuildContext context) => Scaffold(
          body: Column(children: [
        FranjaOndas(
            alto: MediaQuery.paddingOf(context).top + 78,
            radioInferior: 24,
            child: Row(children: [
              const BackButton(color: Colors.white),
              Expanded(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(titulo,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800))))
            ])),
        Expanded(
            child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 22, 16, 32),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 18,
                        children: hijos))))
      ]));
}

enum Acento {
  azul(0xffeaf0fd, 0xff1f5bd6, 0xff7fa8ff),
  gris(0xffededf0, 0xff55555e, 0xffc8c8d0),
  violeta(0xfff1eafd, 0xff6b3fc9, 0xffb9a0f5),
  naranja(0xfffff1e3, 0xffa35407, 0xfff2b65a),
  rojo(0xfffdebEE, 0xffb52a42, 0xffff8fa3);

  const Acento(this.fondo, this.claro, this.oscuro);
  final int fondo, claro, oscuro;
  Widget icono(BuildContext context, IconData icon, {double lado = 36}) {
    final noche = Theme.of(context).brightness == Brightness.dark;
    return Container(
        width: lado,
        height: lado,
        decoration: BoxDecoration(
            color: noche ? Colors.white.withValues(alpha: .07) : Color(fondo),
            borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 20, color: Color(noche ? oscuro : claro)));
  }
}

class CajaPerfil extends StatelessWidget {
  const CajaPerfil(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
        color: c.brightness == Brightness.dark ? c.surfaceContainer : c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: c.outlineVariant)),
        child: child);
  }
}

class GrupoPerfil extends StatelessWidget {
  const GrupoPerfil(this.nombre, this.filas, {super.key});
  final String nombre;
  final List<Widget> filas;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 0, 9),
            child: Text(nombre,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .8,
                    color: Theme.of(context).colorScheme.onSurfaceVariant))),
        CajaPerfil(Column(children: [
          for (final (i, f) in filas.indexed) ...[
            if (i > 0) const Divider(indent: 62, height: 1, thickness: .5),
            f
          ]
        ]))
      ]);
}

class FilaPerfil extends StatelessWidget {
  const FilaPerfil(this.icono, this.titulo, this.accion,
      {this.valor, this.acento = Acento.gris, super.key});
  final IconData icono;
  final String titulo;
  final VoidCallback? accion;
  final String? valor;
  final Acento acento;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return InkWell(
        onTap: accion,
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(children: [
              acento.icono(context, icono),
              const SizedBox(width: 12),
              Expanded(
                  flex: 5,
                  child: Text(titulo,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600))),
              if (valor?.isNotEmpty == true)
                Flexible(
                    flex: 4,
                    child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(valor!,
                            maxLines: 2,
                            textAlign: TextAlign.right,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13, color: c.onSurfaceVariant)))),
              if (accion != null)
                Icon(Icons.chevron_right, size: 19, color: c.onSurfaceVariant)
            ])));
  }
}

class AvatarPerfil extends StatelessWidget {
  const AvatarPerfil(this.miembro, {this.lado = 92, super.key});
  final Miembro miembro;
  final double lado;
  @override
  Widget build(BuildContext context) {
    final foto = miembro.fotoUrl;
    final iniciales = [miembro.nombre, miembro.apellido]
        .where((s) => s.trim().isNotEmpty)
        .map((s) => s.trim().characters.first.toUpperCase())
        .join();
    final letras = Center(
        child: Text(iniciales,
            style: TextStyle(
                fontSize: lado * .34,
                fontWeight: FontWeight.w800,
                color: const Color(0xff1f55d0))));
    return GestureDetector(
        onTap: foto == null || foto.isEmpty
            ? null
            : () => mostrarFotoCompleta(context, foto),
        child: Container(
            width: lado,
            height: lado,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    width: 2, color: Colors.white.withValues(alpha: .6)),
                gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.white, Color(0xffdce6ff)])),
            child: ClipOval(
                child: foto == null || foto.isEmpty
                    ? letras
                    : Image.network(foto,
                        fit: BoxFit.cover,
                        errorBuilder: (_, e, s) => letras))));
  }
}
