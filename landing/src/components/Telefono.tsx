import type { ReactNode } from "react";

/**
 * Marco de celular dibujado con CSS — sirve para mostrar maquetas de
 * pantallas de la app sin depender de capturas que se desactualizan con
 * cada versión. El contenido va adentro como hijos.
 */
export function Telefono({ children, etiqueta }: { children: ReactNode; etiqueta: string }) {
  return (
    <div
      role="img"
      aria-label={etiqueta}
      className="relative w-[260px] sm:w-[280px] aspect-[9/19] rounded-[2.6rem] bg-[#050507] p-2.5 shadow-[0_30px_80px_-20px_rgba(47,111,237,0.45)] ring-1 ring-white/10"
    >
      <div className="absolute top-4 left-1/2 -translate-x-1/2 w-20 h-5 rounded-full bg-black z-10" />
      <div className="relative h-full w-full rounded-[2.1rem] overflow-hidden bg-[#101015] text-texto">
        <div className="flex justify-between px-6 pt-3 text-[10px] text-texto-tenue font-medium">
          <span>9:41</span>
          <span>●●● 100%</span>
        </div>
        <div className="px-4 pt-6 pb-4 h-[calc(100%-1.75rem)] flex flex-col">{children}</div>
      </div>
    </div>
  );
}
