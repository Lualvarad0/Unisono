import { motion } from "framer-motion";
import { ArrowRight, Smartphone } from "lucide-react";
import { QRCodeSVG } from "qrcode.react";
import { useLatestRelease } from "../hooks/useLatestRelease";

/* El QR apunta a la página de la última versión (URL estable), no al
   .apk directo — así el código impreso o en captura no se vence. */
const URL_QR = "https://github.com/Lualvarad0/Unisono/releases/latest";

export function Descargar() {
  const release = useLatestRelease();

  return (
    <section id="descargar" className="bg-fondo py-20 md:py-28 px-4">
      <motion.div
        initial={{ opacity: 0, y: 24 }}
        whileInView={{ opacity: 1, y: 0 }}
        viewport={{ once: true, margin: "-80px" }}
        transition={{ duration: 0.6, ease: [0.22, 1, 0.36, 1] }}
        className="relative max-w-5xl mx-auto overflow-hidden rounded-[2rem] bg-superficie px-6 py-14 md:p-16"
      >
        <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_20%_0%,rgba(47,111,237,0.35),transparent_55%)] pointer-events-none" />
        <div className="noise-overlay absolute inset-0 opacity-[0.04] mix-blend-overlay pointer-events-none" />

        <div className="relative grid md:grid-cols-[1.4fr_1fr] gap-10 items-center">
          <div className="text-center md:text-left">
            <h2 className="text-3xl sm:text-4xl md:text-5xl font-medium tracking-tight leading-tight">
              Prepará tu próximo servicio <span className="italic text-primary-claro">con Unísono.</span>
            </h2>
            <p className="mt-4 text-texto-tenue">Gratis, para Android. Creá tu equipo y compartí el código.</p>
            <div className="mt-8 flex flex-col sm:flex-row items-center gap-3 justify-center md:justify-start">
              <a
                href={release.apkUrl}
                target="_blank"
                rel="noopener"
                className="group inline-flex items-center gap-2 bg-primary hover:gap-3 transition-all rounded-full pl-5 pr-1.5 py-1.5"
              >
                <span className="text-black font-medium">Descargar para Android</span>
                <span className="bg-black rounded-full w-10 h-10 flex items-center justify-center transition-transform group-hover:scale-110">
                  <ArrowRight size={16} className="text-white" />
                </span>
              </a>
              <a href="#instalar" className="text-sm text-texto-tenue hover:text-texto transition-colors">
                ¿Cómo se instala?
              </a>
            </div>
            <p className="mt-3 text-[11px] text-texto-tenue">{release.label}</p>
          </div>

          {/* QR solo en pantallas grandes: desde el celular ya está el botón */}
          <div className="hidden md:flex flex-col items-center gap-4">
            <div className="bg-white rounded-2xl p-4 shadow-[0_20px_60px_-20px_rgba(47,111,237,0.6)]">
              <QRCodeSVG value={URL_QR} size={168} fgColor="#0b0b0f" level="M" />
            </div>
            <p className="flex items-center gap-2 text-xs text-texto-tenue text-center max-w-[200px]">
              <Smartphone size={14} className="flex-shrink-0" />
              Escaneá con la cámara de tu celular para descargarla
            </p>
          </div>
        </div>
      </motion.div>
    </section>
  );
}
