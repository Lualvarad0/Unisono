import { motion } from "framer-motion";
import { Check, GitFork, Heart } from "lucide-react";

const INCLUYE = [
  "Todas las funciones, sin versión premium",
  "Sin planes por cantidad de integrantes",
  "Sin anuncios",
  "Código abierto con licencia MIT",
];

const COMPARACION = [
  { item: "Precio", unisono: "Gratis", otras: "Suscripción mensual" },
  { item: "Integrantes", unisono: "Sin planes por tamaño", otras: "Pagás más si el equipo crece" },
  { item: "Código", unisono: "Abierto en GitHub", otras: "Cerrado" },
];

export function Gratis() {
  return (
    <section id="gratis" className="bg-fondo py-20 md:py-28 px-4">
      <div className="max-w-5xl mx-auto">
        <div className="text-center max-w-2xl mx-auto mb-12">
          <span className="text-primary-claro text-xs font-semibold tracking-widest uppercase">Precio</span>
          <h2 className="mt-3 text-3xl sm:text-4xl md:text-5xl font-medium tracking-tight">
            Gratis. <span className="italic text-primary-claro">Para cualquier iglesia.</span>
          </h2>
          <p className="mt-4 text-texto-tenue">
            Unísono nació para servir a los equipos de alabanza, no para cobrarles por cantidad de
            músicos.
          </p>
        </div>

        <div className="grid md:grid-cols-5 gap-4">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, margin: "-80px" }}
            transition={{ duration: 0.5 }}
            className="md:col-span-2 relative overflow-hidden rounded-2xl p-7 bg-gradient-to-br from-primary to-[#1b4fc4] text-white"
          >
            <div className="absolute -right-10 -bottom-10 w-48 h-48 rounded-full bg-white/10 blur-2xl" />
            <p className="text-sm font-medium text-white/80">Unísono</p>
            <p className="mt-2 flex items-baseline gap-2">
              <span className="text-6xl font-semibold tracking-tight">$0</span>
              <span className="text-white/80">/ siempre</span>
            </p>
            <ul className="mt-6 flex flex-col gap-2.5">
              {INCLUYE.map((i) => (
                <li key={i} className="flex items-start gap-2 text-sm">
                  <Check size={16} className="mt-0.5 flex-shrink-0" /> {i}
                </li>
              ))}
            </ul>
            <a
              href="#descargar"
              className="relative mt-8 inline-flex w-full justify-center rounded-full bg-white text-[#1b4fc4] font-semibold text-sm py-3 hover:bg-white/90 transition-colors"
            >
              Descargar gratis
            </a>
          </motion.div>

          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, margin: "-80px" }}
            transition={{ duration: 0.5, delay: 0.1 }}
            className="md:col-span-3 bg-superficie rounded-2xl p-7 flex flex-col"
          >
            <h3 className="font-semibold">Frente a las apps de pago</h3>
            <div className="mt-5 text-sm divide-y divide-borde">
              <div className="grid grid-cols-3 pb-2 text-xs text-texto-tenue">
                <span />
                <span className="text-primary-claro font-semibold">Unísono</span>
                <span>Típicas de pago</span>
              </div>
              {COMPARACION.map((c) => (
                <div key={c.item} className="grid grid-cols-3 py-3 gap-2">
                  <span className="text-texto-tenue">{c.item}</span>
                  <span className="font-medium">{c.unisono}</span>
                  <span className="text-texto-tenue">{c.otras}</span>
                </div>
              ))}
            </div>
            <div className="mt-auto pt-6 grid sm:grid-cols-2 gap-3">
              <a
                href="https://github.com/Lualvarad0/Unisono"
                target="_blank"
                rel="noopener"
                className="flex items-start gap-3 rounded-xl bg-superficie-2 p-4 hover:ring-1 hover:ring-borde transition"
              >
                <GitFork size={18} className="text-primary-claro flex-shrink-0" />
                <span className="text-xs text-texto-tenue">
                  <span className="block text-sm text-texto font-medium mb-0.5">Mirá el código</span>
                  Revisá cómo funciona o proponé mejoras.
                </span>
              </a>
              <a
                href="#reportar"
                className="flex items-start gap-3 rounded-xl bg-superficie-2 p-4 hover:ring-1 hover:ring-borde transition"
              >
                <Heart size={18} className="text-primary-claro flex-shrink-0" />
                <span className="text-xs text-texto-tenue">
                  <span className="block text-sm text-texto font-medium mb-0.5">Ayudá a mejorarla</span>
                  Contanos las fallas que encuentres.
                </span>
              </a>
            </div>
          </motion.div>
        </div>
      </div>
    </section>
  );
}
