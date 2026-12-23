' --------------------------------------------------------- ficha de filme

' OK num filme de servidor Xtream: a ficha, no mesmo desenho da pagina de
' serie (fundo, titulo, ano, genero, nota, duracao, sinopse, elenco), com os
' botoes. Abre na hora com o que a grade ja tem; o resto chega por tras.
sub openMovie(item as Object)
    stopPreview()
    m.viewStack.Push({
        view: m.view,
        content: m.rowList.content,
        row: m.currentRow,
        item: m.currentItem,
        crumb: m.breadcrumb.text
    })
    m.view = "movie"
    m.movieItem = item
    m.channelList.visible = false
    m.posterGrid.visible = false
    m.previewPanel.visible = false
    m.rowList.visible = false
    m.seriesTitle = item.title
    showSeriesInfo({}, -1)
    buildMovieActions()
    m.hintLabel.text = loc("ui_movie_hint")
    m.movieActions.setFocus(true)

    task = CreateObject("roSGNode", "CategoryTask")
    task.mode = "movie"
    task.sourceId = item.sourceId
    task.streamId = item.streamId
    task.seriesName = item.title
    task.observeField("status", "onMovieStatus")
    m.movieTask = task
    task.control = "RUN"
    emitSimState()
end sub

sub onMovieStatus(event as Object)
    task = event.getRoSGNode()
    if event.getData() <> "ok" or m.view <> "movie" or not task.isSameNode(m.movieTask) then return
    showSeriesInfo(task.seriesMeta, -1)
end sub

' Assistir, ou Continuar/Do comeco quando parou no meio; e o favorito.
sub buildMovieActions()
    item = m.movieItem
    if item = invalid then return
    m.movieActionIds = []
    content = CreateObject("roSGNode", "ContentNode")

    ' A barra do poster na grade acompanha o que acabou de ser visto.
    amount = progressMap()[mediaKey(item.url)]
    if amount <> invalid then item.progressPct = amount

    entry = progressFor(mediaKey(item.url))
    if entry <> invalid
        addMovieAction(content, "resume", loc1("ui_resume_from", timeOf(entry.position)))
        addMovieAction(content, "restart", loc("ui_restart"))
    else
        addMovieAction(content, "play", loc("ui_play"))
    end if
    if item.favorite = true
        addMovieAction(content, "favorite", loc("opt_fav_rem"))
    else
        addMovieAction(content, "favorite", loc("opt_fav_add"))
    end if
    if isWatchlisted(buildStoreEntry(item))
        addMovieAction(content, "watchlist", loc("wl_rem"))
    else
        addMovieAction(content, "watchlist", loc("wl_add"))
    end if

    m.movieActions.numColumns = content.getChildCount()
    m.movieActions.content = content
    m.movieActions.visible = true
    m.movieEntry = entry
end sub

sub addMovieAction(content as Object, id as String, title as String)
    action = content.CreateChild("ContentNode")
    action.title = title
    m.movieActionIds.Push(id)
end sub

sub onMovieAction(event as Object)
    id = m.movieActionIds[event.getData()]
    if id = "resume"
        playCurrent(true, m.movieEntry.position)
    else if id = "play" or id = "restart"
        playCurrent(true, 0)
    else if id = "favorite"
        toggleFavoriteForCurrent()
        buildMovieActions()
        for fIdx = 0 to m.movieActionIds.Count() - 1
            if m.movieActionIds[fIdx] = "favorite" then m.movieActions.jumpToItem = fIdx
        end for
    else if id = "watchlist"
        toggleWatchlist(buildStoreEntry(m.movieItem))
        buildMovieActions()
        for fIdx = 0 to m.movieActionIds.Count() - 1
            if m.movieActionIds[fIdx] = "watchlist" then m.movieActions.jumpToItem = fIdx
        end for
    end if
end sub

' "01:55:37" (provedor) ou "116 min" (TMDB) viram "1h 56min".
function durationLabel(value as String) as String
    if value = "" then return ""
    minutes = 0
    parts = value.Split(":")
    if parts.Count() = 3
        minutes = parts[0].ToInt() * 60 + parts[1].ToInt()
    else
        minutes = value.ToInt()
    end if
    if minutes <= 0 then return ""
    if minutes < 60 then return minutes.ToStr() + " min"
    rest = minutes MOD 60
    if rest = 0 then return (minutes \ 60).ToStr() + "h"
    return (minutes \ 60).ToStr() + "h " + rest.ToStr() + "min"
