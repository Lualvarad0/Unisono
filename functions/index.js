const { setGlobalOptions } = require("firebase-functions");
const { onDocumentCreated, onDocumentUpdated, onDocumentWritten } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");
const { parseLacuerdaHtml } = require("./lacuerda");
const {
  enviarCorreo,
  plantillaRecuperacion,
  plantillaBienvenida,
  plantillaBienvenidaEquipo,
  plantillaInvitacion,
  plantillaReporteFalla,
} = require("./correos");
const { adjuntoDelReporte } = require("./reportes");
const { anunciarVersion, ultimaVersionPublicada } = require("./version");

admin.initializeApp();
const db = admin.firestore();

setGlobalOptions({ maxInstances: 10 });

// Se carga con `firebase functions:secrets:set RESEND_API_KEY` — nunca
// en texto plano en el repo. Ver README, "Correos transaccionales".
const RESEND_API_KEY = defineSecret("RESEND_API_KEY");

// Casilla que recibe los reportes de falla. No es una clave, pero va como
// secreto para que el correo personal no quede en un repo público.
const CORREO_REPORTES = defineSecret("CORREO_REPORTES");

/**
 * Manda una notificación a una lista de tokens FCM, en tandas de 500
 * (límite de sendEachForMulticast) — de sobra para el tamaño de un equipo
 * de alabanza, pero evita que un equipo grande rompa la llamada.
 */
async function notificar(tokens, notification, data = {}) {
  const unicos = [...new Set(tokens)].filter(Boolean);
  if (unicos.length === 0) return;
  for (let i = 0; i < unicos.length; i += 500) {
    const tanda = unicos.slice(i, i + 500);
    try {
      await admin.messaging().sendEachForMulticast({ tokens: tanda, notification, data });
    } catch (error) {
      logger.error("Error al enviar notificación", error);
    }
  }
}

/**
 * Tokens FCM de todo UN equipo puntual (ver `equipos/{equipoId}/miembros`
 * — cada equipo tiene su propia base aislada, no hay un "equipo" global),
 * salvo quien se excluya (ej. quien generó el aviso).
 */
async function tokensDelEquipo(equipoId, { excluirId } = {}) {
  const snapshot = await db.collection("equipos").doc(equipoId).collection("miembros").get();
  return snapshot.docs
    .filter((doc) => doc.id !== excluirId)
    .map((doc) => doc.data().fcmToken)
    .filter(Boolean);
}

/**
 * Límite de frecuencia para avisos a todo el equipo: `firestore.rules`
 * deja que cualquier integrante autenticado escriba en `actividades`
 * (hace falta para que el líder pueda armar un setlist), así que nada
 * impide que alguien —con mala intención, o por un bug del lado del
 * cliente— dispare `onModoEnVivoIniciado`/`onSetlistEscrito` a repetición
 * tocando el mismo campo varias veces seguidas, mandándole un push a
 * todo el equipo cada vez. Esto frena eso: un mismo aviso (misma
 * `clave`, ya con el equipo adentro) no se repite dentro de la ventana,
 * sin importar cuántas escrituras lo disparen. Colección propia a nivel
 * raíz (no adentro de cada equipo) porque es puro control interno, nunca
 * la lee ni la escribe el cliente.
 */
const VENTANA_RATE_LIMIT_MS = 2 * 60 * 1000;

async function dentroDelLimite(clave) {
  const ref = db.collection("rateLimitsAvisos").doc(clave);
  const ahora = Date.now();
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const ultimo = snap.exists ? snap.data().ultimoEnviadoMs : 0;
    if (ahora - ultimo < VENTANA_RATE_LIMIT_MS) return true;
    tx.set(ref, { ultimoEnviadoMs: ahora });
    return false;
  });
}

/**
 * Límite de N intentos por ventana (a diferencia de `dentroDelLimite`,
 * que es "como mucho uno por ventana") — pensado para algo que un
 * usuario real reintenta varias veces seguidas sin culpa (tipeó mal un
 * código), pero que no puede quedar abierto a fuerza bruta: probar las
 * 32^6 combinaciones del código de equipo a mano tardaría años igual,
 * pero sin esto un script sí podría probar miles por segundo.
 */
