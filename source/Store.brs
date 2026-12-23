' Store.brs
' Estado que sobrevive ao fechamento do canal: favoritos, recentes e o
' carimbo do cache da lista. Fica no roRegistry, que e por canal e por
' aparelho. Usado tanto pela cena (thread de render) quanto pela
' PlaylistTask, por isso nao guarda nada em m.

function storeSection() as Object
    return CreateObject("roRegistrySection", "LibreTV")
end function

function storeRead(key as String) as String
    section = storeSection()
    if not section.Exists(key) then return ""
    value = section.Read(key)
    if value = invalid then return ""
    return value
end function

' O registry da Roku tem 16 KB por canal: passou disso, a gravacao falha.
' m.storeWriteFailed avisa quem gravou, para a tela dizer em vez de perder o
' dado calada.
sub storeWrite(key as String, value as String)
    section = storeSection()
    written = section.Write(key, value)
    flushed = section.Flush()
    if not (written and flushed) then m.storeWriteFailed = true
end sub

sub storeDelete(key as String)
    section = storeSection()
    if section.Exists(key)
        section.Delete(key)
        section.Flush()
    end if
end sub

' Remove campos vazios antes de gravar no registry: economiza ~25% dos 16 KB.
function compactEntry(entry as Object) as Object
    out = {}
    for each k in entry
        val = entry[k]
        if val <> invalid
            if type(val) = "roString" or type(val) = "String"
                if val <> "" then out[k] = val
            else
                out[k] = val
            end if
        end if
    end for
    return out
end function

function storeReadList(key as String) as Object
    raw = storeRead(key)
    if raw = "" then return []
    parsed = ParseJson(raw)
    if parsed = invalid or type(parsed) <> "roArray" then return []
    return parsed
end function

sub storeWriteList(key as String, items as Object)
    storeWrite(key, FormatJson(items))
end sub

' Grava lista aparando os itens mais antigos se o teto de 16 KB estourar, para
' progresso/recentes/vistos nunca pararem de salvar calados.
sub storeWriteTrimmed(key as String, items as Object)
    m.storeWriteFailed = false
    storeWriteList(key, items)
    while m.storeWriteFailed = true and items.Count() > 1
        items.Pop()
        m.storeWriteFailed = false
        storeWriteList(key, items)
    end while
end sub

function activeProfileId() as String
    return prefRead("profileId", "")
end function

function profileKey(baseKey as String) as String
    pid = activeProfileId()
    if pid = "" then return baseKey
    return pid + "-" + baseKey
end function

function profilesList() as Object
    list = storeReadList("profiles")
    if list.Count() = 0 then return [{ id: "", name: "Principal" }]
    return list
end function

function activeProfileName() as String
    pid = activeProfileId()
    for each prof in profilesList()
        if prof.id = pid then return prof.name
    end for
    return "Principal"
end function

sub setActiveProfile(id as String)
    prefWrite("profileId", id)
end sub

function createProfile(name as String) as String
    clean = name.Trim()
    if clean = "" then return ""
    list = profilesList()
    if list.Count() >= 4 then return ""
    newId = "p" + (list.Count() + 1).ToStr()
    used = {}
    for each prof in list
        used[prof.id] = true
    end for
    n = 2
    while used.DoesExist(newId)
        newId = "p" + n.ToStr()
        n = n + 1
    end while
    list.Push({ id: newId, name: clean })
    storeWriteList("profiles", list)
    return newId
end function

sub deleteProfile(id as String)
    if id = "" then return
    list = profilesList()
    kept = []
    for each prof in list
        if prof.id <> id then kept.Push(prof)
    end for
    for each k in ["favorites", "watchlist", "progress", "recents", "watched"]
        storeDelete(id + "-" + k)
    end for
    if kept.Count() <= 1
        storeDelete("profiles")
    else
        storeWriteList("profiles", kept)
    end if
    if activeProfileId() = id then setActiveProfile("")
end sub

