' CategoryTask.brs
' Busca sob demanda na API Xtream, fora da thread de render:
'   mode "category" -> itens de uma categoria, num no solto cujos filhos sao
'                      os itens; a cena os transplanta para a linha.
'   mode "series"   -> temporadas de uma serie, num no cujos filhos sao uma
'                      linha por temporada, ja com os episodios.

sub init()
    m.top.functionName = "runLoad"
end sub

sub runLoad()
    config = readConfig()

    ' EPG fatiado vem de URL publica: nao precisa do servidor.
    if m.top.mode = "epgindex"
        loadEpgIndex(config)
        return
    end if

    ' Servidor ja saiu da lista quando a limpeza roda: nao procura por ele.
    if m.top.mode = "purge"
        purgeSource(m.top.sourceId, m.top.purgePrefix)
        return
    end if

    source = invalid
    for each candidate in sourceList()
        if candidate.id = m.top.sourceId then source = candidate
    end for

    if source = invalid
        m.top.status = "servidor não encontrado"
        return
    end if

    if m.top.mode = "series"
        loadSeries(source, config)
    else if m.top.mode = "movie"
        loadMovie(source, config)
    else if m.top.mode = "seriesmeta"
        resMeta = xtreamSeriesInfo(source, m.top.seriesId, config)
        m.top.seriesMeta = resMeta.meta
        m.top.progress = ""
        m.top.status = "ok"
    else if m.top.mode = "tmdb"
        loadTmdb(source, config)
    else if m.top.mode = "account"
        ' Offline tambem e resposta: a tela precisa mostrar.
        m.top.account = xtreamAccount(source, config)
        m.top.status = "ok"
    else
        loadCategory(source, config)
    end if
end sub

' Indice do agregador: items[].id e o tvg-id da playlist, items[].file e o
' nome da fatia no mesmo diretorio do indice. O nome vem pronto, e e usado
' literal: a regra de traducao do tvg-id e do agregador, nao daqui.
sub loadEpgIndex(config as Object)
    response = fetchUrl(m.top.epgUrl, config.headers, config.timeoutSeconds)
    if response.body = ""
        m.top.status = "vazio"
        return
    end if
    trimmed = response.body.Trim()
    if trimmed.Left(1) = "<"
        xmlMap = parseXmltv(response.body)
        index = {}
        for each chId in xmlMap
            progs = []
            for each p in xmlMap[chId]
                progs.Push({ t: p.title, d: p.description, s: p.startAt, e: p.endAt })
            end for
            safeId = chId.Replace("/", "_").Replace(":", "_").Replace(" ", "_")
            slicePath = "cachefs:/xmltv-" + m.top.sourceId + "-" + safeId + ".json"
            if WriteAsciiFile(slicePath, FormatJson({ programmes: progs }))
                index[chId] = slicePath
            end if
        end for
        m.top.epgIndex = index
        m.top.progress = ""
        m.top.status = "ok"
        return
    end if

    parsed = ParseJson(response.body)
    if parsed = invalid or parsed.items = invalid
        m.top.status = "vazio"
        return
    end if

    base = baseOf(m.top.epgUrl)
    index = {}
    for each item in parsed.items
        if item.id <> invalid and item.file <> invalid then index[item.id] = base + item.file
    end for

    m.top.epgIndex = index
    m.top.progress = ""
    m.top.status = "ok"
end sub

function baseOf(url as String) as String
    for idx = url.Len() to 1 step -1
        if Mid(url, idx, 1) = "/" then return url.Left(idx)
    end for
    return url
end function

