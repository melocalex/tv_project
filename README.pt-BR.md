<p align="center">
  <img src="docs/assets/opensofa_hero.png" alt="OpenSofa — Tux relaxando no sofá com controle da TV" width="760" />
</p>

<p align="center">
  <a href="README.md">🇺🇸 English</a> &nbsp;·&nbsp;
  <a href="README.pt-BR.md"><b>🇧🇷 Português (BR)</b></a> &nbsp;·&nbsp;
  <a href="README.es.md">🇪🇸 Español</a> &nbsp;·&nbsp;
  <a href="README.fr.md">🇫🇷 Français</a> &nbsp;·&nbsp;
  <a href="README.de.md">🇩🇪 Deutsch</a>
</p>

<h1 align="center">OpenSofa</h1>

<p align="center">
  Um player IPTV grátis e de código aberto para Roku TV — compatível com lista M3U e Xtream Codes, sem anúncios.
</p>

<p align="center">
  <img src="docs/images/pt-movies.png" alt="Grade de filmes do OpenSofa na Roku (títulos de domínio público e Blender Open Movies)" width="100%" />
</p>

<p align="center">
  <a href="../../releases/latest"><b>Baixar</b></a> &nbsp;·&nbsp;
  <a href="#instalar-em-3-passos"><b>Guia de instalação</b></a>
</p>

> **Sem canais inclusos:** o OpenSofa é apenas um player de mídia. Ele **não** inclui, hospeda, vende nem indica canais, filmes, séries ou assinaturas. Use sua própria lista M3U/M3U8 legal ou conta Xtream Codes.

## Cinco motivos para colocar no seu sofá

- **Grátis e sem anúncios** — código aberto (MIT), sem telas pagas e com contadores anônimos desligados por padrão.
- **Lista M3U e Xtream Codes** — junte vários servidores e listas em uma só interface com Canais, Filmes, Séries e Música.
- **Guia de TV (EPG) e catch-up** — lê links de guia direto do cabeçalho `#EXTM3U` (limite seguro de 4 MB), catch-up M3U/Xtream e busca no guia carregado.
- **Busca e Continuar assistindo** — ache títulos rápido, retome de onde parou e esconda categorias +18 com PIN parental.
- **Pareamento pelo celular com QR Code** — envie sua lista pelo navegador do celular com código de 6 dígitos sem digitar URL no controle.

<p align="center">
  <img src="docs/images/pt-live.png" alt="Lista de canais ao vivo do OpenSofa com prévia do guia EPG" width="49%" />
  <img src="docs/images/pt-movie-detail.png" alt="Tela de detalhes de filme no OpenSofa com sinopse, nota e botões" width="49%" />
</p>
<p align="center">
  <img src="docs/images/pt-search.png" alt="Tela de busca do OpenSofa com resultado" width="49%" />
  <img src="docs/images/pt-pairing.png" alt="Tela de pareamento pelo celular com código de 6 caracteres e QR Code" width="49%" />
</p>

<sub>Capturas feitas no simulador com nomes de canais inventados e filmes de domínio público / licença aberta (Blender Open Movies) — sem logos ou listas reais de provedores.</sub>

---

## Instalar em 3 passos

