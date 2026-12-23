# OpenSofa v1.0.0-beta.1 (Beta)

> **Beta release:** OpenSofa is free, open-source, and has **no channels bundled**. This release is published as a regular release (not marked pre-release) so `releases/latest` works, but it is a **Beta** because physical-device testing across Roku models is still open.

## English

### What it does
OpenSofa is a free, open-source, ad-free M3U/M3U8 and Xtream Codes media player for Roku TVs. Bring your own legal playlist to watch Live TV, Movies, Series, and Music/Radio with TV Guide (EPG), catch-up (`shift`, `append`, `default`, `flussonic`, and Xtream), global + loaded-guide search, profiles, Parental Control PIN, smart playback recovery, 5 languages (`EN`, `PT-BR`, `ES`, `FR`, `DE`), and optional 6-digit QR phone pairing.

### How to install (`OpenSofa.zip`)
1. Turn on Roku Developer Mode using your remote (`Home`×3, `Up`×2, `Right`, `Left`, `Right`, `Left`, `Right`), accept the agreement, note the TV IP address, and create a developer password (the TV will reboot).
2. Download `OpenSofa.zip` from this release. **Do not unzip it** (on Safari, disable "Open 'safe' files after downloading" or use another browser).
3. On a computer on the same Wi-Fi, open `http://<tv-ip>`, sign in as `rokudev` with your developer password, upload `OpenSofa.zip`, and install.

Roku keeps only one sideloaded app at a time, does not auto-update sideloaded apps, and requires deleting an identical version before reinstalling it.

### Known limits (not yet verified on real Roku hardware)
- Video decoding (especially `.ts` streams, 4K, and long 2-hour sessions)
- Memory behavior on 512 MB Roku TVs and Streaming Stick+ (`3810X`) / Premiere+ (`3921X`)
- `rsg_version=1.3` observer behavior and `roAppMemoryMonitor` warnings on physical devices
- `LOCAL_SETUP=true` inbound `roStreamSocket` uploads (disabled by default via `bs_const=LOCAL_SETUP=false`)
- Roku Streaming Store certification checks (Static Analysis & App Behavior Analysis)
- End-to-end TLS check on the default Cloudflare Worker pairing endpoint

### Reporting a problem
Open an issue using the **Bug Report** form. Include your TV model, Roku OS version, app version (`1.0.0-beta.1`), playlist type (M3U or Xtream), and steps to reproduce. **Never paste your developer password, playlist URL, username, or password.**

---

## Português (BR)

### O que o OpenSofa faz
OpenSofa é um player **IPTV grátis**, de código aberto e sem anúncios para **Roku TV**, feito para sua própria **lista M3U**/M3U8 ou conta **Xtream Codes**. Inclui Canais ao vivo, Filmes, Séries, Música/Rádio, Guia de TV (EPG), catch-up (`shift`, `append`, `default`, `flussonic` e Xtream), busca no catálogo e no guia carregado, perfis, Controle Parental com PIN, recuperação automática de reprodução, 5 idiomas (`EN`, `PT-BR`, `ES`, `FR`, `DE`) e pareamento opcional por QR Code. **Não inclui canais nem assinaturas.**

### Como instalar (`OpenSofa.zip`)
1. Ative o Modo Desenvolvedor no controle da Roku (`Home`×3, `Cima`×2, `Direita`, `Esquerda`, `Direita`, `Esquerda`, `Direita`), aceite o termo, anote o IP da TV e crie uma senha (a TV vai reiniciar).
2. Baixe `OpenSofa.zip` nesta release. **Não descompacte o arquivo** (no Safari, desative "Abrir arquivos 'seguros' após transferência" ou use outro navegador).
3. No computador no mesmo Wi-Fi, abra `http://<ip-da-tv>`, entre com usuário `rokudev` e a senha do passo 1, envie `OpenSofa.zip` e instale.

A Roku aceita apenas um app por sideload por vez, não atualiza apps sideload automaticamente e pede para remover a versão anterior se o número da versão for igual.

### Limites conhecidos (ainda não testados em Roku física)
- Decodificação real de vídeo (principalmente `.ts`, 4K e sessões longas de 2 horas)
- Uso de memória em TVs Roku de 512 MB, `3810X` e `3921X`
- Comportamento real de `rsg_version=1.3` e `roAppMemoryMonitor`
- Upload local `LOCAL_SETUP=true` via `roStreamSocket` (desligado por padrão)
- Static Analysis, App Behavior Analysis e aprovação na loja Roku
- Verificação TLS ponta a ponta do Worker de pareamento padrão

### Como reportar um problema
Abra uma issue usando o formulário **Bug Report**. Informe modelo da TV, versão do Roku OS, versão do app (`1.0.0-beta.1`), tipo de fonte (M3U ou Xtream) e passos para reproduzir. **Nunca cole sua senha de desenvolvedor, link da lista, usuário ou senha.**

---

### Checksum (`SHA-256`)
Update this line with the final checksum of the attached `OpenSofa.zip` before publishing:

```text
ab94b2d9b2809fe048327a591df2b5ef18da7c4597b257dba1db767adb37b6e2  OpenSofa.zip
```