end function

' Barra nos cartoes de episodio: progresso de onde parou, cheia se visto.
sub applyEpisodeProgress()
    progress = progressMap()
    for index = 0 to m.seasonsRoot.getChildCount() - 1
        row = m.seasonsRoot.getChild(index)
        for position = 0 to row.getChildCount() - 1
            item = row.getChild(position)
            amount = progress[mediaKey(item.url)]
            if amount <> invalid then item.progressPct = amount
        end for
    end for
end sub

sub refreshSeriesProgress()
    applyEpisodeProgress()
    m.seasonClones = {}
    keep = m.currentItem
    current = m.seasonIndex
    m.seasonIndex = -1
    selectSeason(current)
    m.rowList.jumpToRowItem = [0, keep]
    m.currentItem = keep
end sub

' ------------------------------------------------------------------ series

sub openSeries(item as Object)
    stopPreview()
    ' O no da serie: o * da pagina favorita ela, nao o episodio em foco.
    m.seriesNode = item
    task = CreateObject("roSGNode", "CategoryTask")
    task.mode = "series"
    task.sourceId = item.sourceId
    task.kind = "series"
    task.seriesId = item.seriesId
    task.seriesLogo = posterOf(item)
    task.observeField("status", "onSeriesStatus")

    m.seriesTask = task
    m.seriesTitle = item.title
    m.hintLabel.text = loc1("ui_opening", item.title)
    task.control = "RUN"
end sub

' "2017 · Comédia · ★ 4,5 · 3 temporadas", a sinopse e o elenco, com o fundo
' da serie atras. Campo que o provedor nao mandou simplesmente nao aparece.
sub showSeriesInfo(meta as Dynamic, seasonCount as Integer)
    if meta = invalid then meta = {}
    parts = []
    for each key in ["year", "genre"]
        if meta[key] <> invalid and meta[key] <> "" then parts.Push(meta[key])
    end for
    if meta.rating <> invalid and meta.rating <> "" and meta.rating <> "0" then parts.Push("★ " + meta.rating.Replace(".", ","))
    ' Serie conta temporadas; filme (seasonCount -1) mostra a duracao.
    if seasonCount >= 0
        noun = " temporadas"
        if seasonCount = 1 then noun = " temporada"
        parts.Push(seasonCount.ToStr() + noun)
    else
        duration = durationLabel(valueOrEmpty(meta.duration))
        if duration <> "" then parts.Push(duration)
    end if

    m.seriesTitleLabel.text = titleCase(m.seriesTitle)
    m.seriesMetaLine.text = joinParts(parts, "  ·  ")
    m.seriesPlot.text = valueOrEmpty(meta.plot)
    people = []
    cast = valueOrEmpty(meta.cast)
    if cast <> "" then people.Push("Com " + cast)
    director = valueOrEmpty(meta.director)
    if director <> "" then people.Push("Direção " + director)
    trailer = valueOrEmpty(meta.trailer)
    if trailer <> "" then people.Push(loc("vod_trailer"))
    m.seriesCast.text = joinParts(people, "  ·  ")
    m.seriesInfo.visible = true

    backdrop = valueOrEmpty(meta.backdrop)
    m.backdrop.uri = backdrop
    m.backdrop.visible = (backdrop <> "")
    m.heroShade.visible = true

    ' Sem fundo, o poster grande a direita (em serie, reduzido para caber entre
    ' o botao de favorito e os episodios).
    cover = valueOrEmpty(meta.cover)
    if cover = "" and m.view = "movie" and m.movieItem <> invalid then cover = posterOf(m.movieItem)
    m.heroPoster.visible = (backdrop = "" and cover <> "")
    if m.heroPoster.visible
        if m.view = "series"
            m.heroPoster.translation = [1042, 104]
            m.heroPoster.width = 174
            m.heroPoster.height = 260
            m.heroPoster.loadWidth = 174
            m.heroPoster.loadHeight = 260
        else
            m.heroPoster.translation = [900, 60]
            m.heroPoster.width = 300
            m.heroPoster.height = 450
            m.heroPoster.loadWidth = 300
            m.heroPoster.loadHeight = 450
        end if
        m.heroPoster.uri = cover
    end if
    m.seriesFavBtn.visible = (m.view = "series")
    if m.seriesFavBtn.visible then updateSeriesFavBtn()

    ' Pagina inteira da serie: sem barra lateral nem caminho no topo.
    setChromeVisible(false)
