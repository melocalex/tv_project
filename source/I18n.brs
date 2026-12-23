' I18n.brs
' Localizacao do LibreTV em 3 idiomas: Portugues (BR), Espanhol e Ingles.
' Detecta automaticamente o idioma da TV Roku e permite trocar nos Ajustes.

function detectSystemLang() as String
    di = CreateObject("roDeviceInfo")
    if di <> invalid
        sysLocale = LCase(di.GetCurrentLocale())
        if sysLocale.Left(2) = "pt" then return "pt"
        if sysLocale.Left(2) = "es" then return "es"
    end if
    return "en"
end function

function activeLang() as String
    if m.i18nLang <> invalid and m.i18nLang <> "" then return m.i18nLang
    saved = storeRead("pref-lang")
    if saved = "pt" or saved = "es" or saved = "en"
        m.i18nLang = saved
        return saved
    end if
    detected = detectSystemLang()
    m.i18nLang = detected
    return detected
end function

sub setActiveLang(code as String)
    if code = "pt" or code = "es" or code = "en"
        storeWrite("pref-lang", code)
        m.i18nLang = code
        m.i18nMap = invalid
    end if
end sub

function langDisplayName(code as String) as String
    if code = "pt" then return "Português (Brasil)"
    if code = "es" then return "Español"
    return "English"
end function

function tmdbLangFor(code as String) as String
    if code = "pt" then return "pt-BR"
    if code = "es" then return "es-ES"
    return "en-US"
end function

function loc(key as String) as String
    lang = activeLang()
    if m.i18nMap = invalid or m.i18nLang <> lang
        m.i18nLang = lang
        m.i18nMap = buildI18nTable(lang)
    end if
    val = m.i18nMap[key]
    if val = invalid then return key
    return val
end function

function loc1(key as String, a as String) as String
    return loc(key).Replace("%1", a)
end function

function loc2(key as String, a as String, b as String) as String
    return loc(key).Replace("%1", a).Replace("%2", b)
end function

function buildI18nTable(lang as String) as Object
    if lang = "pt" then return i18nPt()
    if lang = "es" then return i18nEs()
    return i18nEn()
end function

