# Rascunhos — Comunidades Brasileiras (PT-BR)

Adapte com suas próprias palavras, poste em uma comunidade por vez e nunca peça upvotes nem use contas extras.

---

## 1. TabNews

> **Regras da comunidade (verificadas em 2026-12-23):**
> - Fonte: https://www.tabnews.com.br/faq e Termos de Uso.
> - Projetos open source e autorais são bem-vindos quando **agregam valor técnico real** (arquitetura, desafios, aprendizados, código).
> - Se o foco principal for apresentar o projeto (pitch), **coloque `Pitch:` no início do título**.
> - Proibido marketing puramente comercial ou spam/reposts seguidos.

**Título:**
```text
Pitch: OpenSofa — como construí um player IPTV open source para Roku TV em BrighterScript (512 MB RAM)
```

**Corpo:**
Sou o desenvolvedor do **OpenSofa**, um player de **lista M3U** e **Xtream Codes** gratuito, de código aberto (MIT) e sem anúncios para **Roku TV**.

`[SUA HISTÓRIA]`

Antes de tudo, transparência:
- É uma versão **beta (`v1.0.0-beta.1`)**.
- **Não vem com canais, filmes ou assinaturas** — cada pessoa traz a própria lista legal.
- Ainda **não está na loja da Roku**: a instalação hoje é via sideload (Modo Desenvolvedor, ~10 min).

### Decisões técnicas interessantes
1. **BrighterScript (`.bs`) + plugin próprio (`libretv-guard`):** migrei toda a base para BrighterScript (classes, namespaces, interfaces, enums, `??`, `?.`). O plugin trava o build caso alguém importe `Net.bs` na render thread (`roUrlTransfer`/`roFileSystem` causam crash no SceneGraph) ou deixe vazar lista privada.
2. **Pensando em TVs de 512 MB:** `ui_resolutions=hd`, carregamento preguiçoso por categoria, cache em `cachefs:/`, limite de **4 MB em streaming** ao baixar EPG do cabeçalho `url-tvg`/`x-tvg-url` (rejeitando gzip), e registro de `roAppMemoryMonitor` com fallback para modelos antigos.
3. **Recuperação de reprodução:** mensagens de erro traduzidas, fallback `.m3u8` ↔ `.ts` (máx. 4 tentativas), reinício de canal travado após 25 s de buffering, debounce de 3 s e reset só depois de 2 min contínuos.
4. **Pareamento pelo celular (opcional):** QR Code de 6 dígitos via Cloudflare Worker (KV expira em 5 min e apaga na primeira leitura). Para builds sideload existe também um servidor HTTP local opcional (`LOCAL_SETUP=false` por padrão) que aceita upload `.m3u`/`.m3u8` em chunks.
5. **Testes sem TV física:** 249 testes unitários rodando via `brs-cli` + simulador no navegador com proxy CORS local. (Ainda estou coletando testes em TVs reais antes de enviar à loja.)

Código e guia de instalação: https://github.com/melocalex/tv_project

**Pergunta para feedback:** Para quem já desenvolveu para Roku ou TVs com pouca RAM, vocês confiam mais em parsear XMLTV em streaming no próprio aparelho ou exigem EPG pré-processado/limitado antes?

---

## 2. r/brdev

> **Regras da comunidade (verificadas em 2026-12-23):**
> - A flair `Projetos` não permite autopromoção disfarçada nem spam para puxar tráfego — o post precisa focar em **arquitetura, decisões técnicas, dificuldades e código aberto**.
> - Confira a barra lateral atual do `r/brdev` antes de publicar.

**Flair:** `Projetos`

**Título:**
```text
Fiz um player M3U/Xtream open source para Roku TV em BrighterScript — lições lidando com 512 MB de RAM e SceneGraph
```

**Corpo:**
Fala pessoal! Sou o dev do **OpenSofa**, um projeto open source (MIT) que comecei para rodar listas legais M3U/M3U8 e Xtream Codes direto na Roku TV sem pagar app fechado e sem anúncios.

`[SUA HISTÓRIA]`

Aviso direto: está em **beta (`v1.0.0-beta.1`)**, **não inclui nenhum canal/conteúdo** e hoje instala apenas por **sideload** (Modo Desenvolvedor da Roku).

Queria compartilhar o que mais me deu trabalho na arquitetura da Roku:
- **Isolamento de threads no SceneGraph:** tocar `roUrlTransfer` ou `roFileSystem` na render thread mata o canal já no splash. Resolvi criando um plugin pro compilador BrighterScript (`tools/bsc-plugin-libretv-guard.js`) que quebra o build se um módulo seguro importar `Net.bs`.
- **Registry minúsculo:** o limite seguro que adotei foi 16 KB (a Roku documenta 32 KB comprimido por dev ID), então progresso, favoritos e perfis passam por compactação e trim automático.
- **Playlists gigantes em 512 MB:** baixar um M3U inteiro derruba TV de entrada; por Xtream dá para pedir uma categoria por vez e fazer cache em `cachefs:/` (que o OS pode limpar quando quiser).
- **249 testes fora da TV:** uso `bsc` + `brs-cli` para testar parsers, catch-up (`shift`/`append`/`default`/`flussonic`), fallback de formato e servidor HTTP local (`LocalSetup`).

Repositório para quem quiser revisar o código ou testar em TV física: https://github.com/melocalex/tv_project

**Pergunta:** Alguém aqui já submeteu canal com `rsg_version=1.3` na loja da Roku? Mudou algum comportamento de observer na prática?
