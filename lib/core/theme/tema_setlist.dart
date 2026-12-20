import 'package:flutter/material.dart';
import 'app_theme.dart';

/// El azul claro sirve para texto sobre superficies oscuras. Los botones
/// rellenos conservan su fondo saturado y la etiqueta blanca.
class TemaSetlist extends StatelessWidget {
  const TemaSetlist({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (tema.brightness == Brightness.light) return Theme(data: tema, child: child);
    const tinta = AppTheme.acordeOscuro;
    const fondo = AppTheme.fichaAcordeOscuro;
    final controles = tema.copyWith(
      colorScheme: tema.colorScheme.copyWith(
          primary: tinta, onPrimary: fondo, secondaryContainer: fondo, onSecondaryContainer: tinta),
      filledButtonTheme: FilledButtonThemeData(
          style: (tema.filledButtonTheme.style ?? const ButtonStyle()).merge(FilledButton.styleFrom(
              backgroundColor: AppTheme.acento, foregroundColor: Colors.white))),
      appBarTheme: tema.appBarTheme.copyWith(
          iconTheme: const IconThemeData(color: tinta),
          actionsIconTheme: const IconThemeData(color: tinta)),
      inputDecorationTheme: tema.inputDecorationTheme.copyWith(
          floatingLabelStyle: const TextStyle(color: tinta),
          hintStyle: TextStyle(color: tema.colorScheme.onSurfaceVariant)),
      chipTheme: tema.chipTheme
          .copyWith(selectedColor: fondo, secondarySelectedColor: fondo, checkmarkColor: tinta),
    );
    return Theme(data: controles, child: child);
  }
}