async function intentosPermitidos(clave, { maxIntentos, ventanaMs }) {
  const ref = db.collection("rateLimitsIntentos").doc(clave);
  const ahora = Date.now();
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const datos = snap.exists ? snap.data() : null;
    const dentroDeVentana = datos && ahora - datos.inicioMs < ventanaMs;
    const intentosPrevios = dentroDeVentana ? datos.intentos : 0;
    if (intentosPrevios >= maxIntentos) return false;
    tx.set(ref, {
      inicioMs: dentroDeVentana ? datos.inicioMs : ahora,
      intentos: intentosPrevios + 1,
    });
    return true;
  });
}

/**
 * Busca un equipo por su código de 6 caracteres — del lado del
 * servidor, con el Admin SDK, a propósito: antes esto era una query
 * directa desde el cliente (`equipos.where('codigo', '==', ...)`), y
 * para que esa query pudiera funcionar `firestore.rules` tenía que
 * dejar leer (`list`) la colección `equipos` entera a cualquier
 * autenticado — lo que de paso dejaba que cualquiera listara el
 * nombre y el código de TODOS los equipos de un saque, sin necesitar
 * ningún código. Acá en cambio el cliente nunca puede listar nada:
 * solo recibe sí/no + el equipo puntual que preguntó, y con un límite
 * de intentos para que probar códigos al voleo no sea gratis.
 */
exports.buscarEquipoPorCodigo = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Hace falta estar logueado.");
  }
  const codigoCrudo = request.data?.codigo;
  if (typeof codigoCrudo !== "string") {
    throw new HttpsError("invalid-argument", "Falta el código.");
  }
  const codigo = codigoCrudo.trim().toUpperCase();
  if (!/^[A-Z0-9]{6}$/.test(codigo)) {
    throw new HttpsError("invalid-argument", "El código tiene que tener 6 caracteres.");
  }

  const permitido = await intentosPermitidos(`buscarCodigo_${request.auth.uid}`, {
    maxIntentos: 20,
    ventanaMs: 5 * 60 * 1000,
  });
  if (!permitido) {
    throw new HttpsError(
      "resource-exhausted",
      "Demasiados intentos — esperá un momento y probá de nuevo.",
    );
  }

  const resultado = await db.collection("equipos").where("codigo", "==", codigo).limit(1).get();
  if (resultado.empty) return { encontrado: false };
  const doc = resultado.docs[0];
  const datos = doc.data();
  return {
    encontrado: true,
    equipoId: doc.id,
    nombre: datos.nombre,
    creadoPorUid: datos.creadoPorUid,
  };
});

/**
 * Reemplaza `FirebaseAuth.sendPasswordResetEmail` del lado del cliente
 * (ver `AutenticacionService.recuperarContrasena`): esa llamada manda el
 * correo con la plantilla de Firebase Console, que no deja usar HTML
 * propio. Acá se genera el mismo link con el Admin SDK
 * (`generatePasswordResetLink`) y se manda a mano con la plantilla de
 * `correos.js`.
 *
 * Mismo cuidado que ya tenía la versión anterior: si el correo no tiene
 * cuenta (`auth/user-not-found`), se responde success igual — quien pide
 * "Olvidé mi contraseña" no puede usar esto para averiguar qué correos
 * están registrados en la app.
 */