function i18nPt() as Object
    return {
        tab_home: "Início",
        tab_live: "Canais",
        tab_movies: "Filmes",
        tab_series: "Séries",
        tab_music: "Música",
        tab_search: "Buscar",
        tab_settings: "Ajustes",

        hint_tabs: "Esquerda/Direita: abas  ·  Baixo: entrar  ·  Voltar: sair",
        hint_player_live: "Cima/Baixo: zapeia  ·  Direita: tela escura e timer  ·  Replay: anterior  ·  Voltar: sair",
        hint_player_vod: "Cima: título e tempo  ·  Baixo: áudio, legenda e timer  ·  Voltar: sair",
        hint_home: "OK abre  ·  * favorita  ·  Voltar: abas",
        hint_categories: "OK abre  ·  Play: letras  ·  << >> pula letra  ·  * fixar e ordem  ·  Voltar: abas",
        hint_vod_grid: "OK abre  ·  * favorito, sortear e ordem  ·  Esquerda: categorias  ·  Voltar: abas",
        hint_live_list: "OK abre  ·  * favorita  ·  Esquerda: categorias  ·  Voltar: abas  ·  Replay: recarregar",

        set_title: "AJUSTES",
        set_memory: "Memória do aparelho: %1 / 16 KB",
        set_servers: "Listas e Servidores",
        set_servers_d: "Adicionar, trocar ou remover listas M3U e Xtream",
        set_lighteye: "LightEye (TV Pública + Guia)",
        set_lighteye_d: "Canais públicos medidos (iptv-org) com EPG de 24 h",
        set_reload: "Recarregar lista",
        set_reload_d: "Atualiza os canais e o catálogo direto do servidor",
        set_guide: "Guia de programação",
        set_guide_d: "Grade de horários dos canais ao vivo",
        set_timer: "Temporizador",
        set_timer_off: "Desligado — para o vídeo depois do tempo escolhido",
        set_timer_on: "Ativo — encerra em %1 min",
        set_last: "Abrir no último canal",
        set_last_off: "Desligado — abre na tela inicial",
        set_last_on: "Ligado — abre direto no último canal assistido",
        set_parental: "Controle Parental (+18)",
        set_parental_locked: "Categorias adultas ocultas por padrão — gerencie PIN e filtro",
        set_parental_open: "Desbloqueado nesta sessão — pressione OK para gerenciar",
        set_tmdb: "Token do TMDB (opcional)",
        set_tmdb_set: "Salvo no aparelho — enriquece sinopses e episódios",
        set_tmdb_off: "Não configurado — adicione seu token gratuito do TMDB",
        set_lang: "Idioma / Language",
        set_lang_d: "Atual: %1 (Português, Español, English)",
        set_photos: "Fotos (NASA)",
        set_photos_d: "Galeria espacial em tela cheia com relógio",
        set_ambient: "Modo Ambiente",
        set_ambient_d: "Paisagens e frases calmas com relógio",
        set_analytics: "Estatísticas anônimas",
        set_analytics_on: "Ligado — envia apenas contagens anônimas (nunca suas listas ou títulos)",
        set_analytics_off: "Desligado — nenhuma telemetria é enviada",
        set_about: "Sobre o LibreTV",
        set_about_d: "Gratuito, código aberto, dedicatória e aviso legal",

        par_title: "Controle Parental",
        par_msg: "Categorias adultas ficam ocultas por padrão. O desbloqueio vale só até fechar o app.",
        par_unlock: "Desbloquear nesta sessão",
        par_lock: "Bloquear categorias adultas agora",
        par_create_pin: "Criar PIN parental",
        par_change_pin: "Alterar PIN",
        par_keywords: "Editar palavras filtradas",
        par_reset_pin: "Redefinir PIN esquecido",
        par_locked_msg: "Muitas tentativas erradas. Aguarde %1 s.",
        par_pin_reset_ok: "PIN redefinido. Categorias adultas bloqueadas.",
        par_kw_title: "Palavras filtradas (separadas por vírgula)",
        par_kw_saved: "Filtro atualizado. Recarregando categorias...",

        welcome_title: "Bem-vindo ao LibreTV",
        welcome_body: "Um player gratuito, rápido e sem anúncios para suas listas M3U e servidores Xtream.",
        welcome_disclaimer: "Aviso: o LibreTV é apenas um player de mídia. Ele não fornece, vende nem hospeda canais, filmes ou listas de TV.",
        welcome_add: "+ Adicionar Lista / Servidor",
        welcome_pair: "Parear pelo Celular (código)",
        welcome_pair_d: "Cole sua lista M3U ou Xtream pelo celular, sem digitar no controle",
        welcome_demo: "Testar com vídeo público",
        welcome_lighteye: "Carregar LightEye (TV Pública + EPG)",
        welcome_lighteye_d: "Canais públicos validados diariamente (iptv-org) com guia",
        welcome_lang: "Idioma: Português (BR)",
        welcome_about: "Sobre o LibreTV",

        le_title: "LightEye — TV Pública Gratuita",
        le_msg: "Listas públicas medidas diariamente (iptv-org) com EPG de 24 h. Recortes menores abrem bem mais rápido na TV Roku.",
        le_br: "Brasil (98 KB · rápido)",
        le_pt: "Áudio em Português (118 KB · rápido)",
        le_movies: "Filmes (177 KB)",
        le_series: "Séries (118 KB)",
        le_sports: "Esportes (119 KB)",
        le_full: "Catálogo completo (~2,6 MB · 7,9 mil canais)",
        le_cancel: "Cancelar",

        pair_title: "Parear pelo Celular",
        pair_step: "1. Abra no celular: %1" + Chr(10) + "2. Digite este código e cole sua lista M3U ou Xtream:",
        pair_waiting: "Aguardando envio do celular... (expira em 5 min)",
        pair_received: "Lista recebida do celular! Carregando...",
        pair_hint: "* muda o servidor de pareamento  ·  Voltar cancela",
        pair_srv_title: "URL do servidor de pareamento (Cloudflare Worker)",

        about_title: "Sobre o LibreTV",
        about_mission: "O LibreTV existe para dar às pessoas a chance de assistir seus canais e listas favoritas de graça — sem anúncios, sem mensalidade e sem rastreamento.",
        about_dedication: "Sinto falta da minha avó.  ·  Jesus Cristo é o Senhor.",
        about_oss: "Projeto de código aberto (MIT). Quer ajudar a melhorar ou traduzir? Participe no GitHub: github.com/melocalex/tv_project",
        about_legal: "Aviso legal: este aplicativo é somente um player de mídia (BYOC). O LibreTV não fornece, hospeda nem distribui nenhum conteúdo de TV ou VOD.",
        about_hint: "Pressione Voltar para fechar",

        opt_dim: "Tela escura (só áudio)",
        opt_sleep_off: "Temporizador: desligado",
        opt_sleep_on: "Temporizador: %1 min",
        opt_fav_add: "Favoritar",
        opt_fav_rem: "Tirar dos favoritos",
        opt_surprise: "Me surpreenda (sortear)",
        opt_title: "Opções",
        dim_hint: "Qualquer tecla acende a tela",
        offline_preview: "Fora do ar  ·  canal indisponível no provedor",
        ok_watch: "OK para assistir",
        sleep_title: "Temporizador",
        sleep_desc: "Para a reprodução automaticamente após o tempo escolhido.",
        sleep_off_btn: "Desligar temporizador",
        sleep_min: "%1 minutos",
        sleep_warn: "Temporizador: encerra em 1 min  ·  Direita/Baixo cancela",
        sleep_done: "Reprodução encerrada pelo temporizador",
        loading_list: "Carregando a lista...",
        net_wifi: "Wi-Fi",
        net_wired: "Cabo",
        net_none: "Sem rede"
    }
