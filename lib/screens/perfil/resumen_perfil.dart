import 'package:flutter/material.dart';
import '../../models/actividad.dart';
import '../../models/cancion.dart';
import '../../models/miembro.dart';
import '../../core/formato_fecha.dart';
import '../actividades/actividad_utils.dart';
import '../actividades/detalle_actividad_screen.dart';
import '../../widgets/estilo/franja_ondas.dart';
import '../../widgets/estilo/tarjeta_flotante.dart';
import 'componentes_perfil.dart';

class ResumenPerfil extends StatelessWidget {
  const ResumenPerfil(
      {super.key,
      required this.yo,
      required this.equipo,
      required this.actividades,
      required this.canciones,
      required this.editar});
  final Miembro? yo;
  final String equipo;
  final List<Actividad>? actividades;
  final List<Cancion>? canciones;
  final VoidCallback? editar;
  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now(), m = yo;
    final proximas = (actividades ?? const <Actividad>[])
        .where((a) => a.fecha.isAfter(ahora))
        .toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    final mes = actividades
            ?.where((a) => DateUtils.isSameMonth(a.fecha, ahora))
            .length ??
        0;
    // Las entradas solo asignan cantante. No hay asignación por instrumento.
    final turnos = proximas
        .expand((a) => a.setlist)
        .where((e) => e.cantanteId == m?.id)
        .length;
    final total = canciones?.length ?? 0;
    final cifras = [
      if (total > 0)
        (
          total,
          total == 1
              ? 'alabanza en el repertorio'
              : 'alabanzas en el repertorio'
        ),
      if (mes > 0) (mes, mes == 1 ? 'servicio este mes' : 'servicios este mes'),
      if (turnos > 0) (turnos, turnos == 1 ? 'te toca' : 'te tocan')
    ];
    final alto = 282.0 + MediaQuery.paddingOf(context).top;
    const titulo = TextStyle(
        color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800);
    Widget pastilla(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(30)),
        child: child);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Stack(children: [
        FranjaOndas(
            alto: alto,
            child: Column(children: [
              Row(children: [
                const Expanded(child: Text('Perfil', style: titulo)),
                if (editar != null)
                  TextButton(
                      onPressed: editar,
                      child: pastilla(
                          const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.edit_outlined,
                            size: 16, color: Colors.white),
                        SizedBox(width: 6),
                        Text('Editar',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700))
                      ])))
              ]),
              Expanded(
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                          width: MediaQuery.sizeOf(context).width - 40,
                          child: Column(children: [
                            if (m != null) ...[
                              _Pulso(m),
                              Text(m.nombreCompleto,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: titulo)
                            ],
                            Text(equipo,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Color(0xffe3ebff), fontSize: 14)),
                            const SizedBox(height: 9),
                            Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  for (final t in [
                                    if (m?.roles.contains(RolMiembro.lider) ==
                                        true)
                                      '★ Líder',
                                    if (m?.instrumento?.isNotEmpty == true)
                                      m!.instrumento!,
                                    if (m?.nivelInstrumento != null)
                                      m!.nivelInstrumento!.nombreVisible
                                  ])
                                    pastilla(Text(t,
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13)))
                                ])
                          ])))),
              const SizedBox(height: 42)
            ])),
        if (cifras.isNotEmpty)
          Padding(
              padding: EdgeInsets.fromLTRB(16, alto - 30, 16, 0),
              child: TarjetaFlotante(
                  padding:
                      const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                  child: IntrinsicHeight(
                      child: Row(children: [
                    for (final (i, dato) in cifras.indexed) ...[
                      if (i > 0)
                        const VerticalDivider(
                            width: 1, indent: 6, endIndent: 6),
                      Expanded(
                          child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 5),
                              child: Column(children: [
                                Text('${dato.$1}',
                                    style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary)),
                                Text(dato.$2,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant))
                              ])))
                    ]
                  ]))))
      ]),
      if (proximas.isNotEmpty) _Servicio(proximas.first, ahora, m, canciones)
    ]);
  }
}

class _Pulso extends StatefulWidget {
  const _Pulso(this.miembro);
  final Miembro miembro;
  @override
  State<_Pulso> createState() => _PulsoState();
}

class _PulsoState extends State<_Pulso> with SingleTickerProviderStateMixin {
  late final pulso = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1700));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      pulso.stop();
    } else if (!pulso.isAnimating) {
      pulso.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
      dimension: 110,
      child: Stack(alignment: Alignment.center, children: [
        AnimatedBuilder(
            animation: pulso,
            builder: (_, child) =>
                Transform.scale(scale: 1 + .065 * pulso.value, child: child),
            child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Colors.white.withValues(alpha: .38))))),
        AvatarPerfil(widget.miembro)
      ]));
}

class _Servicio extends StatelessWidget {
  const _Servicio(this.actividad, this.ahora, this.yo, this.canciones);
  final Actividad actividad;
  final DateTime ahora;
  final Miembro? yo;
  final List<Cancion>? canciones;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final oscuro = c.brightness == Brightness.dark;
    final fecha = actividad.fecha;
    final dia = etiquetaRelativa(fecha, ahora);
    final entradas = ordenPlano(actividad);
    final cantas = entradas.where((e) => e.cantanteId == yo?.id).length;
    final catalogo = {
      for (final s in canciones ?? const <Cancion>[]) s.id: s.tonoOriginal
    };
    final tonos = {
      for (final e in entradas)
        if (catalogo[e.cancionId]?.isNotEmpty == true)
          transponerTono(catalogo[e.cancionId]!, e.tonoAsignado)
    };
    return Container(
        margin: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: oscuro ? c.outlineVariant : const Color(0xffcfdcfb)),
            gradient: LinearGradient(
                colors: oscuro
                    ? [const Color(0xff182948), c.surfaceContainer]
                    : const [Color(0xffeaf0fd), Color(0xfff6f9ff)])),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 5,
                  children: [
                    Text('TU PRÓXIMO SERVICIO',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: c.primary)),
                    Text(
                        '${dia.isEmpty ? formatearFechaActividad(fecha) : dia} · ${formatearHora(fecha)}',
                        style: const TextStyle(fontSize: 12))
                  ]),
              Text(actividad.nombre,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              if (cantas > 0 || tonos.isNotEmpty)
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final v in [
                    if (cantas > 0) '🎤 Cantas $cantas',
                    if (tonos.isNotEmpty)
                      '🎼 Tonos ${tonos.take(3).join(", ")}${tonos.length > 3 ? "…" : ""}'
                  ])
                    Container(
                        decoration: BoxDecoration(
                            color: oscuro
                                ? c.surfaceContainerHighest
                                : Colors.white,
                            borderRadius: BorderRadius.circular(24)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Text(v,
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)))
                ]),
              Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                      onPressed: () => abrirPerfil(context,
                          DetalleActividadScreen(actividadId: actividad.id)),
                      child: const Text('Ver setlist →')))
            ]));
  }
}