function favoritesList() as Object
    return storeReadList(profileKey("favorites"))
end function

' Serie nao tem URL propria (o que toca e o episodio): o favorito dela e o
' servidor mais o id. Pela URL, que e vazia, duas series favoritadas se
' anulavam e nenhuma ganhava a estrela.
function seriesFavoriteKey(sourceId as Dynamic, seriesId as Dynamic) as String
    if seriesId = invalid or seriesId = "" then return ""
    if sourceId = invalid then sourceId = ""
    return "serie:" + sourceId + ":" + seriesId
end function

function xtreamFavoriteKey(sourceId as Dynamic, section as Dynamic, streamId as Dynamic) as String
    if sourceId = invalid or sourceId = "" then return ""
    if streamId = invalid or streamId = "" then return ""
    sec = "canais"
    if section <> invalid and section <> "" then sec = section
    return "xt:" + sourceId + ":" + sec + ":" + streamId
end function

' Chave de uma entrada gravada: serie, xtream (sem credenciais) ou URL legada/M3U.
function favoriteKey(entry as Object) as String
    if entry.seriesId <> invalid and entry.seriesId <> "" then return seriesFavoriteKey(entry.source, entry.seriesId)
    if entry.source <> invalid and entry.source <> "" and entry.streamId <> invalid and entry.streamId <> ""
        return xtreamFavoriteKey(entry.source, entry.section, entry.streamId)
    end if
    if entry.url <> invalid and entry.url <> "" then return entry.url
    return ""
end function

' Resolve URL de favorito Xtream salvo sem credenciais (funciona na thread de render).
function resolveFavoriteUrl(entry as Object, sources = invalid as Dynamic) as String
    if entry.url <> invalid and entry.url <> "" then return entry.url
    if entry.source = invalid or entry.source = "" or entry.streamId = invalid or entry.streamId = "" then return ""
    if sources = invalid
        rawSrc = storeRead("sources")
        if rawSrc <> ""
            parsedSrc = ParseJson(rawSrc)
            if parsedSrc <> invalid and type(parsedSrc) = "roArray" then sources = parsedSrc
        end if
    end if
    if sources = invalid then return ""
    src = invalid
    for each cand in sources
        if cand.id = entry.source
            src = cand
            exit for
        end if
    end for
    if src = invalid or src.mode <> "xtream" or src.host = "" or src.user = "" then return ""
    base = src.host
    while base.Len() > 0 and base.Right(1) = "/"
        base = base.Left(base.Len() - 1)
    end while
    sec = "canais"
    if entry.section <> invalid and entry.section <> "" then sec = entry.section
    path = "live"
    if sec = "filmes" then path = "movie"
    if sec = "series" then path = "series"
    ext = "m3u8"
    if entry.ext <> invalid and entry.ext <> "" then ext = entry.ext
    uEsc = basicUriEscape(src.user)
    pEsc = basicUriEscape(src.pass)
    return base + "/" + path + "/" + uEsc + "/" + pEsc + "/" + entry.streamId + "." + ext
end function

function basicUriEscape(text as String) as String
    if text = invalid then return ""
    out = text.Replace("%", "%25").Replace(" ", "%20").Replace("&", "%26").Replace("?", "%3F").Replace("#", "%23").Replace("/", "%2F").Replace("@", "%40").Replace(":", "%3A")
    return out
end function