end function

function i18nEs() as Object
    return {
        tab_home: "Inicio",
        tab_live: "Canales",
        tab_movies: "Películas",
        tab_series: "Series",
        tab_music: "Música",
        tab_search: "Buscar",
        tab_settings: "Ajustes",

        hint_tabs: "Izquierda/Derecha: pestañas  ·  Abajo: entrar  ·  Atrás: salir",
        hint_player_live: "Arriba/Abajo: cambiar canal  ·  Derecha: pantalla oscura y temporizador  ·  Replay: anterior  ·  Atrás: salir",
        hint_player_vod: "Arriba: título y tiempo  ·  Abajo: audio, subtítulos y temporizador  ·  Atrás: salir",
        hint_home: "OK abre  ·  * favorito  ·  Atrás: pestañas",
        hint_categories: "OK abre  ·  Play: letras  ·  << >> salta letra  ·  * fijar y orden  ·  Atrás: pestañas",
        hint_vod_grid: "OK abre  ·  * favorito, sorpréndeme y orden  ·  Izquierda: categorías  ·  Atrás: pestañas",
        hint_live_list: "OK abre  ·  * favorito  ·  Izquierda: categorías  ·  Atrás: pestañas  ·  Replay: recargar",

        set_title: "AJUSTES",
        set_memory: "Memoria del dispositivo: %1 / 16 KB",
        set_servers: "Listas y Servidores",
        set_servers_d: "Agregar, cambiar o eliminar listas M3U y Xtream",
        set_lighteye: "LightEye (TV Pública + Guía)",
        set_lighteye_d: "Canales públicos medidos (iptv-org) con EPG de 24 h",
        set_reload: "Recargar lista",
        set_reload_d: "Actualiza canales y catálogo desde el servidor",
        set_guide: "Guía de programación",
        set_guide_d: "Horarios de los canales en vivo",
        set_timer: "Temporizador",
        set_timer_off: "Apagado — detiene la reproducción tras el tiempo elegido",
        set_timer_on: "Activo — se detiene en %1 min",
        set_last: "Abrir en el último canal",
        set_last_off: "Apagado — abre en la pantalla de inicio",
        set_last_on: "Encendido — abre directo en el último canal visto",
        set_parental: "Control Parental (+18)",
        set_parental_locked: "Categorías de adultos ocultas por defecto — configura PIN y filtro",
        set_parental_open: "Desbloqueado en esta sesión — pulsa OK para gestionar",
        set_tmdb: "Token de TMDB (opcional)",
        set_tmdb_set: "Guardado en el televisor — completa sinopsis y episodios",
        set_tmdb_off: "No configurado — agrega tu token gratuito de TMDB",
        set_lang: "Idioma / Language",
        set_lang_d: "Actual: %1 (Português, Español, English)",
        set_photos: "Fotos (NASA)",
        set_photos_d: "Galería espacial en pantalla completa con reloj",
        set_ambient: "Modo Ambiente",
        set_ambient_d: "Paisajes y frases tranquilas con reloj",
        set_analytics: "Estadísticas anónimas",
        set_analytics_on: "Encendido — solo conteos anónimos (nunca tus listas ni títulos)",
        set_analytics_off: "Apagado — no se envía ninguna telemetría",
        set_about: "Acerca de LibreTV",
        set_about_d: "Gratis, código abierto, dedicatoria y aviso legal",

        par_title: "Control Parental",
        par_msg: "Las categorías de adultos están ocultas por defecto. El desbloqueo solo dura esta sesión.",
        par_unlock: "Desbloquear en esta sesión",
        par_lock: "Bloquear categorías de adultos ahora",
        par_create_pin: "Crear PIN parental",
        par_change_pin: "Cambiar PIN",
        par_keywords: "Editar palabras filtradas",
        par_reset_pin: "Restablecer PIN olvidado",
        par_locked_msg: "Demasiados intentos fallidos. Espera %1 s.",
        par_pin_reset_ok: "PIN restablecido. Categorías de adultos bloqueadas.",
        par_kw_title: "Palabras filtradas (separadas por coma)",
        par_kw_saved: "Filtro actualizado. Recargando categorías...",

        welcome_title: "Bienvenido a LibreTV",
        welcome_body: "Un reproductor gratuito, rápido y sin anuncios para tus listas M3U y servidores Xtream.",
        welcome_disclaimer: "Aviso: LibreTV es solo un reproductor multimedia. No proporciona, vende ni aloja canales, películas ni listas.",
        welcome_add: "+ Agregar Lista / Servidor",
        welcome_pair: "Vincular con Celular (código)",
        welcome_pair_d: "Pega tu lista M3U o Xtream desde el celular, sin escribir con el control",
        welcome_demo: "Probar con video público",
        welcome_lighteye: "Cargar LightEye (TV Pública + EPG)",
        welcome_lighteye_d: "Canales públicos validados a diario (iptv-org) con guía",
        welcome_lang: "Idioma: Español",
        welcome_about: "Acerca de LibreTV",

        le_title: "LightEye — TV Pública Gratis",
        le_msg: "Listas públicas medidas a diario (iptv-org) con EPG de 24 h. Los recortes pequeños abren mucho más rápido en Roku.",
        le_br: "Brasil (98 KB · rápido)",
        le_pt: "Audio en Portugués (118 KB · rápido)",
        le_movies: "Películas (177 KB)",
        le_series: "Series (118 KB)",
        le_sports: "Deportes (119 KB)",
        le_full: "Catálogo completo (~2,6 MB · 7,9 mil canales)",
        le_cancel: "Cancelar",

        pair_title: "Vincular con Celular",
        pair_step: "1. Abre en tu celular: %1" + Chr(10) + "2. Ingresa este código y pega tu lista M3U o Xtream:",
        pair_waiting: "Esperando envío del celular... (expira en 5 min)",
        pair_received: "¡Lista recibida del celular! Cargando...",
        pair_hint: "* cambia el servidor de vinculación  ·  Atrás cancela",
        pair_srv_title: "URL del servidor de vinculación (Cloudflare Worker)",

        about_title: "Acerca de LibreTV",
        about_mission: "LibreTV existe para dar a las personas la oportunidad de ver sus canales y listas favoritas gratis — sin anuncios, sin suscripciones y sin rastreo.",
        about_dedication: "Extraño a mi abuela.  ·  Jesucristo es el Señor.",
        about_oss: "Proyecto de código abierto (MIT). ¿Quieres ayudar a mejorarlo? Participa en GitHub: github.com/melocalex/tv_project",
        about_legal: "Aviso legal: esta aplicación es solo un reproductor multimedia (BYOC). LibreTV no proporciona, aloja ni distribuye contenido.",
        about_hint: "Pulsa Atrás para cerrar",

        opt_dim: "Pantalla oscura (solo audio)",
        opt_sleep_off: "Temporizador: apagado",
        opt_sleep_on: "Temporizador: %1 min",
        opt_fav_add: "Añadir a favoritos",
        opt_fav_rem: "Quitar de favoritos",
        opt_surprise: "Sorpréndeme (al azar)",
        opt_title: "Opciones",
        dim_hint: "Cualquier tecla enciende la pantalla",
        offline_preview: "Fuera del aire  ·  canal no disponible",
        ok_watch: "OK para ver",
        sleep_title: "Temporizador",
        sleep_desc: "Detiene la reproducción automáticamente tras el tiempo elegido.",
        sleep_off_btn: "Apagar temporizador",
        sleep_min: "%1 minutos",
        sleep_warn: "Temporizador: se detiene en 1 min  ·  Derecha/Abajo cancela",
        sleep_done: "Reproducción detenida por el temporizador",
        loading_list: "Cargando la lista...",
        net_wifi: "Wi-Fi",
        net_wired: "Cable",
        net_none: "Sin red"
    }