exports.enviarCorreoRecuperacion = onCall(
  { secrets: [RESEND_API_KEY] },
  async (request) => {
    const emailCrudo = request.data?.email;
    if (typeof emailCrudo !== "string" || emailCrudo.trim() === "") {
      throw new HttpsError("invalid-argument", "Falta el correo.");
    }
    const email = emailCrudo.trim();

    const permitido = await intentosPermitidos(`recuperarContrasena_${email}`, {
      maxIntentos: 5,
      ventanaMs: 15 * 60 * 1000,
    });
    if (!permitido) {
      throw new HttpsError(
        "resource-exhausted",
        "Demasiados intentos — esperá un momento y probá de nuevo.",
      );
    }

    let link;
    try {
      link = await admin.auth().generatePasswordResetLink(email);
    } catch (error) {
      if (error.code === "auth/user-not-found") return { enviado: true };
      if (error.code === "auth/invalid-email") {
        throw new HttpsError("invalid-argument", "Ese correo no parece válido.");
      }
      logger.error("Error al generar el link de recuperación", error);
      throw new HttpsError("internal", "Algo no funcionó. Probá de nuevo en un momento.");
    }

    await enviarCorreo({
      apiKey: RESEND_API_KEY.value(),
      to: email,
      subject: "Recuperá tu contraseña de Unísono",
      html: plantillaRecuperacion({ link }),
    });
    return { enviado: true };
  },
);

/**
 * Alternativa a compartir el código a mano (ver `InvitarMiembroScreen`,
 * botón "Copiar mensaje"): manda el mismo código por correo con la
 * plantilla de Unísono. A diferencia de `buscarEquipoPorCodigo` (lee
 * cualquier autenticado, antes de pertenecer a ningún equipo), esto SÍ
 * exige ser líder de `equipoId` — si no, cualquier autenticado podría
 * usar esta función para mandar correos a cualquier dirección usando
 * la cuenta de Resend de la app como relay gratis.
 */
exports.enviarInvitacionCorreo = onCall(
  { secrets: [RESEND_API_KEY] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Hace falta estar logueado.");
    }
    const { equipoId, email: emailCrudo, nombreInvitado, rolTexto } = request.data ?? {};
    if (typeof equipoId !== "string" || equipoId.trim() === "") {
      throw new HttpsError("invalid-argument", "Falta el equipo.");
    }
    if (typeof emailCrudo !== "string" || emailCrudo.trim() === "") {
      throw new HttpsError("invalid-argument", "Falta el correo.");
    }
    const email = emailCrudo.trim();

    const miembroSnap = await db
      .collection("equipos")
      .doc(equipoId)
      .collection("miembros")
      .where("uid", "==", request.auth.uid)
      .limit(1)
      .get();
    const esLider =
      !miembroSnap.empty && (miembroSnap.docs[0].data().roles || []).includes("lider");
    if (!esLider) {
      throw new HttpsError("permission-denied", "Solo el líder puede invitar por correo.");
    }

    const permitido = await intentosPermitidos(`invitarCorreo_${request.auth.uid}`, {
      maxIntentos: 20,
      ventanaMs: 60 * 60 * 1000,
    });
    if (!permitido) {
      throw new HttpsError(
        "resource-exhausted",
        "Demasiados intentos — esperá un momento y probá de nuevo.",
      );
    }

    const equipoDoc = await db.collection("equipos").doc(equipoId).get();
    const datosEquipo = equipoDoc.data() || {};
    await enviarCorreo({
      apiKey: RESEND_API_KEY.value(),
      to: email,
      subject: `Te invitaron a ${datosEquipo.nombre || "un equipo"} en Unísono`,
      html: plantillaInvitacion({
        nombreInvitado: typeof nombreInvitado === "string" ? nombreInvitado : "",
        nombreEquipo: datosEquipo.nombre || "tu equipo",
        codigo: datosEquipo.codigo || "",
        rolTexto: typeof rolTexto === "string" ? rolTexto : "",
      }),
    });
    return { enviado: true };
  },
);