Para rodar IPTV na Roku TV hoje, o OpenSofa usa o [Modo Desenvolvedor oficial da Roku](https://developer.roku.com/dev/docs/developer-setup). Leva cerca de 10 minutos no mesmo Wi-Fi.

1. **Ative o Modo Desenvolvedor na Roku:** no controle remoto, aperte `Home` × 3, `Cima` × 2, `Direita`, `Esquerda`, `Direita`, `Esquerda`, `Direita`. Anote o endereço IP que aparece na tela, ative o instalador de desenvolvimento, aceite o termo e crie uma senha **que diferencia maiúsculas de minúsculas** (a TV vai reiniciar).
2. **Baixe o `OpenSofa.zip`:** abra [**Releases → Latest**](../../releases/latest) e baixe o arquivo `OpenSofa.zip`. **Não descompacte.**
3. **Envie e instale:** em um computador no mesmo Wi-Fi, abra `http://<ip-da-tv>` no navegador, entre com o usuário `rokudev` e a senha do passo 1, envie `OpenSofa.zip` e clique em **Install**.

Fique ligado nesses detalhes antes de instalar:
- **Safari no Mac** pode descompactar arquivos `.zip` automaticamente. Desative em *Safari → Ajustes → Geral → Abrir arquivos "seguros" após transferência*, ou use Chrome/Firefox.
- **Um app sideload por vez:** a Roku mantém apenas um app instalado fora da loja. Instalar o OpenSofa substitui o app sideload anterior.
- **Mesma versão:** se você reenviar um `.zip` com o mesmo número de versão, a Roku pode pedir para apagar o app antigo primeiro na página do instalador.
- **Sem atualização automática:** apps instalados por sideload não atualizam sozinhos — baixe novas versões em Releases quando quiser atualizar.
- **Proteja seus dados:** nunca compartilhe sua senha de desenvolvedor, IP da TV, link da lista ou usuário/senha ao relatar um problema.

---

## Perguntas frequentes (FAQ)

**Vem com canais?**  
Não. O OpenSofa abre vazio e não inclui listas, canais, filmes, séries nem assinaturas.

**Está na loja da Roku?**  
Ainda não. A versão `1.0.0-beta.1` é um beta público instalado via Modo Desenvolvedor enquanto os testes em TV física e dúvidas sobre as regras da loja seguem em aberto.

**Vai funcionar na minha TV?**  
Ele foi feito para Roku OS atual (com `rsg_version=1.3` e interface 720p pensada para modelos de 512 MB), mas ainda falta testar fisicamente em TVs de 512 MB, Streaming Stick+ (`3810X`), Premiere+ (`3921X`) e TVs Roku 4K.

**Quais dados saem da minha TV?**  
Por padrão, a TV fala só com o servidor da sua lista (mais NASA/Wikimedia se você abrir Fotos/Modo Ambiente, ou TMDB se você colocar seu próprio token). Contadores anônimos ficam **desligados por padrão** (opt-in em Ajustes). Se você usar o **Pareamento pelo Celular**, os dados enviados ficam guardados temporariamente no Cloudflare KV por até **5 minutos** e são apagados imediatamente na primeira leitura. Veja [`docs/PRIVACY_POLICY.md`](docs/PRIVACY_POLICY.md).

**Como atualizar ou remover?**  
Para **atualizar**, baixe o `OpenSofa.zip` mais novo em [Releases](../../releases/latest) e envie novamente em `http://<ip-da-tv>` (apague o antigo se a versão for igual). Para **remover**, aperte `*` em cima do ícone do OpenSofa na tela inicial da Roku e escolha **Remover canal** (ou clique em **Delete** na página `http://<ip-da-tv>`).

---

## Limites conhecidos

O OpenSofa `v1.0.0-beta.1` passa na checagem estática (`bsc`), em 225 testes unitários (`brs-cli`) e roda no simulador no navegador, **mas os itens abaixo ainda não foram testados em uma Roku física**:
- Decodificação real de vídeo (incluindo streams `.ts`, 4K e sessões longas de 2 horas)
- Uso de memória em TVs Roku de 512 MB e nos modelos `3810X` / `3921X`
- Comportamento real de `rsg_version=1.3` e `roAppMemoryMonitor` no firmware oficial
- Upload local HTTP (`LOCAL_SETUP=true`, desativado no pacote padrão via `bs_const=LOCAL_SETUP=false`)
- Static Analysis, App Behavior Analysis e aprovação na loja da Roku
- Verificação TLS ponta a ponta do Worker padrão de pareamento

Alguns textos menores ainda aparecem em português quando o idioma está em inglês (ex.: contagem de resultados na busca e crédito de elenco/direção nos detalhes do filme).

---

## Mais documentação

- [**Lista completa de recursos**](docs/FEATURES.md)
- [**Guia para desenvolvedores e self-hosting**](docs/DEVELOPMENT.md)
- [**Configuração local LAN (opcional, só sideload)**](docs/LOCAL_SETUP.md)
- [**Política de privacidade**](docs/PRIVACY_POLICY.md)
- [**Como contribuir**](CONTRIBUTING.md)
- [**Changelog**](CHANGELOG.md)
- [**Roteiro de teste de 10 minutos**](docs/launch/tester-guide.md)
- [**Licença MIT**](LICENSE)

> *Eu sinto falta da minha avó. · Jesus Cristo é o Senhor.*
