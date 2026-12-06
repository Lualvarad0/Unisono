import { MotionConfig } from "framer-motion";
import { NavFija } from "./components/NavFija";
import { Hero } from "./sections/Hero";
import { About } from "./sections/About";
import { Features } from "./sections/Features";
import { Pantallas } from "./sections/Pantallas";
import { Gratis } from "./sections/Gratis";
import { Preguntas } from "./sections/Preguntas";
import { Descargar } from "./sections/Descargar";
import { Instalar } from "./sections/Instalar";
import { ReportarFalla } from "./sections/ReportarFalla";
import { Footer } from "./sections/Footer";

export default function App() {
  return (
    <MotionConfig reducedMotion="user">
      <NavFija />
      <Hero />
      <About />
      <Features />
      <Pantallas />
      <Gratis />
      <Preguntas />
      <Descargar />
      <Instalar />
      <ReportarFalla />
      <Footer />
    </MotionConfig>
  );
}
