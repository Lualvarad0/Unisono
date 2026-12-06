const REPO = "https://github.com/Lualvarad0/Unisono";
const ANIO = new Date().getFullYear();

const COLUMNAS = [
  {
    titulo: "Producto",
    links: [
      { label: "Funciones", href: "#funciones" },
      { label: "En el celular", href: "#pantallas" },
      { label: "Precio", href: "#gratis" },
      { label: "Preguntas frecuentes", href: "#preguntas" },
    ],
  },
  {
    titulo: "Ayuda",
    links: [
      { label: "Cómo instalarla", href: "#instalar" },
      { label: "Reportar una falla", href: "#reportar" },
      { label: "Novedades por versión", href: `${REPO}/releases`, externo: true },
    ],
  },
  {
    titulo: "Código abierto",
    links: [
      { label: "Repositorio en GitHub", href: REPO, externo: true },
      { label: "Hoja de ruta", href: `${REPO}/issues`, externo: true },
      { label: "Licencia MIT", href: `${REPO}/blob/main/LICENSE`, externo: true },
    ],
  },
];

export function Footer() {
  return (
    <footer className="border-t border-borde pt-14 pb-8 px-4">
      <div className="max-w-6xl mx-auto">
        <div className="grid grid-cols-2 md:grid-cols-[1.5fr_1fr_1fr_1fr] gap-10">
          <div className="col-span-2 md:col-span-1">
            <div className="flex items-center gap-2">
              <img src="/icono.png" alt="" className="w-7 h-7 rounded-lg" />
              <span className="font-semibold">Unísono</span>
            </div>
            <p className="mt-3 text-sm text-texto-tenue max-w-xs">
              Letra, acordes y setlists para equipos de alabanza. Gratis y de código abierto.
            </p>
            <a
              href="#descargar"
              className="mt-5 inline-flex rounded-full bg-primary hover:bg-primary-claro transition-colors px-4 py-2 text-sm font-medium text-black"
            >
              Descargar para Android
            </a>
          </div>
          {COLUMNAS.map((col) => (
            <div key={col.titulo}>
              <h3 className="text-xs font-semibold uppercase tracking-widest text-texto-tenue">{col.titulo}</h3>
              <ul className="mt-4 flex flex-col gap-2.5">
                {col.links.map((l) => (
                  <li key={l.label}>
                    <a
                      href={l.href}
                      {...("externo" in l && l.externo ? { target: "_blank", rel: "noopener" } : {})}
                      className="text-sm text-texto-tenue hover:text-texto transition-colors"
                    >
                      {l.label}
                    </a>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </div>

        <div className="mt-12 pt-6 border-t border-borde flex flex-wrap items-center justify-between gap-3 text-xs text-texto-tenue">
          <p>© {ANIO} Unísono — hecha para equipos de alabanza.</p>
          <p>
            Desarrollado por{" "}
            <a
              href="https://www.alvarado-dev.com/"
              target="_blank"
              rel="noopener"
              className="text-primary-claro font-semibold hover:underline"
            >
              Cornerstone Develop
            </a>
          </p>
        </div>
      </div>
    </footer>
  );
}