end sub

sub updateSeriesFavBtn()
    if m.seriesFavBtn = invalid then return
    if m.seriesNode <> invalid and m.seriesNode.favorite = true
        m.seriesFavLabel.text = loc("fav_series_rem")
    else
        m.seriesFavLabel.text = loc("fav_series_add")
    end if
end sub

sub toggleSeriesFavorite()
    if m.seriesNode = invalid then return
    m.seriesNode.favorite = toggleFavoriteOf(m.seriesNode)
    updateSeriesFavBtn()
    m.hintLabel.text = seriesHint()
end sub

function buildStoreEntry(item as Dynamic) as Object
    if item = invalid then return {}
    srcId = valueOrEmpty(item.sourceId)
    stId = valueOrEmpty(item.streamId)
    sec = sectionOf(item)
    entry = { name: item.title, logo: posterOf(item), group: groupOf(item), streamFormat: item.streamFormat, section: sec, source: srcId }
    if valueOrEmpty(item.seriesId) <> ""
        entry.seriesId = item.seriesId
    else if srcId <> "" and stId <> ""
        entry.streamId = stId
        ext = urlExtOf(valueOrEmpty(item.url))
        if ext <> "" then entry.ext = ext
    else
        entry.url = item.url
    end if
    return entry
end function

sub openSeriesOptions()
    ep = invalid
    if m.rowList.isInFocusChain() then ep = currentNode()
    if ep = invalid or ep.url = invalid or ep.url = ""
        toggleSeriesFavorite()
        return
    end if
    m.seriesOptEp = ep
    buttons = []
    m.seriesOptActions = []
    if m.seriesNode <> invalid and m.seriesNode.favorite = true
        buttons.Push(loc("fav_series_rem"))
    else
        buttons.Push(loc("fav_series_add"))
    end if
    m.seriesOptActions.Push("series")
    if ep.favorite = true
        buttons.Push(loc("fav_ep_rem"))
    else
        buttons.Push(loc("fav_ep_add"))
    end if
    m.seriesOptActions.Push("ep")
    if m.seriesNode <> invalid
        if isWatchlisted(buildStoreEntry(m.seriesNode))
            buttons.Push(loc("wl_rem"))
        else
            buttons.Push(loc("wl_add"))
        end if
        m.seriesOptActions.Push("watchlist")
    end if
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = titleCase(ep.title)
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onSeriesOption")
    m.top.dialog = dialog
end sub

sub onSeriesOption(event as Object)
    action = m.seriesOptActions[event.getData()]
    closeDialog()
    if action = "series"
        toggleSeriesFavorite()
    else if action = "watchlist" and m.seriesNode <> invalid
        toggleWatchlist(buildStoreEntry(m.seriesNode))
    else if action = "ep" and m.seriesOptEp <> invalid
        nowFav = toggleFavoriteOf(m.seriesOptEp)
        m.seriesOptEp.favorite = nowFav
        if m.seasonsRoot <> invalid
            for sIdx = 0 to m.seasonsRoot.getChildCount() - 1
                sRow = m.seasonsRoot.getChild(sIdx)
                for eIdx = 0 to sRow.getChildCount() - 1
                    node = sRow.getChild(eIdx)
                    if node.url = m.seriesOptEp.url then node.favorite = nowFav
                end for
            end for
        end if
        updateEpisodeInfo()
    end if
end sub

sub hideSeriesInfo()
    m.seriesInfo.visible = false
    m.seriesFavBtn.visible = false
    m.seasonTabs.visible = false
    m.movieActions.visible = false
    m.episodeInfo.visible = false
    m.heroShade.visible = false
    m.backdrop.visible = false
    m.backdrop.uri = ""
    m.heroPoster.visible = false
    setChromeVisible(true)
end sub

' Abas, rede, sobrelinha e contagem. A coluna de categorias so existe na
' navegacao de uma secao, e a sobrelinha anda junto com ela.
sub setChromeVisible(visible as Boolean)
    m.tabBar.visible = visible
    m.netLabel.visible = visible
    m.navList.visible = visible and m.view = "browse"
    m.breadcrumb.visible = visible
    m.countLabel.visible = visible
    if not visible
        m.browseBar.visible = false
        m.vodPreviewPanel.visible = false
        m.vodPreviewTimer.control = "stop"
    end if
    if m.view = "browse"
        m.breadcrumb.translation = [272, 66]
    else
        m.breadcrumb.translation = [48, 66]
    end if
