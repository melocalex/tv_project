' SearchTask.brs
' Busca global. O Xtream nao tem busca na API, e o catalogo inteiro da conta
' sao 23 MB de JSON (34.137 filmes, 10.568 series, 4.571 canais): nao cabe
' abrir de uma vez. O indice guarda por titulo so o que a busca e o resultado
' precisam, um arquivo de texto por servidor e secao no cachefs:
'
'   chave TAB nome TAB id TAB extensao TAB capa TAB categoria TAB epg TAB numero
'
' chave e o nome sem acento e minusculo (sortKeyOf). A consulta procura nas
' chaves com Instr nativo, sem montar JSON nem no para o que nao aparece.

sub init()
    m.top.functionName = "runTask"
end sub

sub runTask()
    if m.top.mode = "build"
        runBuild()
    else
        runQueries()
    end if
end sub

function searchKinds() as Object
    return ["filmes", "series", "canais"]
end function

function searchIndexFile(source as Object, kind as String) as String
    return "cachefs:/idx-" + source.id + "-" + kind + ".txt"
end function

' ------------------------------------------------------------- montagem

' Todo servidor Xtream cadastrado, ligado ou nao: a busca acha o titulo no
' servidor que nao esta em uso, e o filtro dos resultados escolhe entre eles.
sub runBuild()
    config = readConfig()
    m.top.progressInfo = { state: "building", kind: "init", done: 0, total: 0, pct: 0, indexed: 0 }
    m.indexedTotal = 0
    for each source in sourceList()
        if source.mode = "xtream"
            for each kind in searchKinds()
                path = searchIndexFile(source, kind)
                if indexAgeHours(path, source, kind) >= config.searchIndexHours then buildKind(source, kind, path, config)
            end for
        end if
    end for
    m.top.progress = ""
    m.top.progressInfo = { state: "done", kind: "", done: 0, total: 0, pct: 100, indexed: m.indexedTotal }
    m.top.status = "ok"
end sub

' Horas desde a montagem, pela primeira linha do arquivo; sem arquivo, muito.
' A data da montagem fica no registry (idxAt-<servidor>-<secao>): ler o
' indice inteiro (5 MB nos filmes) so para a primeira linha pesava a cada
' abertura. Sem a chave (indice de antes), vale a primeira linha do arquivo.
function indexAgeHours(path as String, source as Object, kind as String) as Integer
    if not fileExists(path) then return 100000
    savedAt = storeRead("idxAt-" + source.id + "-" + kind).ToInt()
    if savedAt = 0
        raw = ReadAsciiFile(path)
        newline = raw.Instr(chr(10))
        if newline <= 0 then return 100000
        savedAt = raw.Left(newline).ToInt()
    end if
    if savedAt = 0 then return 100000
    return (CreateObject("roDateTime").AsSeconds() - savedAt) \ 3600
end function

