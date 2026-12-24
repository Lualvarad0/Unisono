const test = require("node:test");
const assert = require("node:assert/strict");
const { anunciarVersion, esMasNueva, ultimaVersionPublicada } = require("../version");

const respuesta = (status, location) => ({
  status,
  headers: new Headers(location ? { location } : {}),
});

function conRespuestas(t, ...respuestas) {
  const urls = [];
  t.mock.method(globalThis, "fetch", async (url) => {
    urls.push(url);
    return respuestas.shift();
  });
  return urls;
}

const TAG = "https://github.com/Lualvarad0/Unisono/releases/tag/";

function dbCon(datos) {
  const escrituras = [];
  return {
    escrituras,
    collection: () => ({ doc: () => "config/version" }),
    runTransaction: (f) =>
      f({
        get: async () => ({ data: () => datos }),
        set: (_doc, valor) => escrituras.push(valor),
      }),
  };
}

test("compara por números, no como texto", () => {
  assert.equal(esMasNueva("0.3.12", "0.3.9"), true);
  assert.equal(esMasNueva("0.3.9", "0.3.12"), false);
  assert.equal(esMasNueva("0.3.12", "0.3.12"), false);
  assert.equal(esMasNueva("1.0.0", "0.9.9"), true);
  assert.equal(esMasNueva("0.3.12", undefined), true);
});

test("lee la versión y comprueba su APK", async (t) => {
  const urls = conRespuestas(t, respuesta(302, `${TAG}v0.3.13`), respuesta(302, "https://x.test"));
  assert.equal(await ultimaVersionPublicada(), "0.3.13");
  assert.ok(urls[1].endsWith("/releases/download/v0.3.13/unisono-v0.3.13.apk"));
});

test("espera si el APK todavía no está", async (t) => {
  conRespuestas(t, respuesta(302, `${TAG}v0.3.13`), respuesta(404));
  assert.equal(await ultimaVersionPublicada(), null);
});

test("falla si GitHub no responde lo esperado", async (t) => {
  conRespuestas(t, respuesta(429));
  await assert.rejects(ultimaVersionPublicada(), /429/);
  conRespuestas(t, respuesta(302, `${TAG}prueba`));
  await assert.rejects(ultimaVersionPublicada());
  conRespuestas(t, respuesta(302, `${TAG}v0.3.13`), respuesta(503));
  await assert.rejects(ultimaVersionPublicada(), /503/);
});

test("anuncia solo versiones más nuevas y descarta las notas viejas", async () => {
  const vieja = dbCon({ version: "0.3.12", notas: "viejas" });
  assert.equal(await anunciarVersion(vieja, "0.3.13"), true);
  assert.deepEqual(vieja.escrituras, [{ version: "0.3.13" }]);

  for (const version of ["0.3.12", "0.3.11"]) {
    const db = dbCon({ version: "0.3.12" });
    assert.equal(await anunciarVersion(db, version), false);
    assert.deepEqual(db.escrituras, []);
  }
});
