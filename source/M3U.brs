' M3U.brs
' Leitura de M3U/M3U8 estendida e montagem do conteudo da grade.
' Anexado tanto na PlaylistTask (parse do arquivo baixado) quanto na
' MainScene (montagem das linhas de Favoritos e Recentes).

' Resultado: { groupOrder: [nomes], groups: { nome: [canais] }, total: n }
function parseM3U(text as String, progressNode = invalid as Dynamic) as Object
    quote = chr(34)
    attrPattern = "([a-zA-Z0-9_\-]+)\s*=\s*" + quote + "([^" + quote + "]*)" + quote
    reAttr = CreateObject("roRegex", attrPattern, "")

    result = { groupOrder: [], groups: {}, total: 0 }
    pending = invalid
    extGroup = ""
    lines = text.Replace(chr(13), chr(10)).Split(chr(10))
    lineTotal = lines.Count()
    lineIdx = 0

    ' CR vira LF: CRLF produz uma linha vazia, que o laco ignora.
    for each rawLine in lines
        lineIdx = lineIdx + 1
        line = rawLine.Trim()
        if line <> ""
            if line.Left(8) = "#EXTINF:"
                pending = parseExtInf(line.Mid(8), reAttr, quote)
            else if line.Left(8) = "#EXTGRP:"
                extGroup = line.Mid(8).Trim()
            else if line.Left(11) = "#EXTVLCOPT:"
                if pending = invalid then pending = { name: "", logo: "", group: "", id: "" }
                opt = line.Mid(11).Trim()
                lowOpt = LCase(opt)
                if lowOpt.Left(16) = "http-user-agent="
                    pending.httpUserAgent = opt.Mid(16).Trim()
                else if lowOpt.Left(14) = "http-referrer="
                    pending.httpReferrer = opt.Mid(14).Trim()
                else if lowOpt.Left(13) = "http-referer="
                    pending.httpReferrer = opt.Mid(13).Trim()
                end if
            else if line.Left(1) <> "#"
                addChannel(result, pending, extGroup, line)
                pending = invalid
                if progressNode <> invalid and (result.total MOD 500) = 0
                    pct = 20
                    if lineTotal > 0 then pct = 20 + Int((lineIdx * 30) / lineTotal)
                    progressNode.progressInfo = { stage: "parse", done: result.total, total: 0, pct: pct, source: "" }
                end if
            end if
        end if
    end for

    return result
end function

' Recebe o que vem depois de "#EXTINF:", ou seja duracao, atributos e nome.
function parseExtInf(info as String, reAttr as Object, quote as String) as Object
    entry = { name: "", logo: "", group: "", id: "" }

    for each pair in reAttr.MatchAll(info)
        key = LCase(pair[1])
        value = pair[2]
        ' O Tvheadend e alguns geradores escrevem logo= em vez de tvg-logo=.
        if key = "tvg-logo" or key = "logo"
            entry.logo = value
        else if key = "group-title"
            entry.group = value
        else if key = "tvg-id"
            entry.id = value
        else if key = "tvg-name"
            entry.name = value
        end if
    end for

    ' O nome de exibicao e o que vem depois da primeira virgula apos a ultima
    ' aspa. Cortar pelas aspas evita confundir com virgula dentro de
    ' group-title="Filmes, Series".
    chunks = info.Split(quote)
    tail = chunks[chunks.Count() - 1]
    comma = tail.Instr(",")
    if comma >= 0
        display = tail.Mid(comma + 1).Trim()
        if display <> "" then entry.name = display
    end if

    return entry
end function

sub addChannel(result as Object, pending as Object, extGroup as String, url as String)
    name = ""
    logo = ""
    group = ""
    id = ""
    ua = ""
    ref = ""

    if pending <> invalid
        name = pending.name
        logo = pending.logo
        group = pending.group
        id = pending.id
        if pending.httpUserAgent <> invalid then ua = pending.httpUserAgent
        if pending.httpReferrer <> invalid then ref = pending.httpReferrer
    end if

    if group = "" then group = extGroup
    if group = "" then group = "Sem grupo"
    if name = "" then name = url

    if not result.groups.DoesExist(group)
        result.groups[group] = []
        result.groupOrder.Push(group)
    end if

    ' tvg-id vai tambem como epgId: e a chave que casa o canal com a fatia de
    ' EPG do agregador (index.json, items[].id).
    item = { name: name, logo: logo, url: url, group: group, id: id, epgId: id, sourceId: "" }
    if ua <> "" then item.httpUserAgent = ua
    if ref <> "" then item.httpReferrer = ref
    result.groups[group].Push(item)
    result.total = result.total + 1
end sub

