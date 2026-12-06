import { motion } from "framer-motion";
import { Bell, Check, ChevronDown, ChevronUp, Mic2, Radio, Wifi } from "lucide-react";
import { useState, type ReactNode } from "react";
import { Telefono } from "../components/Telefono";

const EASE: [number, number, number, number] = [0.22, 1, 0.36, 1];

/* ---------- Pantalla 1: actividad con setlist ---------- */

const SETLIST = [
  { cancion: "Tu Presencia", tono: "D", voz: "Ana" },
  { cancion: "Río de Gracia", tono: "G", voz: "Luis" },
  { cancion: "Eres Fiel", tono: "E", voz: "Ana" },
  { cancion: "Santo Eres", tono: "C", voz: "Marta" },
];

function PantallaSetlist() {
  return (
    <>
      <div className="flex items-start gap-2 bg-superficie-2 border border-borde rounded-xl p-2.5 mb-4">
        <Bell size={13} className="text-primary-claro mt-0.5 flex-shrink-0" />
        <p className="text-[10px] leading-snug text-texto-tenue">
          <span className="text-texto font-medium">Nuevo setlist</span> · Te asignaron "Río de
          Gracia" en G
        </p>
      </div>
      <p className="text-[10px] uppercase tracking-widest text-primary-claro font-semibold">
        Domingo · 10:00
      </p>
      <h4 className="text-lg font-bold mb-3">Servicio general</h4>
      <ol className="flex flex-col gap-2">
        {SETLIST.map((s, i) => (
          <li key={s.cancion} className="flex items-center gap-3 bg-superficie rounded-xl px-3 py-2.5">
            <span className="text-[10px] text-texto-tenue w-3">{i + 1}</span>
            <div className="flex-1 min-w-0">
              <p className="text-xs font-semibold truncate">{s.cancion}</p>
              <p className="text-[10px] text-texto-tenue flex items-center gap-1">
                <Mic2 size={9} /> {s.voz}
              </p>
            </div>
            <span className="text-[10px] font-bold text-primary-claro bg-primary/15 rounded-full px-2 py-0.5">
              {s.tono}
            </span>
          </li>
        ))}
      </ol>
    </>
  );
}

/* ---------- Pantalla 2: transposición (interactiva) ---------- */

const NOTAS = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"];