sub loadCategory(source as Object, config as Object)
    clock = CreateObject("roTimespan")
    m.loadPerf = invalid
    ' Campo do proprio no lido uma vez: cada leitura de m.top na Task e uma
    ' sincronizacao com a thread da tela, e o laco abaixo roda por item.
    kind = m.top.kind
    catName = m.top.categoryName
    m.top.progress = "Baixando " + catName + "..."
    entries = xtreamItems(source, kind, m.top.categoryId, catName, config)
    if entries.Count() = 0
        m.top.progress = ""
        m.top.status = "vazio"
        return
    end if
    itemsMs = clock.TotalMilliseconds()
    dedupCount = 0
    rawCount = entries.Count()
    if kind <> "canais"
        entries = dedupeEntries(entries)
        dedupCount = rawCount - entries.Count()
    end if
    if entries.Count() > 100 then m.top.progress = "Ordenando " + entries.Count().ToStr() + " itens..."
    caps = { hasYear: false, hasRating: false, hasAdded: false, hasDirector: false, hasGenre: false, hasPlot: false }
    for each entry in entries
        if entry.year <> invalid and entry.year > 0 then caps.hasYear = true
        if entry.rating <> invalid and entry.rating > 0 then caps.hasRating = true
        if entry.added <> invalid and entry.added > 0 then caps.hasAdded = true
        if entry.directorText <> invalid and entry.directorText <> "" then caps.hasDirector = true
        if entry.genreText <> invalid and entry.genreText <> "" then caps.hasGenre = true
        if entry.plotText <> invalid and entry.plotText <> "" then caps.hasPlot = true
    end for
    m.top.seriesMeta = caps
    sortEntries(entries, m.top.sortMode)
    sortMs = clock.TotalMilliseconds() - itemsMs

    ' Carga progressiva: o primeiro lote e pequeno, para a tela ganhar posteres
    ' logo; o resto vem em lotes maiores por tras. Cada lote completo vira um
    ' filho do outbox e chunkCount sobe.
    favSet = favoritesSet()
    aliases = itemAliasesMap()
    progress = {}
    if kind = "filmes" then progress = progressMap()
    outbox = CreateObject("roSGNode", "ContentNode")
    m.top.outbox = outbox

    ' O lote e montado solto, na Task, e so pendurado no outbox quando fecha.
    ' Depois de m.top.outbox o outbox e da thread da tela: criar o item direto
    ' nele custava uma sincronizacao entre threads por campo (medido na TV,
    ' Netflix com 1.792 series: 2.932 ms so nos nos).
    holder = CreateObject("roSGNode", "ContentNode")
    published = 0
    count = 0
    firstMs = 0
    for each entry in entries
        if aliases.Count() > 0
            if kind = "series"
                aKey = seriesFavoriteKey(source.id, valueTextOf(entry.id))
            else
                aKey = xtreamFavoriteKey(source.id, kind, valueTextOf(entry.id))
            end if
            al = aliases[aKey]
            if al <> invalid
                if al.name <> invalid and al.name <> "" then entry.name = al.name
                if al.num <> invalid and al.num <> "" then entry.channelNumber = al.num
                if al.poster <> invalid and al.poster <> "" then entry.logo = al.poster
            end if
        end if
        item = appendChannel(holder, entry, favSet, config.defaultStreamFormat, kind, source.id)
        if progress.Count() > 0
            amount = progress[mediaKey(entry.url)]
            if amount <> invalid then item.progressPct = amount
        end if
        count = count + 1

        batchFull = (count = config.firstBatchItems)
        if count > config.firstBatchItems then batchFull = ((count - config.firstBatchItems) MOD config.batchItems = 0)

        if batchFull
            outbox.appendChild(holder)
            published = published + 1
            if published = 1 then firstMs = clock.TotalMilliseconds()
            m.top.progress = "Carregando " + count.ToStr() + " / " + entries.Count().ToStr() + "..."
            m.top.chunkCount = published
            holder = CreateObject("roSGNode", "ContentNode")
        end if
    end for

    if holder.getChildCount() > 0
        outbox.appendChild(holder)
        published = published + 1
        if published = 1 then firstMs = clock.TotalMilliseconds()
        m.top.chunkCount = published
    end if

    ' Uma linha por categoria no console da TV (porta 8085): onde o tempo foi.
    perf = m.loadPerf
    if perf <> invalid
        totalMs = clock.TotalMilliseconds()
        buildMs = itemsMs - perf.readMs - perf.parseMs
        nodesMs = totalMs - itemsMs - sortMs
        line = "[carga] " + kind + " " + m.top.categoryName + ": " + entries.Count().ToStr() + " itens, " + perf.bytes.ToStr() + " bytes"
        if dedupCount > 0 then line = line + " (dedup " + dedupCount.ToStr() + ")"
        line = line + " | disco/rede " + perf.readMs.ToStr() + " | json " + perf.parseMs.ToStr() + " | itens " + buildMs.ToStr()
        line = line + " | ordem " + sortMs.ToStr() + " | nos " + nodesMs.ToStr() + " | 1o lote " + firstMs.ToStr() + " | total " + totalMs.ToStr() + " ms"
        print line
    end if
    m.top.progress = ""
    m.top.status = "ok"
