' PlaylistTask.brs
' Monta as tres secoes. Roda fora da thread de render.
'
' Servidor Xtream: so as categorias, que sao poucos KB. Os itens de cada uma
' sao buscados quando o usuario chega nela (CategoryTask). Medido na conta do
' Alex: get.php devolve 102 MB e 382.286 entradas, que nao cabem nesta TV;
' as categorias pela player_api somam menos de 8 KB.
'
' Lista M3U: baixada e interpretada inteira, como sempre - lista M3U pessoal
' e pequena, e nao ha API para pedir por partes.

function cacheFileFor(id as String) as String
    return "cachefs:/meloplayer-" + id + ".m3u"
end function

function sectionKinds() as Object
    return ["canais", "filmes", "series"]
end function

sub init()
    m.top.functionName = "runLoad"
end sub

sub runLoad()
    config = readConfig()
    m.prefetch = []
    seedSources(config.sources)
    seedPrefs(config)
    m.top.maxLoadedCategories = config.maxLoadedCategories
    m.top.maxLoadedItems = config.maxLoadedItems
    m.top.uiConfig = {
        expiryWarnDays: config.expiryWarnDays,
        expiryAlertDays: config.expiryAlertDays,
        slowLatencyMs: config.slowLatencyMs,
        badLatencyMs: config.badLatencyMs,
        adultKeywords: config.adultKeywords,
        ' So o sim/nao: o token fica na Task, a cena nao precisa dele.
        tmdbEnabled: (config.tmdbToken <> "")
    }

    sources = enabledSources()
    if sources.Count() = 0
        if config.url = "" and config.file = ""
            m.top.status = "onboarding"
            return
        end if
        loadFromPackage(config)
        return
    end if

    roots = newRoots()
    counts = newCounts()
    merged = { groupOrder: [], groups: {}, total: 0 }
    failures = []
    epgSources = []
    labels = []
    usedCache = false

    for each source in sources
        if source.mode = "xtream"
            added = addXtreamCategories(source, config, roots, counts)
            if added = 0
                failures.Push(source.name + ": nenhuma categoria")
            else
                labels.Push(source.name)
            end if
        else
            m.top.progressInfo = { stage: "download", source: source.name, done: 0, total: 0, pct: -1 }
            m.top.progress = "Downloading " + source.name + "..."
            result = loadSource(source, config)
            if result.text = ""
                failures.Push(source.name + ": " + result.error)
            else
                if result.fromCache then usedCache = true
                labels.Push(source.name)
                m.top.progressInfo = { stage: "parse", source: source.name, done: 0, total: 0, pct: 20 }
                mergeParsed(merged, parseM3U(result.text, m.top), source.id)
                ' Lista com EPG fatiado (indice JSON opcional do usuario).
                if source.epgUrl <> invalid and source.epgUrl <> ""
                    epgSources.Push({ sourceId: source.id, epgUrl: source.epgUrl })
                end if
            end if
        end if
    end for

    if merged.total > 0
        m.top.progressInfo = { stage: "build", source: "", done: 0, total: merged.total, pct: 52 }
        m.top.progress = "Building " + merged.total.ToStr() + " items..."
        appendSections(roots, counts, buildSections(merged, favoritesSet(), config.defaultStreamFormat, m.top))
    end if

    m.top.sourceLabel = joinWith(labels, " + ")

    if totalGroups(counts) = 0
        m.top.status = "Nenhuma lista carregou. " + joinWith(failures, " · ")
        return
    end if

    ' Antes do status "ok": a cena le os dois juntos quando ele chega.
    m.top.epgSources = epgSources
    publish(roots, counts, usedCache)

    ' Carregou em parte: mostra a grade e diz o que faltou.
    if failures.Count() > 0 then m.top.warning = "Falhou: " + joinWith(failures, " · ")

    ' A grade ja esta na tela. Agora, por tras, o indice de busca das listas
    ' M3U: a SearchTask procura nele como no do Xtream, e a tela nao varre
    ' a lista a cada tecla.
    if merged.total > 0
        writeM3uIndexes(merged, config)
        m.top.m3uIndexReady = true
    end if

    ' Depois aquece o disco com o JSON das primeiras categorias de Filmes e
    ' Series: a primeira abertura delas sai sem esperar rede. So JSON cru,
    ' nenhum no: nao gasta memoria da TV.
    for each job in m.prefetch
        prefetchCategory(job.source, job.kind, job.categoryId, config)
    end for
