/**
 * Detecta la última versión publicada en GitHub Releases. Se consulta la
 * página pública en vez de recibir un aviso desde GitHub: así el repo no
 * necesita ninguna credencial de Firebase. No se usa la API de GitHub
 * porque su límite sin login es por IP, y las de Cloud Functions son
 * compartidas.
 */

const REPO = "https://github.com/Lualvarad0/Unisono";

/** `true` si `a` ("x.y.z") es mayor que `b`; sin `b`, siempre es mayor. */
function esMasNueva(a, b) {
  if (!b) return true;
  const [pa, pb] = [a, b].map((v) => v.split(".").map((n) => Number.parseInt(n, 10) || 0));
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    const diferencia = (pa[i] ?? 0) - (pb[i] ?? 0);
    if (diferencia !== 0) return diferencia > 0;
  }
  return false;
}

async function redireccion(url) {
  return fetch(url, {
    method: "HEAD",
    redirect: "manual",
    signal: AbortSignal.timeout(10000),
  });
}

/**
 * Versión del último release ("x.y.z"), o `null` si su APK todavía no se
 * puede descargar: no hay que avisar antes de que exista qué instalar.
 */
async function ultimaVersionPublicada() {
  const ultima = await redireccion(`${REPO}/releases/latest`);
  const destino = ultima.headers.get("location") ?? "";
  const version = destino.match(/\/releases\/tag\/v(\d+\.\d+\.\d+)$/)?.[1];
  if (!version) throw new Error(`GitHub no indicó la última versión (HTTP ${ultima.status})`);

  const apk = await redireccion(`${REPO}/releases/download/v${version}/unisono-v${version}.apk`);
  if (apk.status === 404) return null;
  if (apk.status !== 200 && apk.status !== 302) {
    throw new Error(`No se pudo comprobar el APK (HTTP ${apk.status})`);
  }
  return version;
}

/**
 * Guarda `version` en `config/version` solo si es más nueva que la ya
 * anunciada. Reemplaza el documento entero para no dejar las `notas` de
 * la versión anterior. Devuelve si hubo cambio.
 */
async function anunciarVersion(db, version) {
  const doc = db.collection("config").doc("version");
  return db.runTransaction(async (transaccion) => {
    const actual = (await transaccion.get(doc)).data()?.version;
    if (!esMasNueva(version, actual)) return false;
    transaccion.set(doc, { version });
    return true;
  });
}

module.exports = { anunciarVersion, esMasNueva, ultimaVersionPublicada };