' Monta URL padrao Xtream timeshift/catch-up (compativel com thread de render).
function xtreamCatchupUrl(sourceId as String, streamId as String, startEpoch as Integer, durationMin as Integer, sources = invalid as Dynamic) as String
    if sourceId = "" or streamId = "" or startEpoch <= 0 or durationMin <= 0 then return ""
    if sources = invalid
        rawSrc = storeRead("sources")
        if rawSrc <> ""
            parsedSrc = ParseJson(rawSrc)
            if parsedSrc <> invalid and type(parsedSrc) = "roArray" then sources = parsedSrc
        end if
    end if
    if sources = invalid then return ""
    src = invalid
    for each cand in sources
        if cand.id = sourceId
            src = cand
            exit for
        end if
    end for
    if src = invalid or src.mode <> "xtream" or src.host = "" or src.user = "" then return ""
    base = src.host
    while base.Len() > 0 and base.Right(1) = "/"
        base = base.Left(base.Len() - 1)
    end while
    dt = CreateObject("roDateTime")
    dt.FromSeconds(startEpoch)
    stamp = dt.GetYear().ToStr() + "-" + Right("0" + dt.GetMonth().ToStr(), 2) + "-" + Right("0" + dt.GetDayOfMonth().ToStr(), 2) + ":" + Right("0" + dt.GetHours().ToStr(), 2) + "-" + Right("0" + dt.GetMinutes().ToStr(), 2)
    return base + "/timeshift/" + basicUriEscape(src.user) + "/" + basicUriEscape(src.pass) + "/" + durationMin.ToStr() + "/" + stamp + "/" + streamId + ".m3u8"
end function

function urlExtOf(url as String) as String
    if url = invalid or url = "" then return ""
    clean = url
    q = clean.Instr("?")
    if q >= 0 then clean = clean.Left(q)
    dot = -1
    for i = clean.Len() to 1 step -1
        ch = Mid(clean, i, 1)
        if ch = "."
            dot = i
            exit for
        else if ch = "/"
            exit for
        end if
    end for
    if dot > 0 and dot < clean.Len() then return clean.Mid(dot)
    return ""
end function

' Mapa chave -> true, para marcar a estrela sem varrer o array por canal.
function favoritesSet() as Object
    set = {}
    for each entry in favoritesList()
        key = favoriteKey(entry)
        if key <> "" then set[key] = true
        if entry.url <> invalid and entry.url <> "" then set[entry.url] = true
    end for
    return set
end function

' Devolve true quando o canal passou a ser favorito. legacyUrl remove entradas
' Xtream salvas antes da migracao (que guardavam apenas a URL sem streamId).
function toggleFavorite(entry as Object, legacyUrl = "" as String) as Boolean
    list = favoritesList()
    key = favoriteKey(entry)
    if key = "" then return false
    found = -1
    for index = 0 to list.Count() - 1
        item = list[index]
        if favoriteKey(item) = key
            found = index
            exit for
        else if legacyUrl <> "" and item.url <> invalid and item.url = legacyUrl
            found = index
            exit for
        end if
    end for

    if found >= 0
        list.Delete(found)
    else
        list.Unshift(compactEntry(entry))
        while list.Count() > 150
            list.Pop()
        end while
    end if

    m.storeWriteFailed = false
    storeWriteList(profileKey("favorites"), list)
    ' Nao coube: o favorito novo nao entrou.
    if m.storeWriteFailed and found < 0 then return false
    return found < 0
end function

function recentsList() as Object
    return storeReadList(profileKey("recents"))
end function

sub pushRecent(entry as Object)
    list = recentsList()
    for index = 0 to list.Count() - 1
        if list[index].url = entry.url
            list.Delete(index)
            exit for
        end if
    end for
    list.Unshift(compactEntry(entry))
    while list.Count() > 12
        list.Pop()
    end while
    storeWriteTrimmed(profileKey("recents"), list)
end sub

' ------------------------------------------------- continuar assistindo
' O registry da Roku tem 16 KB por canal: progresso de 15 titulos e ids de
' ate 400 episodios vistos cabem em ~8 KB.

' Hash deterministico 32 bits em hex (DJB2) para diferenciar URLs M3U que
' terminam com o mesmo arquivo generico (playlist.m3u8, index.m3u8).
function fnvUrlHash(text as String) as String
    h = 5381&
    for idx = 1 to text.Len()
        code = Asc(Mid(text, idx, 1))
        h = ((h * 33&) + code) AND &hFFFFFFFF&
    end for
    hexChars = "0123456789abcdef"
    out = ""
    v = h
    for i = 0 to 7
        digit = v AND 15
        out = Mid(hexChars, digit + 1, 1) + out
        v = v \ 16
    end for
    return out
