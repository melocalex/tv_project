/**
 * Custom BrighterScript compiler plugin for LibreTV.
 * Enforces AGENTS.md architectural invariants at compile time before sideloading:
 *   - LTV001: MainScene.xml must never import Net.bs / Net.brs (render-thread crash).
 *   - LTV002: Render-safe source modules (Store, M3U, Text, I18n, Settings, Xmltv, Types, Models)
 *             must never import Net.bs.
 *   - LTV003: Private data files (config/playlist.json, playlists/amostra.m3u) must never enter
 *             the compiled program.
 */
const path = require("path");

const RENDER_SAFE_MODULES = new Set([
  "store.bs",
  "m3u.bs",
  "text.bs",
  "i18n.bs",
  "settings.bs",
  "xmltv.bs",
  "types.bs",
  "models.bs",
  "playback.bs",
  "localsetup.bs",
]);

const FORBIDDEN_PRIVATE_PATHS = [
  "config/playlist.json",
  "playlists/amostra.m3u",
];

module.exports = function libreTvGuardPlugin() {
  return {
    name: "libretv-guard",
    afterProgramValidate(program) {
      let mainSceneChecked = false;
      for (const file of Object.values(program.files)) {
        const pkgPath = (file.pkgPath || "").replace(/\\/g, "/").toLowerCase();
        const base = path.basename(pkgPath);

        // LTV003: Block private playlists / credentials from ever entering the build graph
        for (const forbidden of FORBIDDEN_PRIVATE_PATHS) {
          if (pkgPath.endsWith(`/${forbidden}`) || pkgPath === forbidden) {
            program.addDiagnostics([
              {
                file,
                code: "LTV003",
                severity: 1, // Error
                message: `Private file must never be bundled in LibreTV (${file.pkgPath}).`,
                range: { start: { line: 0, character: 0 }, end: { line: 0, character: 10 } },
              },
            ]);
          }
        }

        // LTV001: Verify MainScene.xml never pulls in Net.bs / Net.brs
        if (base === "mainscene.xml" && typeof file.getAllDependencies === "function") {
          mainSceneChecked = true;
          const deps = file.getAllDependencies();
          for (const dep of deps) {
            if (dep.toLowerCase().endsWith("/net.bs") || dep.toLowerCase().endsWith("/net.brs")) {
              program.addDiagnostics([
                {
                  file,
                  code: "LTV001",
                  severity: 1, // Error
                  message: `MainScene.xml must never depend on Net.bs (${dep}): roUrlTransfer/roFileSystem crash on the render thread.`,
                  range: { start: { line: 0, character: 0 }, end: { line: 0, character: 10 } },
                },
              ]);
            }
          }
        }

        // LTV002: Render-safe modules must never import Net.bs
        if (RENDER_SAFE_MODULES.has(base) && Array.isArray(file.ownScriptImports)) {
          for (const imp of file.ownScriptImports) {
            const uri = (imp.pkgPath || "").toLowerCase();
            if (uri.endsWith("/net.bs") || uri.endsWith("/net.brs")) {
              program.addDiagnostics([
                {
                  file,
                  code: "LTV002",
                  severity: 1,
                  message: `Render-safe module ${base} must not import Net.bs (${imp.pkgPath}).`,
                  range: imp.filePathRange || { start: { line: 0, character: 0 }, end: { line: 0, character: 10 } },
                },
              ]);
            }
          }
        }
      }
      if (mainSceneChecked) {
        console.log("[libretv-guard] validated MainScene.xml render-thread isolation");
      }
    },
  };
};