end sub

' Mesmo formato do indice da SearchTask (chave, nome, id, extensao, capa,
' categoria, EPG, numero), mais a URL na nona coluna: na M3U ela nao se
' remonta a partir de um id. Um arquivo por lista e secao. Categoria adulta
' fica de fora, como no Xtream.
sub writeM3uIndexes(merged as Object, config as Object)
    files = {}
    sep = chr(9)
    for each groupName in merged.groupOrder
        entries = merged.groups[groupName]
        if entries.Count() > 0 and not adultGroup(groupName, config.adultKeywords)
            kind = sectionFor(entries[0].url, groupName)
            group = indexText(groupName)
            for each entry in entries
                fileKey = entry.sourceId + sep + kind
                lines = files[fileKey]
                if lines = invalid
                    lines = []
                    files[fileKey] = lines
                end if
                name = indexText(entry.name)
                epg = ""
                if entry.epgId <> invalid then epg = indexText(entry.epgId)
                lines.Push(sortKeyOf(name) + sep + name + sep + sep + sep + indexText(entry.logo) + sep + group + sep + epg + sep + sep + indexText(entry.url))
            end for
        end if
    end for

    savedAt = CreateObject("roDateTime").AsSeconds().ToStr()
    for each fileKey in files
        parts = fileKey.Split(sep)
        WriteAsciiFile("cachefs:/idx-" + parts[0] + "-" + parts[1] + ".txt", savedAt + chr(10) + files[fileKey].Join(chr(10)))
    end for
end sub

function adultGroup(name as String, keywords as Dynamic) as Boolean
    if keywords = invalid then return false
    text = normalizeText(name)
    for each word in keywords
        if text.Instr(LCase(word)) >= 0 then return true
    end for
    return false
end function

' Tab e quebra de linha sao os separadores do arquivo.
function indexText(text as Dynamic) as String
    if text = invalid then return ""
    return text.Replace(chr(9), " ").Replace(chr(10), " ").Replace(chr(13), " ")
end function

' Uma linha por categoria, com um item de espera: RowList nao desenha linha
' vazia, e sem ela o usuario nao teria onde parar para disparar a carga.
function addXtreamCategories(source as Object, config as Object, roots as Object, counts as Object) as Integer
    added = 0
    stepNum = 0
    for each kind in sectionKinds()
        stepNum = stepNum + 1
        m.top.progressInfo = { stage: "categories", source: source.name, done: stepNum, total: 3, pct: Int((stepNum - 1) * 33) + 10 }
        m.top.progress = "Categories: " + source.name + "..."
        queued = 0
        for each category in xtreamCategories(source, kind, config)
            ' Canais sao leves e a primeira categoria abre na hora; o que
            ' pesa e Filmes e Series (Netflix: 1.792 itens, 1,35 MB).
            if kind <> "canais" and queued < config.prefetchCategories
                m.prefetch.Push({ source: source, kind: kind, categoryId: category.id })
                queued = queued + 1
            end if

            row = roots[kind].CreateChild("CategoryRow")
            row.id = kind
            row.title = category.name
            row.sourceId = source.id
            row.kind = kind
            row.categoryId = category.id
            addPlaceholder(row, kind, "Carregando...")

            counts[kind].groups = counts[kind].groups + 1
            added = added + 1
        end for
    end for
    return added
end function

