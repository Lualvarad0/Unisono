import { AnimatePresence, motion } from "framer-motion";
import { ArrowDown } from "lucide-react";
import { useEffect, useState } from "react";

const LINKS = [
  { label: "Funciones", href: "#funciones" },
  { label: "En el celular", href: "#pantallas" },
  { label: "Gratis", href: "#gratis" },
  { label: "Preguntas", href: "#preguntas" },
];

/**
 * Menú que aparece fijo arriba una vez que se deja atrás el hero — el
 * hero ya tiene su propio menú, así que este solo se muestra cuando ese
 * deja de verse. Siempre con el botón de descarga a mano.
 */
export function NavFija() {
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    const revisar = () => setVisible(window.scrollY > window.innerHeight * 0.85);
    revisar();
    window.addEventListener("scroll", revisar, { passive: true });
    return () => window.removeEventListener("scroll", revisar);
  }, []);

  return (
    <AnimatePresence>
      {visible && (
        <motion.nav
          initial={{ y: -64, opacity: 0 }}
          animate={{ y: 0, opacity: 1 }}
          exit={{ y: -64, opacity: 0 }}
          transition={{ duration: 0.35, ease: [0.16, 1, 0.3, 1] }}
          className="fixed top-3 inset-x-0 z-50 px-3"
        >
          <div className="max-w-4xl mx-auto flex items-center gap-3 sm:gap-6 bg-black/80 backdrop-blur-md border border-borde rounded-full pl-3 pr-1.5 py-1.5">
            <a href="#" className="flex items-center gap-2 flex-shrink-0" aria-label="Volver arriba">
              <img src="/icono.png" alt="" className="w-6 h-6 rounded-md" />
              <span className="text-sm font-semibold text-texto">Unísono</span>
            </a>
            <div className="flex-1 hidden sm:flex items-center justify-center gap-6">
              {LINKS.map((l) => (
                <a
                  key={l.href}
                  href={l.href}
                  className="text-[11px] sm:text-sm text-texto-tenue hover:text-texto transition-colors whitespace-nowrap"
                >
                  {l.label}
                </a>
              ))}
            </div>
            <a
              href="#descargar"
              className="ml-auto sm:ml-0 flex-shrink-0 inline-flex items-center gap-1.5 bg-primary hover:bg-primary-claro transition-colors rounded-full px-3 sm:px-4 py-1.5 text-black text-xs sm:text-sm font-medium"
            >
              Descargar <ArrowDown size={14} />
            </a>
          </div>
        </motion.nav>
      )}
    </AnimatePresence>
  );
}
