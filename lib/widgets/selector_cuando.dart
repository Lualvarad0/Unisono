import '../core/theme/tema_setlist.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/formato_fecha.dart';
import '../core/theme/app_theme.dart';

Future<DateTime?> elegirCuando(BuildContext context,
        {required DateTime inicial,
        Set<DateTime> diasConActividad = const {},
        List<TimeOfDay> horasFrecuentes = const [],
        bool empezarEnHora = false}) =>
    _abrir(
        context,
        TemaSetlist(
            child: _Cuando(inicial, diasConActividad.map(DateUtils.dateOnly).toSet(),
                horasFrecuentes, empezarEnHora)));
Future<DateTime?> elegirFecha(BuildContext context,
        {required DateTime inicial, required DateTime desde, required DateTime hasta}) =>
    _abrir(context, _Cuando(inicial, const {}, const [], false, desde: desde, hasta: hasta));
Future<DateTime?> _abrir(BuildContext context, Widget child) => showModalBottomSheet<DateTime>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    shape:
        const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => child);

class _Cuando extends StatefulWidget {
  const _Cuando(this.inicial, this.dias, this.horas, this.hora, {this.desde, this.hasta});
  final DateTime inicial;
  final DateTime? desde, hasta;
  final Set<DateTime> dias;
  final List<TimeOfDay> horas;
  final bool hora;
  @override
  State<_Cuando> createState() => _CuandoState();
}

