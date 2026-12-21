import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/preferencias_service.dart';
import 'componentes_perfil.dart';

class AparienciaScreen extends StatelessWidget {
  const AparienciaScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<PreferenciasService>();
    final c = Theme.of(context).colorScheme;
    const modos = {
      ThemeMode.system: 'Sistema',
      ThemeMode.light: 'Claro',
      ThemeMode.dark: 'Oscuro'
    };
    return PaginaPerfil('Apariencia', [
      Text('TEMA',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: .8,
              color: c.onSurfaceVariant)),
      Row(spacing: 8, children: [
        for (final e in modos.entries)
          Expanded(child: Builder(builder: (ctx) {
            final activo = p.temaModo == e.key;
            final radio = BorderRadius.circular(18);
            return Semantics(
                selected: activo,
                button: true,
                child: Material(
                    color: c.surfaceContainer,
                    shape: RoundedRectangleBorder(
                        borderRadius: radio,
                        side: BorderSide(
                            width: activo ? 2 : 1,
                            color: activo ? c.primary : c.outlineVariant)),
                    child: InkWell(
                        borderRadius: radio,
                        onTap: () => p.cambiarTema(e.key),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 18),
                            child: Column(spacing: 12, children: [
                              _Miniatura(e.key),
                              FittedBox(
                                  child: Text(e.value,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: activo
                                              ? c.primary
                                              : c.onSurface))),
                              Icon(
                                  activo
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked,
                                  color: activo ? c.primary : c.outline,
                                  size: 20)
                            ])))));
          }))
      ]),
      Text('Sistema sigue el modo de tu celular.',
          style: TextStyle(color: c.onSurfaceVariant))
    ]);
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura(this.modo);
  final ThemeMode modo;
  @override
  Widget build(BuildContext context) {
    final claro = modo == ThemeMode.light;
    final oscuro = modo == ThemeMode.dark;
    const tinta = Color(0xff17233b);
    return Container(
        width: 58,
        height: 90,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border:
                Border.all(color: Theme.of(context).colorScheme.outlineVariant),
            gradient: LinearGradient(colors: [
              oscuro ? tinta : Colors.white,
              claro ? Colors.white : tinta
            ], stops: const [
              .5,
              .5
            ])),
        child: Column(
            spacing: 6,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                  height: 27,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: const Color(0xff245bd4),
                      borderRadius: BorderRadius.circular(7)),
                  child: const Icon(Icons.music_note,
                      color: Colors.white, size: 16)),
              for (final ancho in [42.0, 32.0, 38.0])
                Container(
                    height: 5,
                    width: ancho,
                    decoration: BoxDecoration(
                        color: const Color(0xff90a9d5),
                        borderRadius: BorderRadius.circular(5)))
            ]));
  }
}