end sub

' Abas "Temporada 1", "Temporada 2"... e uma linha so de episodios: a da aba
' escolhida. A linha e uma copia da temporada, porque um no so tem um pai e
' a original fica guardada em m.seasonsRoot.
sub buildSeasonTabs()
    tabs = CreateObject("roSGNode", "ContentNode")
    for index = 0 to m.seasonsRoot.getChildCount() - 1
        seasonTab = tabs.CreateChild("ContentNode")
        seasonTab.title = m.seasonsRoot.getChild(index).title
    end for
    m.seasonTabs.numColumns = tabs.getChildCount()
    if m.seasonTabs.numColumns > 6 then m.seasonTabs.numColumns = 6
    m.seasonTabs.content = tabs
    m.seasonTabs.visible = true
    m.seasonIndex = -1
    selectSeason(0)
end sub

sub selectSeason(index as Integer)
    if index = m.seasonIndex or index < 0 or index >= m.seasonsRoot.getChildCount() then return
    m.seasonIndex = index

    tabs = m.seasonTabs.content
    for position = 0 to tabs.getChildCount() - 1
        if position = index then tabs.getChild(position).description = "ativa" else tabs.getChild(position).description = ""
    end for

    ' A copia de cada temporada e feita uma vez e guardada: passar o foco
    ' pelas abas clonava a temporada inteira a cada aba. O guardado vale ate
    ' os dados mudarem (TMDB, progresso, outra serie): m.seasonClones = {}.
    if m.seasonClones = invalid then m.seasonClones = {}
    root = m.seasonClones[index.ToStr()]
    if root = invalid
        root = CreateObject("roSGNode", "ContentNode")
        root.appendChild(m.seasonsRoot.getChild(index).clone(true))
        m.seasonClones[index.ToStr()] = root
    end if
    m.rowList.content = root
    m.rowList.jumpToRowItem = [0, 0]
    m.currentRow = 0
    m.currentItem = 0
    updateEpisodeInfo()
end sub

' O provedor nao tem imagem por episodio: ate o TMDB trazer a de cada um, o
' cartao usa o fundo da serie, escurecido, com o numero por cima. Na versao
' de 300 px do TMDB quando da: a de 1280 para um cartao de 244 so pesa.
sub useSeriesImageOnEpisodes(meta as Dynamic)
    if meta = invalid or meta.backdrop = invalid or meta.backdrop = "" then return
    image = meta.backdrop.Replace("/t/p/w1280/", "/t/p/w300/").Replace("/t/p/original/", "/t/p/w300/")
    for index = 0 to m.seasonsRoot.getChildCount() - 1
        row = m.seasonsRoot.getChild(index)
        for position = 0 to row.getChildCount() - 1
            item = row.getChild(position)
            if item.stillUrl = ""
                item.stillUrl = image
                item.stillDim = true
            end if
        end for
    end for
end sub

' Nome, duracao e sinopse do episodio em foco. Sem TMDB, so o nome.
sub updateEpisodeInfo()
    item = currentNode()
    if m.view <> "series" or item = invalid
        m.episodeInfo.visible = false
        return
    end if
    parts = [item.title]
    if item.favorite = true then parts[0] = "★ " + parts[0]
    if item.durationText <> invalid and item.durationText <> "" then parts.Push(item.durationText)
    m.episodeTitle.text = joinParts(parts, "  ·  ")
    m.episodeOverview.text = valueOrEmpty(item.description)
    m.episodeInfo.visible = true
end sub

' Depois que a pagina abriu: nome, sinopse, imagem e duracao de cada episodio
' pelo TMDB, se houver token. Chega em segundo plano; a pagina nao espera.
sub startTmdb()
    if m.config = invalid or m.config.tmdbEnabled <> true then return
    seasons = []
    for index = 0 to m.seasonsRoot.getChildCount() - 1
        seasons.Push(m.seasonsRoot.getChild(index).id)
    end for

    task = CreateObject("roSGNode", "CategoryTask")
    task.mode = "tmdb"
    task.sourceId = m.seriesTask.sourceId
    task.seriesId = m.seriesTask.seriesId
    task.seriesName = m.seriesTitle
    task.seriesMeta = m.seriesTask.seriesMeta
    task.seasonList = seasons
    task.observeField("status", "onTmdbStatus")
    m.tmdbTask = task
    task.control = "RUN"
end sub