class _CuandoState extends State<_Cuando> {
  late DateTime valor = widget.inicial;
  late DateTime mes = DateTime(valor.year, valor.month);
  late bool hora = widget.hora;
  late bool exacto = valor.minute % 5 != 0;
  bool get solo => widget.desde != null;
  Color get azul => AppTheme.colorAcorde(Theme.of(context).brightness);
  Color get suave => AppTheme.colorFichaAcorde(Theme.of(context).brightness);
  void dia(DateTime d) => setState(() {
        valor = DateTime(d.year, d.month, d.day, valor.hour, valor.minute);
        mes = DateTime(d.year, d.month);
      });
  Widget ficha(DateTime d, String texto) => ChoiceChip(
      selected: DateUtils.isSameDay(d, valor),
      showCheckmark: true,
      label: Text(texto),
      onSelected: (_) => dia(d));
  Widget tab(bool esHora) {
    final activo = hora == esHora;
    return Expanded(
        child: Semantics(
            selected: activo,
            button: true,
            child: InkWell(
                onTap: () => setState(() => hora = esHora),
                child: Container(
                    alignment: Alignment.center,
                    constraints: const BoxConstraints(minHeight: 48),
                    decoration: BoxDecoration(
                        color: activo ? suave : null, borderRadius: BorderRadius.circular(12)),
                    child: Column(children: [
                      Text(esHora ? 'Hora' : 'Fecha',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      Text(esHora ? formatearHora(valor) : formatearFechaCorta(valor).toLowerCase(),
                          style: TextStyle(
                              color: activo ? azul : null,
                              fontSize: 15,
                              fontWeight: FontWeight.w800))
                    ])))));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
      top: false,
      child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(solo ? 'Elige una fecha' : '¿Cuándo es?',
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                if (!solo) Row(children: [tab(false), tab(true)]),
                Flexible(
                    child: SingleChildScrollView(
                        key: ValueKey(hora), child: hora ? _hora() : _fecha())),
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(children: [
                      Icon(Icons.calendar_today_outlined, color: azul, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(
                              solo
                                  ? formatearFechaConAnio(valor)
                                  : '${formatearFechaLarga(valor)} · ${formatearHora(valor)}',
                              style: const TextStyle(fontWeight: FontWeight.w700)))
                    ])),
                FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    onPressed: () =>
                        Navigator.pop(context, solo ? DateUtils.dateOnly(valor) : valor),
                    child: const Text('Listo'))
              ])));
  Widget _fecha() {
    final hoy = DateUtils.dateOnly(DateTime.now());
    final manana = DateUtils.addDaysToDate(hoy, 1);
    final domingo = DateUtils.addDaysToDate(hoy, 7 - hoy.weekday + (hoy.weekday >= 6 ? 7 : 0));
    final colores = Theme.of(context).colorScheme;
    String corto(DateTime d) => '${diasSemana[d.weekday - 1].substring(0, 3)} ${d.day}';
    Widget flecha(int delta) {
      final otro = DateTime(mes.year, mes.month + delta);
      final permitido = !solo ||
          (!otro.isAfter(widget.hasta!) &&
              !DateTime(otro.year, otro.month + 1, 0).isBefore(widget.desde!));
      return IconButton.outlined(
          tooltip: delta < 0 ? 'Mes anterior' : 'Mes siguiente',
          onPressed: permitido ? () => setState(() => mes = otro) : null,
          icon: Icon(delta < 0 ? Icons.chevron_left : Icons.chevron_right));
    }

    final nombre = meses[mes.month - 1];
    final inicio = mes.weekday - 1;
    return Column(children: [
      if (!solo)
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: 6, children: [
              ficha(hoy, 'Hoy · ${corto(hoy)}'),
              ficha(manana, 'Mañana · ${corto(manana)}'),
              ficha(domingo, 'Dom ${domingo.day}')
            ]))
      else
        DropdownButton<int>(
            value: mes.year,
            items: [
              for (int y = widget.hasta!.year; y >= widget.desde!.year; y--)
                DropdownMenuItem(value: y, child: Text('$y'))
            ],
            onChanged: (y) {
              if (y != null) {
                setState(() => mes = DateTime(
                    y,
                    y == widget.hasta!.year && mes.month > widget.hasta!.month
                        ? widget.hasta!.month
                        : mes.month));
              }
            }),
      Row(children: [
        flecha(-1),
        Expanded(
            child: Text('${nombre[0].toUpperCase()}${nombre.substring(1)} ${mes.year}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
        flecha(1)
      ]),
      Row(children: [
        for (final l in 'LMXJVSD'.split(''))
          Expanded(
              child: Center(
                  child: Text(l,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colores.onSurfaceVariant))))
      ]),
      GridView.builder(
          shrinkWrap: true,
          primary: false,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7, mainAxisExtent: 44),
          itemCount: inicio + DateUtils.getDaysInMonth(mes.year, mes.month),
          itemBuilder: (_, i) {
            if (i < inicio) return const SizedBox.shrink();
            final d = DateTime(mes.year, mes.month, i - inicio + 1);
            final elegido = DateUtils.isSameDay(d, valor);
            final ocupado = widget.dias.contains(d);
            final habilitado = !solo || (!d.isBefore(widget.desde!) && !d.isAfter(widget.hasta!));
            return Semantics(
                label: '${formatearFechaLarga(d).toLowerCase()}${ocupado ? ", con actividad" : ""}',
                selected: elegido,
                enabled: habilitado,
                button: true,
                onTap: habilitado ? () => dia(d) : null,
                excludeSemantics: true,
                child: InkWell(
                    onTap: habilitado ? () => dia(d) : null,
                    child: Container(
                        decoration: BoxDecoration(
                            color: elegido
                                ? colores.primary
                                : d == hoy
                                    ? suave
                                    : null,
                            borderRadius: BorderRadius.circular(12)),
                        child: Stack(alignment: Alignment.center, children: [
                          Text('${d.day}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: !habilitado
                                      ? Theme.of(context).disabledColor
                                      : elegido
                                          ? colores.onPrimary
                                          : d == hoy
                                              ? azul
                                              : d.isBefore(hoy)
                                                  ? colores.onSurfaceVariant
                                                  : null)),
                          if (ocupado)
                            Positioned(
                                bottom: 3,
                                child: Container(
                                    key: ValueKey('actividad-${d.day}'),
                                    height: 5,
                                    width: 5,
                                    decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: elegido ? colores.onPrimary : azul)))
                        ]))));
          }),
      if (!solo)
        Align(
            alignment: Alignment.centerLeft,
            child:
                Text('● Ya hay una actividad ese día', style: TextStyle(color: azul, fontSize: 12)))
    ]);
  }

  Widget _hora() {
    final pm = valor.hour >= 12;
    Widget periodo(bool tarde) => ChoiceChip(
        showCheckmark: false,
        label: Text(tarde ? 'PM' : 'AM',
            style: TextStyle(color: tarde == pm ? Theme.of(context).colorScheme.onPrimary : null)),
        selectedColor: Theme.of(context).colorScheme.primary,
        selected: pm == tarde,
        onSelected: (_) =>
            setState(() => valor = valor.copyWith(hour: valor.hour % 12 + (tarde ? 12 : 0))));
    final paso = exacto ? 1 : 5;
    final frecuentes = widget.horas.toSet().toList()..sort((a, b) => a.compareTo(b));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (frecuentes.isNotEmpty) ...[
        const Text('Horas de siempre', style: TextStyle(fontWeight: FontWeight.bold)),
        Wrap(spacing: 6, children: [
          for (final h in frecuentes.take(5))
            ChoiceChip(
                label: Text(formatearHora(valor.copyWith(hour: h.hour, minute: h.minute))),
                showCheckmark: true,
                selected: h == TimeOfDay.fromDateTime(valor),
                onSelected: (_) => setState(() {
                      valor = valor.copyWith(hour: h.hour, minute: h.minute);
                      exacto = h.minute % 5 != 0;
                    }))
        ])
      ],
      Row(children: [
        Expanded(
            child: Stack(alignment: Alignment.center, children: [
          Container(
              height: 44,
              decoration: BoxDecoration(color: suave, borderRadius: BorderRadius.circular(12))),
          Row(children: [
            _Rueda('Hora', (valor.hour + 11) % 12, 12, (i) => '${i + 1}',
                (i) => setState(() => valor = valor.copyWith(hour: (i + 1) % 12 + (pm ? 12 : 0)))),
            const Text(':', style: TextStyle(fontSize: 30)),
            _Rueda(
                'Minutos',
                valor.minute ~/ paso,
                60 ~/ paso,
                (i) => (i * paso).toString().padLeft(2, '0'),
                (i) => setState(() => valor = valor.copyWith(minute: i * paso)),
                key: ValueKey(paso))
          ])
        ])),
        const SizedBox(width: 10),
        Column(children: [periodo(false), periodo(true)])
      ]),
      TextButton(
          onPressed: () => setState(() {
                exacto = !exacto;
                if (!exacto) valor = valor.copyWith(minute: valor.minute ~/ 5 * 5);
              }),
          child: Text(exacto ? 'Volver a pasos de 5' : 'Minuto exacto')),
      Text(
          exacto
              ? 'Desliza para elegir el minuto exacto.'
              : 'Desliza para elegir. Los minutos van de 5 en 5. Toca «Minuto exacto» para elegir de uno en uno.',
          style: Theme.of(context).textTheme.bodySmall)
    ]);
  }
}

