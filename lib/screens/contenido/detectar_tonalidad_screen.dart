import 'package:flutter/material.dart';
import '../../widgets/hoja_tono.dart';

class DetectarTonalidadScreen extends StatelessWidget {
  const DetectarTonalidadScreen({super.key, this.tonoSugerido});
  final String? tonoSugerido;
  @override
  Widget build(BuildContext context) =>
      Scaffold(body: SafeArea(child: HojaTono(inicial: tonoSugerido ?? 'C')));
}