end function

function isGenericMediaStem(stem as String) as Boolean
    lower = LCase(stem)
    if lower.Len() < 2 then return true
    if m.genericStems = invalid
        m.genericStems = {
            playlist: true, index: true, master: true, chunklist: true,
            stream: true, live: true, video: true, hls: true,
            manifest: true, channel: true, media: true, play: true, default: true
        }
    end if
    return m.genericStems.DoesExist(lower)
end function

' Chave de filme ou episodio: o id no fim da URL (/movie/u/p/123.mp4 -> 123),
' que nao muda se o titulo for corrigido no provedor. Em listas M3U onde varios
' canais terminam em playlist.m3u8 ou index.m3u8, usa o hash da URL inteira
' para evitar colisao.
function mediaKey(url as String) as String
    if url = invalid or url = "" then return ""
    ' Regex compilado uma vez por thread: roda por item na carga e por
    ' episodio na pagina da serie.
    if m.mediaKeyRe = invalid then m.mediaKeyRe = CreateObject("roRegex", "/([^/?]+?)(\.[A-Za-z0-9]+)?(\?.*)?$", "")
    match = m.mediaKeyRe.Match(url)
    if match.Count() > 1
        stem = match[1]
        if not isGenericMediaStem(stem) then return stem
        return "u:" + fnvUrlHash(url)
    end if
    return "u:" + fnvUrlHash(url)
end function

function progressList() as Object
    return storeReadList(profileKey("progress"))
end function

function progressFor(key as String) as Dynamic
    for each entry in progressList()
        if entry.key = key then return entry
    end for
    return invalid
end function

' entry: { key, url, name, logo, section, group, streamFormat, position, duration, seriesId, season, episode }
sub saveProgress(entry as Object)
    if entry = invalid or entry.key = invalid or entry.key = "" then return
    list = progressList()
    prevPos = 0
    foundIdx = -1
    for index = 0 to list.Count() - 1
        if list[index].key = entry.key
            foundIdx = index
            if list[index].position <> invalid then prevPos = list[index].position
            exit for
        end if
    end for
    ' Nunca sobrescreve progresso salvo positivo com zero.
    if (entry.position = invalid or entry.position <= 0) and prevPos > 0 then return
    if foundIdx >= 0 then list.Delete(foundIdx)
    list.Unshift(compactEntry(entry))
    while list.Count() > 15
        list.Pop()
    end while
    storeWriteTrimmed(profileKey("progress"), list)
end sub

sub clearProgress(key as String)
    list = progressList()
    for index = 0 to list.Count() - 1
        if list[index].key = key
            list.Delete(index)
            storeWriteList(profileKey("progress"), list)
            return
        end if
    end for
end sub

sub markWatched(key as String)
    list = storeReadList(profileKey("watched"))
    for each item in list
        if item = key then return
    end for
    list.Push(key)
    while list.Count() > 400
        list.Shift()
    end while
    m.storeWriteFailed = false
    storeWriteList(profileKey("watched"), list)
    while m.storeWriteFailed = true and list.Count() > 10
        list.Shift()
        m.storeWriteFailed = false
        storeWriteList(profileKey("watched"), list)
    end while
end sub

' Chave da midia -> quanto ja foi visto (0 a 1; 1 = visto), para a barra nos
' posteres e cartoes.
function progressMap() as Object
    found = {}
    for each key in storeReadList(profileKey("watched"))
        found[key] = 1.0
    end for
    for each entry in progressList()
        if entry.duration > 0 then found[entry.key] = entry.position / entry.duration
    end for
    return found
end function

' Ordem dos titulos de Filmes e Series: "nome" (A-Z), "za" (Z-A),
' "recentes", "nota" ou "aleatorio" (embaralhado). Uma por secao.
function sortModeFor(sectionKey as String) as String
    if sectionKey <> "filmes" and sectionKey <> "series" then return ""
    mode = storeRead("sort-" + sectionKey)
    if mode = "" then mode = "nome"
    return mode
