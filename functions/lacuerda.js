"use strict";

/**
 * Convierte una página de canción de acordes.lacuerda.net (issue #26) a
 * los campos que usa `Cancion` (`lib/models/cancion.dart`): título,
 * artista, un tono tentativo y la letra+acordes en formato ChordPro.
 *
 * El sitio le sirve HTML distinto a cada visitante según el
 * User-Agent — a un navegador moderno le arma la letra con JS
 * (`TRAN/main.js` o, en el template `MOVIL`, un bloque
 * `res.body += '...'`), pero a un cliente no reconocido como
 * navegador (como el `fetch` de esta función, con su propio
 * User-Agent) le sigue mandando el HTML "clásico" con todo ya
 * embebido: título y artista en `<div id=tH1><h1><a>Título</a>
 * ...</h1><h2><a>Artista</a></h2></div>`, y la letra en
 * `<div id=t_body><pre>...</pre></div>` (confirmado a mano contra el
 * sitio real el 2026-12-19, issue de la prueba en vivo del usuario).
 * Esto YA pasó una vez antes (de ahí el comentario viejo sobre
 * `rtBody`/`r_head`, que esta versión reemplaza) — si vuelve a
 * romperse, antes de tocar los regex de nuevo conviene volver a
 * bajar la página a mano con el mismo User-Agent que usa
 * `importarCancionLacuerda` (`UnisonoApp/1.0 ...`), porque lo que se
 * ve en un navegador normal no es lo que recibe esta función.
 *
 * El HTML de lacuerda.net sigue sin ser un documento bien formado
 * (etiquetas sin comillas) así que en vez de un parser DOM completo
 * se usan regex puntuales sobre esas dos zonas, con cada acorde
 * envuelto en `<A>...</A>` y cada salto de línea dentro del `<pre>`
 * marcado además con un `<div></div>` suelto (ruido que se descarta).
 *
 * Formato de la letra en `#t_body`: pares de línea-de-acordes +
 * línea-de-letra, donde la columna de texto en la que aparece cada
 * acorde es la misma columna en la que hay que insertarlo dentro de la
 * letra. Una línea de acordes se reconoce porque, sacando los nombres
 * de acorde, lo que queda es solo espacios/paréntesis/barras — una
 * línea como "INTRO ( Sol Do ) 2X" tiene acordes pero también texto
 * propio, así que no se funde con la letra: conserva sus marcas y los acordes entre corchetes.
 */

const ENTIDADES = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " ",
  aacute:"á", eacute:"é", iacute:"í", oacute:"ó", uacute:"ú", ntilde:"ñ", uuml:"ü",
  Aacute:"Á", Eacute:"É", Iacute:"Í", Oacute:"Ó", Uacute:"Ú", Ntilde:"Ñ", Uuml:"Ü", ndash:"–", mdash:"—" };

function decodificarEntidades(texto) {
  return texto.replace(/&(#x?[0-9a-fA-F]+|[a-zA-Z]+);/g, (coincidencia, cuerpo) => {
    if (cuerpo[0] === "#") {
      const codigo = cuerpo[1].toLowerCase() === "x"
        ? parseInt(cuerpo.slice(2), 16)
        : parseInt(cuerpo.slice(1), 10);
      return Number.isNaN(codigo) ? coincidencia : String.fromCodePoint(codigo);
    }
    return ENTIDADES[cuerpo] ?? coincidencia;
  });
}

function quitarEtiquetas(fragmento) {
  return fragmento.replace(/<[^>]+>/g, "");
}

/**
 * El bloque `<div id=tH1>` trae título y artista en `<h1>`/`<h2>`
 * separados, cada uno con su propio `<a>` — ej.
 * `<h1><a href='renuevame'>Renuévame</a> <span .../></h1>
 * <h2><a href='./'>Marcos Witt</a></h2>`.
 */