end function

function i18nEn() as Object
    return {
        tab_home: "Home",
        tab_live: "Live TV",
        tab_movies: "Movies",
        tab_series: "Series",
        tab_music: "Music",
        tab_search: "Search",
        tab_settings: "Settings",

        hint_tabs: "Left/Right: switch tab  ·  Down: enter  ·  Back: exit",
        hint_player_live: "Up/Down: channel zap  ·  Right: screen dimmer & timer  ·  Replay: previous  ·  Back: exit",
        hint_player_vod: "Up: title & time  ·  Down: audio, subtitles & timer  ·  Back: exit",
        hint_home: "OK opens  ·  * favorite  ·  Back: tabs",
        hint_categories: "OK opens  ·  Play: letters  ·  << >> jump letter  ·  * pin & sort  ·  Back: tabs",
        hint_vod_grid: "OK opens  ·  * favorite, surprise me & sort  ·  Left: categories  ·  Back: tabs",
        hint_live_list: "OK opens  ·  * favorite  ·  Left: categories  ·  Back: tabs  ·  Replay: reload",

        set_title: "SETTINGS",
        set_memory: "Device memory: %1 / 16 KB",
        set_servers: "Playlists & Servers",
        set_servers_d: "Add, switch, or remove M3U playlists and Xtream servers",
        set_lighteye: "LightEye (Public TV + EPG)",
        set_lighteye_d: "Evidence-measured public streams (iptv-org) with 24 h guide",
        set_reload: "Reload Playlist",
        set_reload_d: "Fetch fresh channels and catalog from your server",
        set_guide: "TV Guide",
        set_guide_d: "Live channel schedule and upcoming shows",
        set_timer: "Sleep Timer",
        set_timer_off: "Off — automatically stops playback after chosen time",
        set_timer_on: "Active — stops in %1 min",
        set_last: "Open on Last Channel",
        set_last_off: "Off — starts on the Home screen",
        set_last_on: "On — jumps straight to your last watched live channel",
        set_parental: "Parental Control (18+)",
        set_parental_locked: "Restricted categories hidden by default — manage PIN & filter",
        set_parental_open: "Unlocked for this session — press OK to manage",
        set_tmdb: "TMDB API Token (Optional)",
        set_tmdb_set: "Saved on TV — enriches movie & episode details",
        set_tmdb_off: "Not set — add your free TMDB read token",
        set_lang: "Language / Idioma",
        set_lang_d: "Current: %1 (English, Português, Español)",
        set_photos: "Photos (NASA)",
        set_photos_d: "Full-screen space photography gallery with clock",
        set_ambient: "Ambient Mode",
        set_ambient_d: "Calm landscapes, quotes, and living-room clock",
        set_analytics: "Anonymous Analytics",
        set_analytics_on: "On — aggregate counts only (never your playlists, URLs, or titles)",
        set_analytics_off: "Off — zero telemetry sent",
        set_about: "About LibreTV",
        set_about_d: "Free, open source, dedication & legal notice",

        par_title: "Parental Control",
        par_msg: "Adult/restricted categories are hidden by default. Unlocking only lasts for the current session.",
        par_unlock: "Unlock for this session",
        par_lock: "Lock adult categories now",
        par_create_pin: "Create Parental PIN",
        par_change_pin: "Change PIN",
        par_keywords: "Edit filtered keywords",
        par_reset_pin: "Reset forgotten PIN",
        par_locked_msg: "Too many wrong attempts. Wait %1 s.",
        par_pin_reset_ok: "PIN reset. Adult categories are locked.",
        par_kw_title: "Filtered keywords (comma-separated)",
        par_kw_saved: "Filter updated. Reloading categories...",

        welcome_title: "Welcome to LibreTV",
        welcome_body: "A free, fast, ad-free media player for your own M3U playlists and Xtream servers.",
        welcome_disclaimer: "Notice: LibreTV is a media player only. It does not provide, sell, or host any TV channels, movies, or playlists.",
        welcome_add: "+ Add Playlist / Server",
        welcome_pair: "Pair from Phone (code)",
        welcome_pair_d: "Paste your M3U or Xtream from your phone — no remote typing",
        welcome_demo: "Try Public Demo Stream",
        welcome_lighteye: "Load LightEye (Public TV + EPG)",
        welcome_lighteye_d: "Daily-probed public streams (iptv-org) with sliced EPG",
        welcome_lang: "Language: English",
        welcome_about: "About LibreTV",

        le_title: "LightEye — Free Public TV",
        le_msg: "Public iptv-org playlists probed daily with a 24 h sliced EPG. Smaller slices load much faster on Roku TV.",
        le_br: "Brazil (98 KB · fast)",
        le_pt: "Portuguese Audio (118 KB · fast)",
        le_movies: "Movies (177 KB)",
        le_series: "Series (118 KB)",
        le_sports: "Sports (119 KB)",
        le_full: "Full Catalog (~2.6 MB · 7.9k channels)",
        le_cancel: "Cancel",

        pair_title: "Pair from Phone",
        pair_step: "1. Open on your phone: %1" + Chr(10) + "2. Enter this code and paste your M3U or Xtream playlist:",
        pair_waiting: "Waiting for your phone... (expires in 5 min)",
        pair_received: "Playlist received from phone! Loading...",
        pair_hint: "* changes pairing server URL  ·  Back cancels",
        pair_srv_title: "Pairing server URL (Cloudflare Worker)",

        about_title: "About LibreTV",
        about_mission: "LibreTV exists to give people a chance to watch their favorite playlists and channels for free — no ads, no paywalls, no tracking.",
        about_dedication: "I miss my grandma.  ·  Jesus Christ is the Lord.",
        about_oss: "Open source (MIT). Want to help build or translate it? Join us on GitHub: github.com/melocalex/tv_project",
        about_legal: "Legal notice: this app is a Bring-Your-Own-Content (BYOC) media player only. LibreTV does not provide, host, or distribute any content.",
        about_hint: "Press Back to close",

        opt_dim: "Screen Off (Audio Only)",
        opt_sleep_off: "Sleep Timer: Off",
        opt_sleep_on: "Sleep Timer: %1 min",
        opt_fav_add: "Add to Favorites",
        opt_fav_rem: "Remove from Favorites",
        opt_surprise: "Surprise Me (Random)",
        opt_title: "Options",
        dim_hint: "Press any key to wake screen",
        offline_preview: "Off air  ·  stream unavailable",
        ok_watch: "OK to watch",
        sleep_title: "Sleep Timer",
        sleep_desc: "Automatically stops playback after the selected time.",
        sleep_off_btn: "Turn off timer",
        sleep_min: "%1 minutes",
        sleep_warn: "Sleep timer: stopping in 1 min  ·  Right/Down to cancel",
        sleep_done: "Playback stopped by sleep timer",
        loading_list: "Loading playlist...",
        net_wifi: "Wi-Fi",
        net_wired: "Ethernet",
        net_none: "Offline"
    }
end function
