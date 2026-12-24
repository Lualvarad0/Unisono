const test = require("node:test");
const assert = require("node:assert/strict");
const { adjuntoDelReporte, escaparHtml } = require("../reportes");
const { enviarCorreo, plantillaReporteFalla } = require("../correos");

function bucketCon(metadata) {
  const pedidos = [];
  return {
    pedidos,
    getFiles: async (opciones) => {
      pedidos.push(opciones);
      return [metadata ? [{ metadata, download: async () => [Buffer.from("hola")] }] : []];
    },
  };
}

test("escaparHtml neutraliza etiquetas y atributos", () => {
  assert.equal(
    escaparHtml(`<a href="x" title='y'>&`),
    "&lt;a href=&quot;x&quot; title=&#39;y&#39;&gt;&amp;",
  );
});

test("la plantilla no deja pasar HTML del reporte", () => {
  const html = plantillaReporteFalla({
    mensaje: `<img src=x onerror=alert(1)>`,
    reporteId: "<b>id</b>",
    conImagen: false,
  });
  assert.ok(!html.includes("<img src=x"));
  assert.ok(!html.includes("<b>id</b>"));
  assert.ok(html.includes("&lt;img src=x onerror=alert(1)&gt;"));
});

test("adjunta una imagen válida buscando solo en la carpeta del reporte", async () => {
  const bucket = bucketCon({ contentType: "image/png", size: "4" });
  assert.deepEqual(await adjuntoDelReporte(bucket, "abc"), {
    filename: "captura.png",
    content: Buffer.from("hola").toString("base64"),
  });
  assert.equal(bucket.pedidos[0].prefix, "reportes/abc/");
});

test("no adjunta SVG, archivos grandes ni reportes sin imagen", async () => {
  assert.equal(await adjuntoDelReporte(bucketCon({ contentType: "image/svg+xml", size: "4" }), "a"), null);
  assert.equal(await adjuntoDelReporte(bucketCon({ contentType: "image/png", size: "5242881" }), "a"), null);
  assert.equal(await adjuntoDelReporte(bucketCon({ contentType: "image/png" }), "a"), null);
  assert.equal(await adjuntoDelReporte(bucketCon(null), "a"), null);
});

test("enviarCorreo manda adjuntos solo cuando los hay", async (t) => {
  const cuerpos = [];
  t.mock.method(globalThis, "fetch", async (_url, { body }) => {
    cuerpos.push(JSON.parse(body));
    return { ok: true };
  });
  const base = { apiKey: "prueba", to: "destino@example.com", subject: "s", html: "h" };
  await enviarCorreo(base);
  await enviarCorreo({ ...base, attachments: [{ filename: "a.png", content: "eA==" }] });
  assert.ok(!("attachments" in cuerpos[0]));
  assert.equal(cuerpos[1].attachments[0].filename, "a.png");
});
