import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../core/theme/app_theme.dart';
import '../../core/genero_colores.dart';
import '../../models/bloque_setlist.dart';
import '../../models/nota.dart';
import '../../services/en_vivo/recorrido_en_vivo.dart';
import '../../services/en_vivo/sesion_en_vivo.dart';
import '../../services/preferencias_service.dart';
import '../../widgets/estilo/ecualizador_animado.dart';
import '../../widgets/estilo/franja_ondas.dart';
import '../../widgets/estilo/punto_en_vivo.dart';
import '../../widgets/estilo/tarjeta_flotante.dart';
import '../../widgets/linea_chordpro_widget.dart';
part 'contexto_en_vivo.dart';
part 'navegacion_en_vivo.dart';

const _azul = Color(0xff7fa8ff),
    _ambar = Color(0xfff2b65a),
    _fondoNota = Color(0xff33270f),
    _verde = Color(0xff7ce4a8),
    _muted = Color(0xffbcc2cf);
const _rotulo = TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .6);

/// Comparte las dos fuentes de posición con la entrada, sin volver a
/// suscribirse al cambiar de canción.
class VistaEnVivoScreen extends StatefulWidget {
  const VistaEnVivoScreen({super.key, required this.sesion});
  final SesionEnVivo sesion;
  @override
  State<VistaEnVivoScreen> createState() => _VistaEnVivoScreenState();
}

class _VistaEnVivoScreenState extends State<VistaEnVivoScreen> {
  SesionEnVivo get s => widget.sesion;
  late final PageController _paginas;
  late final PreferenciasService _prefs;
  late bool _acordes;
  late final String _id;
  late final ThemeData _tema = AppTheme.dark;
  int _pagina = 0;
  int? _entrada;
  bool _saliendo = false;
  final _chips = ScrollController();
  late final bool _mantenerEncendida;
  final _seleccion = GlobalKey();
  @override
  void initState() {
    super.initState();
    _prefs = context.read<PreferenciasService>();
    _id = s.sesionId;
    _acordes = s.puedeAcordes;
    _pagina = s.indice < 0 ? 0 : s.indice;
    _entrada = s.actual?.entradaIndice;
    _paginas = PageController(initialPage: _pagina);
    _mantenerEncendida = _prefs.mantenerPantallaEncendida;
    if (_mantenerEncendida) WakelockPlus.enable();
    s.addListener(_seguir);
    _centrar();
  }