sub onTmdbStatus(event as Object)
    if event.getData() <> "ok" or m.view <> "series" then return
    task = event.getRoSGNode()
    ' Resposta de uma serie que ja ficou para tras.
    if not task.isSameNode(m.tmdbTask) then return
    data = task.tmdb

    for index = 0 to m.seasonsRoot.getChildCount() - 1
        row = m.seasonsRoot.getChild(index)
        season = data[Val(row.id).ToStr()]
        if season <> invalid
            for position = 0 to row.getChildCount() - 1
                item = row.getChild(position)
                episode = season[Val(item.episodeNumber).ToStr()]
                if episode <> invalid then applyTmdbEpisode(item, episode)
            end for
        end if
    end for

    ' A linha na tela e uma copia: refaz a copia, no mesmo episodio.
    m.seasonClones = {}
    keep = m.currentItem
    current = m.seasonIndex
    m.seasonIndex = -1
    selectSeason(current)
    m.rowList.jumpToRowItem = [0, keep]
    m.currentItem = keep
    updateEpisodeInfo()
end sub

sub applyTmdbEpisode(item as Object, episode as Object)
    label = "Episódio " + item.episodeNumber
    if episode.name <> invalid and episode.name <> "" then label = label + " · " + episode.name
    item.title = label
    if episode.overview <> invalid then item.description = episode.overview
    if episode.still <> invalid and episode.still <> ""
        item.stillUrl = episode.still
        item.stillDim = false
    end if
    if episode.runtime <> invalid and episode.runtime > 0 then item.durationText = episode.runtime.ToStr() + " min"
end sub

' Passar o foco pela aba ja troca a linha, como no tvOS; OK desce para ela.
sub onSeasonTabFocused(event as Object)
    if m.view = "series" and m.seasonTabs.isInFocusChain() then selectSeason(event.getData())
end sub

sub onSeasonTabSelected()
    m.rowList.setFocus(true)
end sub

function valueOrEmpty(value as Dynamic) as String
    if value = invalid then return ""
    return value
end function

sub onSeriesStatus(event as Object)
    status = event.getData()
    if status = "" then return

    if status <> "ok"
        m.hintLabel.text = m.seriesTitle + ": nenhum episódio encontrado"
        ' A pagina nao abriu: a busca, escondida para ela, volta.
        if m.searchLive = true and m.view = "rows" then m.searchScreen.visible = true
        return
    end if

    ' Empilha a grade atual inteira, para o Voltar devolver exatamente onde
    ' o usuario estava.
    m.viewStack.Push({
        view: m.view,
        content: m.rowList.content,
        row: m.currentRow,
        item: m.currentItem,
        crumb: m.breadcrumb.text
    })

    ' Pagina propria da serie: ficha, abas de temporada e uma linha so de
    ' episodios, no RowList.
    m.view = "series"
    m.channelList.visible = false
    m.posterGrid.visible = false
    m.previewPanel.visible = false
    applyShapeFor("episodios")
    m.seasonsRoot = m.seriesTask.items
    m.seasonClones = {}
    useSeriesImageOnEpisodes(m.seriesTask.seriesMeta)
    applyEpisodeProgress()
    showSeriesInfo(m.seriesTask.seriesMeta, m.seasonsRoot.getChildCount())
    buildSeasonTabs()
    m.hintLabel.text = seriesHint()

    ' Serie ja comecada abre no episodio a continuar, nao no T1 E1.
    target = resumeEpisode()
    if target <> invalid
        if target.season <> m.seasonIndex then selectSeason(target.season)
        m.seasonTabs.jumpToItem = target.season
        m.rowList.jumpToRowItem = [0, target.index]
        m.currentRow = 0
        m.currentItem = target.index
        season = m.seasonsRoot.getChild(target.season).title.Replace("Temporada ", "T")
        m.hintLabel.text = "Continuar: " + season + " · " + target.item.title + "  ·  OK assiste  ·  Cima: temporadas"
    end if

    updateEpisodeInfo()
    startTmdb()
    m.rowList.visible = true
    m.breadcrumb.text = loc1("ui_series_crumb", UCase(m.seriesTitle))
    m.rowList.setFocus(true)
    emitSimState()
end sub

