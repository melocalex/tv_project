<p align="center">
  <img src="docs/assets/opensofa_hero.png" alt="OpenSofa — Tux relaxando no sofá com controle da TV" width="100%" />
</p>

<p align="center">
  <a href="README.md">🇺🇸 English</a> &nbsp;·&nbsp;
  <a href="README.pt-BR.md"><b>🇧🇷 Português (BR)</b></a> &nbsp;·&nbsp;
  <a href="README.es.md">🇪🇸 Español</a> &nbsp;·&nbsp;
  <a href="README.fr.md">🇫🇷 Français</a> &nbsp;·&nbsp;
  <a href="README.de.md">🇩🇪 Deutsch</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/licen%C3%A7a-MIT-00d8ff?style=flat-square" alt="Licença MIT" />
  <img src="https://img.shields.io/badge/Roku-BrighterScript-8b5cf6?style=flat-square" alt="Roku BrighterScript" />
  <img src="https://img.shields.io/badge/pacote-1.1%20MB-10b981?style=flat-square" alt="Pacote 1.1 MB" />
  <img src="https://img.shields.io/badge/idiomas-5-f59e0b?style=flat-square" alt="5 Idiomas" />
  <img src="https://img.shields.io/badge/an%C3%BAncios-ZERO-f43f5e?style=flat-square" alt="Sem anúncios" />
</p>

---

**Conheça o OpenSofa** — um player **M3U e Xtream Codes** gratuito, de código aberto e sem anúncios para TVs Roku.  
Feito em **BrighterScript + SceneGraph**, otimizado para TVs de 512 MB e listas gigantes — estrelado por um pinguim bem tranquilo que se recusa a pagar R\$ 100 só para abrir a própria playlist.

> **Aviso (BYOC):** O OpenSofa é **apenas** um player de mídia. Ele **não** inclui, hospeda, vende nem indica canais, filmes, séries ou assinaturas. Use sua própria lista M3U/M3U8 legal ou conta Xtream Codes.

---

## O que vem no sofá

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/assets/tux_popcorn.png" alt="Tux comendo pipoca no sofá" width="100%" /><br/>
      <b>Filmes, Séries, Música e Catch-up</b><br/>
      • <b>Xtream + M3U/M3U8 + múltiplos servidores</b> numa grade só<br/>
      • <b>TMDB opcional</b> (com seu próprio token gratuito)<br/>
      • <b>Continuar assistindo e próximo episódio automático</b><br/>
      • <b>Modo Grade e Lista</b> com sinopse, ano, nota e filtro por diretor<br/>
      • <b>Ordenação e Aleatório</b>: A–Z, Z–A, recentes, ano, nota e Surpreenda-me<br/>
      • <b>Aba Música / Rádio</b> + tela escura só áudio<br/>
      • <b>Catch-up M3U e Xtream</b> (<code>shift</code>, <code>append</code>, <code>default</code>, <code>flussonic</code>) + dia anterior no guia
    </td>
    <td width="50%" valign="top">
      <img src="docs/assets/tux_phone.png" alt="Tux transmitindo do celular" width="100%" /><br/>
      <b>Celular e Controle Remoto</b><br/>
      • <b>Pareamento com QR Code (6 dígitos)</b> sem digitar URL no controle<br/>
      • <b>Companion mobile</b>: troca perfis, navega em Filmes/Séries/Canais/Música e envia direto pra TV<br/>
      • <b>Sessão autenticada</b> (<code>X-Companion-Token</code>), expira em 5 min e apaga na leitura<br/>
      • <b>Teste de servidor inline</b> + perfil salvo localmente (opt-in)<br/>
      • <b>Configuração HTTP local opcional</b> e upload <code>.m3u</code>/<code>.m3u8</code> (até 100 MB, atrás de <code>bs_const=LOCAL_SETUP=false</code> — veja <a href="docs/LOCAL_SETUP.md">docs/LOCAL_SETUP.md</a>)
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/assets/tux_sleep.png" alt="Tux dormindo no sofá" width="100%" /><br/>
      <b>Conforto e Segurança na Sala</b><br/>
      • <b>Recuperação inteligente</b>: erros explicados, fallback <code>.m3u8</code> ↔ <code>.ts</code> (máx. 4 tentativas), reinício de canal travado (25 s), debounce de 3 s e reset só após 2 min contínuos<br/>
      • <b>EPG automático no cabeçalho</b> (<code>url-tvg</code> / <code>x-tvg-url</code>, limite de 4 MB, rejeita gzip)<br/>
      • <b>Busca no guia carregado</b>: passado/ao vivo/em breve sem baixar dados extras (respeita controle parental)<br/>
      • <b>Margens de overscan</b> (0 / 16 / 28 / 40 px — vídeo em tela cheia intacto)<br/>
      • <b>Perfis (até 4)</b> + <b>PIN parental</b> (categorias +18 ocultas por padrão)<br/>
      • <b>Fotos da NASA e Modo Ambiente</b> sem chave de API
    </td>
    <td width="50%" valign="top">
      <img src="docs/assets/tux_builder.png" alt="Tux programando em BrighterScript" width="100%" /><br/>
      <b>Por Baixo dos Panos</b><br/>
      • <b>100% BrighterScript (<code>.bs</code>)</b> com namespaces, classes, herança, enums, interfaces, <code>??</code>, <code>?.</code> e template strings<br/>
      • <b>Plugin <code>libretv-guard</code></b> (<code>LTV001</code>–<code>LTV003</code>) protegendo a thread de render e bloqueando listas privadas<br/>
      • <b>Super leve</b>: pacote de <b>1,1 MB</b> e <b>225 testes passando</b> no <code>brs-cli</code><br/>
      • <b>Código aberto (MIT)</b> — contribuições, traduções e testes em TV real são super bem-vindos!
    </td>
  </tr>
</table>

---

## Como rodar

```bash
swift tools/render_flat_opensofa.swift images   # recria ícones e splashes 2D
./tests/run.sh                                  # checagem estática + 225 testes
./scripts/package.sh                            # gera dist/LibreTV.zip (~1.1 MB)
./scripts/simulator.sh                          # simulador no navegador com mouse
ROKU_IP=192.168.1.50 ./scripts/install.sh       # sideload em TV Roku
```

> **Nota honesta:** Testes unitários e simulador não provam reprodução de vídeo, memória em 512 MB nem aprovação na loja da Roku. Teste em TV real antes de publicar (`docs/ROKU_STORE_CHECKLIST.md`).

> *Eu sinto falta da minha avó. · Jesus Cristo é o Senhor.*

Licença: **[MIT](LICENSE)** · Repositório: `github.com/melocalex/tv_project`