' Sem nenhuma lista cadastrada: usa o que veio no pacote, que por padrao e a
' lista de validacao.
sub loadFromPackage(config as Object)
    text = ""

    if config.url <> ""
        m.top.sourceLabel = config.url
        result = loadSource(packageSource(config.url), config)
        text = result.text
        if text = ""
            m.top.status = result.error
            return
        end if
    else
        m.top.sourceLabel = config.file
        if fileExists(config.file)
            text = ReadAsciiFile(config.file)
            if text = invalid then text = ""
        end if
        if text = ""
            m.top.status = "Não consegui ler a lista em " + config.file
            return
        end if
    end if

    merged = { groupOrder: [], groups: {}, total: 0 }
    mergeParsed(merged, parseM3U(text))

    if merged.total = 0
        m.top.status = "A lista foi lida mas não tem nenhum canal (" + m.top.sourceLabel + ")"
        return
    end if

    sections = buildSections(merged, favoritesSet(), config.defaultStreamFormat)
    publish(sections.roots, sections.counts, false)
end sub

function packageSource(url as String) as Object
    source = sourceTemplate()
    source.id = "pacote"
    source.name = "lista do pacote"
    source.url = url
    return source
end function

function newRoots() as Object
    return {
        canais: CreateObject("roSGNode", "ContentNode"),
        filmes: CreateObject("roSGNode", "ContentNode"),
        series: CreateObject("roSGNode", "ContentNode")
    }
end function

function newCounts() as Object
    return {
        canais: { items: 0, groups: 0 },
        filmes: { items: 0, groups: 0 },
        series: { items: 0, groups: 0 }
    }
end function

function totalGroups(counts as Object) as Integer
    return counts.canais.groups + counts.filmes.groups + counts.series.groups
end function

' Passa as linhas montadas de uma M3U para as raizes comuns. Tira do pai
' antigo explicitamente antes de pendurar no novo, para nao depender de como o
' firmware trata um no que ja tem pai.
sub appendSections(roots as Object, counts as Object, sections as Object)
    for each kind in sectionKinds()
        origin = sections.roots[kind]
        while origin.getChildCount() > 0
            child = origin.getChild(0)
            origin.removeChildIndex(0)
            roots[kind].appendChild(child)
        end while
        counts[kind].items = counts[kind].items + sections.counts[kind].items
        counts[kind].groups = counts[kind].groups + sections.counts[kind].groups
    end for
end sub

sub publish(roots as Object, counts as Object, fromCache as Boolean)
    m.top.contentCanais = roots.canais
    m.top.contentFilmes = roots.filmes
    m.top.contentSeries = roots.series
    m.top.counts = counts
    m.top.total = counts.canais.items + counts.filmes.items + counts.series.items
    m.top.groupCount = totalGroups(counts)
    m.top.fromCache = fromCache
    m.top.status = "ok"
end sub

' sourceId marca cada canal com o servidor de origem: e por ele que a cena
' acha o indice de EPG certo quando ha varias listas combinadas.
sub mergeParsed(target as Object, parsed as Object, sourceId = "" as String)
    for each groupName in parsed.groupOrder
        if not target.groups.DoesExist(groupName)
            target.groups[groupName] = []
            target.groupOrder.Push(groupName)
        end if

        entries = parsed.groups[groupName]
        for each entry in entries
            entry.sourceId = sourceId
            target.groups[groupName].Push(entry)
        end for
        target.total = target.total + entries.Count()
    end for
end sub

function joinWith(parts as Object, separator as String) as String
    out = ""
    for each part in parts
        if out <> "" then out = out + separator
        out = out + part
    end for
    return out
end function

' Lista M3U. Devolve { text, fromCache, error }.
function loadSource(source as Object, config as Object) as Object
    result = { text: "", fromCache: false, error: "" }
    url = sourceUrlFor(source)
    if url = ""
        result.error = "sem URL"
        return result
    end if

    if not m.top.forceRefresh
        ttlMin = config.cacheMinutes
        userHours = refreshIntervalHours()
        if userHours > 0 then ttlMin = userHours * 60
        result.text = readCache(source.id, url, ttlMin)
        if result.text <> ""
            result.fromCache = true
            return result
        end if
    end if

    download = fetchUrlWithTick(url, config.headers, config.timeoutSeconds, source.name)
    if download.body <> ""
        result.text = download.body
        writeCache(source.id, url, download.body)
        return result
    end if

    result.error = downloadErrorText(download.code, config.timeoutSeconds)

    ' Rede falhou: um cache vencido ainda e melhor que tela vazia.
    result.text = readCache(source.id, url, -1)
    result.fromCache = (result.text <> "")
    return result
