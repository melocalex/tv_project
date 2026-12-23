' Xtream.brs
' Cliente da player_api.php.
'
' Por que existe: a lista do provedor do Alex, baixada por get.php, tem 102 MB
' e 382.286 entradas. Isso nao cabe na memoria desta TV, nem como string nem
' como no de SceneGraph. A mesma conta pela player_api devolve 3,6 KB de
' categorias, e os itens de uma categoria por vez. Alem de caber, e de la que
' saem temporada, episodio e EPG prontos, sem adivinhar nada do nome.

function xtreamBase(source as Object) as String
    base = source.host
    while base.Len() > 0 and base.Right(1) = "/"
        base = base.Left(base.Len() - 1)
    end while
    return base
end function

function xtreamApiUrl(source as Object, action as String, extra as String) as String
    escaper = CreateObject("roUrlTransfer")
    url = xtreamBase(source) + "/player_api.php?username=" + escaper.Escape(source.user) + "&password=" + escaper.Escape(source.pass)
    if action <> "" then url = url + "&action=" + action
    if extra <> "" then url = url + "&" + extra
    return url
end function

' Os tres tipos de midia, com o nome que a API usa em cada um.
function xtreamActions(kind as String) as Object
    if kind = "filmes" then return { categories: "get_vod_categories", items: "get_vod_streams", idField: "stream_id", path: "movie" }
    if kind = "series" then return { categories: "get_series_categories", items: "get_series", idField: "series_id", path: "series" }
    return { categories: "get_live_categories", items: "get_live_streams", idField: "stream_id", path: "live" }
end function

' URL de reproducao. O container de live e m3u8; filme e episodio vem com a
' extensao propria no campo container_extension.
' O meio da URL (host/usuario/senha escapados) e o mesmo para todo item do
' servidor: monta uma vez por thread, e nao um roUrlTransfer por item (1.792
' por categoria na Netflix).
function xtreamStreamUrl(source as Object, path as String, id as String, extension as String) as String
    key = source.id + chr(9) + source.user + chr(9) + source.pass
    if m.xtreamPrefix = invalid then m.xtreamPrefix = {}
    prefix = m.xtreamPrefix[key]
    if prefix = invalid
        escaper = CreateObject("roUrlTransfer")
        prefix = { base: xtreamBase(source) + "/", creds: "/" + escaper.Escape(source.user) + "/" + escaper.Escape(source.pass) + "/" }
        m.xtreamPrefix[key] = prefix
    end if
    suffix = extension
    if suffix = "" then suffix = "m3u8"
    return prefix.base + path + prefix.creds + id + "." + suffix
end function

' Devolve [{ id, name }] ou [] quando falha. Usa cache em disco e timeout curto
' para nao travar a abertura quando um servidor esta lento ou fora do ar.
function xtreamCategories(source as Object, kind as String, config as Object) as Object
    actions = xtreamActions(kind)
    url = xtreamApiUrl(source, actions.categories, "")
    body = readCategoryCache(source, "cats", kind, config.categoryCacheMinutes)
    if body = ""
        shortTimeout = config.timeoutSeconds
        if shortTimeout <= 0 or shortTimeout > 8 then shortTimeout = 8
        resp = fetchUrl(url, config.headers, shortTimeout)
        if resp.body <> ""
            check = ParseJson(resp.body)
            if check <> invalid and type(check) = "roArray"
                body = resp.body
                writeCategoryCache(source, "cats", kind, body)
            end if
        end if
        if body = "" then body = readCategoryCache(source, "cats", kind, 999999)
    end if
    parsed = invalid
    if body <> "" then parsed = ParseJson(body)

    out = []
    if parsed = invalid or type(parsed) <> "roArray" then return out

    for each entry in parsed
        if entry.category_id <> invalid
            out.Push({ id: xtreamText(entry.category_id), name: xtreamText(entry.category_name) })
        end if
    end for

    return out
end function

