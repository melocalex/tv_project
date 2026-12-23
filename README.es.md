<p align="center">
  <img src="docs/assets/opensofa_hero.png" alt="OpenSofa — Tux descansando en el sofá con el control" width="100%" />
</p>

<p align="center">
  <a href="README.md">🇺🇸 English</a> &nbsp;·&nbsp;
  <a href="README.pt-BR.md">🇧🇷 Português (BR)</a> &nbsp;·&nbsp;
  <a href="README.es.md"><b>🇪🇸 Español</b></a> &nbsp;·&nbsp;
  <a href="README.fr.md">🇫🇷 Français</a> &nbsp;·&nbsp;
  <a href="README.de.md">🇩🇪 Deutsch</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/licencia-MIT-00d8ff?style=flat-square" alt="Licencia MIT" />
  <img src="https://img.shields.io/badge/Roku-BrighterScript-8b5cf6?style=flat-square" alt="Roku BrighterScript" />
  <img src="https://img.shields.io/badge/paquete-1.1%20MB-10b981?style=flat-square" alt="Paquete 1.1 MB" />
  <img src="https://img.shields.io/badge/idiomas-5-f59e0b?style=flat-square" alt="5 Idiomas" />
  <img src="https://img.shields.io/badge/anuncios-CERO-f43f5e?style=flat-square" alt="Cero anuncios" />
</p>

---

**Conoce OpenSofa** — un reproductor **M3U y Xtream Codes** gratuito, de código abierto y sin anuncios para Roku TV.  
Hecho con **BrighterScript + SceneGraph**, optimizado para televisores de 512 MB y listas enormes, protagonizado por un pingüino muy relajado que no piensa pagar por abrir su propia lista.

> **Aviso (BYOC):** OpenSofa es **solo** un reproductor multimedia. **No** incluye, aloja ni vende canales, películas, series o suscripciones. Usa tu propia lista legal.

---

## Todo lo que trae OpenSofa

- 🍿 **Películas, Series, Música y Catch-up:** Xtream + M3U/M3U8 combinados, enriquecimiento TMDB opcional, Continuar viendo, siguiente episodio automático, vista cuadrícula/lista, filtros adaptativos, modo aleatorio y **catch-up M3U/Xtream** (`shift`, `append`, `default`, `flussonic`) + día anterior en la guía.
- 📱 **Compañero móvil y control remoto:** código QR de 6 dígitos (Cloudflare Worker que borra credenciales al leerlas), cambio de perfiles, navegación de catálogo y envío directo a la TV. También incluye **configuración local HTTP** opcional y subida de `.m3u`/`.m3u8` (detrás de `bs_const=LOCAL_SETUP=false`, ver [`docs/LOCAL_SETUP.md`](docs/LOCAL_SETUP.md)).
- 🛟 **Reproducción resistente:** errores explicados en tu idioma, cambio automático `.m3u8` ↔ `.ts` (máx. 4 intentos), reinicio de canales congelados (25 s), debounce de 3 s y reset tras 2 min estables.
- 📺 **Guía EPG inteligente:** lee `url-tvg` / `x-tvg-url` del encabezado (límite 4 MB, omite gzip), búsqueda en programas ya cargados (pasado/en vivo/próximo, filtro parental).
- 🌙 **Comodidad:** márgenes de overscan (0 / 16 / 28 / 40 px), hasta 4 perfiles, control parental con PIN, temporizador, pantalla oscura solo audio, fotos de la NASA y modo ambiente.
- 🧑‍💻 **BrighterScript + MIT:** namespaces, classes, enums, plugin `libretv-guard`, paquete de **1.1 MB** y **225 pruebas unitarias**.

```bash
./tests/run.sh && ./scripts/package.sh && ./scripts/simulator.sh
```

> *Extraño a mi abuela. · Jesucristo es el Señor.*

Licencia: **[MIT](LICENSE)** · Pruebas en TV física siguen pendientes antes de la tienda Roku.
