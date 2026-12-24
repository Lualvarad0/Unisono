# Política de seguridad

## Versiones con soporte

Unísono está en desarrollo activo (`0.x`). Solo la
[última versión publicada](https://github.com/Lualvarad0/Unisono/releases/latest)
recibe correcciones de seguridad; no se publican parches para versiones
anteriores.

| Versión                       | Con soporte        |
| ----------------------------- | ------------------ |
| Última versión publicada      | :white_check_mark: |
| Cualquier versión anterior    | :x:                |

Si usas una versión anterior, actualiza antes de reportar y comprueba si
el problema continúa.

## Reportar una vulnerabilidad

**No abras un issue público ni un pull request con los detalles de una
vulnerabilidad.** Usa uno de estos canales privados:

1. **GitHub (recomendado):**
   [envía un reporte privado](https://github.com/Lualvarad0/Unisono/security/advisories/new).
   Permite dar seguimiento y conversar sobre la corrección.
2. **Sin cuenta de GitHub:** usa el formulario para reportar una falla en
   la [página de Unísono](https://app-alabanzas.web.app/#reportar). El reporte no es
   público. Si quieres respuesta, incluye una forma de contacto.

### Qué incluir

- La versión de Unísono y, si aplica, el dispositivo y la versión de
  Android.
- La parte afectada: aplicación, reglas de Firestore o Storage, Cloud
  Functions o página web.
- Los pasos para reproducir el problema y su posible impacto.

No incluyas contraseñas, credenciales ni datos personales de terceros.

### Qué esperar

- El reporte se revisa y, si hace falta, se piden más detalles. No hay un
  plazo de respuesta garantizado.
- **Si se acepta**, la corrección se publica en una versión nueva o se
  despliega en el servidor, según la parte afectada. Los detalles deben
  mantenerse en privado hasta que la corrección esté disponible.
- **Si se descarta**, se explica el motivo cuando haya una forma de
  responder.

## Pruebas responsables

- Haz las pruebas con tus propias cuentas y equipos, o con
  [un proyecto Firebase propio](README.md#configurar-tu-propio-proyecto-firebase).
- No accedas a datos de otros equipos, no los modifiques ni los borres.
- No hagas pruebas de denegación de servicio ni envíes tráfico masivo.

## Antes de reportar

La [guía de seguridad](docs/SEGURIDAD.md) describe las protecciones
actuales y las [limitaciones conocidas](docs/SEGURIDAD.md#-afuera-de-alcance).
La `apiKey` de Firebase incluida en la aplicación identifica el proyecto y
no es secreta; encontrarla no constituye por sí sola una vulnerabilidad.