  void _centrar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _seleccion.currentContext;
      if (!mounted || ctx == null || !_chips.hasClients) return;
      _chips.position.ensureVisible(ctx.findRenderObject()!,
          alignment: .5, duration: const Duration(milliseconds: 180));
    });
  }

  void _seguir() {
    if (!mounted || _saliendo) return;
    if (!s.incompatible && (!s.activa || (_id.isNotEmpty && s.sesionId != _id))) {
      _saliendo = true;
      final ruta = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ruta != null) {
          Navigator.popUntil(context, (r) => r == ruta);
          Navigator.pop(context);
        }
      });
      setState(() {});
      return;
    }
    final p = s.actual;
    if (p != null && s.indice != _pagina) {
      if (s.dirige && _entrada != p.entradaIndice) HapticFeedback.lightImpact();
      _entrada = p.entradaIndice;
      _pagina = s.indice;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _paginas.hasClients && _paginas.page?.round() != _pagina) {
          _paginas.jumpToPage(_pagina);
        }
      });
      _centrar();
    }
    setState(() {});
  }

  @override
  void dispose() {
    s.removeListener(_seguir);
    if (_mantenerEncendida) WakelockPlus.disable();
    _chips.dispose();
    _paginas.dispose();
    super.dispose();
  }

  Future<void> _salir(BuildContext ctx) async {
    final detener = await showDialog<bool>(
        context: ctx,
        builder: (c) => AlertDialog(title: const Text('¿Salir del servicio?'), actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Salir')),
              if (s.dirige)
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Detener para todos'))
            ]));
    if (!mounted || detener == null || _saliendo) return;
    _saliendo = true;
    if (detener) s.detener();
    Navigator.pop(context);
  }

  void _tamano(BuildContext ctx) {
    showModalBottomSheet<void>(
        context: ctx,
        showDragHandle: true,
        builder: (c) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final valor in TamanoLetra.values)
                ListTile(
                    title: Text(valor.etiqueta),
                    selected: valor == _prefs.tamanoLetra,
                    onTap: () {
                      _prefs.cambiarTamanoLetra(valor);
                      Navigator.pop(c);
                    })
            ])));
  }

  @override
  Widget build(BuildContext context) {
    final escala = context.watch<PreferenciasService>().tamanoLetra.tamanoBaseLetra / 28;
    return Theme(
        data: _tema,
        child: Builder(builder: (ctx) {
          final p = s.actual;
          if (s.incompatible || p == null || !s.completo) {
            return Scaffold(
                appBar: AppBar(leading: const CloseButton()),
                body: Center(
                    child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(s.incompatible
                            ? avisoVersion
                            : 'Esperando el programa actualizado.'))));
          }
          final cambio = cambioAlTerminar(s.pasos, s.indice);
          final proximo = siguiente(s.pasos, s.indice);
          return PopScope(
              canPop: false,
              onPopInvokedWithResult: (salio, resultado) {
                if (!salio) _salir(ctx);
              },
              child: Scaffold(body: SafeArea(child: LayoutBuilder(builder: (context, lim) {
                final compacto = lim.maxWidth <= 380 ||
                    lim.maxHeight < 740 ||
                    MediaQuery.textScalerOf(context).scale(14) > 17;
                final notas = s.notas.where((n) => n.cancionId == p.cancionId).toList();
                return Column(children: [
                  _EncabezadoCompacto(s: s, onSalir: () => _salir(ctx)),
                  if (notas.isNotEmpty)
                    Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: _NotasEquipo(
                            key: ValueKey((p.entradaIndice, compacto)),
                            notas: notas,
                            s: s,
                            compacto: compacto)),
                  SizedBox(
                      height: 48,
                      child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          controller: _chips,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(children: [
                            for (final (i, paso) in s.pasos.indexed)
                              if (paso.mismaParte(p))
                                Center(
                                    child: Padding(
                                        padding: const EdgeInsets.only(right: 6),
                                        child: OutlinedButton(
                                            key: s.indice == i ? _seleccion : null,
                                            style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(44, 36),
                                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                                backgroundColor:
                                                    s.indice == i ? AppTheme.acento : null,
                                                foregroundColor:
                                                    i < s.indice ? _muted : Colors.white,
                                                disabledForegroundColor:
                                                    i < s.indice ? _muted : Colors.white,
                                                disabledBackgroundColor:
                                                    i == s.indice ? AppTheme.acento : null,
                                                side: BorderSide(
                                                    color: i == s.indice
                                                        ? AppTheme.acento
                                                        : Colors.white24)),
                                            onPressed: s.dirige ? () => s.ir(i) : null,
                                            child: Text(
                                                '${i < s.indice ? '✓ ' : ''}${paso.etiquetaVuelta}'))))
                          ]))),
                  Expanded(
                      child: PageView.builder(
                          controller: _paginas,
                          physics: s.dirige
                              ? const PageScrollPhysics()
                              : const NeverScrollableScrollPhysics(),
                          itemCount: s.pasos.length,
                          onPageChanged: (i) {
                            if (s.dirige && i != s.indice) s.ir(i);
                          },
                          itemBuilder: (_, i) => _Letra(
                              key: ValueKey((i, s.extra)),
                              paso: s.pasos[i],
                              proximo: siguiente(s.pasos, i),
                              extra: i == s.indice ? s.extra : 0,
                              acordes: _acordes,
                              escala: escala))),
                  AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                              position: Tween<Offset>(begin: const Offset(0, .2), end: Offset.zero)
                                  .animate(anim),
                              child: child)),
                      child: cambio == null
                          ? const SizedBox.shrink(key: ValueKey('sin-aviso'))
                          : _Aviso(
                              key: ValueKey('${proximo!.entradaIndice}-${proximo.seccionIndice}'),
                              p: p,
                              cambio: cambio,
                              proximo: proximo,
                              color: _color(
                                  s.actividad!.bloquesOrdenados
                                      .firstWhere((b) => b.id == proximo.bloqueId),
                                  s))),
                  _Controles(
                      s: s, acordes: _acordes, onAcordes: _alternarAcordes, onTamano: _tamano)
                ]);
              }))));
        }));
  }

  void _alternarAcordes() => setState(() => _acordes = !_acordes);
}

