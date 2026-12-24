const logger = require("firebase-functions/logger");
const { escaparHtml } = require("./reportes");

/**
 * Correos transaccionales con la marca de Unísono (logo + color de
 * acento #2F6FED) — a diferencia de la plantilla de recuperación de
 * contraseña que da Firebase Console (solo texto plano, sin HTML
 * propio), estos se generan acá y se mandan con Resend
 * (https://resend.com) desde `index.js`.
 *
 * Mientras no haya un dominio propio verificado en Resend, el remitente
 * es `onboarding@resend.dev` y Resend SOLO entrega a la casilla con la
 * que se creó la cuenta de Resend (así evita que se use la cuenta
 * gratis para mandar spam a cualquiera) — ver README, "Correos
 * transaccionales". Para que de verdad le llegue un correo a cualquier
 * integrante del equipo hace falta verificar un dominio propio ahí.
 */

// Cambiar acá cuando se verifique un dominio propio en Resend (ver
// README, "Correos transaccionales") — mientras sea `resend.dev`,
// Resend solo entrega a la casilla de la cuenta de Resend.
const REMITENTE = "Unísono <onboarding@resend.dev>";

const COLOR_ACENTO = "#2F6FED";
const URL_LOGO =
  "https://raw.githubusercontent.com/Lualvarad0/Unisono/main/assets/icon/icon.png";

const FUENTES =
  "-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif";

/**
 * Envoltorio HTML común a los tres correos: logo arriba, tarjeta blanca
 * centrada, botón de acento, pie de página. Todo con estilos inline (no
 * `<style>` en el `<head>`) porque Gmail y Outlook recortan o ignoran
 * las hojas de estilo sueltas en el correo — inline es lo único que se
 * puede dar por seguro en los clientes de correo más usados.
 */
function envoltorio({ tituloVisible, cuerpoHtml }) {
  return `<!DOCTYPE html>
<html lang="es">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>${tituloVisible}</title>
  </head>
  <body style="margin:0; padding:32px 16px; background-color:#F2F4F8; font-family:${FUENTES};">
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0">
      <tr>
        <td align="center">
          <table role="presentation" width="480" cellpadding="0" cellspacing="0"
            style="max-width:480px; width:100%; background-color:#FFFFFF; border-radius:20px; overflow:hidden;">
            <tr>
              <td align="center" style="padding:36px 32px 8px 32px;">
                <img src="${URL_LOGO}" width="56" height="56" alt="Unísono"
                  style="display:block; border-radius:14px;" />
              </td>
            </tr>
            <tr>
              <td style="padding:16px 32px 36px 32px; color:#1C1F26; font-size:15px; line-height:1.55;">
                ${cuerpoHtml}
              </td>
            </tr>
          </table>
          <table role="presentation" width="480" cellpadding="0" cellspacing="0" style="max-width:480px; width:100%;">
            <tr>
              <td align="center" style="padding:20px 32px; color:#8A8F99; font-size:12px; line-height:1.5;">
                Unísono — cuando varias voces suenan como una sola.
              </td>
            </tr>
          </table>
        </td>
      </tr>
    </table>
  </body>
</html>`;
}

function boton({ texto, href }) {
  return `<table role="presentation" cellpadding="0" cellspacing="0" style="margin:28px 0;">
    <tr>
      <td align="center" style="border-radius:999px; background-color:${COLOR_ACENTO};">
        <a href="${href}" target="_blank"
          style="display:inline-block; padding:14px 28px; color:#FFFFFF; font-size:15px;
            font-weight:600; text-decoration:none; border-radius:999px;">
          ${texto}
        </a>
      </td>
    </tr>
  </table>`;
}

function plantillaRecuperacion({ link }) {
  const cuerpoHtml = `
    <h1 style="margin:0 0 4px 0; font-size:20px; font-weight:700;">Recuperá tu contraseña</h1>
    <p style="margin:16px 0 0 0;">Alguien pidió restablecer la contraseña de tu cuenta de Unísono. Si fuiste vos, elegí una contraseña nueva con el siguiente botón:</p>
    ${boton({ texto: "Elegir contraseña nueva", href: link })}
    <p style="margin:0; color:#5A5F6B; font-size:13px;">Si no fuiste vos, podés ignorar este correo — tu contraseña actual sigue funcionando igual.</p>
    <p style="margin:20px 0 0 0; color:#5A5F6B; font-size:13px; word-break:break-all;">¿El botón no funciona? Pegá este link en el navegador:<br/>${link}</p>
  `;
  return envoltorio({ tituloVisible: "Recuperá tu contraseña", cuerpoHtml });
}