' Onde continuar: o episodio desta serie tocado por ultimo que ficou pela
' metade (a lista de progresso vem do mais recente); senao o seguinte ao
' ultimo visto ate o fim. Serie nunca vista: invalid, e abre no T1 E1.
function resumeEpisode() as Dynamic
    places = {}
    lastWatched = invalid
    for season = 0 to m.seasonsRoot.getChildCount() - 1
        row = m.seasonsRoot.getChild(season)
        for index = 0 to row.getChildCount() - 1
            item = row.getChild(index)
            places[mediaKey(item.url)] = { season: season, index: index, item: item }
            if item.progressPct >= 1 then lastWatched = { season: season, index: index }
        end for
    end for

    for each entry in progressList()
        place = places[entry.key]
        if place <> invalid then return place
    end for

    if lastWatched = invalid then return invalid
    row = m.seasonsRoot.getChild(lastWatched.season)
    if lastWatched.index + 1 < row.getChildCount() then return { season: lastWatched.season, index: lastWatched.index + 1, item: row.getChild(lastWatched.index + 1) }
    if lastWatched.season + 1 < m.seasonsRoot.getChildCount()
        following = m.seasonsRoot.getChild(lastWatched.season + 1)
        if following.getChildCount() > 0 then return { season: lastWatched.season + 1, index: 0, item: following.getChild(0) }
    end if
    return invalid
end function

function popView() as Boolean
    if m.viewStack.Count() = 0 then return false

    previous = m.viewStack.Pop()
    ' A tela de antes primeiro: hideSeriesInfo devolve abas e coluna conforme
    ' ela. Sem isso, voltar da ficha para a busca deixava m.view em "movie",
    ' e o OK seguinte reabria o mesmo filme.
    m.view = previous.view
    hideSeriesInfo()
    m.currentRow = previous.row
    m.currentItem = previous.item
    m.breadcrumb.text = previous.crumb
    m.hintLabel.text = gridHint()

    if previous.view = "browse"
        m.rowList.visible = false
        applyBrowseViewMode()
        list = activeBrowseList()
        m.lastScrollIndex = previous.item
        list.jumpToItem = previous.item
        list.setFocus(true)
        ' jumpToItem poe o item no topo da janela.
        columns = 1
        if list.subtype() = "MarkupGrid" then columns = list.numColumns
        m.viewTopRow = Int(previous.item / columns)
        updateCount()
    else if previous.view = "home"
        ' Refeito, nao restaurado: o que se viu na ficha ou na serie muda o
        ' Continuar.
        refreshHome(previous.row, previous.item)
        if m.rowList.visible then m.rowList.setFocus(true)
    else if previous.view = "settings"
        m.rowList.visible = false
        showSettings()
        m.settingsList.setFocus(true)
    else if previous.view = "movie" and m.movieItem <> invalid
        m.rowList.visible = false
        m.seriesTitle = m.movieItem.title
        showSeriesInfo({}, -1)
        buildMovieActions()
        m.movieActions.setFocus(true)
    else
        ' Volta para os resultados da busca ou do curador IA.
        if m.searchLive = true
            m.searchScreen.visible = true
            showSearchRows(previous.content)
            m.hintLabel.text = searchResultsHint()
        else
            m.rowList.content = previous.content
            m.rowList.visible = true
            m.hintLabel.text = "OK abre a ficha  ·  Voltar sai"
        end if
        m.currentRow = previous.row
        m.currentItem = previous.item
        m.rowList.jumpToRowItem = [previous.row, previous.item]
        m.rowList.setFocus(true)
    end if
    emitSimState()
    return true
end function

' O no cujos filhos incluem o item corrente: a categoria aberta, na navegacao
' por categoria, ou a linha corrente do RowList.
function currentContainer() as Object
    if m.view = "browse" then return activeBrowseList().content
    if m.view = "movie" and m.movieItem <> invalid then return m.movieItem.getParent()

    content = m.rowList.content
    if content = invalid then return invalid
    if m.currentRow < 0 or m.currentRow >= content.getChildCount() then return invalid
    return content.getChild(m.currentRow)
end function

function currentNode() as Object
    if m.directPlayItem <> invalid then return m.directPlayItem
    if m.view = "movie" then return m.movieItem
    container = currentContainer()
    if container = invalid then return invalid
    if m.currentItem < 0 or m.currentItem >= container.getChildCount() then return invalid
    return container.getChild(m.currentItem)
end function

function posterOf(item as Object) as String
    uri = item.HDPOSTERURL
    if uri = invalid then return ""
    return uri
end function

function groupOf(item as Object) as String
    group = item.groupName
    if group = invalid then return ""
    return group
end function

function sectionOf(item as Object) as String
    value = item.sectionName
    if value = invalid or value = "" then return "canais"
    return value
end function