end sub

' Tudo o que o servidor deixou: no cachefs, a lista M3U guardada, os caches
' de categoria, ficha, serie e TMDB (cat-<id>-*) e o indice da busca
' (idx-<id>-*); no registry, as entradas que apontam para ele.
sub purgeSource(sourceId as String, urlPrefix as String)
    if sourceId = "" then return
    fs = CreateObject("roFileSystem")
    removed = 0
    for each name in fs.GetDirectoryListing("cachefs:/")
        if name.Left(sourceId.Len() + 5) = "cat-" + sourceId + "-" or name.Left(sourceId.Len() + 5) = "idx-" + sourceId + "-" or name = "meloplayer-" + sourceId + ".m3u"
            if fs.Delete("cachefs:/" + name) then removed = removed + 1
        end if
    end for
    purgeSourceReferences(sourceId, urlPrefix)
    print "[servidor] " + sourceId + " apagado: " + removed.ToStr() + " arquivos do cache"
    m.top.progress = ""
    m.top.status = "ok"
end sub

' Remove duplicatas exatas (mesmo id ou mesmo titulo normalizado mantendo
' [L]/[LEG] separado de [D]/[DUB]), preservando o de maior nota ou mais recente.
function dedupeEntries(entries as Object) as Object
    seenId = {}
    seenTitle = {}
    out = []
    for each entry in entries
        idKey = valueTextOf(entry.id)
        skipDup = (idKey <> "" and seenId.DoesExist(idKey))
        if not skipDup
            titleKey = sortKeyOf(entry.name)
            lowerName = LCase(entry.name)
            if lowerName.Instr("[l]") >= 0 or lowerName.Instr("legendad") >= 0
                titleKey = titleKey + "|leg"
            else if lowerName.Instr("[d]") >= 0 or lowerName.Instr("dublad") >= 0
                titleKey = titleKey + "|dub"
            end if
            if seenTitle.DoesExist(titleKey)
                prevIdx = seenTitle[titleKey]
                prev = out[prevIdx]
                better = (entry.rating > prev.rating) or (entry.rating = prev.rating and entry.added > prev.added)
                if better then out[prevIdx] = entry
            else
                if idKey <> "" then seenId[idKey] = true
                seenTitle[titleKey] = out.Count()
                out.Push(entry)
            end if
        end if
    end for
    return out
end function

function valueTextOf(val as Dynamic) as String
    if val = invalid then return ""
    if type(val) = "roString" or type(val) = "String" then return val
    return val.ToStr()
end function