/**
 * Correo de bienvenida al crear la cuenta (issue de la prueba en vivo
 * del 2026-11-28) — dispara con CUALQUIER forma de alta (email+contraseña
 * o "Continuar con Google"), porque ambas terminan creando el mismo
 * `User` de Firebase Auth. Todavía no existe el `Miembro` en este punto
 * (elegir/crear equipo es el paso siguiente), así que el saludo es
 * genérico, sin nombre.
 *
 * No es un trigger de Auth: el `auth.user().onCreate` de v1 quedó
 * indesplegable (Gen1 sin runtime de Node soportado en este proyecto) y
 * su reemplazo v2 (`beforeUserCreated`) solo existe en proyectos con
 * Identity Platform, que este no tiene. En vez de eso, el cliente
 * (`AutenticacionService`) escribe un marcador en
 * `bienvenidasPendientes/{uid}` apenas crea la cuenta, y esta función
 * (`onDocumentCreated`, Gen2 normal) lo recoge y manda el correo —
 * totalmente desacoplado del alta real: si esto falla o tarda, no
 * afecta para nada el login/registro de quien se anota.
 */
exports.alCrearCuenta = onDocumentCreated(
  { document: "bienvenidasPendientes/{uid}", secrets: [RESEND_API_KEY] },
  async (event) => {
    const datos = event.data?.data();
    if (!datos?.email) return;
    await enviarCorreo({
      apiKey: RESEND_API_KEY.value(),
      to: datos.email,
      subject: "¡Bienvenido a Unísono!",
      html: plantillaBienvenida(),
    });
    await event.data.ref.delete();
  },
);

/**
 * Llegó un reporte de falla desde la landing (sin login): avisa por correo
 * a quien mantiene la app. El reporte queda siempre en Firestore; si se
 * supera el límite o falla el envío, solo se pierde el aviso. El límite es
 * global (no hay cuenta que identificar) para que un script no llene la
 * casilla ni agote la cuota de Resend.
 */
exports.onReporteDeFalla = onDocumentCreated(
  {
    document: "reportesDeFalla/{reporteId}",
    secrets: [RESEND_API_KEY, CORREO_REPORTES],
    maxInstances: 2,
  },
  async (event) => {
    const mensaje = event.data?.data()?.mensaje;
    if (!mensaje) return;
    const permitido = await intentosPermitidos("reportesDeFalla", {
      maxIntentos: 20,
      ventanaMs: 60 * 60 * 1000,
    });
    if (!permitido) {
      logger.warn("Reporte de falla sin aviso: se superó el límite por hora");
      return;
    }
    const { reporteId } = event.params;
    let adjunto = null;
    try {
      adjunto = await adjuntoDelReporte(admin.storage().bucket(), reporteId);
    } catch (error) {
      logger.error("No se pudo leer la imagen del reporte", error);
    }
    await enviarCorreo({
      apiKey: RESEND_API_KEY.value(),
      to: CORREO_REPORTES.value().trim(),
      subject: "Nuevo reporte de falla en Unísono",
      html: plantillaReporteFalla({ mensaje, reporteId, conImagen: adjunto !== null }),
      attachments: adjunto ? [adjunto] : [],
    });
  },
);

/**
 * El líder inicia "Modo en vivo": `cancionActivaId` pasa de vacío a tener
 * valor. Es el mismo campo que ya usa Vista en vivo (Firestore en tiempo
 * real) para que los celulares sepan qué mostrar — acá solo se avisa
 * al resto que arrancó.
 */
exports.onModoEnVivoIniciado = onDocumentUpdated(
  "equipos/{equipoId}/actividades/{actividadId}",
  async (event) => {
    const antes = event.data.before.data();
    const despues = event.data.after.data();
    if (antes.cancionActivaId || !despues.cancionActivaId) return;
    const { equipoId, actividadId } = event.params;
    if (await dentroDelLimite(`${equipoId}_modoEnVivo_${actividadId}`)) return;

    const tokens = await tokensDelEquipo(equipoId);
    await notificar(tokens, {
      title: "🔴 Modo en vivo",
      body: `El líder inició la transmisión de "${despues.nombre}"`,
    });
  },
);

/**
 * Setlist armado, cambiado, o con una canción/cantante reasignado — los
 * tres pasan por escrituras del mismo documento `Actividad`, así que se
 * comparan `before`/`after` acá en vez de triplicar el trigger.
 */