function transponer(acorde: string, semitonos: number) {
  const m = acorde.match(/^([A-G](?:#|b)?)(.*)$/);
  if (!m) return acorde;
  const equivalentes: Record<string, string> = { Db: "C#", "D#": "Eb", Gb: "F#", "G#": "Ab", "A#": "Bb" };
  const raiz = equivalentes[m[1]] ?? m[1];
  const i = NOTAS.indexOf(raiz);
  if (i < 0) return acorde;
  return NOTAS[(i + semitonos + 120) % 12] + m[2];
}

const LETRA = [
  { acordes: ["D", "G"], texto: "Tu presencia aquí está" },
  { acordes: ["Em", "A"], texto: "Nos querés transformar" },
  { acordes: ["D", "G", "A"], texto: "Cantaremos sin cesar" },
  { acordes: ["Bm", "A"], texto: "Tu amor es sin igual" },
];

function PantallaTransponer({ semitonos, setSemitonos }: { semitonos: number; setSemitonos: (n: number) => void }) {
  return (
    <>
      <h4 className="text-lg font-bold">Tu Presencia</h4>
      <div className="flex items-center justify-between mt-2 mb-4 bg-superficie rounded-xl p-1.5">
        <button
          onClick={() => setSemitonos(semitonos - 1)}
          aria-label="Bajar medio tono"
          className="w-8 h-8 rounded-lg bg-superficie-2 flex items-center justify-center hover:bg-primary/25 transition-colors"
        >
          <ChevronDown size={14} />
        </button>
        <span className="text-xs">
          Tono <span className="font-bold text-primary-claro">{transponer("D", semitonos)}</span>
        </span>
        <button
          onClick={() => setSemitonos(semitonos + 1)}
          aria-label="Subir medio tono"
          className="w-8 h-8 rounded-lg bg-superficie-2 flex items-center justify-center hover:bg-primary/25 transition-colors"
        >
          <ChevronUp size={14} />
        </button>
      </div>
      <div className="font-mono text-[12px] flex flex-col gap-3">
        {LETRA.map((l) => (
          <div key={l.texto}>
            <div className="flex gap-4 text-primary-claro font-bold text-[11px]">
              {l.acordes.map((a, j) => (
                <motion.span key={`${j}-${semitonos}`} initial={{ opacity: 0, y: -4 }} animate={{ opacity: 1, y: 0 }}>
                  {transponer(a, semitonos)}
                </motion.span>
              ))}
            </div>
            <div>{l.texto}</div>
          </div>
        ))}
      </div>
    </>
  );
}

/* ---------- Pantalla 3: modo en vivo ---------- */

const SECCIONES = ["Intro", "Verso 1", "Coro", "Verso 2", "Coro", "Puente"];

function PantallaEnVivo() {
  return (
    <>
      <div className="flex items-center justify-between mb-4">
        <span className="inline-flex items-center gap-1.5 text-[10px] font-semibold text-red-300 bg-red-500/15 rounded-full px-2 py-0.5">
          <span className="w-1.5 h-1.5 rounded-full bg-red-400 motion-safe:animate-pulse" /> EN VIVO
        </span>
        <span className="text-[10px] text-texto-tenue flex items-center gap-1">
          <Wifi size={10} /> 5 conectados
        </span>
      </div>
      <p className="text-[10px] text-texto-tenue">Canción 2 de 4</p>
      <h4 className="text-lg font-bold mb-4">Río de Gracia</h4>
      <div className="flex flex-col gap-1.5">
        {SECCIONES.map((s, i) => (
          <div
            key={i}
            className={`rounded-lg px-3 py-2 text-xs flex items-center justify-between ${
              i === 2 ? "bg-primary text-black font-semibold" : i < 2 ? "text-texto-tenue/60" : "bg-superficie"
            }`}
          >
            {s}
            {i < 2 && <Check size={12} />}
            {i === 2 && <Radio size={12} />}
          </div>
        ))}
      </div>
      <p className="mt-auto text-[10px] text-center text-texto-tenue">El líder avanza · todos lo ven</p>
    </>
  );
}

/* ---------- Fila de texto + celular ---------- */

function Fila({
  eyebrow,
  titulo,
  texto,
  puntos,
  telefono,
  invertida,
}: {
  eyebrow: string;
  titulo: string;
  texto: string;
  puntos: string[];
  telefono: ReactNode;
  invertida?: boolean;
}) {
  return (
    <div className="grid md:grid-cols-2 gap-10 md:gap-16 items-center">
      <motion.div
        initial={{ opacity: 0, y: 24 }}
        whileInView={{ opacity: 1, y: 0 }}
        viewport={{ once: true, margin: "-80px" }}
        transition={{ duration: 0.6, ease: EASE }}
        className={invertida ? "md:order-2" : ""}
      >
        <span className="text-primary-claro text-xs font-semibold tracking-widest uppercase">{eyebrow}</span>
        <h3 className="mt-3 text-2xl sm:text-3xl md:text-4xl font-medium leading-tight tracking-tight">{titulo}</h3>
        <p className="mt-4 text-texto-tenue leading-relaxed">{texto}</p>
        <ul className="mt-6 flex flex-col gap-2.5">
          {puntos.map((p) => (
            <li key={p} className="flex items-start gap-2.5 text-sm">
              <span className="w-5 h-5 rounded-full bg-primary/15 flex items-center justify-center flex-shrink-0 mt-px">
                <Check size={12} className="text-primary-claro" />
              </span>
              {p}
            </li>
          ))}
        </ul>
      </motion.div>
      <motion.div
        initial={{ opacity: 0, y: 40, rotate: invertida ? -3 : 3 }}
        whileInView={{ opacity: 1, y: 0, rotate: 0 }}
        viewport={{ once: true, margin: "-80px" }}
        transition={{ duration: 0.8, ease: EASE }}
        className={`flex justify-center ${invertida ? "md:order-1" : ""}`}
      >
        {telefono}
      </motion.div>
    </div>
  );
}

export function Pantallas() {
  const [semitonos, setSemitonos] = useState(0);

  return (
    <section id="pantallas" className="relative bg-fondo py-20 md:py-28 px-4 md:px-6 overflow-hidden">
      <div className="max-w-6xl mx-auto">
        <div className="text-center max-w-2xl mx-auto mb-16 md:mb-24">
          <span className="text-primary-claro text-xs font-semibold tracking-widest uppercase">En tu celular</span>
          <h2 className="mt-3 text-3xl sm:text-4xl md:text-5xl font-medium tracking-tight">
            Tu equipo ya vive en el celular.{" "}
            <span className="italic text-primary-claro">Unísono también.</span>
          </h2>
        </div>

        <div className="flex flex-col gap-24 md:gap-32">
          <Fila
            eyebrow="Actividades y setlists"
            titulo="Cada uno sabe qué canta, en qué tono y cuándo."
            texto="Armá la actividad, ordená las canciones y asigná quién dirige cada una. El equipo recibe el aviso en el momento."
            puntos={[
              "Setlist ordenado con tono y voz por canción",
              "Notificaciones de actividad, setlist y asignación",
              "Duplicá actividades para no empezar de cero",
            ]}
            telefono={
              <Telefono etiqueta="Pantalla de una actividad con su setlist y una notificación de asignación">
                <PantallaSetlist />
              </Telefono>
            }
          />
          <Fila
            invertida
            eyebrow="Letra y acordes"
            titulo="Cambiá el tono con un toque. Probalo en el celular."
            texto="Las canciones se guardan en formato ChordPro, así que los acordes se transponen solos. Los cantantes ven solo la letra; los músicos, letra y acordes."
            puntos={[
              "Transposición instantánea de toda la canción",
              "Importá letra y acordes desde lacuerda.net",
              "Lo ya descargado se puede leer sin internet",
            ]}
            telefono={
              <Telefono etiqueta="Hoja de acordes de una canción con botones para subir y bajar el tono">
                <PantallaTransponer semitonos={semitonos} setSemitonos={setSemitonos} />
              </Telefono>
            }
          />
          <Fila
            eyebrow="Modo en vivo"
            titulo="El líder avanza. Todo el equipo lo sigue."
            texto="Durante el servicio, el líder marca la canción y la sección, y aparecen en el celular de cada músico y cantante al mismo tiempo."
            puntos={[
              "Canción y sección activa sincronizadas",
              "Vista de escenario según tu rol",
              "Notas y ejercicios de práctica para el ensayo",
            ]}
            telefono={
              <Telefono etiqueta="Modo en vivo mostrando la sección que está sonando y cuántos están conectados">
                <PantallaEnVivo />
              </Telefono>
            }
          />
        </div>
      </div>
    </section>
  );
}