' Uma categoria por vez, do disco quando ela ja foi aberta, da rede quando
' nao. O que vem da rede nao vai para o cache de categoria: 23 MB no cachefs
' expulsariam o que importa. Categoria adulta fica de fora do indice: o PIN
' vale por sessao e a busca nao pode mostrar o que ele esconde.
sub buildKind(source as Object, kind as String, path as String, config as Object)
    clock = CreateObject("roTimespan")
    actions = xtreamActions(kind)
    categories = xtreamCategories(source, kind, config)
    if categories.Count() = 0 then return

    labels = { filmes: "Filmes", series: "Séries", canais: "Canais" }
    chunks = []
    done = 0
    catTotal = categories.Count()
    if m.indexedTotal = invalid then m.indexedTotal = 0
    m.top.progress = labels[kind] + " 0/" + catTotal.ToStr()
    m.top.progressInfo = { state: "building", kind: kind, done: 0, total: catTotal, pct: 0, indexed: m.indexedTotal }
    ' Primeira montagem (sem indice antigo para usar enquanto isso): grava o
    ' que ja tem a cada 5 categorias, com data 0 (incompleto: refeito na
    ' proxima abertura se a TV desligar no meio), e a busca ja funciona com
    ' essa parte.
    firstBuild = not fileExists(path)
    for each category in categories
        waitWhilePaused(kind, done, catTotal)
        if not isAdultCategory(category.name, config.adultKeywords)
            body = readCategoryCache(source, kind, category.id, 10080)
            if body = ""
                url = xtreamApiUrl(source, actions.items, "category_id=" + category.id)
                body = fetchUrl(url, config.headers, config.timeoutSeconds).body
                ' Rede da casa e de todos: um respiro entre os pedidos.
                sleep(200)
            end if
            parsed = invalid
            if body <> "" then parsed = ParseJson(body)
            lines = indexLines(parsed, actions.idField, category.name, kind)
            if lines.Count() > 0
                chunks.Push(lines.Join(chr(10)))
                m.indexedTotal = m.indexedTotal + lines.Count()
            end if
        end if
        done = done + 1
        pct = 0
        if catTotal > 0 then pct = Int((done * 100) / catTotal)
        m.top.progress = labels[kind] + " " + done.ToStr() + "/" + catTotal.ToStr()
        m.top.progressInfo = { state: "building", kind: kind, done: done, total: catTotal, pct: pct, indexed: m.indexedTotal }
    end for

    savedAt = CreateObject("roDateTime").AsSeconds()
    text = chunks.Join(chr(10))
    WriteAsciiFile(path, savedAt.ToStr() + chr(10) + text)
    storeWrite("idxAt-" + source.id + "-" + kind, savedAt.ToStr())
    print "[indice] " + source.id + " " + kind + ": " + categories.Count().ToStr() + " categorias, " + text.Len().ToStr() + " bytes, " + clock.TotalMilliseconds().ToStr() + " ms"
end sub

sub waitWhilePaused(kind = "" as String, done = 0 as Integer, catTotal = 0 as Integer)
    notified = false
    while m.top.paused
        if not notified
            pct = 0
            if catTotal > 0 then pct = Int((done * 100) / catTotal)
            m.top.progressInfo = { state: "paused", kind: kind, done: done, total: catTotal, pct: pct, indexed: m.indexedTotal }
            notified = true
        end if
        sleep(500)
    end while
    if notified
        pct = 0
        if catTotal > 0 then pct = Int((done * 100) / catTotal)
        m.top.progressInfo = { state: "building", kind: kind, done: done, total: catTotal, pct: pct, indexed: m.indexedTotal }
    end if
end sub

function isAdultCategory(name as String, keywords as Dynamic) as Boolean
    if keywords = invalid then return false
    text = normalizeText(name)
    for each word in keywords
        if text.Instr(LCase(word)) >= 0 then return true
    end for
    return false
end function

function indexLines(parsed as Dynamic, idField as String, categoryName as String, kind as String) as Object
    lines = []
    if parsed = invalid or type(parsed) <> "roArray" then return lines
    sep = chr(9)
    category = indexClean(categoryName)
    for each entry in parsed
        id = xtreamText(entry[idField])
        if id <> ""
            name = indexClean(xtreamText(entry.name))
            logo = xtreamText(entry.stream_icon)
            if logo = "" then logo = xtreamText(entry.cover)
            extension = ""
            epg = ""
            number = ""
            if kind = "filmes" then extension = xtreamText(entry.container_extension)
            if kind = "canais"
                epg = indexClean(xtreamText(entry.epg_channel_id))
                number = xtreamText(entry.num)
            end if
            keyText = sortKeyOf(name)
            extraDir = indexClean(xtreamText(entry.director))
            extraGenre = indexClean(xtreamText(entry.genre))
            if extraDir <> "" then keyText = keyText + " " + sortKeyOf(extraDir)
            if extraGenre <> "" then keyText = keyText + " " + sortKeyOf(extraGenre)
            lines.Push(keyText + sep + name + sep + id + sep + extension + sep + indexClean(logo) + sep + category + sep + epg + sep + number)
        end if
    end for
    return lines
end function

' Tab e quebra de linha sao os separadores do arquivo.
function indexClean(text as String) as String
    return text.Replace(chr(9), " ").Replace(chr(10), " ").Replace(chr(13), " ")
end function

' --------------------------------------------------------------- consulta

