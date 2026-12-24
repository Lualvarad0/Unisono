/**
 * Aviso por correo de los reportes de falla que llegan desde la landing
 * (`reportesDeFalla`, sin login). Todo lo que trae un reporte lo escribe
 * un desconocido: el texto se escapa antes de ir al HTML y la imagen
 * viaja adjunta, nunca como un link que alguien pueda elegir.
 */

const MAX_IMAGEN_BYTES = 5 * 1024 * 1024;

// Solo formatos de mapa de bits: un SVG puede traer scripts adentro.
const EXTENSIONES = {
  "image/jpeg": "jpg",
  "image/png": "png",
  "image/webp": "webp",
  "image/gif": "gif",
};

const ENTIDADES = {
  "&": "&amp;",
  "<": "&lt;",
  ">": "&gt;",
  '"': "&quot;",
  "'": "&#39;",
};

function escaparHtml(texto) {
  return String(texto).replace(/[&<>"']/g, (c) => ENTIDADES[c]);
}

/**
 * Busca la imagen del reporte por su carpeta (`reportes/{id}/`) y la
 * devuelve lista para adjuntar, o `null` si no hay ninguna válida.
 */
async function adjuntoDelReporte(bucket, reporteId) {
  const [archivos] = await bucket.getFiles({
    prefix: `reportes/${reporteId}/`,
    maxResults: 1,
  });
  const archivo = archivos[0];
  if (!archivo) return null;
  const extension = EXTENSIONES[archivo.metadata.contentType];
  if (!extension || !(Number(archivo.metadata.size) <= MAX_IMAGEN_BYTES)) return null;
  const [contenido] = await archivo.download();
  return { filename: `captura.${extension}`, content: contenido.toString("base64") };
}

module.exports = { adjuntoDelReporte, escaparHtml };
