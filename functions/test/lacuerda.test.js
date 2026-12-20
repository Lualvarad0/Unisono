"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const { parseLacuerdaHtml } = require("../lacuerda");

function leerFixture(nombre) {
  return fs.readFileSync(path.join(__dirname, "fixtures", nombre), "utf8");
}

test("parsea título, artista, tono y acordes fusionados con la letra", () => {
  const resultado = parseLacuerdaHtml(leerFixture("cancion_basica.shtml"));

  assert.equal(resultado.titulo, "Canción de Prueba");
  assert.equal(resultado.artista, "Grupo de Prueba");
  assert.equal(resultado.tono, "Sol");
  assert.match(resultado.contenidoChordPro, /\[Sol\]Vamos \[Mim\]cantando \[Do\]con gozo/);
  assert.match(resultado.contenidoChordPro, /\[Re\]Con todo el \[Lam\]corazon/);
});

test("reconoce la etiqueta 'coro:' como {start_of_chorus}", () => {
  const { contenidoChordPro } = parseLacuerdaHtml(leerFixture("cancion_basica.shtml"));

  assert.match(contenidoChordPro, /\{start_of_chorus: Coro\}/);
  assert.match(contenidoChordPro, /\{end_of_chorus\}/);
  assert.match(contenidoChordPro, /\[Do\]Te alabamos \[Sol\]oh Senor/);
});

test("reconoce 'Puente:' como puente", () => {
  const { contenidoChordPro } = parseLacuerdaHtml(leerFixture("cancion_basica.shtml"));

  assert.match(contenidoChordPro, /\{start_of_bridge: Puente\}/);
  assert.match(contenidoChordPro, /\[Lam\]Gloria a tu nombre/);
});

test("una línea de acordes sin letra abajo (ej. INTRO) conserva las marcas", () => {
  const { contenidoChordPro } = parseLacuerdaHtml(leerFixture("cancion_basica.shtml"));

  assert.match(contenidoChordPro, /\{start_of_verse: Intro\}\n\( \[Sol\] \[Do\] \) 2X/);
});

test("una página sin el bloque rtBody lanza un error legible", () => {
  assert.throws(
    () => parseLacuerdaHtml(leerFixture("pagina_sin_cuerpo.shtml")),
    /no tiene el formato de una canción de lacuerda\.net/,
  );
});

test("canción con varias tonalidades: usa la página de comparación (r_head/rtBody)", () => {
  const resultado = parseLacuerdaHtml(leerFixture("comparacion_tonos.shtml"));

  assert.equal(resultado.titulo, "Canción de Prueba");
  assert.equal(resultado.artista, "Grupo de Prueba");
  assert.equal(resultado.tono, "Mim");
  assert.match(resultado.contenidoChordPro, /\[Mim\]Vamos \[Sol\]cantando \[Do\]con gozo/);
});

test("un HTML vacío o no-string lanza en vez de reventar", () => {
  assert.throws(() => parseLacuerdaHtml(""), /no tiene el formato/);
  assert.throws(() => parseLacuerdaHtml(null), /no tiene el formato/);
});

test("medley: partes, etiquetas pendientes, progresiones y columnas", () => {
  const { contenidoChordPro: texto } = parseLacuerdaHtml(leerFixture("medley.shtml"));
  assert.deepEqual(texto.match(/\{part: .*?\}/g), [
    "{part: Grita, Canta, Danza}", "{part: Yo tengo gozo, tengo alegría}",
  ]);
  assert.equal(texto.match(/start_of_verse: Verso 1/g).length, 2);
  assert.ok(texto.includes("{start_of_verse: Intro}\n[Cm] [Ab] [Bb] [Gm] [Cm] ([Cm] [Bb]) | x2"));
  assert.ok(texto.includes("{start_of_verse: Interludio}\n[G] [D] 2X"));
  assert.ok(texto.includes("[Cm]Yo estoy conte[Ab]nto, porque en mí tengo la vida"));
  assert.ok(texto.includes("{start_of_chorus: Coro}"));
  assert.ok(texto.includes("{start_of_verse: Outro}"));
  assert.ok(!texto.includes("{comment:"));
});

test("normaliza etiquetas y conserva números", () => {
  for (const [entrada, salida] of Object.entries({
    "Estrofa 3": "verse: Verso 3", "Coro 2": "chorus: Coro 2",
    "Coro final": "chorus: Coro final", "Tag": "tag: Tag",
    "Instrumental": "verse: Instrumental", "Solo": "verse: Solo",
    "Pre coro": "prechorus: Pre-coro", "Pre-coro": "prechorus: Pre-coro",
    "Precoro": "prechorus: Pre-coro",
  })) {
    const html = "<div id=t_body><pre>" + entrada + ":\n\nTexto</pre></div>";
    assert.ok(parseLacuerdaHtml(html).contenidoChordPro.includes("{start_of_" + salida + "}"));
  }
});