' O Video node precisa saber o container. Lista de IPTV raramente diz, entao
' deduz pela extensao. Quando a URL nao tem extensao nenhuma - o caso de
' gateway de tuner, por exemplo /stream/channel/<uuid> do Tvheadend - vale o
' fallback, que vem da config.
function streamFormatFor(url as String, fallback = "hls" as String) as String
    clean = LCase(url)
    query = clean.Instr("?")
    if query >= 0 then clean = clean.Left(query)

    if clean.Instr(".m3u8") >= 0 then return "hls"
    if clean.Instr(".mpd") >= 0 then return "dash"
    if clean.Instr(".ism") >= 0 then return "ism"
    if clean.Instr(".mp4") >= 0 or clean.Instr(".mov") >= 0 or clean.Instr(".m4v") >= 0 then return "mp4"
    if clean.Instr(".mkv") >= 0 then return "mkv"
    if clean.Instr(".mp3") >= 0 then return "mp3"
    if clean.Right(4) = ".avi" or clean.Right(4) = ".wmv" or clean.Right(4) = ".flv" or clean.Right(5) = ".rmvb" or clean.Right(4) = ".vob" or clean.Right(5) = ".divx" then return "unsupported"
    if clean.Instr(".ts") >= 0 then return "ts"
    return fallback
end function

' Acentuacao: LCase nao rebaixa vogal acentuada, entao normaliza antes de
' comparar. Roda uma vez por grupo, nao por canal.
function normalizeText(text as String) as String
    out = LCase(text)
    ' Texto so ASCII (a maioria dos nomes) nao passa pelas 28 trocas.
    if m.normNonAscii = invalid then m.normNonAscii = CreateObject("roRegex", "[^\x00-\x7F]", "")
    if not m.normNonAscii.IsMatch(out) then return out
    out = out.Replace("Á", "a").Replace("À", "a").Replace("Ã", "a").Replace("Â", "a")
    out = out.Replace("á", "a").Replace("à", "a").Replace("ã", "a").Replace("â", "a")
    out = out.Replace("É", "e").Replace("Ê", "e").Replace("é", "e").Replace("ê", "e")
    out = out.Replace("Í", "i").Replace("í", "i")
    out = out.Replace("Ó", "o").Replace("Ô", "o").Replace("Õ", "o")
    out = out.Replace("ó", "o").Replace("ô", "o").Replace("õ", "o")
    out = out.Replace("Ú", "u").Replace("ú", "u")
    out = out.Replace("Ç", "c").Replace("ç", "c")
    return out
end function

' Em que secao o grupo entra. O caminho da URL manda, porque lista Xtream
' (type=m3u_plus) ja separa /live/, /movie/ e /series/.
'
' Sem pista no caminho, so e acervo (Filmes ou Series) se a URL for arquivo de
' video. Um grupo "Filmes" com stream HLS e canal ao vivo que passa filme - o
' caso das listas do iptv-org, como "🇧🇷 Brasil • Filmes" - e vai para Canais.
' Antes o nome do grupo decidia sozinho e esses canais viravam poster.
function sectionFor(url as String, groupTitle as String) as String
    path = LCase(url)
    query = path.Instr("?")
    if query >= 0 then path = path.Left(query)

    if path.Instr("/movie/") >= 0 or path.Instr("/movies/") >= 0 then return "filmes"
    if path.Instr("/series/") >= 0 then return "series"
    if path.Instr("/live/") >= 0 then return "canais"

    if not isVodFile(path) then return "canais"

    name = normalizeText(groupTitle)
    if name.Instr("serie") >= 0 or name.Instr("temporada") >= 0 or name.Instr("anime") >= 0 or name.Instr("tv show") >= 0 then return "series"
    return "filmes"
end function

function isVodFile(path as String) as Boolean
    for each extension in [".mp4", ".mkv", ".avi", ".mov", ".m4v", ".wmv"]
        if path.Right(extension.Len()) = extension then return true
    end for
    return false
end function

' Devolve { roots: { canais, filmes, series }, counts: { secao: {items, groups} } }.
' Sao tres arvores independentes porque um no do SceneGraph so tem um pai: nao
' da para mostrar a mesma linha em duas secoes.
function buildSections(parsed as Object, favSet as Object, defaultFormat = "hls" as String, progressNode = invalid as Dynamic) as Object
    roots = {
        canais: CreateObject("roSGNode", "ContentNode"),
        filmes: CreateObject("roSGNode", "ContentNode"),
        series: CreateObject("roSGNode", "ContentNode")
    }
    counts = {
        canais: { items: 0, groups: 0 },
        filmes: { items: 0, groups: 0 },
        series: { items: 0, groups: 0 }
    }
    built = 0
    grandTotal = parsed.total
    aliases = itemAliasesMap()

    for each groupName in parsed.groupOrder
        entries = parsed.groups[groupName]
        key = sectionFor(entries[0].url, groupName)

        row = roots[key].CreateChild("ContentNode")
        row.id = key
        row.title = groupName
        for each entry in entries
            if aliases.Count() > 0
                al = aliases[favoriteKey(entry)]
                if al <> invalid
                    if al.name <> invalid and al.name <> "" then entry.name = al.name
                    if al.num <> invalid and al.num <> "" then entry.channelNumber = al.num
                    if al.poster <> invalid and al.poster <> "" then entry.logo = al.poster
                end if
            end if
            appendChannel(row, entry, favSet, defaultFormat, key, entry.sourceId)
            built = built + 1
            if progressNode <> invalid and (built MOD 250) = 0
                pct = 55
                if grandTotal > 0 then pct = 52 + Int((built * 44) / grandTotal)
                progressNode.progressInfo = { stage: "build", done: built, total: grandTotal, pct: pct, source: "" }
            end if
        end for

        counts[key].items = counts[key].items + entries.Count()
        counts[key].groups = counts[key].groups + 1
    end for

    return { roots: roots, counts: counts }