' Fica de pe: carregar o indice custa (Split de dezenas de milhares de
' linhas), consultar nao. Teclas digitadas em sequencia chegam juntas e so a
' ultima e respondida.
sub runQueries()
    port = CreateObject("roMessagePort")
    m.top.observeField("query", port)
    m.top.observeField("reload", port)
    m.config = readConfig()
    loadIndexes()

    while true
        msg = wait(0, port)
        latest = invalid
        reload = false
        while msg <> invalid
            if type(msg) = "roSGNodeEvent"
                if msg.getField() = "reload" then reload = true
                if msg.getField() = "query" then latest = msg.getData()
            end if
            msg = wait(20, port)
        end while
        if reload then loadIndexes()
        if latest <> invalid then answer(latest)
    end while
end sub

' Por secao, uma entrada por servidor: as linhas inteiras, as chaves numa
' string so (para o Instr nativo) e onde cada chave comeca nela.
sub loadIndexes()
    clock = CreateObject("roTimespan")
    m.indexes = {}
    info = {}
    for each kind in searchKinds()
        m.indexes[kind] = []
        info[kind] = 0
    end for

    servers = []
    for each source in sourceList()
        ' Xtream: todo cadastrado (a montagem cobre todos). M3U: so a lista
        ' ligada, cujo indice a PlaylistTask grava na carga.
        if source.mode = "xtream" or (source.mode = "m3u" and source.enabled = true)
            indexed = false
            for each kind in searchKinds()
                path = searchIndexFile(source, kind)
                if fileExists(path)
                    ' Split direto no texto lido, sem a copia de raw.Mid (o
                    ' indice dos filmes tem 5 MB); a primeira linha e a data.
                    raw = ReadAsciiFile(path)
                    lines = raw.Split(chr(10))
                    raw = invalid
                    if lines.Count() > 1
                        lines.Shift()
                        keys = []
                        offsets = []
                        position = 0
                        for each line in lines
                            key = line.Left(line.Instr(chr(9)))
                            offsets.Push(position)
                            keys.Push(key)
                            position = position + key.Len() + 1
                        end for
                        offsets.Push(position)
                        m.indexes[kind].Push({ source: source, lines: lines, keys: keys.Join(chr(10)) + chr(10), offsets: offsets })
                        info[kind] = info[kind] + lines.Count()
                        indexed = true
                    end if
                end if
            end for
            if indexed then servers.Push({ id: source.id, name: source.name })
        end if
    end for
    print "[indice] carregado: " + FormatJson(info) + " em " + clock.TotalMilliseconds().ToStr() + " ms"
    m.serverCount = servers.Count()
    m.top.servers = servers
    m.top.indexInfo = info
end sub

sub answer(query as String)
    term = sortKeyOf(query.Trim())
    root = CreateObject("roSGNode", "ContentNode")
    if term.Len() >= 2
        favSet = favoritesSet()
        labels = { filmes: "Filmes", series: "Séries", canais: "Canais" }
        order = [m.top.firstKind]
        for each kind in searchKinds()
            if kind <> m.top.firstKind then order.Push(kind)
        end for
        ' Mais de um servidor no indice: uma linha por servidor em cada secao
        ' ("Filmes · Servidor (40)"), para saber de onde vem; com o filtro, so
        ' o servidor escolhido.
        filter = m.top.sourceFilter
        split = (m.serverCount > 1 and filter = "")
        for each kind in order
            if m.indexes[kind] <> invalid
                groups = []
                if split
                    for each index in m.indexes[kind]
                        groups.Push([index])
                    end for
                else
                    chosen = []
                    for each index in m.indexes[kind]
                        if filter = "" or index.source.id = filter then chosen.Push(index)
                    end for
                    groups.Push(chosen)
                end if
                for each group in groups
                    hits = []
                    if group.Count() > 0 then hits = findHits(group, term, 60)
                    if hits.Count() > 0
                        row = CreateObject("roSGNode", "ContentNode")
                        row.id = kind
                        label = labels[kind]
                        if split then label = label + " · " + group[0].source.name
                        row.title = label + " (" + hits.Count().ToStr() + ")"
                        for each hit in hits
                            appendChannel(row, entryFromLine(hit.index, hit.line, kind), favSet, m.config.defaultStreamFormat, kind, hit.index.source.id)
                        end for
                        root.appendChild(row)
                    end if
                end for
            end if
        end for
    end if
    m.top.resultsFor = query
    m.top.results = root
