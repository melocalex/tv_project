<p align="center">
  <img src="docs/assets/opensofa_hero.png" alt="OpenSofa — Tux détendu sur le canapé" width="100%" />
</p>

<p align="center">
  <a href="README.md">🇺🇸 English</a> &nbsp;·&nbsp;
  <a href="README.pt-BR.md">🇧🇷 Português (BR)</a> &nbsp;·&nbsp;
  <a href="README.es.md">🇪🇸 Español</a> &nbsp;·&nbsp;
  <a href="README.fr.md"><b>🇫🇷 Français</b></a> &nbsp;·&nbsp;
  <a href="README.de.md">🇩🇪 Deutsch</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/licence-MIT-00d8ff?style=flat-square" alt="Licence MIT" />
  <img src="https://img.shields.io/badge/Roku-BrighterScript-8b5cf6?style=flat-square" alt="Roku BrighterScript" />
  <img src="https://img.shields.io/badge/paquet-1.1%20MB-10b981?style=flat-square" alt="Paquet 1.1 MB" />
  <img src="https://img.shields.io/badge/langues-5-f59e0b?style=flat-square" alt="5 Langues" />
  <img src="https://img.shields.io/badge/pubs-Z%C3%89RO-f43f5e?style=flat-square" alt="Zéro pub" />
</p>

---

**Découvrez OpenSofa** — un lecteur **M3U & Xtream Codes** gratuit, open source et sans publicité pour Roku TV.  
Développé en **BrighterScript + SceneGraph**, conçu pour les TV Roku 512 Mo et les grands catalogues.

> **Avis (BYOC) :** OpenSofa est uniquement un lecteur multimédia. Il ne fournit, n'héberge ni ne vend aucune chaîne ou vidéo.

## Fonctionnalités principales

- 🍿 **Films, Séries, Musique & Rattrapage :** fusion Xtream + M3U/M3U8, TMDB optionnel, Reprise & épisode suivant auto, mode grille/liste, tri/aléatoire et **catch-up M3U/Xtream** (`shift`, `append`, `default`, `flussonic`) + jour précédent dans le guide.
- 📱 **Compagnon mobile :** QR code à 6 chiffres (Worker Cloudflare supprimé à la lecture), profils, navigation catalogue et télécommande. Configuration HTTP locale optionnelle + upload `.m3u`/`.m3u8` derrière `bs_const=LOCAL_SETUP=false` ([`docs/LOCAL_SETUP.md`](docs/LOCAL_SETUP.md)).
- 🛟 **Lecture fiable :** erreurs expliquées en 5 langues, bascule `.m3u8` ↔ `.ts` (4 essais max), reprise de flux figé (25 s), debounce 3 s, reset après 2 min stables.
- 📺 **Guide EPG :** `url-tvg` / `x-tvg-url` (limite 4 Mo, gzip ignoré), recherche dans le guide déjà chargé (passé/direct/à venir, filtre parental).
- 🌙 **Confort :** marges d'overscan, jusqu'à 4 profils, contrôle parental PIN, minuterie, mode écran noir audio, photos NASA et mode Ambiance.
- 🧑‍💻 **BrighterScript + MIT :** plugin `libretv-guard`, paquet **1,1 Mo** et **249 tests unitaires**.

```bash
./tests/run.sh && ./scripts/package.sh && ./scripts/simulator.sh
```

> *Ma grand-mère me manque. · Jésus-Christ est le Seigneur.*

Licence : **[MIT](LICENSE)** · Tests sur Roku physique encore à faire avant publication store.