' Itens de uma categoria, no mesmo formato que o parser de M3U produz, para a
' grade nao precisar saber de onde veio.
function xtreamItems(source as Object, kind as String, categoryId as String, categoryName as String, config as Object) as Object
    actions = xtreamActions(kind)
    url = xtreamApiUrl(source, actions.items, "category_id=" + categoryId)

    ' Tempo de cada etapa, para a linha "[carga]" do console (m.loadPerf).
    clock = CreateObject("roTimespan")
    body = categoryJson(source, kind, categoryId, url, config)
    readMs = clock.TotalMilliseconds()
    parsed = invalid
    if body <> "" then parsed = ParseJson(body)
    parseMs = clock.TotalMilliseconds() - readMs
    m.loadPerf = { readMs: readMs, parseMs: parseMs, bytes: body.Len() }

    ' Cache que nao abre (gravacao interrompida, ou a pre-carga ainda
    ' escrevendo): vai a rede em vez de dar a categoria como vazia.
    if parsed = invalid
        response = fetchUrl(url, config.headers, config.timeoutSeconds)
        if response.body <> ""
            parsed = ParseJson(response.body)
            if parsed <> invalid then writeCategoryCache(source, kind, categoryId, response.body)
        end if
    end if

    out = []
    if parsed = invalid or type(parsed) <> "roArray" then return out

    for each entry in parsed
        id = xtreamText(entry[actions.idField])
        if id <> ""
            item = {
                name: xtreamText(entry.name),
                logo: xtreamText(entry.stream_icon),
                url: "",
                group: categoryName,
                id: id,
                streamFormat: ""
            }

            if item.logo = "" then item.logo = xtreamText(entry.cover)

            ' Para ordenar e filtrar: data, nota, ano e metadados opcionais.
            item.added = xtreamText(entry.added).ToInt()
            if item.added = 0 then item.added = xtreamText(entry.last_modified).ToInt()
            item.rating = Val(xtreamText(entry.rating))
            if item.rating = 0 then item.rating = Val(xtreamText(entry.rating_5based)) * 2
            yearRaw = xtreamText(entry.year)
            if yearRaw = "" then yearRaw = xtreamText(entry.release_date).Left(4)
            if yearRaw = "" then yearRaw = xtreamText(entry.releaseDate).Left(4)
            yearNum = yearRaw.ToInt()
            if yearNum >= 1900 and yearNum <= 2035
                item.year = yearNum
                item.yearText = yearNum.ToStr()
            else
                item.year = 0
                item.yearText = ""
            end if
            if item.rating > 0
                tenths = Int(item.rating * 10 + 0.5)
                item.ratingText = (tenths \ 10).ToStr() + "." + (tenths MOD 10).ToStr()
            else
                item.ratingText = ""
            end if
            if kind <> "canais"
                item.genreText = xtreamText(entry.genre)
                item.plotText = xtreamText(entry.plot)
                if item.plotText = "" then item.plotText = xtreamText(entry.description)
                item.directorText = xtreamText(entry.director)
                item.castText = xtreamText(entry.cast)
                if item.castText = "" then item.castText = xtreamText(entry.actors)
                item.durationText = xtreamText(entry.duration)
                if item.durationText = "" then item.durationText = xtreamText(entry.episode_run_time)
                if item.durationText = "None" or item.durationText = "0" then item.durationText = ""
                item.extText = UCase(xtreamText(entry.container_extension))
                rawBd = entry.backdrop_path
                if rawBd <> invalid
                    if type(rawBd) = "roArray" and rawBd.Count() > 0
                        item.backdropUrl = xtreamText(rawBd[0])
                    else
                        if m.backdropRe = invalid then m.backdropRe = CreateObject("roRegex", "https?://[^'" + Chr(34) + "\]\s]+", "")
                        bdMatch = m.backdropRe.Match(xtreamText(rawBd))
                        if bdMatch.Count() > 0 then item.backdropUrl = bdMatch[0]
                    end if
                end if
                ' Resumo curto para a 2a linha da lista (ex.: "2020  ·  ★ 7.6").
                subParts = []
                if item.yearText <> "" then subParts.Push(item.yearText)
                if item.ratingText <> "" then subParts.Push("★ " + item.ratingText)
                if item.genreText <> "" and subParts.Count() < 2 then subParts.Push(item.genreText.Split(",")[0].Trim())
                if subParts.Count() > 0
                    lineText = subParts[0]
                    for sIdx = 1 to subParts.Count() - 1
                        lineText = lineText + "  ·  " + subParts[sIdx]
                    end for
                    item.nowText = lineText
                end if
            end if

            if kind = "series"
                ' Serie nao tem URL propria: o que se toca e o episodio, e ele
                ' so aparece depois de get_series_info.
                item.seriesId = id
            else
                extension = xtreamText(entry.container_extension)
                if kind = "canais" then extension = "m3u8"
                item.url = xtreamStreamUrl(source, actions.path, id, extension)
                item.streamFormat = streamFormatFor(item.url, config.defaultStreamFormat)
                item.epgId = xtreamText(entry.epg_channel_id)
                item.streamId = id
                item.channelNumber = xtreamText(entry.num)
                if kind = "canais"
                    item.tvArchive = (xtreamText(entry.tv_archive) = "1")
                    item.tvArchiveDuration = xtreamText(entry.tv_archive_duration).ToInt()
                end if
            end if

            out.Push(item)
        end if
    end for

    return out