end function

' Item de espera de uma categoria ainda nao carregada, ou descarregada para
' liberar memoria. Sem url: selecionar nao tenta tocar nada.
sub addPlaceholder(row as Object, kind as String, text as String)
    item = row.CreateChild("ChannelContent")
    item.title = text
    item.sectionName = kind
end sub

' entry: { name, logo, url, group }. Serve tanto para o que saiu do parse
' quanto para o que saiu do registry (favoritos e recentes), e o do registry
' ja traz o streamFormat resolvido na epoca em que foi salvo.
' Todos os campos numa chamada so (setFields). Gravar campo a campo eram ate
' 12 idas ao sistema de campos do SceneGraph por item: medido na TV, 1.400 ms
' para os 1.792 itens da Netflix, a etapa mais cara da carga.
function appendChannel(row as Object, entry as Object, favSet as Object, defaultFormat = "hls" as String, sectionName = "canais" as String, sourceId = "" as String) as Object
    ' So o que tem valor: campo vazio ja nasce vazio, e cada campo gravado
    ' pesa. As celulas leem a capa de HDPOSTERURL (HDGRIDPOSTERURL, quando
    ' vazio, cai nele), entao ela vai uma vez so.
    fields = {
        title: entry.name,
        sectionName: sectionName,
        sourceId: sourceId
    }

    url = entry.url
    if (url = invalid or url = "") and entry.source <> invalid and entry.source <> "" and entry.streamId <> invalid and entry.streamId <> ""
        url = resolveFavoriteUrl(entry)
    end if
    if url <> invalid and url <> ""
        fields.url = url
        if entry.streamFormat <> invalid and entry.streamFormat <> ""
            fields.streamFormat = entry.streamFormat
        else
            fields.streamFormat = streamFormatFor(url, defaultFormat)
        end if
        if favSet <> invalid
            isFav = favSet.DoesExist(url)
            if not isFav and entry.streamId <> invalid and entry.streamId <> ""
                isFav = favSet.DoesExist(xtreamFavoriteKey(sourceId, sectionName, entry.streamId))
            end if
            fields.favorite = isFav
        end if
    end if

    if entry.logo <> invalid and entry.logo <> "" then fields.HDPOSTERURL = entry.logo
    if entry.group <> invalid then fields.groupName = entry.group

    if entry.seriesId <> invalid and entry.seriesId <> ""
        fields.seriesId = entry.seriesId
        ' Serie sem URL: a estrela vem da chave da serie (Store.brs).
        if favSet <> invalid and fields.url = invalid then fields.favorite = favSet.DoesExist(seriesFavoriteKey(sourceId, entry.seriesId))
    end if
    if entry.parentSeriesId <> invalid and entry.parentSeriesId <> "" then fields.parentSeriesId = entry.parentSeriesId
    if entry.reasonText <> invalid and entry.reasonText <> "" then fields.reasonText = entry.reasonText
    if entry.streamId <> invalid and entry.streamId <> "" then fields.streamId = entry.streamId
    if entry.epgId <> invalid and entry.epgId <> "" then fields.epgId = entry.epgId
    if entry.channelNumber <> invalid and entry.channelNumber <> "" then fields.channelNumber = entry.channelNumber
    if entry.yearText <> invalid and entry.yearText <> "" then fields.yearText = entry.yearText
    if entry.ratingText <> invalid and entry.ratingText <> "" then fields.ratingText = entry.ratingText
    if entry.genreText <> invalid and entry.genreText <> "" then fields.genreText = entry.genreText
    if entry.plotText <> invalid and entry.plotText <> "" then fields.plotText = entry.plotText
    if entry.directorText <> invalid and entry.directorText <> "" then fields.directorText = entry.directorText
    if entry.castText <> invalid and entry.castText <> "" then fields.castText = entry.castText
    if entry.durationText <> invalid and entry.durationText <> "" then fields.durationText = entry.durationText
    if entry.backdropUrl <> invalid and entry.backdropUrl <> "" then fields.backdropUrl = entry.backdropUrl
    if entry.extText <> invalid and entry.extText <> "" then fields.extText = entry.extText
    if entry.nowText <> invalid and entry.nowText <> "" then fields.nowText = entry.nowText
    if entry.httpUserAgent <> invalid and entry.httpUserAgent <> "" then fields.httpUserAgent = entry.httpUserAgent
    if entry.httpReferrer <> invalid and entry.httpReferrer <> "" then fields.httpReferrer = entry.httpReferrer
    if entry.tvArchive = true then fields.tvArchive = true
    if entry.tvArchiveDuration <> invalid and entry.tvArchiveDuration > 0 then fields.tvArchiveDuration = entry.tvArchiveDuration

    item = row.CreateChild("ChannelContent")
    item.setFields(fields)
    return item
end function