exports.onSetlistEscrito = onDocumentWritten(
  "equipos/{equipoId}/actividades/{actividadId}",
  async (event) => {
    const despuesExiste = event.data.after.exists;
    if (!despuesExiste) return;
    const despues = event.data.after.data();
    const { equipoId, actividadId } = event.params;

    const antesExiste = event.data.before.exists;
    if (!antesExiste) {
      if ((despues.setlist || []).length === 0) return;
      if (await dentroDelLimite(`${equipoId}_setlist_${actividadId}`)) return;
      const tokens = await tokensDelEquipo(equipoId);
      await notificar(tokens, {
        title: "📋 Nuevo setlist",
        body: `Se armó el setlist de "${despues.nombre}"`,
      });
      return;
    }

    const antes = event.data.before.data();
    const setlistAntes = antes.setlist || [];
    const setlistDespues = despues.setlist || [];

    // Misma canción+orden con otro cantante = reasignación puntual, se avisa
    // solo a quien queda asignado ahora (no a todo el equipo).
    const asignaciones = [];
    for (const entrada of setlistDespues) {
      const anterior = setlistAntes.find(
        (e) => e.cancionId === entrada.cancionId && e.orden === entrada.orden,
      );
      if (anterior && anterior.cantanteId !== entrada.cantanteId && entrada.cantanteId) {
        asignaciones.push(entrada);
      }
    }
    const miembrosRef = db.collection("equipos").doc(equipoId).collection("miembros");
    const cancionesRef = db.collection("equipos").doc(equipoId).collection("canciones");
    for (const entrada of asignaciones) {
      const miembro = await miembrosRef.doc(entrada.cantanteId).get();
      const token = miembro.data()?.fcmToken;
      if (!token) continue;
      const cancion = await cancionesRef.doc(entrada.cancionId).get();
      const titulo = cancion.data()?.titulo ?? "una canción";
      await notificar([token], {
        title: "🎵 Canción asignada",
        body: `Te asignaron "${titulo}" en "${despues.nombre}"`,
      });
    }

    // Además de reasignaciones puntuales, ¿cambió qué canciones tiene o en
    // qué orden? Eso sí es aviso para todo el equipo.
    const firmaAntes = JSON.stringify(setlistAntes.map((e) => [e.cancionId, e.orden]));
    const firmaDespues = JSON.stringify(setlistDespues.map((e) => [e.cancionId, e.orden]));
    if (firmaAntes !== firmaDespues) {
      if (await dentroDelLimite(`${equipoId}_setlist_${actividadId}`)) return;
      const tokens = await tokensDelEquipo(equipoId);
      await notificar(tokens, {
        title: "📋 Setlist actualizado",
        body: `Se actualizó el setlist de "${despues.nombre}"`,
      });
    }
  },
);

/**
 * `Miembro.uid` pasa de null a tener valor cuando alguien "reclama" su
 * perfil invitado (crear equipo / unirse con código) — recién ahí es una
 * persona real usando la app, así que se avisa al resto del equipo. No
 * se le avisa por PUSH a quien se acaba de unir: todavía no tenía token
 * FCM guardado antes de este mismo evento, no hay a qué dispositivo
 * mandarle nada — pero sí tiene correo (es ya una cuenta de Firebase
 * Auth), así que a quien se une le llega la bienvenida AL EQUIPO por
 * correo en vez de push.
 */
exports.onMiembroSeUnioAlEquipo = onDocumentUpdated(
  { document: "equipos/{equipoId}/miembros/{miembroId}", secrets: [RESEND_API_KEY] },
  async (event) => {
    const antes = event.data.before.data();
    const despues = event.data.after.data();
    if (antes.uid || !despues.uid) return;
    const { equipoId, miembroId } = event.params;

    const tokens = await tokensDelEquipo(equipoId, { excluirId: miembroId });
    await notificar(tokens, {
      title: "👋 Nuevo integrante",
      body: `${despues.nombre} se unió al equipo`,
    });

    const [equipo, usuario] = await Promise.all([
      db.collection("equipos").doc(equipoId).get(),
      admin.auth().getUser(despues.uid).catch(() => null),
    ]);
    if (usuario?.email) {
      await enviarCorreo({
        apiKey: RESEND_API_KEY.value(),
        to: usuario.email,
        subject: `Te uniste a ${equipo.data()?.nombre ?? "tu equipo"} en Unísono`,
        html: plantillaBienvenidaEquipo({
          nombreMiembro: despues.nombre,
          nombreEquipo: equipo.data()?.nombre ?? "tu equipo",
        }),
      });
    }
  },
);