' Aqui, e nao na cena: 1.700 titulos ordenados na thread da Task nao travam
' a tela. Evita calcular sortKeyOf quando ordenando por data, nota ou aleatorio
' (cortando ~90% do tempo de ordem em categorias grandes como Netflix).
sub sortEntries(entries as Object, mode as String)
    if mode = "" or entries.Count() <= 1 then return
    if mode = "aleatorio"
        for idx = entries.Count() - 1 to 1 step -1
            swapIdx = Rnd(idx + 1) - 1
            tmp = entries[idx]
            entries[idx] = entries[swapIdx]
            entries[swapIdx] = tmp
        end for
        return
    end if
    if mode = "recentes" and entries[0].added <> invalid
        entries.SortBy("added", "r")
        return
    end if
    if mode = "ano" and entries[0].year <> invalid
        entries.SortBy("year", "r")
        return
    end if
    if mode = "nota" and entries[0].rating <> invalid
        entries.SortBy("rating", "r")
        return
    end if
    for each entry in entries
        entry.sortKey = sortKeyOf(entry.name)
    end for
    if mode = "za"
        entries.SortBy("sortKey", "r")
    else
        entries.SortBy("sortKey", "i")
    end if
end sub

' Ficha de filme: provedor, e o TMDB no que ficou vazio. O resultado fica em
' disco pelo mesmo tmdbCacheMinutes: a ficha de um filme quase nao muda.
' Lista M3U nao tem API: so o que a playlist trouxe (titulo e capa).
' "movie2": a ficha gravada antes da regra da capa (tmdbFindMovie) podia ser
' de outro filme; o nome novo do arquivo deixa a antiga para tras.
sub loadMovie(source as Object, config as Object)
    cached = readCategoryCache(source, "movie2", m.top.streamId, config.tmdbCacheMinutes)
    if cached <> ""
        meta = ParseJson(cached)
        if meta <> invalid
            m.top.seriesMeta = meta
            m.top.status = "ok"
            return
        end if
    end if

    meta = {}
    if source.mode = "xtream" then meta = xtreamMovieInfo(source, m.top.streamId, config)
    if config.tmdbToken <> "" then tmdbMovieFill(meta, m.top.seriesName, valueOrBlank(meta.year), config)
    writeCategoryCache(source, "movie2", m.top.streamId, FormatJson(meta))
    m.top.seriesMeta = meta
    m.top.progress = ""
    m.top.status = "ok"
end sub

' Episodios pelo TMDB, com o resultado guardado em disco por tmdbCacheMinutes:
' a busca da serie mais uma chamada por temporada so na primeira vez.
sub loadTmdb(source as Object, config as Object)
    if config.tmdbToken = ""
        m.top.status = "vazio"
        return
    end if

    cached = readCategoryCache(source, "tmdb", m.top.seriesId, config.tmdbCacheMinutes)
    if cached <> ""
        data = ParseJson(cached)
        if data <> invalid
            m.top.tmdb = data
            m.top.status = "ok"
            return
        end if
    end if

    data = tmdbEpisodes(m.top.seriesMeta, m.top.seriesName, m.top.seasonList, config)
    if data.Count() = 0
        m.top.status = "vazio"
        return
    end if
    writeCategoryCache(source, "tmdb", m.top.seriesId, FormatJson(data))
    m.top.tmdb = data
    m.top.progress = ""
    m.top.status = "ok"
end sub

sub loadSeries(source as Object, config as Object)
    result = xtreamSeriesInfo(source, m.top.seriesId, config)
    seasons = result.seasons
    m.top.seriesMeta = result.meta
    if seasons.Count() = 0
        m.top.status = "vazio"
        return
    end if

    root = CreateObject("roSGNode", "ContentNode")
    favSet = favoritesSet()
    seriesLogo = m.top.seriesLogo
    for each season in seasons
        row = root.CreateChild("ContentNode")
        row.title = "Temporada " + season.season
        ' Numero puro, para casar com o TMDB depois.
        row.id = season.season
        for each episode in season.episodes
            ' Episodio nao tem capa propria na API: herda a da serie.
            if seriesLogo <> "" then episode.logo = seriesLogo
            item = appendChannel(row, episode, favSet, config.defaultStreamFormat, "series", source.id)
            item.episodeNumber = episode.episodeNumber
        end for
    end for

    m.top.items = root
    m.top.progress = ""
    m.top.status = "ok"
end sub