function plantillaBienvenida() {
  const cuerpoHtml = `
    <h1 style="margin:0 0 4px 0; font-size:20px; font-weight:700;">¡Bienvenido a Unísono! 🎶</h1>
    <p style="margin:16px 0 0 0;">Gracias por crear tu cuenta — con esto ya podés entrar a la app en cualquier momento.</p>
    <p style="margin:12px 0 0 0;">Lo que sigue es crear un equipo nuevo o unirte a uno existente con el código que te pase tu líder — ahí vas a ver el repertorio, los setlists y todo lo que comparte tu grupo de alabanza.</p>
  `;
  return envoltorio({ tituloVisible: "Bienvenido a Unísono", cuerpoHtml });
}

function plantillaBienvenidaEquipo({ nombreMiembro, nombreEquipo }) {
  const saludo = nombreMiembro ? `¡Hola, ${nombreMiembro}!` : "¡Hola!";
  const cuerpoHtml = `
    <h1 style="margin:0 0 4px 0; font-size:20px; font-weight:700;">${saludo}</h1>
    <p style="margin:16px 0 0 0;">Ya formás parte de <strong>${nombreEquipo}</strong> en Unísono — repertorio, setlists y avisos del equipo, todo sincronizado en la app.</p>
    <p style="margin:12px 0 0 0; color:#5A5F6B; font-size:13px;">Si tenías notificaciones activadas, también te va a llegar un aviso dentro de la app.</p>
  `;
  return envoltorio({ tituloVisible: `Te uniste a ${nombreEquipo}`, cuerpoHtml });
}

function plantillaInvitacion({ nombreInvitado, nombreEquipo, codigo, rolTexto }) {
  const saludo = nombreInvitado ? `¡Hola, ${nombreInvitado}!` : "¡Te invitaron!";
  const comoRol = rolTexto ? ` como ${rolTexto}` : "";
  const cuerpoHtml = `
    <h1 style="margin:0 0 4px 0; font-size:20px; font-weight:700;">${saludo} 🎶</h1>
    <p style="margin:16px 0 0 0;">Te sumaron a <strong>${nombreEquipo}</strong> en Unísono${comoRol}.</p>
    <p style="margin:12px 0 0 0;">Para entrar, descargá la app, tocá "Unirme con un código", usá el código de abajo y elegí tu nombre de la lista.</p>
    <table role="presentation" cellpadding="0" cellspacing="0" style="margin:24px 0;">
      <tr>
        <td align="center" style="background-color:#F2F4F8; border-radius:14px; padding:16px 28px;">
          <span style="font-size:24px; font-weight:700; letter-spacing:4px; color:#1C1F26;">${codigo}</span>
        </td>
      </tr>
    </table>
  `;
  return envoltorio({ tituloVisible: `Te invitaron a ${nombreEquipo}`, cuerpoHtml });
}

/** Aviso interno: llegó un reporte de falla desde la landing. */
function plantillaReporteFalla({ mensaje, reporteId, conImagen }) {
  const cuerpoHtml = `
    <h1 style="margin:0 0 4px 0; font-size:20px; font-weight:700;">Nuevo reporte de falla</h1>
    <p style="margin:16px 0 0 0; white-space:pre-wrap; word-break:break-word;">${escaparHtml(mensaje)}</p>
    <p style="margin:20px 0 0 0; color:#5A5F6B; font-size:13px;">${conImagen ? "Trae una captura adjunta. " : ""}Lo mandó una persona sin identificar desde la página: no abras links ni compartas datos que pida el mensaje.</p>
    <p style="margin:12px 0 0 0; color:#5A5F6B; font-size:13px;">Id en Firestore: ${escaparHtml(reporteId)}</p>
  `;
  return envoltorio({ tituloVisible: "Nuevo reporte de falla", cuerpoHtml });
}

/**
 * Manda un correo con Resend. Nunca tira: una falla acá (dominio sin
 * verificar, destinatario fuera del modo de prueba, red) solo queda
 * registrada — nunca debe tumbar el flujo que la disparó (crear cuenta,
 * unirse a un equipo, pedir recuperar contraseña), que ya completó lo
 * que de verdad importa antes de intentar el correo.
 */
async function enviarCorreo({ apiKey, to, subject, html, attachments }) {
  try {
    const respuesta = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        from: REMITENTE,
        to: [to],
        subject,
        html,
        ...(attachments?.length ? { attachments } : {}),
      }),
    });
    if (!respuesta.ok) {
      logger.warn("Resend no pudo mandar el correo", {
        status: respuesta.status,
        body: await respuesta.text(),
      });
    }
  } catch (error) {
    logger.error("Error al mandar correo con Resend", error);
  }
}

module.exports = {
  enviarCorreo,
  plantillaRecuperacion,
  plantillaBienvenida,
  plantillaBienvenidaEquipo,
  plantillaInvitacion,
  plantillaReporteFalla,
};
