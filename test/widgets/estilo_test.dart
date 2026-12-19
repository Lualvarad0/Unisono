import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/widgets/estilo/ecualizador_animado.dart';
import 'package:app_alabanzas/widgets/estilo/franja_ondas.dart';
import 'package:app_alabanzas/widgets/estilo/punto_en_vivo.dart';

void main() {
  Widget envolver(Widget child, {bool disableAnimations = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: MaterialApp(home: Scaffold(body: child)));

  testWidgets('FranjaOndas no anima con "reducir animaciones" del sistema', (t) async {
    await t.pumpWidget(envolver(
        const FranjaOndas(child: SizedBox()),
        disableAnimations: true));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('FranjaOndas anima normalmente', (t) async {
    await t.pumpWidget(envolver(const FranjaOndas(child: SizedBox())));
    await t.pump();
    expect(t.hasRunningAnimations, isTrue);
    // Desmonta para no dejar el ticker real corriendo al terminar el test.
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('EcualizadorAnimado no anima con "reducir animaciones" del sistema', (t) async {
    await t.pumpWidget(envolver(const EcualizadorAnimado(), disableAnimations: true));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('EcualizadorAnimado no anima cuando animar es false', (t) async {
    await t.pumpWidget(envolver(const EcualizadorAnimado(animar: false)));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('EcualizadorAnimado anima normalmente', (t) async {
    await t.pumpWidget(envolver(const EcualizadorAnimado()));
    await t.pump();
    expect(t.hasRunningAnimations, isTrue);
    // Desmonta para no dejar el ticker real corriendo al terminar el test.
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('PuntoEnVivo no anima con "reducir animaciones" del sistema', (t) async {
    await t.pumpWidget(envolver(const PuntoEnVivo(), disableAnimations: true));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
  });
}