class _Rueda extends StatefulWidget {
  const _Rueda(this.nombre, this.indice, this.cantidad, this.texto, this.cambiar, {super.key});
  final String nombre;
  final int indice, cantidad;
  final String Function(int) texto;
  final ValueChanged<int> cambiar;
  @override
  State<_Rueda> createState() => _RuedaState();
}

class _RuedaState extends State<_Rueda> {
  late final control = FixedExtentScrollController(initialItem: widget.indice);
  @override
  void dispose() {
    control.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(_Rueda old) {
    super.didUpdateWidget(old);
    if (widget.indice != old.indice &&
        control.hasClients &&
        control.selectedItem != widget.indice) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && control.hasClients && control.selectedItem != widget.indice) {
          control.jumpToItem(widget.indice);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.indice;
    void paso(int delta) => control.jumpToItem((n + delta).clamp(0, widget.cantidad - 1));
    final c = Theme.of(context).colorScheme;
    return Expanded(
        child: CallbackShortcuts(
            bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => paso(-1),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => paso(1)
        },
            child: Focus(
                child: Semantics(
                    excludeSemantics: true,
                    label: widget.nombre,
                    value: widget.texto(n),
                    increasedValue: n + 1 < widget.cantidad ? widget.texto(n + 1) : null,
                    decreasedValue: n > 0 ? widget.texto(n - 1) : null,
                    onIncrease: n + 1 < widget.cantidad ? () => paso(1) : null,
                    onDecrease: n > 0 ? () => paso(-1) : null,
                    child: SizedBox(
                        height: 220,
                        child: ListWheelScrollView.useDelegate(
                            controller: control,
                            itemExtent: 44,
                            diameterRatio: 12,
                            physics: const FixedExtentScrollPhysics(),
                            onSelectedItemChanged: widget.cambiar,
                            childDelegate: ListWheelChildBuilderDelegate(
                                childCount: widget.cantidad,
                                builder: (_, i) {
                                  final distancia = (n - i).abs();
                                  return Center(
                                      child: FittedBox(
                                          child: Text(widget.texto(i),
                                              style: TextStyle(
                                                  fontSize: distancia == 0
                                                      ? 30
                                                      : distancia == 1
                                                          ? 22
                                                          : 17,
                                                  fontWeight: distancia == 0
                                                      ? FontWeight.w800
                                                      : FontWeight.w500,
                                                  color: distancia > 1
                                                      ? c.onSurfaceVariant.withValues(alpha: .7)
                                                      : c.onSurface))));
                                })))))));
  }
}