end function

sub saveSortMode(sectionKey as String, mode as String)
    storeWrite("sort-" + sectionKey, mode)
end sub

' Modo de exibicao de Filmes e Series: "grid" (padrao) ou "list".
function viewModeFor(sectionKey as String) as String
    if sectionKey <> "filmes" and sectionKey <> "series" then return "list"
    mode = storeRead("view-" + sectionKey)
    if mode <> "list" then return "grid"
    return "list"
end function

sub saveViewMode(sectionKey as String, mode as String)
    if mode = "list"
        storeWrite("view-" + sectionKey, "list")
    else
        storeDelete("view-" + sectionKey)
    end if
end sub

' Ordem personalizada das categorias por secao (so gravada ao reordenar).
function categoryOrder(sectionKey as String) as Object
    return storeReadList("ord-" + sectionKey)
end function

sub saveCategoryOrder(sectionKey as String, list as Object)
    if list = invalid or list.Count() = 0
        storeDelete("ord-" + sectionKey)
        return
    end if
    m.storeWriteFailed = false
    storeWriteList("ord-" + sectionKey, list)
end sub

sub resetCategoryOrder(sectionKey as String)
    storeDelete("ord-" + sectionKey)
end sub

' Categorias ocultadas manualmente pelo usuario (por secao).
function hiddenCategories(sectionKey as String) as Object
    return storeReadList("hid-" + sectionKey)
end function

function toggleHiddenCategory(sectionKey as String, title as String) as Boolean
    list = hiddenCategories(sectionKey)
    found = -1
    for i = 0 to list.Count() - 1
        if list[i] = title
            found = i
            exit for
        end if
    end for
    if found >= 0
        list.Delete(found)
    else
        list.Push(title)
    end if
    if list.Count() = 0
        storeDelete("hid-" + sectionKey)
    else
        m.storeWriteFailed = false
        storeWriteList("hid-" + sectionKey, list)
    end if
    return found < 0
end function

sub resetHiddenCategories(sectionKey as String)
    storeDelete("hid-" + sectionKey)
end sub

' Valida deep link Roku (mediaType oficial; ao vivo = "livefeed").
function validateDeepLink(args as Dynamic) as Object
    out = { ok: false, contentId: "", mediaType: "", reason: "empty" }
    if args = invalid then return out
    cid = ""
    if args.contentId <> invalid then cid = args.contentId.Trim()
    mt = ""
    if args.mediaType <> invalid then mt = LCase(args.mediaType.Trim())
    if cid = "" or mt = ""
        out.reason = "missing"
        return out
    end if
    validTypes = {
        movie: true, episode: true, series: true,
        shortformvideo: true, tvspecial: true,
        livefeed: true, sportsevent: true
    }
    if not validTypes.DoesExist(mt)
        out.reason = "mediaType"
        return out
    end if
    out.ok = true
    out.contentId = cid
    out.mediaType = mt
    out.reason = ""
    return out
end function

' Categorias fixadas no topo, pelo nome cru da categoria, por secao.
function pinnedCategories(sectionKey as String) as Object
    return storeReadList("pins-" + sectionKey)
end function

' Devolve se ficou fixada.
function togglePinnedCategory(sectionKey as String, title as String) as Boolean
    list = pinnedCategories(sectionKey)
    for index = 0 to list.Count() - 1
        if list[index] = title
            list.Delete(index)
            storeWriteList("pins-" + sectionKey, list)
            return false
        end if
    end for
    list.Push(title)
    storeWriteList("pins-" + sectionKey, list)
    return true
end function