function extraerTituloArtista(html) {
  const bloque = html.match(/<div id=['"]?tH1['"]?>([\s\S]*?)<\/div>/i);
  if (!bloque) return { titulo: "", artista: "" };
  const h1 = bloque[1].match(/<h1>[\s\S]*?<a[^>]*>([\s\S]*?)<\/a>/i);
  const h2 = bloque[1].match(/<h2>[\s\S]*?<a[^>]*>([\s\S]*?)<\/a>/i);
  const limpiar = (fragmento) => decodificarEntidades(quitarEtiquetas(fragmento ?? "")).trim();
  return {
    titulo: limpiar(h1?.[1]),
    artista: limpiar(h2?.[1]),
  };
}

/**
 * La letra+acordes vive en `<div id=t_body><pre>...</pre></div>` —
 * algunas canciones traen varias versiones/transposiciones en la
 * misma página, pero son páginas `-N.shtml` separadas (no varios
 * `t_body` en una sola), así que alcanza con el primero.
 */
function extraerCuerpoCrudo(html) {
  const bloque = html.match(/<div id=['"]?t_body['"]?[^>]*>\s*<pre>([\s\S]*?)<\/pre>/i);
  return bloque ? bloque[1] : null;
}

/**
 * Cuando una canción tiene varias tonalidades, la URL "linda" (sin
 * `-N.shtml`) no sirve la página de una tonalidad sino una
 * comparación de todas juntas: el título y artista están en
 * `<div id=r_head><H1>Título <br><A>Artista</A></H1>...`, y cada
 * tonalidad trae su propia `<div class='rtBody'><pre>...</pre></div>`
 * (mismo formato de `<A>acorde</A>` que `t_body`). Esta función y
 * `extraerCuerpoCrudoComparacion` leen esa variante, usando siempre la
 * primera tonalidad que aparece en el HTML (confirmado a mano contra
 * https://acordes.lacuerda.net/new_wine/incomprensible_amor, que es
 * -2.shtml). Esto reemplaza el soporte viejo de `r_head`/`rtBody` que
 * mencionaba el comentario de archivo (ver arriba) — esta vez para
 * páginas de varias tonalidades, no para el formato general.
 */
function extraerTituloArtistaComparacion(html) {
  const bloque = html.match(/<div id=['"]?r_head['"]?>([\s\S]*?)<\/div>/i);
  const h1 = bloque && bloque[1].match(/<h1>([\s\S]*?)<\/h1>/i);
  if (!h1) return { titulo: "", artista: "" };
  const [tituloCrudo, artistaCrudo] = h1[1].split(/<br\s*\/?>/i);
  const limpiar = (fragmento) => decodificarEntidades(quitarEtiquetas(fragmento ?? "")).trim();
  return { titulo: limpiar(tituloCrudo), artista: limpiar(artistaCrudo) };
}

function extraerCuerpoCrudoComparacion(html) {
  const bloque = html.match(/<div class=['"]?rtBody['"]?>\s*<pre>([\s\S]*?)<\/pre>/i);
  return bloque ? bloque[1] : null;
}

/** Cada ocurrencia de `<A>acorde</A>` dentro de una línea, en orden. */
function extraerAcordes(linea) {
  const regex = /<A>([^<]*)<\/A>/g;
  const acordes = [];
  let coincidencia;
  while ((coincidencia = regex.exec(linea)) !== null) acordes.push(coincidencia);
  return acordes;
}

/**
 * Para una línea cruda (con sus `<A>`): el texto plano resultante, en
 * qué columna de ese texto arranca cada acorde, y si la línea es
 * "pura de acordes" (nada más que espacios/paréntesis/barras fuera de
 * los `<A>`) — ver nota de formato arriba.
 */
function analizarLinea(lineaCruda) {
  // En <pre> cada tab avanza hasta la próxima columna múltiplo de ocho.
  function expandir(fragmento, inicio) {
    let salida = "";
    for (const c of decodificarEntidades(fragmento)) {
      salida += c === "\t" ? " ".repeat(8 - (inicio + salida.length) % 8) : c;
    }
    return salida;
  }
  let progresion = "";
  const acordes = extraerAcordes(lineaCruda);
  let texto = "";
  let huecos = "";
  let cursor = 0;
  const columnas = [];
  for (const coincidencia of acordes) {
    const previo = expandir(lineaCruda.slice(cursor, coincidencia.index), texto.length);
    progresion += previo;
    texto += previo;
    huecos += previo;
    const nombre = decodificarEntidades(coincidencia[1]).trim();
    if (nombre !== "") columnas.push({ columna: texto.length, acorde: nombre });
    texto += nombre;
    if (nombre) progresion += "[" + nombre + "]";
    cursor = coincidencia.index + coincidencia[0].length;
  }
  const resto = expandir(lineaCruda.slice(cursor), texto.length);
  progresion += resto;
  texto += resto;
  huecos += resto;
  const soloAcordes = columnas.length > 0 && /^\s*$/.test(huecos);
  return { texto, columnas, soloAcordes, progresion: progresion.trim().replace(/\]\[/g, "] [").replace(/\s+/g, " ") };
}

/** Inserta `[Acorde]` en `letra` en las columnas de `columnas`, de izquierda a derecha. */
function fusionarAcordesEnLetra(columnas, letra) {
  let resultado = letra;
  let desplazamiento = 0;
  for (const { columna, acorde } of columnas) {
    const posicion = Math.min(columna + desplazamiento, resultado.length);
    const inserto = `[${acorde}]`;
    resultado = resultado.slice(0, posicion) + inserto + resultado.slice(posicion);
    desplazamiento += inserto.length;
  }
  return resultado;
}

const ETIQUETAS_SECCION =
  /^(coro(?:\s+final)?|estribillo|puente|verso|estrofa|intro(?:ducci[oó]n)?|final|outro|interludio|pre[- ]?coro|instrumental|solo|tag)\s*(\d*)\s*:?$/i;

const DIRECTIVAS = { Coro: "chorus", "Pre-coro": "prechorus", Puente: "bridge", Tag: "tag" };

function normalizarEtiqueta(crudo) {
  const [, tipo, numero] = crudo.trim().match(ETIQUETAS_SECCION);
  const clave = tipo.toLowerCase().replace(/[-\s]/g, "");
  const alias = { estribillo: "Coro", estrofa: "Verso", precoro: "Pre-coro",
    corofinal: "Coro final", introduccion: "Intro", introducción: "Intro" };
  const nombre = alias[clave] ?? clave[0].toUpperCase() + clave.slice(1);
  return numero ? nombre + " " + numero : nombre;
}

function tituloParte(texto) {
  const parte = texto.match(/^\s*[-–—=_*]{3,}\s*(.+?)\s*[-–—=_*]{3,}\s*$/);
  return parte && /[^\s–—=_*-]/.test(parte[1]) ? parte[1].trim().replace(/\s+/g, " ") : null;
}

/**
 * Convierte el cuerpo crudo de `#t_body` a ChordPro, agrupando en
 * `{start_of_verse}`/`{start_of_chorus}` por bloques separados por
 * líneas en blanco o por una etiqueta reconocida (p. ej. "coro:").
 * Devuelve también el primer acorde encontrado, como tono tentativo.
 */
function convertirCuerpoAChordPro(cuerpoCrudo) {
  const lineas = cuerpoCrudo.replace(/<div><\/div>/g, "").split(/\r?\n/);

  let primerAcorde = null;
  const unidades = [];
  for (let i = 0; i < lineas.length; i++) {
    const actual = analizarLinea(lineas[i]);
    if (!primerAcorde && actual.columnas.length > 0) {
      primerAcorde = actual.columnas[0].acorde;
    }
    if (actual.columnas.length > 0) {
      if (actual.soloAcordes) {
        const siguienteCruda = lineas[i + 1];
        const siguiente = siguienteCruda !== undefined ? analizarLinea(siguienteCruda) : null;
        const siguienteEsLetra =
          siguiente && siguiente.columnas.length === 0 && siguiente.texto.trim() !== "" &&
          !ETIQUETAS_SECCION.test(siguiente.texto.trim()) && !tituloParte(siguiente.texto);
        if (siguienteEsLetra) {
          unidades.push({ tipo: "texto", texto: fusionarAcordesEnLetra(actual.columnas, siguiente.texto) });
          i++;
          continue;
        }
      }
      // También hay introducciones rotuladas en la misma línea.
      let progresion = actual.progresion;
      const prefijo = progresion.split(/[\[(|]/, 1)[0].trim();
      if (ETIQUETAS_SECCION.test(prefijo)) {
        unidades.push({ tipo: "etiqueta", nombre: normalizarEtiqueta(prefijo) });
        progresion = progresion.slice(prefijo.length).trim();
      }
      unidades.push({ tipo: "texto", texto: progresion });
      continue;
    }
    const parte = tituloParte(actual.texto);
    if (parte) {
      unidades.push({ tipo: "parte", nombre: parte });
      continue;
    }
    const comoEtiqueta = actual.texto.trim().match(ETIQUETAS_SECCION);
    unidades.push(
      comoEtiqueta
        ? { tipo: "etiqueta", nombre: normalizarEtiqueta(comoEtiqueta[0]) }
        : { tipo: "texto", texto: actual.texto },
    );
  }

  const bloques = [];
  let actualEtiqueta = null;
  let actualLineas = [];
  let contadorVerso = 1;

  const cerrarBloque = () => {
    const tieneContenido = actualLineas.some((l) => l.texto.trim() !== "");
    if (tieneContenido) {
      const nombre = actualEtiqueta ?? `Verso ${contadorVerso++}`;
      const directiva = DIRECTIVAS[nombre.split(" ")[0]] ?? "verse";
      const cuerpo = actualLineas.map((l) => l.texto).join("\n").trim();
      bloques.push(`{start_of_${directiva}: ${nombre}}\n${cuerpo}\n{end_of_${directiva}}`);
    }
    actualEtiqueta = null;
    actualLineas = [];
  };

  for (const unidad of unidades) {
    if (unidad.tipo === "parte") {
      cerrarBloque();
      bloques.push("{part: " + unidad.nombre + "}");
      contadorVerso = 1;
      continue;
    }
    if (unidad.tipo === "etiqueta") {
      cerrarBloque();
      actualEtiqueta = unidad.nombre;
      continue;
    }
    if (unidad.tipo === "texto" && unidad.texto.trim() === "") {
      if (actualLineas.length) cerrarBloque();
      continue;
    }
    actualLineas.push(unidad);
  }
  cerrarBloque();

  return {
    contenidoChordPro: bloques.join("\n\n"),
    tono: primerAcorde ? primerAcorde.split("/")[0] : null,
  };
}

/**
 * @param {string} html Documento completo de una página de
 *   acordes.lacuerda.net.
 * @returns {{titulo: string, artista: string, tono: string|null, contenidoChordPro: string}}
 * @throws {Error} si no parece una página de canción de lacuerda.net,
 *   o si no se encontró letra para importar — mensajes pensados para
 *   mostrarse tal cual al líder (ver `importarCancionLacuerda` en
 *   `index.js`).
 */
function parseLacuerdaHtml(html) {
  const esSimple = typeof html === "string" && /id=['"]?t_body['"]?/i.test(html);
  const esComparacion = typeof html === "string" && !esSimple &&
    /id=['"]?r_head['"]?/i.test(html) && /class=['"]?rtBody['"]?/i.test(html);
  if (!esSimple && !esComparacion) {
    throw new Error("Esa página no tiene el formato de una canción de lacuerda.net.");
  }
  const { titulo, artista } = esSimple ? extraerTituloArtista(html) : extraerTituloArtistaComparacion(html);
  const cuerpoCrudo = esSimple ? extraerCuerpoCrudo(html) : extraerCuerpoCrudoComparacion(html);
  if (!cuerpoCrudo) {
    throw new Error("No se encontró la letra y los acordes en esa página.");
  }
  const { contenidoChordPro, tono } = convertirCuerpoAChordPro(cuerpoCrudo);
  if (contenidoChordPro.trim() === "") {
    throw new Error("Esa página no tiene letra para importar.");
  }
  return { titulo, artista, tono, contenidoChordPro };
}

module.exports = { parseLacuerdaHtml };