end function

' ----------------------------------------------- cache de categoria em disco
'
' Rede era 40% da carga de uma categoria grande (1,3 a 1,7 s na Netflix). O
' JSON cru vai para cachefs; abrir de novo nao toca na rede. A data fica na
' primeira linha do proprio arquivo, e nao no registry, que tem 16 KB por
' canal e nao comporta uma chave por categoria.

function categoryCacheFile(source as Object, kind as String, categoryId as String) as String
    return "cachefs:/cat-" + source.id + "-" + kind + "-" + categoryId + ".json"
end function

' JSON da categoria: do disco se estiver valido, senao da rede (e grava).
function categoryJson(source as Object, kind as String, categoryId as String, url as String, config as Object) as String
    cached = readCategoryCache(source, kind, categoryId, config.categoryCacheMinutes)
    if cached <> "" then return cached

    response = fetchUrl(url, config.headers, config.timeoutSeconds)
    if response.body <> "" then writeCategoryCache(source, kind, categoryId, response.body)
    return response.body
end function

function readCategoryCache(source as Object, kind as String, categoryId as String, maxAgeMinutes as Integer) as String
    path = categoryCacheFile(source, kind, categoryId)
    if not fileExists(path) then return ""

    raw = ReadAsciiFile(path)
    if raw = invalid or raw = "" then return ""

    newline = raw.Instr(chr(10))
    if newline <= 0 then return ""
    savedAt = raw.Left(newline).ToInt()
    now = CreateObject("roDateTime").AsSeconds()
    if savedAt = 0 or (now - savedAt) > maxAgeMinutes * 60 then return ""

    return raw.Mid(newline + 1)
end function

sub writeCategoryCache(source as Object, kind as String, categoryId as String, body as String)
    savedAt = CreateObject("roDateTime").AsSeconds()
    path = categoryCacheFile(source, kind, categoryId)
    ' Se o cachefs estiver cheio a gravacao falha, e tudo bem: na proxima vez
    ' a categoria so vem da rede.
    ' ToStr, nao Str: na Roku Str recebe Float e um epoch de 10 digitos sai
    ' "1.79282e+09", que ToInt le como 1 e o cache parece sempre vencido.
    WriteAsciiFile(path, savedAt.ToStr() + chr(10) + body)
end sub

' Aquece o disco sem montar no nenhum: so baixa o JSON se nao houver cache.
sub prefetchCategory(source as Object, kind as String, categoryId as String, config as Object)
    if readCategoryCache(source, kind, categoryId, config.categoryCacheMinutes) <> "" then return
    actions = xtreamActions(kind)
    url = xtreamApiUrl(source, actions.items, "category_id=" + categoryId)
    response = fetchUrl(url, config.headers, config.timeoutSeconds)
    if response.body <> "" then writeCategoryCache(source, kind, categoryId, response.body)
end sub

