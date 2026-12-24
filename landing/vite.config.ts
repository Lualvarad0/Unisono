import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { defineConfig, type Plugin } from 'vite'

// Solo se permite cargar código propio y hablar con los servicios que usa
// la página. Va como <meta> y solo en el build: en desarrollo, Vite
// necesita scripts en línea. `style-src` admite estilos en línea por
// framer-motion.
const CSP = [
  "default-src 'none'",
  "script-src 'self'",
  "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
  "font-src https://fonts.gstatic.com",
  "img-src 'self' data: blob:",
  "connect-src https://firestore.googleapis.com https://firebasestorage.googleapis.com https://api.github.com",
  "base-uri 'none'",
  "form-action 'none'",
].join('; ')

const politicaDeContenido: Plugin = {
  name: 'politica-de-contenido',
  apply: 'build',
  transformIndexHtml: () => [
    {
      tag: 'meta',
      attrs: { 'http-equiv': 'Content-Security-Policy', content: CSP },
      injectTo: 'head-prepend',
    },
  ],
}

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), tailwindcss(), politicaDeContenido],
  build: {
    outDir: 'dist',
  },
})