' Servidor apagado: favoritos, recentes e progresso que apontam para ele saem
' junto, pelo servidor gravado na entrada ou, nas antigas (sem o campo), pelo
' comeco da URL (urlPrefix, so no Xtream: a URL leva o host dele). E as
' marcas do cache da lista dele.
sub purgeSourceReferences(sourceId as String, urlPrefix as String)
    for each key in ["favorites", "recents", "progress"]
        kept = []
        for each entry in storeReadList(key)
            fromSource = (entry.source <> invalid and entry.source = sourceId)
            if not fromSource and urlPrefix <> "" and entry.url <> invalid then fromSource = (entry.url.Left(urlPrefix.Len()) = urlPrefix)
            if not fromSource then kept.Push(entry)
        end for
        storeWriteList(key, kept)
    end for
    section = storeSection()
    section.Delete("cacheUrl-" + sourceId)
    section.Delete("cacheAt-" + sourceId)
    for each kind in ["filmes", "series", "canais"]
        section.Delete("idxAt-" + sourceId + "-" + kind)
    end for
    section.Flush()
end sub

' Bytes usados no registry do canal (a Roku da 16 KB por canal): a linha
' "[registry]" do console mostra quanto sobra.
function registryBytes() as Integer
    section = storeSection()
    total = 0
    for each key in section.GetKeyList()
        total = total + key.Len() + section.Read(key).Len()
    end for
    return total
end function

' ------------------------------------------------- preferencias e paridade Beta
' Sem config/playlist.json (canal Beta), tmdbToken, multiviewUrl e curatorUrl
' moram no registry compartilhado do mesmo DevID e podem ser trocados nos Ajustes.

sub seedPrefs(config as Object)
    if config = invalid then return
    val = config["tmdbToken"]
    if val <> invalid and val <> "" and storeRead("pref-tmdbToken") = ""
        storeWrite("pref-tmdbToken", val)
    end if
end sub

function adultKeywordsDefault() as Object
    return ["adult", "+18", "18+", "xxx", "adulto", "adultos", "porn", "erotic", "erotico"]
end function

function adultKeywordsList(fallback = invalid as Dynamic) as Object
    raw = storeRead("pref-adultKeywords")
    if raw <> ""
        out = []
        for each part in raw.Split(",")
            cleaned = LCase(part.Trim())
            if cleaned <> "" then out.Push(cleaned)
        end for
        if out.Count() > 0 then return out
    end if
    if fallback <> invalid and type(fallback) = "roArray" and fallback.Count() > 0 then return fallback
    return adultKeywordsDefault()
end function

sub saveAdultKeywords(rawCsv as String)
    cleaned = rawCsv.Trim()
    if cleaned = ""
        storeDelete("pref-adultKeywords")
    else
        storeWrite("pref-adultKeywords", cleaned)
    end if
end sub

sub resetAdultPin()
    storeDelete("adultPin")
    storeDelete("adultPinSalt")
    clearPinFailures()
end sub

function prefRead(key as String, fallback = "" as String) as String
    val = storeRead("pref-" + key)
    if val = "" then return fallback
    return val
end function

sub prefWrite(key as String, value as String)
    if value = ""
        storeDelete("pref-" + key)
    else
        storeWrite("pref-" + key, value)
    end if
end sub

function openLastChannelEnabled() as Boolean
    return prefRead("openLastChannel", "0") = "1"
end function

sub setOpenLastChannel(enabled as Boolean)
    if enabled
        prefWrite("openLastChannel", "1")
    else
        prefWrite("openLastChannel", "0")
    end if
end sub

function analyticsEnabled() as Boolean
    return prefRead("analytics", "0") = "1"
end function

sub setAnalyticsEnabled(enabled as Boolean)
    if enabled
        prefWrite("analytics", "1")
    else
        prefWrite("analytics", "0")
    end if
end sub

function livePreviewEnabled(defaultOn = true as Boolean) as Boolean
    saved = prefRead("livePreview", "")
    if saved = "1" then return true
    if saved = "0" then return false
    return defaultOn
end function

sub setLivePreviewEnabled(enabled as Boolean)
    if enabled
        prefWrite("livePreview", "1")
    else
        prefWrite("livePreview", "0")
    end if
end sub