' Temporadas e episodios de uma serie: [{ season, episodes: [item] }].
' Temporadas e a ficha da serie: { seasons, meta }. O provedor nao manda nome,
' sinopse nem imagem por episodio (medido em 8 series: tmdb_id vazio,
' cover_big null, title so "Serie S01E01"); sinopse, ano, genero, nota e
' fundo sao da serie inteira.
function xtreamSeriesInfo(source as Object, seriesId as String, config as Object) as Object
    ' Fica em disco pelo mesmo categoryCacheMinutes das categorias: abrir a
    ' mesma serie de novo nao toca na rede (episodio novo chega na proxima).
    url = xtreamApiUrl(source, "get_series_info", "series_id=" + seriesId)
    parsed = invalid
    body = categoryJson(source, "serieinfo", seriesId, url, config)
    if body <> "" then parsed = ParseJson(body)

    result = { seasons: [], meta: {} }
    if parsed = invalid then return result
    if parsed.info <> invalid then result.meta = xtreamSeriesMeta(parsed.info)
    if parsed.episodes = invalid then return result

    for each seasonKey in parsed.episodes
        episodes = []
        for each entry in parsed.episodes[seasonKey]
            id = xtreamText(entry.id)
            if id <> ""
                episodes.Push({
                    name: episodeLabel(entry),
                    logo: "",
                    url: xtreamStreamUrl(source, "series", id, xtreamText(entry.container_extension)),
                    group: "Temporada " + seasonKey,
                    id: id,
                    streamFormat: "",
                    episodeNumber: xtreamText(entry.episode_num)
                })
            end if
        end for
        if episodes.Count() > 0 then result.seasons.Push({ season: seasonKey, episodes: episodes })
    end for

    return result
end function

function xtreamSeriesMeta(info as Object) as Object
    year = xtreamText(info.year)
    if year = "" then year = xtreamText(info.release_date).Left(4)
    if year = "" then year = xtreamText(info.releasedate).Left(4)
    if year = "" then year = xtreamText(info.releaseDate).Left(4)

    ' backdrop_path vem como lista JSON ou como texto de lista Python
    ' ("['https://...']"), conforme o painel: pega a primeira URL.
    backdrop = ""
    raw = info.backdrop_path
    if type(raw) = "roArray" and raw.Count() > 0
        backdrop = xtreamText(raw[0])
    else
        if m.backdropRe = invalid then m.backdropRe = CreateObject("roRegex", "https?://[^'" + Chr(34) + "\]\s]+", "")
        match = m.backdropRe.Match(xtreamText(raw))
        if match.Count() > 0 then backdrop = match[0]
    end if

    plot = xtreamText(info.plot)
    if plot = "" then plot = xtreamText(info.description)
    cast = xtreamText(info.cast)
    if cast = "" then cast = xtreamText(info.actors)

    return {
        plot: plot,
        year: year,
        genre: xtreamText(info.genre),
        rating: xtreamText(info.rating_5based),
        cast: cast,
        director: xtreamText(info.director),
        trailer: xtreamText(info.youtube_trailer),
        backdrop: backdrop,
        ' Capa do TMDB, quando e de la: desempata a busca da serie no TMDB.
        cover: xtreamText(info.cover)
    }
end function

' Ficha de um filme pelo get_vod_info: o que o provedor tiver. Medido em 6
' filmes: 4 com sinopse, genero, fundo e tmdb_id; nenhum com elenco; alguns
' so com a duracao. O TMDB completa o resto (tmdbMovieFill).
function xtreamMovieInfo(source as Object, vodId as String, config as Object) as Object
    parsed = xtreamFetchJson(xtreamApiUrl(source, "get_vod_info", "vod_id=" + vodId), config)
    if parsed = invalid or parsed.info = invalid then return {}
    info = parsed.info
    meta = xtreamSeriesMeta(info)
    meta.director = xtreamText(info.director)
    if meta.cast = "" then meta.cast = xtreamText(info.actors)
    meta.duration = xtreamText(info.duration)
    if meta.duration = "None" then meta.duration = ""
    ' O get_vod_info traz a nota em 0-10; a ficha mostra 0-5, como a de serie.
    if (meta.rating = "" or meta.rating = "0") and Val(xtreamText(info.rating)) > 0 then meta.rating = ratingFive(Val(xtreamText(info.rating)))
    meta.tmdbId = xtreamText(info.tmdb_id)
    if meta.cover = "" then meta.cover = xtreamText(info.movie_image)
    return meta
