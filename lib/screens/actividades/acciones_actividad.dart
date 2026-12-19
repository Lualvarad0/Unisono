import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/actividad.dart';
import '../../models/miembro.dart';
import '../../repositories/actividad_repository.dart';
import '../../widgets/dialogo_unisono.dart';
import '../../widgets/toast_unisono.dart';
import 'actividad_utils.dart';

/// El detalle y el formulario usan confirmación. El gesto de la lista
/// usa el mismo borrado con opción de restaurar durante seis segundos.
Future<bool> eliminarActividad(BuildContext context, Actividad actividad, Miembro miembro,
    {bool deslizando = false}) async {
  if (!puedeEliminarActividades(miembro)) return false;
  const aviso = 'Termina el modo en vivo antes de eliminarla';
  if (actividad.enVivo) {
    mostrarToast(context, aviso);
    return false;
  }
  if (!deslizando) {
    final acepta = await confirmar(context,
        titulo: '¿Eliminar "${actividad.nombre}"?',
        mensaje:
            'Se quita del calendario y del setlist del equipo. Las alabanzas siguen en el repertorio.',
        textoConfirmar: 'Eliminar',
        tipo: TipoDialogo.destructivo);
    if (!acepta || !context.mounted) return false;
  }
  final repo = context.read<ActividadRepository>();
  final anfitrion = Navigator.of(context);
  try {
    final copia = await repo.eliminarSiInactiva(actividad.id);
    if (!anfitrion.mounted) return true;
    if (copia == null) {
      mostrarToast(anfitrion.context, aviso);
      return false;
    }
    mostrarToast(anfitrion.context, 'Actividad eliminada',
        tipo: TipoToast.deshacer, textoAccion: 'Deshacer', onAccion: () async {
      try {
        await repo.crear(copia, id: copia.id);
      } catch (_) {
        if (anfitrion.mounted) {
          mostrarToast(anfitrion.context, 'No se pudo restaurar la actividad',
              tipo: TipoToast.error);
        }
      }
    });
    return true;
  } catch (_) {
    if (context.mounted) {
      mostrarToast(context, 'No se pudo eliminar la actividad', tipo: TipoToast.error);
    }
    return false;
  }
}