end function

' maxAgeMinutes negativo aceita cache de qualquer idade.
function readCache(id as String, url as String, maxAgeMinutes as Integer) as String
    if storeRead("cacheUrl-" + id) <> url then return ""

    savedAt = storeRead("cacheAt-" + id).ToInt()
    if savedAt = 0 then return ""

    if maxAgeMinutes >= 0
        now = CreateObject("roDateTime").AsSeconds()
        if (now - savedAt) > (maxAgeMinutes * 60) then return ""
    end if

    path = cacheFileFor(id)
    if not fileExists(path) then return ""

    body = ReadAsciiFile(path)
    if body = invalid then return ""
    return body
end function

' Download nao-bloqueante com timeout de inatividade (cancela apenas se os
' dados pararem de chegar por timeoutSeconds), suportando listas grandes em
' Wi-Fi lento. Faz fallback para AsyncGetToString se o ambiente nao suportar arquivo.
function fetchUrlWithTick(url as String, headers as Object, timeoutSeconds as Integer, sourceName as String) as Object
    result = { body: "", code: 0 }
    port = CreateObject("roMessagePort")
    transfer = CreateObject("roUrlTransfer")
    transfer.SetMessagePort(port)
    transfer.SetUrl(url)
    transfer.SetRequest("GET")
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()
    transfer.EnableEncodings(true)

    if headers <> invalid
        for each name in headers
            transfer.AddHeader(name, headers[name])
        end for
    end if

    stallMs = timeoutSeconds * 1000
    if stallMs < 15000 then stallMs = 15000
    maxMs = 180000
    tmpPath = "cachefs:/dl-tmp.m3u"
    fs = CreateObject("roFileSystem")
    useFile = false
    if fs <> invalid
        if fs.Exists(tmpPath) then fs.Delete(tmpPath)
        useFile = transfer.AsyncGetToFile(tmpPath)
    end if
    if not useFile
        if not transfer.AsyncGetToString() then return result
    end if

    totalClock = CreateObject("roTimespan")
    stallClock = CreateObject("roTimespan")
    lastBytes = 0
    lastSec = -1
    while true
        elapsedMs = totalClock.TotalMilliseconds()
        if useFile and fs <> invalid and fs.Exists(tmpPath)
            st = fs.Stat(tmpPath)
            if st <> invalid and st.size <> invalid and st.size > lastBytes
                lastBytes = st.size
                stallClock.Mark()
            end if
        end if
        if stallClock.TotalMilliseconds() >= stallMs or elapsedMs >= maxMs
            transfer.AsyncCancel()
            if useFile and fs <> invalid and fs.Exists(tmpPath) then fs.Delete(tmpPath)
            result.code = -1
            return result
        end if
        sec = elapsedMs \ 1000
        if sec <> lastSec
            lastSec = sec
            m.top.progressInfo = { stage: "download", source: sourceName, done: sec, total: timeoutSeconds, pct: -1 }
        end if
        event = wait(500, port)
        if type(event) = "roUrlEvent"
            result.code = event.GetResponseCode()
            if result.code = 200
                if useFile
                    raw = ReadAsciiFile(tmpPath)
                    if raw <> invalid then result.body = raw
                else
                    result.body = event.GetString()
                end if
            end if
            if useFile and fs <> invalid and fs.Exists(tmpPath) then fs.Delete(tmpPath)
            return result
        end if
    end while
end function

sub writeCache(id as String, url as String, text as String)
    if not WriteAsciiFile(cacheFileFor(id), text) then return
    savedAt = CreateObject("roDateTime").AsSeconds()
    storeWrite("cacheUrl-" + id, url)
    storeWrite("cacheAt-" + id, savedAt.ToStr())
end sub
