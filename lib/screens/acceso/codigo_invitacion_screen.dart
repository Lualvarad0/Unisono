import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/repositories/equipo_repository.dart';
import 'package:app_alabanzas/screens/acceso/componentes_acceso.dart';
import 'package:app_alabanzas/screens/acceso/login_screen.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';

/// "Tengo una invitación": quien recibió un código de 6 caracteres por
/// WhatsApp lo escribe acá ANTES de tener cuenta — no se valida contra el
/// servidor porque `buscarEquipoPorCodigo` exige estar logueado (ver
/// `EquipoRepository.buscarPorCodigo`). Con 6 caracteres válidos se guarda
/// como pendiente en `PreferenciasService` y se pasa a Iniciar sesión;
/// una vez esa cuenta entra, `ElegirEquipoScreen` lee el pendiente y
/// verifica sola.
class CodigoInvitacionScreen extends StatefulWidget {
  const CodigoInvitacionScreen({super.key});

  @override
  State<CodigoInvitacionScreen> createState() => _CodigoInvitacionScreenState();
}

class _MayusculasTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}

class _CodigoInvitacionScreenState extends State<CodigoInvitacionScreen> {
  final _controlador = TextEditingController();
  final _foco = FocusNode();

  @override
  void initState() {
    super.initState();
    _controlador.addListener(() => setState(() {}));
    _foco.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controlador.dispose();
    _foco.dispose();
    super.dispose();
  }

  String _filtrar(String texto) {
    final mayus = texto.toUpperCase();
    final buffer = StringBuffer();
    for (final caracter in mayus.split('')) {
      if (EquipoRepository.caracteresCodigo.contains(caracter)) buffer.write(caracter);
    }
    final filtrado = buffer.toString();
    return filtrado.length > 6 ? filtrado.substring(0, 6) : filtrado;
  }

  Future<void> _pegar() async {
    final datos = await Clipboard.getData('text/plain');
    final texto = datos?.text;
    if (texto == null) return;
    final filtrado = _filtrar(texto);
    setState(() {
      _controlador.text = filtrado;
      _controlador.selection = TextSelection.collapsed(offset: filtrado.length);
    });
  }

  Future<void> _continuar() async {
    final codigo = _controlador.text;
    if (codigo.length != 6) return;
    await context.read<PreferenciasService>().guardarCodigoInvitacionPendiente(codigo);
    if (!mounted) return;
    Navigator.of(context).push(rutaAcceso(const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final codigo = _controlador.text;
    final completo = codigo.length == 6;
    return PantallaAcceso(
      encabezado: const EncabezadoAcceso(
        titulo: 'Escribe tu código',
        subtitulo: 'Son 6 letras o números. Te lo mandó tu líder por WhatsApp.',
        icono: Icon(Icons.confirmation_number_outlined, color: Colors.white, size: 26),
      ),
      tarjeta: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _foco.requestFocus(),
        child: Stack(
          children: [
            SizedBox(
              height: 0,
              width: 0,
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: _controlador,
                  focusNode: _foco,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    _MayusculasTextFormatter(),
                    FilteringTextInputFormatter.allow(
                      RegExp('[${EquipoRepository.caracteresCodigo}]'),
                    ),
                    LengthLimitingTextInputFormatter(6),
                  ],
                ),
              ),
            ),
            Column(
              children: [
                Row(
                  children: [
                    for (var i = 0; i < 6; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _CasillaCodigo(
                          caracter: i < codigo.length ? codigo[i] : '',
                          activa: _foco.hasFocus && i == codigo.length,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: _pegar,
                  icon: const Icon(Icons.content_paste_outlined),
                  label: const Text('Pegar'),
                ),
              ],
            ),
          ],
        ),
      ),
      debajo: [
        const SizedBox(height: 14),
        Text(
          'El código queda guardado mientras entras.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
      pie: SizedBox(
        width: double.infinity,
        height: 56,
        child: FilledButton(
          onPressed: completo ? _continuar : null,
          child: const Text('Continuar'),
        ),
      ),
    );
  }
}

class _CasillaCodigo extends StatelessWidget {
  const _CasillaCodigo({required this.caracter, required this.activa});

  final String caracter;
  final bool activa;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: activa ? c.primary : c.outlineVariant,
          width: activa ? 2 : 1,
        ),
      ),
      child: Text(
        caracter,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
      ),
    );
  }
}
