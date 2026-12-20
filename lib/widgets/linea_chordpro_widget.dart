import 'package:flutter/material.dart';

import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/models/chordpro/chordpro_modelo.dart';

/// Una línea de canción ya parseada, con cada acorde flotando arriba de
/// la sílaba donde va — la misma pieza de UI la usan la Vista de
/// detalle (Paso 5) y la vista previa del editor simple, para que lo que
/// se ve mientras se carga una canción sea exactamente lo que después se
/// ve al leerla.
///
/// La línea se arma por *palabras*, no por segmentos ChordPro: así el
/// salto de línea solo ocurre entre palabras (nunca "Bueno es D" / "ios")
/// y un tramo largo de letra sin acordes puede partirse donde haga falta.
/// Cuando la línea tiene al menos un acorde, todas las piezas reservan la
/// fila de acordes (aunque la suya esté vacía), para que la letra quede
/// siempre en la misma línea base.
class LineaChordProWidget extends StatelessWidget {
  const LineaChordProWidget({
    super.key,
    required this.linea,
    this.mostrarAcordes = true,
    this.escala = 1.0,
    this.tamanoLetra = 18,
    this.tamanoAcorde = 15,
  });

  final LineaChordPro linea;

  /// false = modo "Solo letra" de la Vista de canción: se muestra
  /// `linea.soloLetra` sin fila de acordes. Por defecto en `true` para no
  /// cambiar nada en la vista previa de `editor_simple_screen.dart`.
  final bool mostrarAcordes;

  /// Multiplica el tamaño de letra y acorde — el control "A− A+" de la
  /// Vista de canción, guardado en `PreferenciasService`. 1.0 = tamaño
  /// base (letra 18px, acorde 15px).
  final double escala, tamanoLetra, tamanoAcorde;

  static final RegExp _palabraConEspacios = RegExp(r'\S*\s*');

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final tieneAcordes = linea.segmentos.any((s) => s.acorde != null);
    if (linea.soloLetra.trim().isEmpty && !tieneAcordes) {
      return const SizedBox(height: 12);
    }

    final estiloLetra = TextStyle(
      fontFamily: tema.textTheme.bodyLarge?.fontFamily,
      color: tema.colorScheme.onSurface,
      fontSize: tamanoLetra * escala,
      height: 26 / 18,
    );

    if (!mostrarAcordes) {
      if (linea.esProgresion || linea.soloLetra.trim().isEmpty) return const SizedBox(height: 12);
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(linea.soloLetra, style: estiloLetra),
      );
    }

    final estiloAcorde = TextStyle(
      fontFamily: tema.textTheme.bodyMedium?.fontFamily,
      color: AppTheme.colorAcorde(tema.brightness),
      fontWeight: FontWeight.w700,
      fontSize: tamanoAcorde * escala,
      height: 20 / 15,
    );

    if (linea.esProgresion && linea.soloLetra.trim().isNotEmpty) {
      return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(spacing: 6, runSpacing: 4, children: [
            for (final e in linea.elementos)
              Text(e.texto,
                  style: e.acorde
                      ? estiloAcorde
                      : estiloAcorde.copyWith(color: tema.colorScheme.onSurfaceVariant))
          ]));
    }
    final palabras = _armarPalabras();
    final soloAcordes = linea.soloLetra.trim().isEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: tieneAcordes ? 8 : 4),
      child: Wrap(
        runSpacing: tieneAcordes ? 6 : 2,
        children: [
          for (final palabra in palabras)
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final pieza in palabra)
                  _PiezaWidget(
                    pieza: pieza,
                    reservarFilaAcorde: tieneAcordes,
                    soloAcordes: soloAcordes,
                    estiloLetra: estiloLetra,
                    estiloAcorde: estiloAcorde,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// Parte los segmentos en palabras; cada palabra es una lista de piezas
  /// (acorde opcional + trozo de texto) que no se puede cortar al hacer
  /// wrap. El espacio final de cada palabra viaja con ella.
  List<List<_Pieza>> _armarPalabras() {
    final palabras = <List<_Pieza>>[];
    var actual = <_Pieza>[];

    for (final segmento in linea.segmentos) {
      final acorde = segmento.acorde?.toString();
      if (segmento.letra.isEmpty) {
        if (acorde != null) actual.add(_Pieza(acorde, ''));
        continue;
      }
      var primero = true;
      for (final match in _palabraConEspacios.allMatches(segmento.letra)) {
        final trozo = match.group(0)!;
        if (trozo.isEmpty) continue;
        actual.add(_Pieza(primero ? acorde : null, trozo));
        primero = false;
        if (trozo.trimRight().length != trozo.length) {
          palabras.add(actual);
          actual = <_Pieza>[];
        }
      }
    }
    if (actual.isNotEmpty) palabras.add(actual);
    return palabras;
  }
}

class _Pieza {
  const _Pieza(this.acorde, this.texto);

  final String? acorde;
  final String texto;
}

class _PiezaWidget extends StatelessWidget {
  const _PiezaWidget({
    required this.pieza,
    required this.reservarFilaAcorde,
    required this.soloAcordes,
    required this.estiloLetra,
    required this.estiloAcorde,
  });

  final _Pieza pieza;
  final bool reservarFilaAcorde;
  final bool soloAcordes;
  final TextStyle? estiloLetra;
  final TextStyle? estiloAcorde;

  @override
  Widget build(BuildContext context) {
    // Línea de solo acordes (intro, interludio): no hace falta la fila de
    // letra debajo, los acordes van seguidos con un poco de aire.
    if (soloAcordes) {
      if (pieza.acorde == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(right: 14),
        child: Text(pieza.acorde!, style: estiloAcorde),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (reservarFilaAcorde)
          Padding(
            // Aire a la derecha para que dos acordes seguidos no se peguen
            // cuando la sílaba de abajo es más corta que el acorde.
            padding: EdgeInsets.only(right: pieza.acorde == null ? 0 : 6),
            child: Text(pieza.acorde ?? '\u200B', style: estiloAcorde),
          ),
        Text(pieza.texto, style: estiloLetra),
      ],
    );
  }
}