/**
 * Corre cada 15 minutos y avisa las actividades de CUALQUIER equipo que
 * empiezan dentro de la próxima hora — `collectionGroup` busca en todas
 * las subcolecciones `actividades`, sin importar de qué equipo sean. La
 * ventana (50-70 min) es más ancha que el intervalo del scheduler para
 * no perderse ninguna por el redondeo de la corrida; `recordatoriosEnviados`
 * (clave `equipoId_actividadId`) evita mandar el mismo aviso dos veces si
 * dos corridas la agarran dentro de la ventana.
 */
exports.recordatorioAntesDelServicio = onSchedule("every 15 minutes", async () => {
  const ahora = Date.now();
  const desde = admin.firestore.Timestamp.fromMillis(ahora + 50 * 60 * 1000);
  const hasta = admin.firestore.Timestamp.fromMillis(ahora + 70 * 60 * 1000);

  const snapshot = await db
    .collectionGroup("actividades")
    .where("fecha", ">=", desde)
    .where("fecha", "<=", hasta)
    .get();

  for (const doc of snapshot.docs) {
    const equipoId = doc.ref.parent.parent.id;
    const clave = `${equipoId}_${doc.id}`;
    const yaEnviado = await db.collection("recordatoriosEnviados").doc(clave).get();
    if (yaEnviado.exists) continue;

    const actividad = doc.data();
    const tokens = await tokensDelEquipo(equipoId);
    await notificar(tokens, {
      title: "⏰ Recordatorio",
      body: `"${actividad.nombre}" empieza pronto`,
    });
    await db
      .collection("recordatoriosEnviados")
      .doc(clave)
      .set({ enviadoEn: admin.firestore.FieldValue.serverTimestamp() });
  }
});

/**
 * Revisa si hay un release nuevo en GitHub y lo anota en
 * `config/version`, lo que a su vez dispara `onNuevaVersionPublicada` y
 * el banner de la app. Ver `version.js`.
 */
exports.revisarNuevaVersion = onSchedule("every 15 minutes", async () => {
  const version = await ultimaVersionPublicada();
  if (version && (await anunciarVersion(db, version))) {
    logger.info("Versión nueva anunciada", { version });
  }
});

/**
 * Se dispara al cambiar `config/version` (lo escribe
 * `revisarNuevaVersion`; ver `firestore.rules` — la app nunca lo
 * escribe) al publicar un release nuevo. Le pega a TODOS los dispositivos de TODOS
 * los equipos (a diferencia de `tokensDelEquipo`, que es por equipo),
 * por eso usa `collectionGroup` sobre `miembros` en vez de la colección
 * de un equipo puntual.
 *
 * El aviso "en la app" persistente (para quien tenga notificaciones
 * apagadas, o no haya conexión justo en ese momento) es
 * `ActualizacionService`/`BannerActualizacion` del lado del cliente —
 * este push es el refuerzo inmediato, no el único camino.
 */
exports.onNuevaVersionPublicada = onDocumentWritten("config/version", async (event) => {
  const despues = event.data.after.exists ? event.data.after.data() : null;
  const version = despues?.version;
  if (!version) return;

  const antes = event.data.before.exists ? event.data.before.data() : null;
  if (antes?.version === version) return; // ya se avisó esta versión

  const snapshot = await db.collectionGroup("miembros").get();
  const tokens = snapshot.docs.map((doc) => doc.data().fcmToken).filter(Boolean);
  await notificar(
    tokens,
    {
      title: "⬆️ Nueva actualización disponible",
      body: despues.notas || `Ya puedes actualizar Unísono a la versión ${version}.`,
    },
    { tipo: "actualizacion_disponible", version },
  );
});