function refreshIntervalHours() as Integer
    return prefRead("refreshHours", "0").ToInt()
end function

sub setRefreshIntervalHours(hours as Integer)
    if hours <= 0
        prefWrite("refreshHours", "")
    else
        prefWrite("refreshHours", hours.ToStr())
    end if
end sub

' Remove URLs (que podem conter credenciais em listas M3U ou legadas) do backup.
function sanitizeEntriesForBackup(list as Object) as Object
    out = []
    if list = invalid then return out
    for each item in list
        if type(item) = "roAssociativeArray"
            clean = {}
            for each k in item
                if LCase(k) <> "url" then clean[k] = item[k]
            end for
            out.Push(clean)
        end if
    end for
    return out
end function

' Exporta/importa preferencias, favoritos, watchlist e organizacao (SEM credenciais).
function exportBackupJson() as String
    payload = {
        version: 1,
        favorites: sanitizeEntriesForBackup(favoritesList()),
        watchlist: sanitizeEntriesForBackup(watchlistList()),
        ordCanais: categoryOrder("canais"),
        ordFilmes: categoryOrder("filmes"),
        ordSeries: categoryOrder("series"),
        hidCanais: hiddenCategories("canais"),
        hidFilmes: hiddenCategories("filmes"),
        hidSeries: hiddenCategories("series"),
        pinsCanais: pinnedCategories("canais"),
        pinsFilmes: pinnedCategories("filmes"),
        pinsSeries: pinnedCategories("series"),
        audioLang: preferredAudioLang(),
        subLang: preferredSubtitleLang(),
        refreshHours: refreshIntervalHours(),
        viewFilmes: viewModeFor("filmes"),
        viewSeries: viewModeFor("series")
    }
    return FormatJson(payload)
end function

function importBackupJson(raw as String) as Boolean
    if raw = invalid or raw = "" then return false
    data = ParseJson(raw)
    if data = invalid or type(data) <> "roAssociativeArray" then return false
    if data.version = invalid then return false
    if data.favorites <> invalid and type(data.favorites) = "roArray" then storeWriteTrimmed(profileKey("favorites"), data.favorites)
    if data.watchlist <> invalid and type(data.watchlist) = "roArray" then storeWriteTrimmed(profileKey("watchlist"), data.watchlist)
    if data.ordCanais <> invalid and type(data.ordCanais) = "roArray" then saveCategoryOrder("canais", data.ordCanais)
    if data.ordFilmes <> invalid and type(data.ordFilmes) = "roArray" then saveCategoryOrder("filmes", data.ordFilmes)
    if data.ordSeries <> invalid and type(data.ordSeries) = "roArray" then saveCategoryOrder("series", data.ordSeries)
    if data.hidCanais <> invalid and type(data.hidCanais) = "roArray" then storeWriteList("hid-canais", data.hidCanais)
    if data.hidFilmes <> invalid and type(data.hidFilmes) = "roArray" then storeWriteList("hid-filmes", data.hidFilmes)
    if data.hidSeries <> invalid and type(data.hidSeries) = "roArray" then storeWriteList("hid-series", data.hidSeries)
    if data.pinsCanais <> invalid and type(data.pinsCanais) = "roArray" then storeWriteList("pins-canais", data.pinsCanais)
    if data.pinsFilmes <> invalid and type(data.pinsFilmes) = "roArray" then storeWriteList("pins-filmes", data.pinsFilmes)
    if data.pinsSeries <> invalid and type(data.pinsSeries) = "roArray" then storeWriteList("pins-series", data.pinsSeries)
    if data.audioLang <> invalid then setPreferredAudioLang(data.audioLang)
    if data.subLang <> invalid then setPreferredSubtitleLang(data.subLang)
    if data.refreshHours <> invalid then setRefreshIntervalHours(data.refreshHours)
    if data.viewFilmes <> invalid then saveViewMode("filmes", data.viewFilmes)
    if data.viewSeries <> invalid then saveViewMode("series", data.viewSeries)
    return true
