import { AnimatePresence, motion } from "framer-motion";
import { Plus } from "lucide-react";
import { useState } from "react";

/* Respuestas alineadas con el estado real descrito en el README —
   en especial lo de "sin internet", que todavía es parcial. */
const PREGUNTAS = [
  {
    p: "¿Cuánto cuesta?",
    r: "Nada. Unísono es gratis, sin versión premium ni planes según el tamaño del equipo. El código es abierto con licencia MIT.",
  },
  {
    p: "¿Hay versión para iPhone?",
    r: "Todavía no. Por ahora solo está para Android. El proyecto ya tiene la base para iOS, pero falta probarla y publicarla.",
  },
  {
    p: "¿Por qué no está en Google Play?",
    r: "Todavía no la publicamos en la tienda. Mientras tanto, el instalador (APK) se descarga directo desde GitHub, y las versiones nuevas se instalan encima sin perder tus datos.",
  },
  {
    p: "¿Funciona sin internet?",
    r: "En parte. Las canciones y setlists que ya se descargaron en tu celular se pueden leer sin conexión. El modo en vivo hoy necesita internet; la sincronización entre celulares cercanos sin conexión está en desarrollo.",
  },
  {
    p: "¿Quién puede ver las canciones de mi equipo?",
    r: "Solo los integrantes de tu equipo. Cada equipo tiene su propio espacio separado del resto, y para unirse hace falta el código de acceso.",
  },
  {
    p: "¿Tengo que cargar todas las canciones a mano?",
    r: "No necesariamente. Podés importar letra y acordes desde una página de lacuerda.net y revisarla antes de guardar, o escribirlas en formato ChordPro.",
  },
  {
    p: "¿Los cantantes ven los acordes?",
    r: "No. La vista de escenario cambia según el rol: los cantantes ven solo la letra y los músicos ven letra y acordes. Una misma persona puede tener más de un rol.",
  },
];

function Pregunta({ p, r, abierta, alternar }: { p: string; r: string; abierta: boolean; alternar: () => void }) {
  return (
    <div className="border-b border-borde">
      <button
        onClick={alternar}
        aria-expanded={abierta}
        className="w-full flex items-center justify-between gap-4 py-5 text-left"
      >
        <span className="font-medium text-texto">{p}</span>
        <span
          className={`w-8 h-8 rounded-full bg-superficie-2 flex items-center justify-center flex-shrink-0 transition-transform duration-300 ${
            abierta ? "rotate-45" : ""
          }`}
        >
          <Plus size={16} className="text-primary-claro" />
        </span>
      </button>
      <AnimatePresence initial={false}>
        {abierta && (
          <motion.div
            initial={{ height: 0, opacity: 0 }}
            animate={{ height: "auto", opacity: 1 }}
            exit={{ height: 0, opacity: 0 }}
            transition={{ duration: 0.3, ease: [0.22, 1, 0.36, 1] }}
            className="overflow-hidden"
          >
            <p className="pb-5 pr-12 text-sm text-texto-tenue leading-relaxed">{r}</p>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}

export function Preguntas() {
  const [abierta, setAbierta] = useState<number | null>(0);

  return (
    <section id="preguntas" className="bg-fondo py-20 md:py-28 px-4">
      <div className="max-w-5xl mx-auto grid md:grid-cols-[1fr_1.6fr] gap-10 md:gap-16">
        <div>
          <span className="text-primary-claro text-xs font-semibold tracking-widest uppercase">
            Preguntas frecuentes
          </span>
          <h2 className="mt-3 text-3xl sm:text-4xl font-medium tracking-tight">Lo que los líderes preguntan</h2>
          <p className="mt-4 text-sm text-texto-tenue">
            ¿No encontrás tu respuesta?{" "}
            <a href="#reportar" className="text-primary-claro hover:underline">
              Escribinos
            </a>
            .
          </p>
        </div>
        <div className="border-t border-borde">
          {PREGUNTAS.map((q, i) => (
            <Pregunta
              key={q.p}
              p={q.p}
              r={q.r}
              abierta={abierta === i}
              alternar={() => setAbierta(abierta === i ? null : i)}
            />
          ))}
        </div>
      </div>
    </section>
  );
}