/**
 * Mismo chequeo que `esLiderDeEquipo` de `firestore.rules`, pero del
 * lado de la función: no alcanza con las reglas porque esta función no
 * escribe en `canciones` (eso lo sigue haciendo el cliente, con los
 * datos ya revisados por el líder) — es la función la que tiene que
 * decidir si deja o no importar.
 */
async function esLiderDeEquipo(uid) {
  const usuarioEquipo = await db.collection("usuarioEquipo").doc(uid).get();
  if (!usuarioEquipo.exists) return false;
  const { equipoId, miembroId } = usuarioEquipo.data();
  if (!equipoId || !miembroId) return false;
  const miembro = await db
    .collection("equipos")
    .doc(equipoId)
    .collection("miembros")
    .doc(miembroId)
    .get();
  return miembro.exists && (miembro.data().roles || []).includes("lider");
}

/**
 * Importa letra + acordes desde una página de acordes.lacuerda.net
 * (issue #26) — descarga el HTML del lado del servidor (evita CORS en
 * el cliente y no mete un scraper en la app) y lo convierte a los
 * campos de `Cancion` con `parseLacuerdaHtml`. Devuelve los datos para
 * que el líder los revise en el formulario; nunca guarda nada sola.
 *
 * Solo el líder del equipo puede llamarla — no por ser un dato
 * sensible (`canciones` ya es de lectura/escritura para todo el
 * equipo), sino para que la decisión de qué URL de terceros se trae
 * al repertorio quede en una sola persona por equipo.
 */
exports.importarCancionLacuerda = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Hace falta estar logueado.");
  }

  const permitido = await intentosPermitidos(`importarLacuerda_${request.auth.uid}`, {
    maxIntentos: 20,
    ventanaMs: 10 * 60 * 1000,
  });
  if (!permitido) {
    throw new HttpsError(
      "resource-exhausted",
      "Demasiados intentos — esperá un momento y probá de nuevo.",
    );
  }

  if (!(await esLiderDeEquipo(request.auth.uid))) {
    throw new HttpsError("permission-denied", "Solo el líder del equipo puede importar canciones.");
  }

  const urlCruda = request.data?.url;
  if (typeof urlCruda !== "string" || urlCruda.trim() === "") {
    throw new HttpsError("invalid-argument", "Falta la URL de la canción.");
  }
  let url;
  try {
    url = new URL(urlCruda.trim());
  } catch {
    throw new HttpsError("invalid-argument", "Esa URL no es válida.");
  }
  if (url.protocol !== "https:" || url.hostname !== "acordes.lacuerda.net") {
    throw new HttpsError(
      "invalid-argument",
      "Por ahora solo se puede importar desde acordes.lacuerda.net.",
    );
  }

  let html;
  try {
    const respuesta = await fetch(url, {
      signal: AbortSignal.timeout(10_000),
      headers: { "User-Agent": "UnisonoApp/1.0 (+https://github.com/Lualvarad0/Unisono)" },
    });
    if (!respuesta.ok) {
      throw new HttpsError("not-found", "No se pudo abrir esa página (puede ya no existir).");
    }
    html = await respuesta.text();
  } catch (error) {
    if (error instanceof HttpsError) throw error;
    logger.warn("Fallo al descargar canción de lacuerda.net", error);
    throw new HttpsError("unavailable", "No se pudo descargar esa página — probá de nuevo en un rato.");
  }
  if (html.length > 2_000_000) {
    throw new HttpsError("invalid-argument", "Esa página es demasiado grande para importarla.");
  }

  try {
    return parseLacuerdaHtml(html);
  } catch (error) {
    throw new HttpsError("invalid-argument", error.message);
  }
});
