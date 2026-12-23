' Testes unitarios das funcoes puras em source/ via brs-cli.

sub assertEq(actual as Dynamic, expected as Dynamic, label as String)
    if actual <> expected
        print "FAIL: " + label + " (esperado=" + expected.ToStr() + ", veio=" + actual.ToStr() + ")"
        m.failed = m.failed + 1
    else
        m.passed = m.passed + 1
    end if
end sub

sub assertTrue(cond as Boolean, label as String)
    if not cond
        print "FAIL: " + label
        m.failed = m.failed + 1
    else
        m.passed = m.passed + 1
    end if
end sub

sub Main()
    m.passed = 0
    m.failed = 0

    ' 1. mediaKey: Xtream mantem id numerico; M3U generico nao colide
    assertEq(mediaKey("http://host/movie/u/p/12345.mp4"), "12345", "mediaKey Xtream movie")
    assertEq(mediaKey("http://host/series/u/p/998877.mkv"), "998877", "mediaKey Xtream series")
    k1 = mediaKey("http://cdn.tv/ch1/playlist.m3u8")
    k2 = mediaKey("http://cdn.tv/ch2/playlist.m3u8")
    k3 = mediaKey("http://cdn.tv/ch2/index.m3u8")
    assertTrue(k1.Left(2) = "u:", "mediaKey playlist.m3u8 usa hash")
    assertTrue(k1 <> k2, "mediaKey playlist.m3u8 ch1 != ch2")
    assertTrue(k2 <> k3, "mediaKey playlist.m3u8 != index.m3u8")
    assertEq(k1, mediaKey("http://cdn.tv/ch1/playlist.m3u8"), "mediaKey hash deterministico")

    ' 2. seriesFavoriteKey e favoriteKey
    assertEq(seriesFavoriteKey("srv1", "42"), "serie:srv1:42", "seriesFavoriteKey")
    assertEq(favoriteKey({ url: "", source: "srv1", seriesId: "42" }), "serie:srv1:42", "favoriteKey serie")
    assertEq(favoriteKey({ url: "http://x/1.ts", source: "srv1" }), "http://x/1.ts", "favoriteKey canal")

    ' 3. compactEntry remove vazios e preserva valores
    c = compactEntry({ name: "Globo", url: "http://x", logo: "", parentSeriesId: "", position: 120 })
    assertEq(c.name, "Globo", "compactEntry mantem name")
    assertEq(c.position, 120, "compactEntry mantem int")
    assertTrue(not c.DoesExist("logo"), "compactEntry tira string vazia")
    assertTrue(not c.DoesExist("parentSeriesId"), "compactEntry tira parentSeriesId vazio")

    ' 4. normalizeText e sectionFor
    assertEq(normalizeText("SÉRIES AÇÃO"), "series acao", "normalizeText acentos")
    assertEq(sectionFor("http://x/live/u/p/1.m3u8", "FILMES"), "canais", "sectionFor /live/ vence grupo")
    assertEq(sectionFor("http://x/movie/u/p/1.mp4", "CANAIS"), "filmes", "sectionFor /movie/")
    assertEq(sectionFor("http://x/series/u/p/1.mp4", "CANAIS"), "series", "sectionFor /series/")

    ' 5. PIN lockout (3 erros -> 60s)
    clearPinFailures()
    assertEq(pinLockRemaining(), 0, "pin sem trava inicial")
    assertEq(recordPinFailure(), 0, "pin 1o erro sem trava")
    assertEq(recordPinFailure(), 0, "pin 2o erro sem trava")
    assertEq(recordPinFailure(), 60, "pin 3o erro trava 60s")
    assertTrue(pinLockRemaining() > 0, "pinLockRemaining ativo")
    clearPinFailures()
    assertEq(pinLockRemaining(), 0, "clearPinFailures limpa trava")

    ' 6. Preferencias e Controle Parental no registry
    prefWrite("tmdbToken", "tok-test")
    assertEq(prefRead("tmdbToken"), "tok-test", "prefWrite/prefRead")
    prefWrite("tmdbToken", "")
    assertEq(prefRead("tmdbToken", "padrao"), "padrao", "prefWrite vazio apaga")

    saveAdultKeywords("adult, +18, custom")
    kws = adultKeywordsList()
    assertEq(kws.Count(), 3, "adultKeywordsList conta 3")
    assertEq(kws[2], "custom", "adultKeywordsList normaliza")
    saveAdultKeywords("")
    assertTrue(adultKeywordsList().Count() >= 5, "adultKeywordsDefault fallback")

    ' 7. Localizacao trilingue (PT-BR, ES, EN)
    setActiveLang("pt")
    assertEq(loc("tab_movies"), "Filmes", "i18n PT Filmes")
    assertTrue(loc("about_dedication").Instr("Jesus Cristo") >= 0, "i18n PT dedicatoria")
    setActiveLang("es")
    assertEq(loc("tab_movies"), "Películas", "i18n ES Peliculas")
    assertTrue(loc("about_dedication").Instr("Jesucristo") >= 0, "i18n ES dedicatoria")
    setActiveLang("en")
    assertEq(loc("tab_movies"), "Movies", "i18n EN Movies")
    assertTrue(loc("about_dedication").Instr("Jesus Christ") >= 0, "i18n EN dedicatoria")
    assertEq(activeLang(), "en", "i18n cache mantem EN")
    storeWrite("pref-lang", "pt")
    assertEq(activeLang(), "en", "i18n activeLang usa cache sem reler registry")
    setActiveLang("pt")
    assertEq(activeLang(), "pt", "setActiveLang atualiza cache")
    assertTrue(loc("load_title").Len() > 0, "i18n PT load_title")
    assertTrue(loc("wiz_epg").Instr("EPG") >= 0, "i18n PT wiz_epg")
    setActiveLang("es")
    assertTrue(loc("load_title").Len() > 0, "i18n ES load_title")
    setActiveLang("en")
    assertTrue(loc("load_title").Len() > 0, "i18n EN load_title")

    ' 8. parseM3U basico mantem compatibilidade sem progressNode
    sample = "#EXTM3U" + chr(10) + "#EXTINF:-1 tvg-id=" + chr(34) + "ch1" + chr(34) + " group-title=" + chr(34) + "News" + chr(34) + ",Demo News" + chr(10) + "http://example.com/live/ch1.m3u8"
    parsed = parseM3U(sample)
    assertEq(parsed.total, 1, "parseM3U conta 1 canal")

    ' 9. viewModeFor e categoryOrder no registry
    assertEq(viewModeFor("filmes"), "grid", "viewMode padrao grid")
    saveViewMode("filmes", "list")
    assertEq(viewModeFor("filmes"), "list", "saveViewMode list")
    saveViewMode("filmes", "grid")
    assertEq(viewModeFor("filmes"), "grid", "saveViewMode volta grid")

    saveCategoryOrder("filmes", ["Z", "A", "B"])
    ord = categoryOrder("filmes")
    assertEq(ord.Count(), 3, "categoryOrder salva 3")
    assertEq(ord[0], "Z", "categoryOrder preserva ordem")
    resetCategoryOrder("filmes")
    assertEq(categoryOrder("filmes").Count(), 0, "resetCategoryOrder limpa")

    ' 10. validateDeepLink (livefeed valido; live invalido)
    dlOk = validateDeepLink({ contentId: "demo", mediaType: "livefeed" })
    assertTrue(dlOk.ok, "validateDeepLink livefeed valido")
    dlBad = validateDeepLink({ contentId: "demo", mediaType: "live" })
    assertTrue(not dlBad.ok, "validateDeepLink rejeita live")
    dlMiss = validateDeepLink({ contentId: "abc" })
    assertTrue(not dlMiss.ok, "validateDeepLink exige mediaType")

    ' 11. analytics opt-in (desligado por padrao)
    prefWrite("analytics", "")
    assertTrue(not analyticsEnabled(), "analytics desligado por padrao")
    setAnalyticsEnabled(true)
    assertTrue(analyticsEnabled(), "analytics liga quando usuario ativa")
    setAnalyticsEnabled(false)
    assertTrue(not analyticsEnabled(), "analytics desliga")

    ' 12. saveProgress nunca sobrescreve posicao valida com zero
    saveProgress({ key: "mov-99", url: "http://x/movie/99.mp4", name: "Test", position: 420, duration: 3600 })
    saveProgress({ key: "mov-99", url: "http://x/movie/99.mp4", name: "Test", position: 0, duration: 3600 })
    savedP = progressFor("mov-99")
    assertTrue(savedP <> invalid, "saveProgress manteve mov-99")
    assertEq(savedP.position, 420, "saveProgress nao sobrescreve com 0")
    clearProgress("mov-99")

    ' 13. livePreviewEnabled respeita padrao por modelo e override do usuario
    prefWrite("livePreview", "")
    assertTrue(not livePreviewEnabled(false), "livePreview off por padrao em 512 MB")
    assertTrue(livePreviewEnabled(true), "livePreview on por padrao em >= 1 GB")
    setLivePreviewEnabled(true)
    assertTrue(livePreviewEnabled(false), "livePreview override liga")
    setLivePreviewEnabled(false)
    assertTrue(not livePreviewEnabled(true), "livePreview override desliga")

    ' 14. Favoritos Xtream sem credenciais + compatibilidade com URL legada
    assertEq(xtreamFavoriteKey("s1", "filmes", "555"), "xt:s1:filmes:555", "xtreamFavoriteKey")
    assertEq(favoriteKey({ source: "s1", section: "filmes", streamId: "555" }), "xt:s1:filmes:555", "favoriteKey xtream sem URL")
    assertEq(urlExtOf("http://h/movie/u/p/555.mp4?t=1"), "mp4", "urlExtOf mp4")
    fakeSrc = [{ id: "s1", mode: "xtream", host: "http://h/", user: "u1", pass: "p@1" }]
    resolved = resolveFavoriteUrl({ source: "s1", section: "filmes", streamId: "555", ext: "mp4" }, fakeSrc)
    assertEq(resolved, "http://h/movie/u1/p%401/555.mp4", "resolveFavoriteUrl sem URL salva")
    legacyUrl = "http://h/live/u1/p1/77.m3u8"
    assertEq(resolveFavoriteUrl({ url: legacyUrl }, fakeSrc), legacyUrl, "resolveFavoriteUrl preserva legado")

    ' 15. streamFormatFor detecta formatos suportados e nao suportados
    assertEq(streamFormatFor("http://x/a.m4v"), "mp4", "streamFormatFor m4v")
    assertEq(streamFormatFor("http://x/a.mp3"), "mp3", "streamFormatFor mp3")
    assertEq(streamFormatFor("http://x/a.avi"), "unsupported", "streamFormatFor avi")
    assertEq(streamFormatFor("http://x/a.wmv?k=1"), "unsupported", "streamFormatFor wmv")

    ' 16. parseM3U le #EXTVLCOPT http-user-agent e http-referrer
    m3uOpt = "#EXTM3U" + chr(10) + "#EXTINF:-1 group-title=" + chr(34) + "TV" + chr(34) + ",Test UA" + chr(10) + "#EXTVLCOPT:http-user-agent=LibreTV/1.0" + chr(10) + "#EXTVLCOPT:http-referrer=https://ref.example/" + chr(10) + "http://example.com/live/ua.m3u8"
    parsedOpt = parseM3U(m3uOpt)
    chOpt = parsedOpt.groups["TV"][0]
    assertEq(chOpt.httpUserAgent, "LibreTV/1.0", "parseM3U http-user-agent")
    assertEq(chOpt.httpReferrer, "https://ref.example/", "parseM3U http-referrer")

    ' 17. Novas chaves I18n ui_* em PT, ES e EN
    setActiveLang("en")
    assertEq(loc("ui_guide"), "Guide", "i18n EN ui_guide")
    assertEq(loc("ui_servers_title"), "SERVERS", "i18n EN ui_servers_title")
    setActiveLang("es")
    assertEq(loc("ui_guide"), "Guía", "i18n ES ui_guide")
    setActiveLang("pt")
    assertEq(loc("ui_guide"), "Guia", "i18n PT ui_guide")

    ' 18. hiddenCategories
    resetHiddenCategories("canais")
    assertTrue(toggleHiddenCategory("canais", "ARABIC"), "oculta categoria ARABIC")
    assertEq(hiddenCategories("canais").Count(), 1, "1 categoria oculta")
    assertTrue(not toggleHiddenCategory("canais", "ARABIC"), "reexibe categoria ARABIC")
    assertEq(hiddenCategories("canais").Count(), 0, "0 categorias ocultas")

    ' 19. Preferencia de idioma de audio e legenda
    setPreferredAudioLang("PT")
    assertEq(preferredAudioLang(), "pt", "preferredAudioLang normaliza")
    setPreferredSubtitleLang("en")
    assertEq(preferredSubtitleLang(), "en", "preferredSubtitleLang salva")
    setPreferredAudioLang("")
    setPreferredSubtitleLang("")

    ' 20. Watchlist
    wlEntry = { name: "Demo Movie", source: "s1", section: "filmes", streamId: "900", ext: "mp4" }
    assertTrue(toggleWatchlist(wlEntry), "adiciona na watchlist")
    assertTrue(isWatchlisted(wlEntry), "isWatchlisted true")
    assertTrue(not toggleWatchlist(wlEntry), "remove da watchlist")
    assertTrue(not isWatchlisted(wlEntry), "isWatchlisted false")

    ' 21. Perfis locais isolam favoritos sem quebrar perfil padrao legado
    setActiveProfile("")
    p2 = createProfile("Kids")
    assertTrue(p2 <> "", "cria perfil Kids")
    setActiveProfile(p2)
    toggleWatchlist(wlEntry)
    assertTrue(isWatchlisted(wlEntry), "watchlist salva no perfil Kids")
    setActiveProfile("")
    assertTrue(not isWatchlisted(wlEntry), "perfil principal isolado de Kids")
    deleteProfile(p2)
    assertEq(activeProfileId(), "", "volta ao perfil principal")

    ' 22. Busca fuzzy (distancia de edicao <= 1)
    assertTrue(isFuzzyMatch("barraca", "baraca"), "fuzzy insercao/remocao baraca->barraca")
    assertTrue(isFuzzyMatch("batman", "batmen"), "fuzzy substituicao batman->batmen")
    assertTrue(not isFuzzyMatch("batman", "superman"), "fuzzy rejeita palavras distantes")

    ' 23. Xtream Catch-up / Timeshift URL
    cu = xtreamCatchupUrl("s1", "88", 1700000000, 60, fakeSrc)
    assertTrue(cu.Instr("/timeshift/u1/p%401/60/") >= 0 and cu.Right(8) = "/88.m3u8", "xtreamCatchupUrl formato")

    ' 24. Auto-refresh schedule
    setRefreshIntervalHours(0)
    assertEq(refreshIntervalHours(), 0, "refresh manual padrao")
    setRefreshIntervalHours(24)
    assertEq(refreshIntervalHours(), 24, "refresh 24h")
    setRefreshIntervalHours(0)

    ' 25. Backup export/import (sem senhas)
    setPreferredAudioLang("es")
    saveCategoryOrder("series", ["Drama", "Comedy"])
    bak = exportBackupJson()
    assertTrue(bak.Instr("password") < 0 and bak.Instr("Drama") >= 0, "exportBackupJson limpo e completo")
    setPreferredAudioLang("")
    resetCategoryOrder("series")
    assertTrue(importBackupJson(bak), "importBackupJson ok")
    assertEq(preferredAudioLang(), "es", "importBackupJson restaura audioLang")
    assertEq(categoryOrder("series")[0], "Drama", "importBackupJson restaura ordem")
    setPreferredAudioLang("")
    resetCategoryOrder("series")

    ' 26. Apelidos personalizados (nome, numero, capa)
    setItemAlias("xt:s1:filmes:555", "Barraca 2 (Fix)", "10", "http://img/2.jpg")
    al = itemAliasFor("xt:s1:filmes:555")
    assertTrue(al <> invalid and al.name = "Barraca 2 (Fix)" and al.num = "10", "setItemAlias/itemAliasFor")
    setItemAlias("xt:s1:filmes:555", "", "", "")
    assertTrue(itemAliasFor("xt:s1:filmes:555") = invalid, "remove itemAlias")

    ' 27. XMLTV parser leve
    xmlSample = "<tv><programme start=" + chr(34) + "20261223120000 +0000" + chr(34) + " stop=" + chr(34) + "20261223130000 +0000" + chr(34) + " channel=" + chr(34) + "ch1" + chr(34) + "><title>News &amp; Weather</title><desc>Live desk</desc></programme></tv>"
    nowEp = xmltvEpoch("20261223123000 +0000")
    xMap = parseXmltv(xmlSample, nowEp)
    assertTrue(xMap.DoesExist("ch1") and xMap["ch1"].Count() = 1, "parseXmltv encontrou ch1")
    assertEq(xMap["ch1"][0].title, "News & Weather", "parseXmltv unescape &amp;")

    ' 28. F5: xmltvEpoch respeita offset de fuso (-0300 / +0530)
    epUtc = xmltvEpoch("20261223200000 +0000")
    epBr = xmltvEpoch("20261223170000 -0300")
    epIn = xmltvEpoch("20261224013000 +0530")
    assertEq(epBr, epUtc, "xmltvEpoch -0300 igual UTC")
    assertEq(epIn, epUtc, "xmltvEpoch +0530 igual UTC")

    ' 29. F4: desfavoritar Xtream legado remove em vez de duplicar
    legacyFavUrl = "http://h/movie/u/p/777.mp4"
    storeWriteList("favorites", [{ name: "Old", url: legacyFavUrl, section: "filmes", source: "s1" }])
    newFavEntry = { name: "Old", section: "filmes", source: "s1", streamId: "777", ext: "mp4" }
    assertTrue(not toggleFavorite(newFavEntry, legacyFavUrl), "toggleFavorite remove entrada legada")
    assertEq(favoritesList().Count(), 0, "favoritos sem duplicata apos remover legado")

    ' 30. F8: exportBackupJson remove URLs com credenciais
    storeWriteList("favorites", [{ name: "M3U Secret", url: "http://h/live/user123/secretpass/42.m3u8", section: "canais" }])
    safeBak = exportBackupJson()
    assertTrue(safeBak.Instr("user123") < 0 and safeBak.Instr("secretpass") < 0, "exportBackupJson omite credenciais da URL")
    storeDelete("favorites")

    print "TESTES BRS: " + m.passed.ToStr() + " ok, " + m.failed.ToStr() + " falhas"
    if m.failed > 0 then stop
end sub