end function

' Nota de 0-10 para 0-5 com uma casa: 7.4 -> "3.7".
function ratingFive(ten as Float) as String
    tenths = Int(ten * 5 + 0.5)
    return (tenths \ 10).ToStr() + "." + (tenths MOD 10).ToStr()
end function

' "O11ZE S02E04" vira "Episodio 4". Se sobrar nome depois do SxxEyy, ele vai
' junto: "Episodio 4 · O Retorno".
function episodeLabel(entry as Object) as String
    title = xtreamText(entry.title)
    number = xtreamText(entry.episode_num)
    if number = "" then return title

    label = "Episódio " + number
    if m.episodeNameRe = invalid then m.episodeNameRe = CreateObject("roRegex", "S\d+\s*E\d+\s*[-:]?\s*(.*)$", "i")
    match = m.episodeNameRe.Match(title)
    if match.Count() > 1 and match[1].Trim() <> "" then label = label + " · " + match[1].Trim()
    return label
end function

' Programacao curta de um canal: [{ title, start, end }]. Pequeno de proposito,
' carregado so para o canal em foco.
' limit 4 cobre a previa (agora + 2 proximos); o Guia pede 12, umas horas.
function xtreamShortEpg(source as Object, streamId as String, config as Object, limit = 4 as Integer) as Object
    parsed = xtreamFetchJson(xtreamApiUrl(source, "get_short_epg", "stream_id=" + streamId + "&limit=" + limit.ToStr()), config)

    out = []
    if parsed = invalid or parsed.epg_listings = invalid then return out

    for each entry in parsed.epg_listings
        out.Push({
            title: xtreamDecode(xtreamText(entry.title)),
            description: xtreamDecode(xtreamText(entry.description)),
            startAt: xtreamText(entry.start_timestamp).ToInt(),
            endAt: xtreamText(entry.stop_timestamp).ToInt()
        })
    end for

    return out
end function

' Dados da conta no handshake da API: validade e limite de telas. Foi assim
' que se descobriu que a conta do Alex aceita uma conexao so - e por isso o
' app mostra o limite em vez de deixar o usuario descobrir pela queda.
' Devolve sempre um objeto: reachable falso quando o servidor nao respondeu,
' para a tela dizer "offline" em vez de ficar sem informacao. latencyMs e o
' tempo da propria chamada, que ja precisava ser feita.
function xtreamAccount(source as Object, config as Object) as Object
    clock = CreateObject("roTimespan")
    parsed = xtreamFetchJson(xtreamApiUrl(source, "", ""), config)
    elapsed = clock.TotalMilliseconds()

    if parsed = invalid or parsed.user_info = invalid
        return { reachable: false, latencyMs: -1, status: "", expDate: 0, maxConnections: "", activeConnections: "" }
    end if

    info = parsed.user_info
    return {
        reachable: true,
        latencyMs: elapsed,
        status: xtreamText(info.status),
        expDate: xtreamText(info.exp_date).ToInt(),
        maxConnections: xtreamText(info.max_connections),
        activeConnections: xtreamText(info.active_cons)
    }
end function

' A API devolve titulo e descricao do EPG em base64.
function xtreamDecode(value as String) as String
    if value = "" then return ""
    decoded = CreateObject("roByteArray")
    decoded.FromBase64String(value)
    text = decoded.ToAsciiString()
    if text = "" then return value
    return text
end function

' A API mistura numero e string no mesmo campo conforme o painel.
function xtreamText(value as Dynamic) as String
    if value = invalid then return ""
    if type(value) = "roString" or type(value) = "String" then return value
    ' Campo vazio as vezes vem como lista ([]) ou objeto: nao e texto.
    if GetInterface(value, "ifToStr") = invalid then return ""
    ' Str passa por Float e corrompe inteiro com mais de 7 digitos.
    return value.ToStr()
end function

function xtreamFetchJson(url as String, config as Object) as Object
    response = fetchUrl(url, config.headers, config.timeoutSeconds)
    if response.body = "" then return invalid
    return ParseJson(response.body)
end function