class _Letra extends StatelessWidget {
  const _Letra(
      {super.key,
      required this.paso,
      required this.proximo,
      required this.extra,
      required this.acordes,
      required this.escala});
  final PasoEnVivo paso;
  final PasoEnVivo? proximo;
  final int extra;
  final bool acordes;
  final double escala;
  @override
  Widget build(BuildContext context) {
    final p = paso, n = proximo;
    return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
              [
                p.etiqueta.toUpperCase(),
                if (p.vueltasTotales > 1) 'vuelta ${p.vuelta} de ${p.vueltasTotales}',
                if (extra > 0) 'otra vez'
              ].join(' · '),
              style: _rotulo.copyWith(color: _azul)),
          const SizedBox(height: 8),
          for (final linea in p.seccion.lineas)
            if (acordes && linea.esProgresion)
              Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final e in linea.elementos)
                      Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              color: e.acorde ? AppTheme.colorFichaAcorde(Brightness.dark) : null,
                              borderRadius: BorderRadius.circular(10)),
                          child: Text(e.texto,
                              style: TextStyle(
                                  fontSize: (e.acorde ? 24 : 17) * escala,
                                  color: e.acorde ? _azul : _muted,
                                  fontWeight: FontWeight.w800)))
                  ])
            else if (acordes)
              LineaChordProWidget(linea: linea, tamanoLetra: 28, tamanoAcorde: 17, escala: escala)
            else if (!linea.esProgresion)
              Text(linea.soloLetra,
                  style: TextStyle(fontSize: 32 * escala, height: 1.25, color: Colors.white)),
          if (!acordes && p.seccion.lineas.every((l) => l.esProgresion))
            const Text('Instrumental', style: TextStyle(fontSize: 24, color: _muted)),
          if (!acordes && n != null) ...[
            const SizedBox(height: 20),
            LayoutBuilder(
                builder: (_, b) => Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate((b.maxWidth / 9).floor(),
                        (_) => Container(width: 4, height: 1, color: _muted)))),
            const SizedBox(height: 12),
            Text('SIGUE · ${n.etiqueta.toUpperCase()}', style: _rotulo.copyWith(color: _muted)),
            Text(
                !p.mismaParte(n)
                    ? n.titulo
                    : n.seccion.lineas
                            .where((l) => !l.esProgresion && l.soloLetra.trim().isNotEmpty)
                            .firstOrNull
                            ?.soloLetra ??
                        'Instrumental',
                style: const TextStyle(color: _muted, fontSize: 21))
          ]
        ]));
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(
      {super.key, required this.p, required this.cambio, required this.proximo, required this.color});
  final PasoEnVivo p, proximo;
  final CambioProximo cambio;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: TarjetaFlotante(
          padding: EdgeInsets.zero,
          child: IntrinsicHeight(
              child: Row(children: [
            Container(
                width: 5,
                decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.horizontal(left: Radius.circular(22)))),
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('SIGUE: DESPUÉS DE ESTE ${p.etiqueta.toUpperCase()}',
                          style: _rotulo.copyWith(color: _ambar),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      Text(
                          [
                            '${(proximo.parteIndice ?? proximo.entradaIndice) + 1}',
                            cambio.titulo,
                            cambio.primeraSeccion,
                            if (cambio.cambiaTono) 'cambia a ${cambio.tono}',
                            if (cambio.sinPausa) 'sin pausa'
                          ].join(' · '),
                          style: const TextStyle(
                              color: _ambar, fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis)
                    ])))
          ]))));
}