end function

' Apelidos personalizados de canal/filme (nome, numero e capa).
function itemAliasesMap() as Object
    raw = storeRead("aliases")
    if raw = "" then return {}
    parsed = ParseJson(raw)
    if parsed = invalid or type(parsed) <> "roAssociativeArray" then return {}
    return parsed
end function

function itemAliasFor(key as String) as Dynamic
    if key = "" then return invalid
    return itemAliasesMap()[key]
end function

sub setItemAlias(key as String, name as String, number as String, poster as String)
    if key = "" then return
    all = itemAliasesMap()
    if name = "" and number = "" and poster = ""
        all.Delete(key)
    else
        rec = {}
        if name <> "" then rec.name = name
        if number <> "" then rec.num = number
        if poster <> "" then rec.poster = poster
        all[key] = rec
    end if
    ' Cap de 40 apelidos para manter folga dentro dos 16 KB do registry.
    keys = all.Keys()
    while keys.Count() > 40
        all.Delete(keys.Shift())
    end while
    if all.Count() = 0
        storeDelete("aliases")
    else
        storeWrite("aliases", FormatJson(all))
    end if
end sub

function preferredAudioLang() as String
    return prefRead("audioLang", "")
end function

sub setPreferredAudioLang(lang as String)
    prefWrite("audioLang", LCase(lang.Trim()))
end sub

function preferredSubtitleLang() as String
    return prefRead("subLang", "")
end function

sub setPreferredSubtitleLang(lang as String)
    prefWrite("subLang", LCase(lang.Trim()))
end sub

' Lista "Assistir depois" (Watchlist), separada dos Favoritos.
function watchlistList() as Object
    return storeReadList(profileKey("watchlist"))
end function

function isWatchlisted(entry as Object) as Boolean
    key = favoriteKey(entry)
    if key = "" then return false
    for each item in watchlistList()
        if favoriteKey(item) = key then return true
    end for
    return false
end function

function toggleWatchlist(entry as Object) as Boolean
    key = favoriteKey(entry)
    if key = "" then return false
    list = watchlistList()
    found = -1
    for i = 0 to list.Count() - 1
        if favoriteKey(list[i]) = key
            found = i
            exit for
        end if
    end for
    if found >= 0
        list.Delete(found)
    else
        list.Unshift(compactEntry(entry))
        while list.Count() > 60
            list.Pop()
        end while
    end if
    storeWriteTrimmed(profileKey("watchlist"), list)
    return found < 0
end function

function lastLiveChannel() as Dynamic
    raw = storeRead("lastLive")
    if raw = "" then return invalid
    parsed = ParseJson(raw)
    if parsed = invalid or type(parsed) <> "roAssociativeArray" then return invalid
    if parsed.url = invalid or parsed.url = "" then return invalid
    return parsed
end function

sub saveLastLiveChannel(entry as Object)
    if entry = invalid or entry.url = invalid or entry.url = "" then return
    storeWrite("lastLive", FormatJson(compactEntry(entry)))
end sub

' ------------------------------------------------- trava de tentativas do PIN
' 3 erros seguidos bloqueiam novas tentativas por 60 s.
function pinLockRemaining() as Integer
    raw = storeRead("pinLockUntil")
    if raw = "" then return 0
    untilSec = raw.ToInt()
    nowSec = CreateObject("roDateTime").AsSeconds()
    if untilSec > nowSec then return untilSec - nowSec
    return 0
end function

function recordPinFailure() as Integer
    fails = storeRead("pinFails").ToInt() + 1
    if fails >= 3
        storeWrite("pinFails", "0")
        untilSec = CreateObject("roDateTime").AsSeconds() + 60
        storeWrite("pinLockUntil", untilSec.ToStr())
        return 60
    end if
    storeWrite("pinFails", fails.ToStr())
    return 0
end function

sub clearPinFailures()
    storeDelete("pinFails")
    storeDelete("pinLockUntil")
end sub