end sub

' Primeiro o que comeca pelo termo, depois o que tem uma palavra comecando
' por ele, depois o resto; em cada grupo, ordem alfabetica. O mesmo titulo
' em duas categorias (Lancamentos e Acao) aparece uma vez.
function findHits(indexes as Object, term as String, limit as Integer) as Object
    groups = [[], [], []]
    seen = {}
    found = 0
    for each index in indexes
        blob = index.keys
        position = blob.Instr(0, term)
        while position >= 0 and found < limit * 4
            line = lineAt(index.offsets, position)
            start = index.offsets[line]
            group = 2
            if position = start
                group = 0
            else if blob.Mid(position - 1, 1) = " "
                group = 1
            end if
            ' Na M3U nao ha id: o titulo repetido e o da mesma URL.
            parts = index.lines[line].Split(chr(9))
            id = parts[2]
            if id = "" and parts.Count() > 8 then id = parts[8]
            if not seen.DoesExist(id)
                seen[id] = true
                groups[group].Push({ key: blob.Mid(start, index.offsets[line + 1] - start - 1), index: index, line: line })
                found = found + 1
            end if
            position = blob.Instr(index.offsets[line + 1], term)
        end while
    end for

    out = []
    for each hits in groups
        hits.SortBy("key")
        for each hit in hits
            if out.Count() < limit then out.Push(hit)
        end for
    end for

    ' Fallback tolerante a erro de digitacao (ex.: "baraca" -> "barraca")
    if out.Count() < 5 and term.Len() >= 4
        seed = term.Left(3)
        fuzzy = []
        for each index in indexes
            blob = index.keys
            position = blob.Instr(0, seed)
            scanned = 0
            while position >= 0 and fuzzy.Count() < (limit - out.Count()) and scanned < 400
                scanned = scanned + 1
                line = lineAt(index.offsets, position)
                start = index.offsets[line]
                lineKey = blob.Mid(start, index.offsets[line + 1] - start - 1)
                parts = index.lines[line].Split(chr(9))
                id = parts[2]
                if id = "" and parts.Count() > 8 then id = parts[8]
                if not seen.DoesExist(id)
                    matched = false
                    for each word in lineKey.Split(" ")
                        if isFuzzyMatch(word, term)
                            matched = true
                            exit for
                        end if
                    end for
                    if matched
                        seen[id] = true
                        fuzzy.Push({ key: lineKey, index: index, line: line })
                    end if
                end if
                position = blob.Instr(index.offsets[line + 1], seed)
            end while
        end for
        fuzzy.SortBy("key")
        for each hit in fuzzy
            if out.Count() < limit then out.Push(hit)
        end for
    end if
    return out
end function

' Linha da chave que contem a posicao: busca binaria nos inicios.
function lineAt(offsets as Object, position as Integer) as Integer
    low = 0
    high = offsets.Count() - 2
    while low < high
        middle = (low + high + 1) \ 2
        if offsets[middle] <= position
            low = middle
        else
            high = middle - 1
        end if
    end while
    return low
end function

function entryFromLine(index as Object, line as Integer, kind as String) as Object
    parts = index.lines[line].Split(chr(9))
    while parts.Count() < 9
        parts.Push("")
    end while
    source = index.source
    entry = { name: parts[1], logo: parts[4], group: parts[5], url: "", streamFormat: "" }
    ' Lista M3U: a URL vem pronta na nona coluna.
    if parts[8] <> ""
        entry.url = parts[8]
        entry.streamFormat = streamFormatFor(entry.url, m.config.defaultStreamFormat)
        entry.epgId = parts[6]
        return entry
    end if
    if kind = "series"
        entry.seriesId = parts[2]
    else
        extension = parts[3]
        if kind = "canais" then extension = "m3u8"
        entry.url = xtreamStreamUrl(source, xtreamActions(kind).path, parts[2], extension)
        entry.streamFormat = streamFormatFor(entry.url, m.config.defaultStreamFormat)
        entry.streamId = parts[2]
        entry.epgId = parts[6]
        entry.channelNumber = parts[7]
    end if
    return entry
end function
