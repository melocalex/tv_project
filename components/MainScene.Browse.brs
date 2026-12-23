' --------------------------------------------------- coluna de categorias

sub onNavSelected(event as Object)
    index = event.getData()
    content = m.navList.content
    if content = invalid or index = invalid or index >= content.getChildCount() then return

    action = content.getChild(index).id

    if action = "guia"
        openGuide()
        return
    end if

    if action = "adult:toggle"
        toggleAdult()
        return
    end if

    if action.Left(4) = "cat:"
        openCategory(action.Mid(4).ToInt())
        activeBrowseList().setFocus(true)
        updateCount()
    end if
end sub

' ------------------------------------------------- navegacao por categoria

' Lista de canais ou modo Lista tem uma coluna so; na grade de posteres,
' Esquerda so leva ao menu a partir da primeira coluna, senao anda entre posteres.
function isFirstColumn() as Boolean
    if m.browseKind = "canais" or viewModeFor(m.browseKind) = "list" then return true
    return (m.currentItem MOD m.posterGrid.numColumns) = 0
end function

function activeBrowseList() as Object
    if m.browseKind = "canais" or viewModeFor(m.browseKind) = "list" then return m.channelList
    return m.posterGrid
end function

sub applyBrowseViewMode()
    isList = (m.browseKind = "canais" or viewModeFor(m.browseKind) = "list")
    m.channelList.visible = isList
    m.posterGrid.visible = not isList
    m.previewPanel.visible = (m.browseKind = "canais")
    m.heroPoster.visible = false
    if m.browseKind <> "canais" and isList
        m.vodPreviewPanel.visible = true
        updateListPoster()
    else
        m.vodPreviewTimer.control = "stop"
        m.vodPreviewPanel.visible = false
    end if
    updateBrowseBar()
end sub

sub updateListPoster()
    if m.view <> "browse" or m.browseKind = "canais" or viewModeFor(m.browseKind) <> "list" then return
    item = currentNode()
    if item = invalid or (valueOrEmpty(item.url) = "" and valueOrEmpty(item.seriesId) = "")
        m.vodPreviewTimer.control = "stop"
        m.vodPoster.visible = false
        m.vodBackdrop.visible = false
        m.vodTitle.text = ""
        m.vodMeta.text = ""
        m.vodDirector.visible = false
        m.vodCast.visible = false
        m.vodStatus.text = ""
        m.vodPlotHeader.visible = false
        m.vodPlot.visible = false
        m.vodFooter.text = ""
        return
    end if
    cacheKey = vodCacheKey(item)
    cachedMeta = invalid
    if cacheKey <> "" then cachedMeta = m.vodMetaCache[cacheKey]
    renderVodPreview(item, cachedMeta, false)
    m.vodPreviewTimer.control = "stop"
    if cachedMeta = invalid and cacheKey <> ""
        m.vodPreviewTimer.control = "start"
    end if
end sub

function vodCacheKey(item as Object) as String
    if item = invalid then return ""
    sid = valueOrEmpty(item.sourceId)
    if valueOrEmpty(item.streamId) <> "" then return "m:" + sid + ":" + item.streamId
    if valueOrEmpty(item.seriesId) <> "" then return "s:" + sid + ":" + item.seriesId
    return ""
end function

sub onVodPreviewTimer()
    if m.view <> "browse" or m.browseKind = "canais" or viewModeFor(m.browseKind) <> "list" then return
    item = currentNode()
    key = vodCacheKey(item)
    if key = "" or m.vodMetaCache.DoesExist(key) then return
    renderVodPreview(item, invalid, true)
    task = CreateObject("roSGNode", "CategoryTask")
    if valueOrEmpty(item.streamId) <> ""
        task.mode = "movie"
        task.streamId = item.streamId
    else
        task.mode = "seriesmeta"
        task.seriesId = item.seriesId
    end if
    task.sourceId = valueOrEmpty(item.sourceId)
    task.seriesName = item.title
    task.observeField("status", "onVodPreviewMeta")
    m.vodMetaTask = task
    m.vodMetaTaskKey = key
    m.vodMetaTaskItem = item
    task.control = "RUN"
end sub

sub onVodPreviewMeta(event as Object)
    if event.getData() = "" then return
    task = event.getRoSGNode()
    if m.vodMetaTask = invalid or not task.isSameNode(m.vodMetaTask) then return
    meta = task.seriesMeta
    if meta = invalid then meta = {}
    if m.vodMetaCache.Count() > 200 then m.vodMetaCache = {}
    m.vodMetaCache[m.vodMetaTaskKey] = meta
    if m.vodMetaTaskItem <> invalid
        if valueOrEmpty(m.vodMetaTaskItem.plotText) = "" and valueOrEmpty(meta.plot) <> "" then m.vodMetaTaskItem.plotText = meta.plot
        if valueOrEmpty(m.vodMetaTaskItem.genreText) = "" and valueOrEmpty(meta.genre) <> "" then m.vodMetaTaskItem.genreText = meta.genre
        if valueOrEmpty(m.vodMetaTaskItem.directorText) = "" and valueOrEmpty(meta.director) <> "" then m.vodMetaTaskItem.directorText = meta.director
        if valueOrEmpty(m.vodMetaTaskItem.castText) = "" and valueOrEmpty(meta.cast) <> "" then m.vodMetaTaskItem.castText = meta.cast
        if valueOrEmpty(m.vodMetaTaskItem.backdropUrl) = "" and valueOrEmpty(meta.backdrop) <> "" then m.vodMetaTaskItem.backdropUrl = meta.backdrop
        if valueOrEmpty(m.vodMetaTaskItem.yearText) = "" and valueOrEmpty(meta.year) <> "" then m.vodMetaTaskItem.yearText = meta.year.Left(4)
        if valueOrEmpty(m.vodMetaTaskItem.durationText) = "" and valueOrEmpty(meta.duration) <> "" then m.vodMetaTaskItem.durationText = durationLabel(meta.duration)
    end if
    if m.view = "browse" and m.browseKind <> "canais" and viewModeFor(m.browseKind) = "list"
        cur = currentNode()
        if vodCacheKey(cur) = m.vodMetaTaskKey then renderVodPreview(cur, meta, false)
    end if
end sub

sub renderVodPreview(item as Object, meta as Dynamic, loading as Boolean)
    poster = posterOf(item)
    m.vodPoster.uri = poster
    m.vodPoster.visible = (poster <> "")
    m.vodTitle.text = titleCase(item.title)

    yearVal = valueOrEmpty(item.yearText)
    genreVal = valueOrEmpty(item.genreText)
    ratingVal = valueOrEmpty(item.ratingText)
    durVal = valueOrEmpty(item.durationText)
    dirVal = valueOrEmpty(item.directorText)
    castVal = valueOrEmpty(item.castText)
    plotVal = valueOrEmpty(item.plotText)
    bdVal = valueOrEmpty(item.backdropUrl)
    extVal = valueOrEmpty(item.extText)
    trailerVal = ""

    if meta <> invalid
        if yearVal = "" then yearVal = valueOrEmpty(meta.year).Left(4)
        if genreVal = "" then genreVal = valueOrEmpty(meta.genre)
        if ratingVal = "" and valueOrEmpty(meta.rating) <> "" and valueOrEmpty(meta.rating) <> "0"
            rNum = Val(meta.rating)
            if rNum <= 5 then rNum = rNum * 2
            tenths = Int(rNum * 10 + 0.5)
            ratingVal = (tenths \ 10).ToStr() + "." + (tenths MOD 10).ToStr()
        end if
        if durVal = "" and valueOrEmpty(meta.duration) <> "" then durVal = durationLabel(meta.duration)
        if dirVal = "" then dirVal = valueOrEmpty(meta.director)
        if castVal = "" then castVal = valueOrEmpty(meta.cast)
        if plotVal = "" then plotVal = valueOrEmpty(meta.plot)
        if bdVal = "" then bdVal = valueOrEmpty(meta.backdrop)
        trailerVal = valueOrEmpty(meta.trailer)
    end if

    if bdVal <> ""
        m.vodBackdrop.uri = bdVal.Replace("/t/p/w1280/", "/t/p/w780/").Replace("/t/p/original/", "/t/p/w780/")
        m.vodBackdrop.visible = true
    else
        m.vodBackdrop.visible = false
    end if

    metaParts = []
    if yearVal <> "" then metaParts.Push(yearVal)
    if genreVal <> "" then metaParts.Push(genreVal.Split(",")[0].Trim())
    if ratingVal <> "" then metaParts.Push("★ " + ratingVal + "/10")
    if durVal <> "" then metaParts.Push(durVal)
    if extVal <> "" then metaParts.Push(extVal)
    m.vodMeta.text = joinParts(metaParts, "  ·  ")

    if dirVal <> ""
        m.vodDirector.text = loc1("vod_director", dirVal)
        m.vodDirector.visible = true
    else
        m.vodDirector.visible = false
    end if

    if castVal <> ""
        m.vodCast.text = loc1("vod_cast", castVal)
        m.vodCast.visible = true
    else
        m.vodCast.visible = false
    end if

    statusParts = []
    if item.favorite = true then statusParts.Push(loc("bar_fav_on"))
    if item.progressPct >= 0.95
        statusParts.Push(loc("vod_watched"))
    else if item.progressPct > 0.01
        pct = Int(item.progressPct * 100)
        statusParts.Push(loc1("vod_progress", pct.ToStr()))
    end if
    m.vodStatus.text = joinParts(statusParts, "  ·  ")

    if plotVal <> ""
        m.vodPlotHeader.text = loc("vod_synopsis")
        m.vodPlotHeader.visible = true
        m.vodPlot.text = plotVal
        m.vodPlot.visible = true
    else
        m.vodPlotHeader.visible = false
        m.vodPlot.visible = false
    end if

    if loading
        m.vodFooter.text = loc("vod_loading")
    else if trailerVal <> ""
        m.vodFooter.text = loc("vod_trailer") + "  ·  " + loc("vod_hint")
    else
        m.vodFooter.text = loc("vod_hint")
    end if
end sub

sub updateBrowseBar()
    show = (m.view = "browse" and m.browseRoot <> invalid and m.navOrder <> invalid and m.navOrder.Count() > 0)
    m.browseBar.visible = show
    if not show then return
    isVod = (m.browseKind = "filmes" or m.browseKind = "series")
    m.barSortBtn.visible = isVod
    m.barFilterBtn.visible = isVod
    m.barViewBtn.visible = isVod
    if isVod
        mode = sortModeFor(m.browseKind)
        if mode = "" then mode = "nome"
        caps = categoryMetaCaps()
        if mode = "ano" and not caps.hasYear then mode = "nome"
        if mode = "nota" and not caps.hasRating then mode = "nome"
        if mode = "recentes" and not caps.hasAdded then mode = "nome"
        m.barSortLabel.text = loc1("bar_sort", loc("sort_" + mode))
        if m.activeFilter <> invalid and m.activeFilter.kind <> ""
            m.barFilterLabel.text = loc1("bar_filter_n", "1")
        else
            m.barFilterLabel.text = loc("bar_filter")
        end if
        if viewModeFor(m.browseKind) = "list"
            m.barViewLabel.text = loc("bar_grid")
        else
            m.barViewLabel.text = loc("bar_list")
        end if
    end if
    m.barRandomLabel.text = loc("bar_random")
    item = currentNode()
    if item <> invalid and item.favorite = true
        m.barFavLabel.text = loc("bar_fav_on")
    else
        m.barFavLabel.text = loc("bar_fav")
    end if
end sub

sub toggleViewMode()
    if m.browseKind <> "filmes" and m.browseKind <> "series" then return
    if m.browseRoot = invalid then return
    curItem = m.currentItem
    row = activeBrowseList().content
    if row = invalid then row = m.browseRoot.getChild(m.browseRowIndex)
    nextMode = "list"
    if viewModeFor(m.browseKind) = "list" then nextMode = "grid"
    saveViewMode(m.browseKind, nextMode)
    m.channelList.content = invalid
    m.posterGrid.content = invalid
    applyBrowseViewMode()
    list = activeBrowseList()
    list.content = row
    if row <> invalid and curItem >= 0 and curItem < row.getChildCount()
        m.currentItem = curItem
    else
        m.currentItem = 0
    end if
    list.jumpToItem = m.currentItem
    m.lastScrollIndex = m.currentItem
    cols = 1
    if list.subtype() = "MarkupGrid" then cols = list.numColumns
    m.viewTopRow = Int(m.currentItem / cols)
    list.setFocus(true)
    updateSkeleton()
    updateListPoster()
    updateBrowseBar()
    updateCount()
end sub

sub enterBrowse()
    stopPreview()
    m.serverPanel.visible = false
    m.view = "browse"
    setChromeVisible(true)
    m.browseRoot = m.playlistContent
    m.browseKind = activeSectionKey()

    m.rowList.visible = false
    showCategoryNav()
    ' O resumo da aba Musica conta a fatia, que so existe depois da coluna.
    m.countLabel.text = summaryText()
    ' Musica numa lista sem categoria de radio ou musica: diz, em vez de
    ' abrir uma categoria qualquer de Canais.
    if m.navOrder.Count() = 0 and m.navFilter <> ""
        m.navList.visible = false
        m.channelList.visible = false
        m.posterGrid.visible = false
        m.heroPoster.visible = false
        m.previewPanel.visible = false
        m.vodPreviewPanel.visible = false
        m.vodPreviewTimer.control = "stop"
        m.browseBar.visible = false
        m.breadcrumb.text = ""
        m.statusLabel.text = loc("ui_no_music")
        return
    end if
    applyBrowseViewMode()
    openCategory(firstCategoryIndex())
end sub

' Coluna recortada (aba Musica): a linha entra? Sem recorte, todas.
function navAccepts(row as Object) as Boolean
    if m.navHiddenSet <> invalid and row.id <> "favoritesRow" and row.id <> "recentsRow" and row.id <> "continueRow"
        if m.navHiddenSet.DoesExist(row.title) then return false
    end if
    if m.navFilter <> "musica" then return true
    return isMusicCategory(row.title)
end function

' Radio e musica pelo nome, nunca pelo id: os ids sao de uma conta, e outra
' lista devolveria uma aba vazia sem dizer por que. Casa o nome cru do
' provedor alem do bonito: o bonito corta o que vem antes do ultimo "|", e e
' ali que "RADIOS" costuma estar. Sem acento antes do regex: o roRegex nao
' casa letra acentuada dentro de [ ].
function isMusicCategory(title as Dynamic) as Boolean
    if title = invalid or title = "" then return false
    if m.musicRe = invalid then m.musicRe = CreateObject("roRegex", "radio|music|\bfm\b|\bshows?\b", "i")
    if m.musicRe.IsMatch(normalizeText(title)) then return true
    return m.musicRe.IsMatch(normalizeText(prettyCategory(title)))
end function

' Onde a categoria aberta de cada aba fica lembrada: Musica e Canais leem a
' mesma secao, e sem isso abrir uma radio e voltar a Canais abria Canais na
' radio.
function categoryMemoryKey() as String
    if m.navFilter <> "" then return m.navFilter
    return activeSectionKey()
end function

' Pula Favoritos e Recentes na abertura: entrar na secao cai na primeira
' categoria de verdade, que e o que se veio ver.
function firstCategoryIndex() as Integer
    ' Voltando a secao pelas abas: a categoria em que se estava. Guardada
    ' pelo no, porque o Continuar que aparece ou some anda os indices.
    remembered = m.sectionCategory[categoryMemoryKey()]
    if remembered <> invalid
        for index = 0 to m.browseRoot.getChildCount() - 1
            if m.browseRoot.getChild(index).isSameNode(remembered) then return index
        end for
    end if
    ' Categoria fixada e a que se veio ver: abre nela.
    for each title in pinnedCategories(activeSectionKey())
        for index = 0 to m.browseRoot.getChildCount() - 1
            row = m.browseRoot.getChild(index)
            if row.title = title and navAccepts(row) then return index
        end for
    end for
    for index = 0 to m.browseRoot.getChildCount() - 1
        row = m.browseRoot.getChild(index)
        rowId = row.id
        if rowId <> "favoritesRow" and rowId <> "recentsRow" and rowId <> "continueRow" and navAccepts(row) then return index
    end for
    return 0
end function

' Em Canais, a primeira linha abre o Guia: o que passa nos canais e coisa
' dos canais, e o menu de secoes que ficava aqui virou as abas. m.navHead
' conta as linhas antes das categorias.
sub showCategoryNav()
    content = CreateObject("roSGNode", "ContentNode")

    m.navHead = 0
    m.navInitials = []
    m.navHiddenSet = {}
    for each hTitle in hiddenCategories(activeSectionKey())
        m.navHiddenSet[hTitle] = true
    end for
    ' Na aba Musica nao: radio nao tem grade de programacao.
    if activeSectionKey() = "canais" and m.navFilter = ""
        guide = content.CreateChild("ContentNode")
        guide.id = "guia"
        guide.title = loc("ui_guide")
        guide.HDPOSTERURL = "pkg:/images/icon_guia.png"
        m.navHead = 1
        m.navInitials.Push("")
    end if

    ' Continuar/Favoritos/Recentes, depois as fixadas (na ordem em que foram
    ' fixadas), depois o resto na ordem do provedor. m.navOrder guarda a
    ' linha de cada posicao: a barra deixou de ter a ordem das linhas.
    m.navOrder = []
    pinned = {}
    pinnedList = pinnedCategories(activeSectionKey())
    for each title in pinnedList
        pinned[title] = true
    end for
    ' Recortada (Musica), so o que o recorte aceita; Continuar, Favoritos e
    ' Recentes sao de Canais inteiro e ficam de fora.
    if m.navFilter = ""
        for index = 0 to m.browseRoot.getChildCount() - 1
            rowId = m.browseRoot.getChild(index).id
            if rowId = "favoritesRow" or rowId = "recentsRow" or rowId = "continueRow" then m.navOrder.Push(index)
        end for
    end if
    rowsByTitle = {}
    for index = 0 to m.browseRoot.getChildCount() - 1
        row = m.browseRoot.getChild(index)
        if not rowsByTitle.DoesExist(row.title) then rowsByTitle[row.title] = []
        rowsByTitle[row.title].Push(index)
    end for
    for each title in pinnedList
        matches = rowsByTitle[title]
        if matches <> invalid
            for each index in matches
                if navAccepts(m.browseRoot.getChild(index)) then m.navOrder.Push(index)
            end for
        end if
    end for
    ' Ordem personalizada das demais categorias (preservando novas do provedor no fim).
    customOrder = categoryOrder(activeSectionKey())
    addedCustom = {}
    for each title in customOrder
        if not pinned.DoesExist(title) and not addedCustom.DoesExist(title)
            matches = rowsByTitle[title]
            if matches <> invalid
                addedCustom[title] = true
                for each index in matches
                    row = m.browseRoot.getChild(index)
                    if row.id <> "favoritesRow" and row.id <> "recentsRow" and row.id <> "continueRow" and navAccepts(row)
                        m.navOrder.Push(index)
                    end if
                end for
            end if
        end if
    end for
    for index = 0 to m.browseRoot.getChildCount() - 1
        row = m.browseRoot.getChild(index)
        if row.id <> "favoritesRow" and row.id <> "recentsRow" and row.id <> "continueRow" and not pinned.DoesExist(row.title) and not addedCustom.DoesExist(row.title) and navAccepts(row) then m.navOrder.Push(index)
    end for

    ' Nome e inicial de cada posicao, calculados aqui uma vez: os saltos de
    ' letra (<< >>, teclado) so consultam. Fixadas e Continuar/Favoritos/
    ' Recentes ficam fora das letras: ja estao no topo.
    m.navLetterFirst = {}
    m.navLetterFirst.SetModeCaseSensitive()
    m.navLetterCount = {}
    m.navLetterCount.SetModeCaseSensitive()
    for each index in m.navOrder
        row = m.browseRoot.getChild(index)
        entry = content.CreateChild("ContentNode")
        entry.id = "cat:" + index.ToStr()
        label = displayCategory(row.title)
        entry.title = label
        ' Marca discreta de fixada, antes do nome.
        if pinned.DoesExist(row.title) then entry.title = "• " + label
        synthetic = (row.id = "favoritesRow" or row.id = "recentsRow" or row.id = "continueRow")
        letter = ""
        if not synthetic and not pinned.DoesExist(row.title)
            letter = initialOf(label)
            if not m.navLetterFirst.DoesExist(letter) then m.navLetterFirst[letter] = m.navInitials.Count()
            count = m.navLetterCount[letter]
            if count = invalid then count = 0
            m.navLetterCount[letter] = count + 1
        end if
        m.navInitials.Push(letter)
    end for

    ' Por ultimo, e so na secao que tem categoria adulta (na aba Musica nao).
    adult = m.adultRows[activeSectionKey()]
    if adult <> invalid and adult.Count() > 0 and m.navFilter = ""
        entry = content.CreateChild("ContentNode")
        entry.id = "adult:toggle"
        if m.adultUnlocked then entry.title = loc("ui_adult_lock") else entry.title = loc("ui_adult_locked")
    end if

    m.navLast = -1
    m.navClock.Mark()
    m.navList.content = content
    m.navMode = "categories"
    markCategoryActive(m.browseRowIndex)
end sub

' Canais, Filmes e Series se navegam sempre pelas categorias: entrar numa
' secao troca a barra lateral pelas categorias dela. Voltar para a mesma
' secao reabre a categoria em que se estava, em vez de recomecar da primeira.
sub enterSection(key as String)
    if key = activeSectionKey() and m.view = "browse" and m.browseRoot <> invalid
        showCategoryNav()
    else
        for position = 0 to m.sectionList.Count() - 1
            if m.sectionList[position].key = key then showSection(position)
        end for
    end if
    if m.view = "browse" and m.navMode = "categories" then navJumpTo(catNavIndex(m.browseRowIndex))
end sub

' Na coluna, o Guia (em Canais) vem antes de tudo, e as fixadas sobem: a
' posicao da categoria sai de m.navOrder.
function catNavIndex(rowIndex as Integer) as Integer
    if m.navOrder <> invalid
        for position = 0 to m.navOrder.Count() - 1
            if m.navOrder[position] = rowIndex then return position + m.navHead
        end for
    end if
    return rowIndex + m.navHead
end function

' A linha (em m.browseRoot) da categoria na posicao da coluna; -1 se nao e
' categoria (Guia, adultos).
function navRowAt(position as Integer) as Integer
    if m.navOrder = invalid or position < m.navHead or position >= m.navOrder.Count() + m.navHead then return -1
    return m.navOrder[position - m.navHead]
end function

' Voltar sobe um nivel: player ou ficha, conteudo, abas, sai do canal. So
' nas abas a tecla segue adiante, e a Roku fecha o canal.
function goHome() as Boolean
    if m.guide <> invalid
        closeGuide()
        enterTab()
        return true
    end if
    if m.groupPanel.visible
        closeGroups()
        return true
    end if
    if m.view = "servers"
        closeServers()
        return true
    end if
    if popView() then return true
    if m.tabBar.isInFocusChain() then return false
    focusTabs()
    return true
end function

' Cima so chega a cena quando a lista nao tem para onde subir: no topo dela.
' A coluna de categorias nao entra: nela as pontas dao a volta, e Voltar e o
' caminho para as abas.
function atTopOfContent() as Boolean
    if m.navList.isInFocusChain() then return false
    if m.view = "browse"
        list = activeBrowseList()
        if not list.isInFocusChain() then return false
        if m.browseKind = "canais" then return m.currentItem = 0
        return m.currentItem < m.posterGrid.numColumns
    end if
    if m.settingsList.isInFocusChain() then return m.settingsList.itemFocused = 0
    if m.serverList.isInFocusChain() then return m.serverList.itemFocused = 0
    if m.searchKeyboard <> invalid and m.searchKeyboard.isInFocusChain() then return true
    if m.rowList.isInFocusChain() and (m.view = "home" or m.view = "rows") then return m.currentRow = 0
    return false
end function

sub openCategory(rowIndex as Integer)
    if m.browseRoot = invalid then return
    if rowIndex < 0 or rowIndex >= m.browseRoot.getChildCount() then return

    row = m.browseRoot.getChild(rowIndex)
    m.rawBrowseRow = row
    m.activeFilter = { kind: "", value: "", label: "" }
    m.browseRowIndex = rowIndex
    m.currentRow = rowIndex
    m.currentItem = 0

    list = activeBrowseList()
    list.content = row
    list.jumpToItem = 0
    ' Salto programado, nao rolagem: nao acende a letra.
    m.lastScrollIndex = 0
    m.viewTopRow = 0

    ' A secao ja esta na aba: a sobrelinha diz so a categoria.
    m.breadcrumb.text = UCase(displayCategory(row.title))
    m.sectionCategory[categoryMemoryKey()] = row
    markCategoryActive(rowIndex)
    ensureLoaded(row)
    updateSkeleton()
    updatePreview()
    updateListPoster()
    updateBrowseBar()
end sub

sub markCategoryActive(rowIndex as Integer)
    content = m.navList.content
    if content = invalid or m.navMode <> "categories" then return

    ' So a marcada antes e a nova: cada campo mudado repinta o item, e a
    ' barra pode ter 130 categorias. Barra nova (showCategoryNav) nao tem
    ' marcada antes: m.navActiveContent aponta para o conteudo antigo.
    if m.navActiveContent <> invalid and m.navActiveContent.isSameNode(content) and m.navActiveItem <> invalid
        m.navActiveItem.description = ""
    end if
    m.navActiveItem = invalid
    m.navActiveContent = content
    position = catNavIndex(rowIndex)
    item = content.getChild(position)
    if item <> invalid and item.id = "cat:" + rowIndex.ToStr()
        item.description = "ativa"
        m.navActiveItem = item
    end if
end sub

' "CANAIS | ESPORTES DO DIA" vira "Esportes do Dia": o tipo ja esta no titulo
' da tela, e caixa alta ocupa largura que a barra lateral nao tem.
function displayCategory(title as String) as String
    return prettyCategory(title)
end function

sub onBrowseFocused(event as Object)
    m.currentItem = event.getData()
    noteScroll(m.currentItem)
    updateListPoster()
    updateBrowseBar()
    updateCount()
    updatePreview()
end sub

' "Mostrando 11-20 de 245": as linhas que estao de fato na tela da lista ou
' grade em foco. O foco flutua (floatingFocus): a janela so anda quando ele
' passa da borda, e aqui se acompanha isso em vez de supor pagina fixa. Na
' barra de categorias, "Categoria 3 de 22"; no resto, o resumo da secao.
sub updateCount()
    ' A dica do rodape acompanha o foco: barra de categorias ou grade.
    if m.view = "browse" and m.guide = invalid then m.hintLabel.text = gridHint()
    if m.view = "browse" and m.browseRoot <> invalid
        list = activeBrowseList()
        content = list.content
        if list.isInFocusChain() and content <> invalid and hasRealItems(content)
            total = content.getChildCount()
            columns = 1
            if list.subtype() = "MarkupGrid" then columns = list.numColumns
            rows = list.numRows
            row = Int(m.currentItem / columns)
            if row < m.viewTopRow then m.viewTopRow = row
            if row > m.viewTopRow + rows - 1 then m.viewTopRow = row - rows + 1
            first = m.viewTopRow * columns + 1
            last = first + rows * columns - 1
            if last > total then last = total
            m.countLabel.text = loc2("ui_showing", first.ToStr(), last.ToStr()).Replace("%3", total.ToStr())
            emitSimState()
            return
        end if
        if m.navMode = "categories" and m.navList.isInFocusChain()
            ' So as categorias da coluna: sem o Guia do topo nem o Adultos do
            ' fim, e na aba Musica so as do recorte.
            index = navPosition() - m.navHead
            count = m.navOrder.Count()
            if index >= 0 and index < count
                m.countLabel.text = loc2("ui_cat_of", (index + 1).ToStr(), count.ToStr())
                emitSimState()
                return
            end if
        end if
    end if
    m.countLabel.text = summaryText()
    emitSimState()
end sub

' Linha so com o item de espera ("Carregando...") nao conta como itens.
function hasRealItems(row as Object) as Boolean
    count = row.getChildCount()
    if count = 0 then return false
    if count > 1 then return true
    first = row.getChild(0)
    return (first.url <> invalid and first.url <> "") or (first.seriesId <> invalid and first.seriesId <> "")
end function

' O MarkupList pagina sozinho no << >> e a tecla nem chega a onKeyEvent. O
' salto nativo aparece aqui como um pulo de mais de uma linha que a cena nao
' pediu (os dela passam por navJumpTo); nas categorias ele vira salto de
' letra a partir de onde o foco estava.
sub onNavFocused(event as Object)
    index = event.getData()
    previous = m.navLast
    m.navLast = index
    ' Logo depois de conteudo novo ou de um salto da cena, os avisos chegam
    ' fora de ordem (o foco 0 do conteudo novo depois do salto): nada ali e
    ' pagina nativa.
    if m.navClock.TotalMilliseconds() < 600
        updateCount()
        return
    end if
    if previous >= 0 and Abs(index - previous) > 1 and m.navMode = "categories" and m.navList.isInFocusChain() and m.view = "browse"
        queueLetterJump("nav", index > previous, previous)
        return
    end if
    updateCount()
end sub

' O salto de letra espera a animacao da pagina nativa acabar: pular no meio
' dela deixa a janela da lista para tras, com o foco fora da tela. Dois <<
' >> seguidos somam: o segundo parte da letra do primeiro.
' So na barra: na grade o << >> nativo anda uma linha, igual a Baixo, e nao
' da para saber que foi ele (la a letra fica no * > Ir para a letra).
sub queueLetterJump(target as String, forward as Boolean, fromIndex as Integer)
    pending = m.letterJump
    if pending <> invalid then fromIndex = nextNavLetterPosition(pending.forward, pending.from)
    m.letterJump = { target: target, forward: forward, from: fromIndex }
    m.letterJumpTimer.control = "stop"
    m.letterJumpTimer.control = "start"
end sub

sub onLetterJumpTimer()
    pending = m.letterJump
    m.letterJump = invalid
    if pending <> invalid then jumpNavLetter(pending.forward, pending.from)
end sub

' Na TV o jumpToItem nao avisa itemFocused: a posicao vai gravada aqui, e o
' aviso, se vier, e engolido em onNavFocused.
sub navJumpTo(position as Integer)
    m.navClock.Mark()
    m.navLast = position
    m.navList.jumpToItem = position
    updateCount()
end sub

' Posicao do foco na barra: a gravada pelo ultimo salto ou aviso, que o
' itemFocused pode ainda nao refletir.
function navPosition() as Integer
    if m.navLast <> invalid and m.navLast >= 0 then return m.navLast
    return m.navList.itemFocused
end function

' << e >> pulam uma pagina: o que a lista mostra de uma vez na tela.
sub pageJump(list as Object, forward as Boolean)
    if list.content = invalid then return
    count = list.content.getChildCount()
    if count = 0 then return

    page = list.numRows
    if list.subtype() = "MarkupGrid" then page = list.numRows * list.numColumns
    if not forward then page = -page

    target = list.itemFocused + page
    if target < 0 then target = 0
    if target > count - 1 then target = count - 1
    if target = list.itemFocused then return

    list.jumpToItem = target
end sub

' ------------------------------------------------------------ por letra

' Categorias na barra: >> vai para a proxima letra que existe, << para a
' anterior, dando a volta. Fixadas e Continuar/Favoritos/Recentes ficam de
' fora: ja estao no topo. A ordem do provedor nao e alfabetica, entao o
' salto cai na primeira categoria daquela letra.
sub jumpNavLetter(forward as Boolean, fromPosition as Integer)
    positions = navLetterPositions()
    target = nextNavLetter(positions, forward, fromPosition)
    if target <> "" then jumpNavTo(target, positions)
end sub

function nextNavLetter(positions as Object, forward as Boolean, fromPosition as Integer) as String
    letters = positions.Keys()
    if letters.Count() = 0 then return ""
    letters.Sort()

    current = navLetterAt(fromPosition)
    target = ""
    if forward
        target = letters[0]
        for each letter in letters
            if letter > current
                target = letter
                exit for
            end if
        end for
    else
        target = letters[letters.Count() - 1]
        for each letter in letters
            if letter < current then target = letter
        end for
        if current = "" then target = letters[letters.Count() - 1]
    end if
    return target
end function

function nextNavLetterPosition(forward as Boolean, fromPosition as Integer) as Integer
    positions = navLetterPositions()
    letter = nextNavLetter(positions, forward, fromPosition)
    if letter = "" then return fromPosition
    return positions[letter]
end function

sub jumpNavTo(letter as String, positions as Object)
    position = positions[letter]
    if position = invalid then return
    navJumpTo(position)
    count = m.navLetterCount[letter]
    if count = invalid then count = 0
    noun = " categorias"
    if count = 1 then noun = " categoria"
    showLetterHint(letter, count.ToStr() + noun, [272 + (984 - 150) / 2, 246])
end sub

' Letra -> primeira posicao da barra com ela, so das categorias comuns.
function navLetterPositions() as Object
    if m.navLetterFirst = invalid then return {}
    return m.navLetterFirst
end function

' Inicial da categoria na posicao; fixadas, sinteticas, Menu e adultos: "".
function navLetterAt(position as Integer) as String
    if m.navInitials = invalid or position < 0 or position >= m.navInitials.Count() then return ""
    return m.navInitials[position]
end function

' Centro da lista ativa, no alto: nao cobre a previa do canal.
function scrollHintPlace(list as Object) as Object
    width = list.itemSize[0]
    if list.subtype() = "MarkupGrid" then width = list.numColumns * list.itemSize[0] + (list.numColumns - 1) * list.itemSpacing[0]
    origin = list.translation
    return [origin[0] + (width - 150) / 2, origin[1] + 150]
end function

' Titulos em ordem alfabetica: primeiro indice com inicial >= letra, por
' busca binaria na lista ja ordenada pela Task (1.700 titulos, ~11 leituras).
function firstIndexFrom(content as Object, letter as String) as Integer
    low = 0
    high = content.getChildCount()
    while low < high
        middle = (low + high) \ 2
        if initialOf(content.getChild(middle).title) >= letter
            high = middle
        else
            low = middle + 1
        end if
    end while
    return low
end function

sub showLetterHint(letter as String, caption as String, place as Object)
    m.scrollLetter.text = letter
    m.scrollCount.text = caption
    m.scrollHint.translation = place
    m.scrollHintFade.control = "stop"
    m.scrollHint.opacity = 1
    m.scrollHintTimer.control = "stop"
    m.scrollHintTimer.control = "start"
end sub

' Teclado de letras (# A..Z), 9 x 3: qualquer letra a no maximo 6 cliques.
' target "nav" pula nas categorias; "list" nos titulos da categoria aberta.
sub openLetterPicker(target as String)
    present = {}
    present.SetModeCaseSensitive()
    if target = "nav"
        present = navLetterPositions()
    else
        ' Lista ja em ordem alfabetica: uma busca binaria por letra (~300
        ' leituras), e nao todos os titulos.
        content = activeBrowseList().content
        if content <> invalid and hasRealItems(content)
            count = content.getChildCount()
            for each letter in ["#", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
                index = firstIndexFrom(content, letter)
                if index < count and initialOf(content.getChild(index).title) = letter then present[letter] = true
            end for
        end if
    end if

    letters = CreateObject("roSGNode", "ContentNode")
    first = -1
    labels = ["#", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
    for index = 0 to labels.Count() - 1
        cell = letters.CreateChild("ContentNode")
        cell.title = labels[index]
        if present.DoesExist(labels[index])
            if first < 0 then first = index
        else
            cell.description = "vazia"
        end if
    end for
    if first < 0 then return

    m.letterTarget = target
    m.letterLabels = labels
    m.letterPresent = present
    m.letterGrid.content = letters
    m.letterGrid.jumpToItem = first
    m.letterTitle.text = loc("cat_letter")
    if target = "list" then m.letterTitle.text = loc("cat_title_letter")
    m.letterPanel.visible = true
    m.letterGrid.setFocus(true)
end sub

sub closeLetterPicker()
    m.letterPanel.visible = false
    if m.letterTarget = "list"
        activeBrowseList().setFocus(true)
    else
        m.navList.setFocus(true)
    end if
end sub

' Letra sem nada: vai para a proxima que tem.
sub onLetterChosen(event as Object)
    index = event.getData()
    letter = ""
    for position = index to m.letterLabels.Count() - 1
        if letter = "" and m.letterPresent.DoesExist(m.letterLabels[position]) then letter = m.letterLabels[position]
    end for
    if letter = "" then letter = m.letterLabels[0]
    closeLetterPicker()
    if m.letterTarget = "nav"
        jumpNavTo(letter, navLetterPositions())
    else
        list = activeBrowseList()
        target = firstIndexFrom(list.content, letter)
        if target >= list.content.getChildCount() then target = 0
        m.lastScrollIndex = target
        list.jumpToItem = target
        m.currentItem = target
        updateCount()
        updatePreview()
        showLetterHint(letter, (target + 1).ToStr() + " de " + list.content.getChildCount().ToStr(), scrollHintPlace(list))
    end if
end sub

' * nas categorias: letra, fixar no topo, reordenar, modo lista e ordem dos titulos.
sub openCategoryOptions()
    m.optionsFrom = "nav"
    m.categoryActions = []
    buttons = []
    buttons.Push(loc("cat_letter"))
    m.categoryActions.Push("letter")

    section = activeSectionKey()
    mode = sortModeFor(section)
    if mode = "nome"
        buttons.Push(loc("cat_title_letter"))
        m.categoryActions.Push("titleLetter")
    end if

    m.optionRow = navRowAt(navPosition())
    if m.optionRow >= 0
        row = m.browseRoot.getChild(m.optionRow)
        if row.id <> "favoritesRow" and row.id <> "recentsRow" and row.id <> "continueRow"
            isPinned = false
            for each title in pinnedCategories(section)
                if title = row.title then isPinned = true
            end for
            if isPinned then buttons.Push(loc("cat_unpin")) else buttons.Push(loc("cat_pin"))
            m.categoryActions.Push("pin")
            if not isPinned
                buttons.Push(loc("cat_move_up"))
                m.categoryActions.Push("moveUp")
                buttons.Push(loc("cat_move_down"))
                m.categoryActions.Push("moveDown")
                buttons.Push(loc("cat_hide"))
                m.categoryActions.Push("hideCat")
            end if
        end if
    end if

    hidList = hiddenCategories(section)
    if hidList.Count() > 0
        buttons.Push(loc1("cat_show_hidden", hidList.Count().ToStr()))
        m.categoryActions.Push("resetHidden")
    end if

    if categoryOrder(section).Count() > 0
        buttons.Push(loc("cat_reset_order"))
        m.categoryActions.Push("resetOrder")
    end if

    if mode <> ""
        buttons.Push(loc("cat_toggle_view"))
        m.categoryActions.Push("toggleView")
        buttons.Push(loc("bar_filter"))
        m.categoryActions.Push("filter")
        buttons.Push(loc("opt_surprise"))
        m.categoryActions.Push("surprise")
        for each option in availableSortModes()
            label = loc1("bar_sort", loc("sort_" + option))
            if option = mode then label = "• " + label
            buttons.Push(label)
            m.categoryActions.Push("sort:" + option)
        end for
    else
        buttons.Push(loc("opt_jump_num"))
        m.categoryActions.Push("jumpNum")
    end if

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    title = "Categorias"
    if m.optionRow >= 0 then title = displayCategory(m.browseRoot.getChild(m.optionRow).title)
    dialog.title = title
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onCategoryOption")
    m.top.dialog = dialog
end sub

function categoryMetaCaps() as Object
    caps = { hasYear: false, hasRating: false, hasAdded: false, hasDirector: false, hasGenre: false, hasPlot: false }
    row = m.rawBrowseRow
    if row = invalid and m.browseRoot <> invalid and m.browseRowIndex >= 0 and m.browseRowIndex < m.browseRoot.getChildCount()
        row = m.browseRoot.getChild(m.browseRowIndex)
    end if
    if row = invalid then return caps
    if row.subtype() = "CategoryRow" and row.metaCaps <> invalid then return row.metaCaps
    limit = row.getChildCount()
    if limit > 80 then limit = 80
    for idx = 0 to limit - 1
        it = row.getChild(idx)
        if valueOrEmpty(it.yearText) <> "" then caps.hasYear = true
        if valueOrEmpty(it.ratingText) <> "" then caps.hasRating = true
        if valueOrEmpty(it.directorText) <> "" then caps.hasDirector = true
        if valueOrEmpty(it.genreText) <> "" then caps.hasGenre = true
        if valueOrEmpty(it.plotText) <> "" then caps.hasPlot = true
    end for
    return caps
end function

function availableSortModes() as Object
    caps = categoryMetaCaps()
    modes = ["nome", "za"]
    if caps.hasYear then modes.Push("ano")
    if caps.hasRating then modes.Push("nota")
    if caps.hasAdded then modes.Push("recentes")
    modes.Push("aleatorio")
    return modes
end function

sub openRenameItemDialog()
    item = currentNode()
    if item = invalid then return
    m.renameTarget = item
    kd = CreateObject("roSGNode", "StandardKeyboardDialog")
    kd.title = loc("opt_rename_prompt")
    kd.text = item.title
    kd.buttons = ["OK", "Cancel"]
    kd.observeField("buttonSelected", "onRenameItemDone")
    m.fieldDialog = kd
    m.top.dialog = kd
end sub

sub onRenameItemDone(event as Object)
    choice = event.getData()
    val = m.fieldDialog.text.Trim()
    closeDialog()
    if choice = 0 and m.renameTarget <> invalid
        key = favoriteKey(buildStoreEntry(m.renameTarget))
        if val = ""
            setItemAlias(key, "", "", "")
            m.hintLabel.text = loc("opt_rename_cleared")
        else
            setItemAlias(key, val, valueOrEmpty(m.renameTarget.channelNumber), "")
            m.renameTarget.title = val
        end if
        updateListPoster()
        updatePreview()
    end if
    activeBrowseList().setFocus(true)
end sub

sub openJumpNumberDialog()
    kd = CreateObject("roSGNode", "StandardKeyboardDialog")
    kd.title = loc("opt_jump_num_prompt")
    kd.buttons = ["OK", "Cancel"]
    kd.observeField("buttonSelected", "onJumpNumberDone")
    m.fieldDialog = kd
    m.top.dialog = kd
end sub

sub onJumpNumberDone(event as Object)
    choice = event.getData()
    numStr = m.fieldDialog.text.Trim()
    closeDialog()
    if choice = 0 and numStr <> ""
        list = activeBrowseList()
        if list <> invalid and list.content <> invalid
            for idx = 0 to list.content.getChildCount() - 1
                node = list.content.getChild(idx)
                if node <> invalid and valueOrEmpty(node.channelNumber) = numStr
                    m.currentItem = idx
                    list.jumpToItem = idx
                    list.setFocus(true)
                    updateCount()
                    updatePreview()
                    return
                end if
            end for
        end if
    end if
    activeBrowseList().setFocus(true)
end sub

sub openSortDialog()
    section = activeSectionKey()
    mode = sortModeFor(section)
    if mode = "" then return
    m.optionsFrom = "list"
    m.optionRow = -1
    m.categoryActions = []
    buttons = []
    for each option in availableSortModes()
        label = loc("sort_" + option)
        if option = mode then label = "• " + label
        buttons.Push(label)
        m.categoryActions.Push("sort:" + option)
    end for
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("sort_dialog_title")
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onCategoryOption")
    m.top.dialog = dialog
end sub

sub openFilterDialog()
    if m.rawBrowseRow = invalid or not hasRealItems(m.rawBrowseRow) then return
    caps = categoryMetaCaps()
    buttons = []
    m.filterActions = []
    if m.activeFilter <> invalid and m.activeFilter.kind <> ""
        buttons.Push(loc("filter_clear") + " (" + m.activeFilter.label + ")")
        m.filterActions.Push("clear")
    end if
    buttons.Push(loc("filter_unwatched"))
    m.filterActions.Push("unwatched")
    if caps.hasRating
        buttons.Push(loc("filter_rating_7"))
        m.filterActions.Push("rating:7")
        buttons.Push(loc("filter_rating_8"))
        m.filterActions.Push("rating:8")
    end if
    if caps.hasYear
        buttons.Push(loc("filter_year"))
        m.filterActions.Push("pick:year")
    end if
    if caps.hasGenre
        buttons.Push(loc("filter_genre"))
        m.filterActions.Push("pick:genre")
    end if
    if caps.hasDirector
        buttons.Push(loc("filter_director"))
        m.filterActions.Push("pick:director")
    end if
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("filter_title")
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onFilterChosen")
    m.top.dialog = dialog
end sub

sub onFilterChosen(event as Object)
    action = m.filterActions[event.getData()]
    closeDialog()
    if action = "clear"
        clearCategoryFilter()
    else if action = "unwatched"
        applyCategoryFilter("unwatched", "1", loc("filter_unwatched"))
    else if action = "rating:7"
        applyCategoryFilter("rating", "7", "★ 7+")
    else if action = "rating:8"
        applyCategoryFilter("rating", "8", "★ 8+")
    else if action.Left(5) = "pick:"
        openFilterValueDialog(action.Mid(5))
    end if
end sub

sub openFilterValueDialog(kind as String)
    if m.rawBrowseRow = invalid then return
    counts = {}
    for idx = 0 to m.rawBrowseRow.getChildCount() - 1
        it = m.rawBrowseRow.getChild(idx)
        vals = []
        if kind = "year"
            yr = valueOrEmpty(it.yearText).ToInt()
            if yr >= 1900 then vals.Push(yr.ToStr())
        else if kind = "genre"
            raw = valueOrEmpty(it.genreText)
            if raw <> ""
                for each part in raw.Split(",")
                    v = part.Trim()
                    if v <> "" then vals.Push(v)
                end for
            end if
        else if kind = "director"
            raw = valueOrEmpty(it.directorText)
            if raw <> ""
                for each part in raw.Split(",")
                    v = part.Trim()
                    if v <> "" then vals.Push(v)
                end for
            end if
        end if
        for each v in vals
            if counts.DoesExist(v) then counts[v] = counts[v] + 1 else counts[v] = 1
        end for
    end for
    if counts.Count() = 0 then return
    keys = counts.Keys()
    if kind = "year"
        keys.Sort("r")
    else
        keys.Sort()
    end if
    limit = keys.Count()
    if limit > 16 then limit = 16
    m.filterValueKind = kind
    m.filterValues = []
    buttons = []
    for idx = 0 to limit - 1
        k = keys[idx]
        m.filterValues.Push(k)
        buttons.Push(k + " (" + counts[k].ToStr() + ")")
    end for
    titleKey = "filter_choose_year"
    if kind = "genre" then titleKey = "filter_choose_genre"
    if kind = "director" then titleKey = "filter_choose_director"
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc(titleKey)
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onFilterValueChosen")
    m.top.dialog = dialog
end sub

sub onFilterValueChosen(event as Object)
    val = m.filterValues[event.getData()]
    closeDialog()
    applyCategoryFilter(m.filterValueKind, val, val)
end sub

sub applyCategoryFilter(kind as String, value as String, label as String)
    if m.rawBrowseRow = invalid then return
    m.activeFilter = { kind: kind, value: value, label: label }
    filtered = CreateObject("roSGNode", "ContentNode")
    filtered.title = m.rawBrowseRow.title
    minR = Val(value)
    for idx = 0 to m.rawBrowseRow.getChildCount() - 1
        it = m.rawBrowseRow.getChild(idx)
        keep = false
        if kind = "unwatched"
            keep = (it.progressPct < 0.95)
        else if kind = "rating"
            keep = (Val(valueOrEmpty(it.ratingText)) >= minR)
        else if kind = "year"
            keep = (valueOrEmpty(it.yearText) = value)
        else if kind = "genre"
            keep = (LCase(valueOrEmpty(it.genreText)).Instr(LCase(value)) >= 0)
        else if kind = "director"
            keep = (LCase(valueOrEmpty(it.directorText)).Instr(LCase(value)) >= 0)
        end if
        if keep then filtered.appendChild(it.clone(false))
    end for
    list = activeBrowseList()
    list.content = filtered
    m.currentItem = 0
    m.viewTopRow = 0
    m.lastScrollIndex = 0
    list.jumpToItem = 0
    list.setFocus(true)
    m.breadcrumb.text = UCase(displayCategory(m.rawBrowseRow.title)) + " · " + UCase(label)
    updateListPoster()
    updateBrowseBar()
    updateCount()
    emitSimState()
end sub

sub clearCategoryFilter()
    if m.rawBrowseRow = invalid then return
    m.activeFilter = { kind: "", value: "", label: "" }
    list = activeBrowseList()
    list.content = m.rawBrowseRow
    m.currentItem = 0
    m.viewTopRow = 0
    m.lastScrollIndex = 0
    list.jumpToItem = 0
    list.setFocus(true)
    m.breadcrumb.text = UCase(displayCategory(m.rawBrowseRow.title))
    updateListPoster()
    updateBrowseBar()
    updateCount()
    emitSimState()
end sub

function sectionOrderedTitles(section as String) as Object
    pinned = {}
    for each title in pinnedCategories(section)
        pinned[title] = true
    end for
    existing = {}
    seen = {}
    for index = 0 to m.browseRoot.getChildCount() - 1
        row = m.browseRoot.getChild(index)
        if row.id <> "favoritesRow" and row.id <> "recentsRow" and row.id <> "continueRow" and not pinned.DoesExist(row.title)
            existing[row.title] = true
        end if
    end for
    ordered = []
    for each title in categoryOrder(section)
        if existing.DoesExist(title) and not seen.DoesExist(title)
            seen[title] = true
            ordered.Push(title)
        end if
    end for
    for index = 0 to m.browseRoot.getChildCount() - 1
        row = m.browseRoot.getChild(index)
        if existing.DoesExist(row.title) and not seen.DoesExist(row.title)
            seen[row.title] = true
            ordered.Push(row.title)
        end if
    end for
    return ordered
end function

sub moveCategory(rowIndex as Integer, delta as Integer)
    if m.browseRoot = invalid or rowIndex < 0 or rowIndex >= m.browseRoot.getChildCount() then return
    section = activeSectionKey()
    targetTitle = m.browseRoot.getChild(rowIndex).title
    ordered = sectionOrderedTitles(section)
    curIdx = -1
    for idx = 0 to ordered.Count() - 1
        if ordered[idx] = targetTitle
            curIdx = idx
            exit for
        end if
    end for
    if curIdx < 0 then return
    newPos = curIdx + delta
    if newPos < 0 or newPos >= ordered.Count() then return
    tmp = ordered[curIdx]
    ordered[curIdx] = ordered[newPos]
    ordered[newPos] = tmp
    saveCategoryOrder(section, ordered)
    if m.storeWriteFailed = true
        m.storeWriteFailed = false
        m.hintLabel.text = loc("ui_reg_full")
    end if
    showCategoryNav()
    navJumpTo(catNavIndex(rowIndex))
    m.navList.setFocus(true)
    emitSimState()
end sub

' * num filme ou serie da grade: favorito, modo lista, letra e ordem.
sub openItemOptions()
    item = currentNode()
    if item = invalid or not hasRealItems(activeBrowseList().content) then return
    m.optionsFrom = "list"
    m.optionRow = -1
    m.categoryActions = []
    buttons = []
    if item.favorite = true then buttons.Push(loc("opt_fav_rem")) else buttons.Push(loc("opt_fav_add"))
    m.categoryActions.Push("favorite")

    if isWatchlisted(buildStoreEntry(item)) then buttons.Push(loc("wl_rem")) else buttons.Push(loc("wl_add"))
    m.categoryActions.Push("watchlist")

    buttons.Push(loc("opt_rename"))
    m.categoryActions.Push("renameItem")

    buttons.Push(loc("opt_surprise"))
    m.categoryActions.Push("surprise")

    buttons.Push(loc("cat_toggle_view"))
    m.categoryActions.Push("toggleView")

    mode = sortModeFor(m.browseKind)
    if mode = "nome"
        buttons.Push(loc("cat_letter"))
        m.categoryActions.Push("titleLetter")
    end if
    for each option in availableSortModes()
        label = loc1("bar_sort", loc("sort_" + option))
        if option = mode then label = "• " + label
        buttons.Push(label)
        m.categoryActions.Push("sort:" + option)
    end for

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = titleCase(item.title)
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onCategoryOption")
    m.top.dialog = dialog
end sub

sub onCategoryOption(event as Object)
    action = m.categoryActions[event.getData()]
    closeDialog()
    if action = "favorite"
        toggleFavoriteForCurrent()
        updateBrowseBar()
        activeBrowseList().setFocus(true)
    else if action = "watchlist"
        wlItem = currentNode()
        if wlItem <> invalid then toggleWatchlist(buildStoreEntry(wlItem))
        activeBrowseList().setFocus(true)
    else if action = "renameItem"
        openRenameItemDialog()
    else if action = "surprise"
        pickRandomTitle(true)
    else if action = "toggleView"
        toggleViewMode()
    else if action = "filter"
        openFilterDialog()
    else if action = "jumpNum"
        openJumpNumberDialog()
    else if action = "letter"
        openLetterPicker("nav")
    else if action = "titleLetter"
        openLetterPicker("list")
    else if action = "pin"
        row = m.browseRoot.getChild(m.optionRow)
        togglePinnedCategory(activeSectionKey(), row.title)
        showCategoryNav()
        navJumpTo(catNavIndex(m.optionRow))
        m.navList.setFocus(true)
    else if action = "moveUp"
        moveCategory(m.optionRow, -1)
    else if action = "moveDown"
        moveCategory(m.optionRow, 1)
    else if action = "hideCat"
        hRow = m.browseRoot.getChild(m.optionRow)
        if hRow <> invalid
            toggleHiddenCategory(activeSectionKey(), hRow.title)
            showCategoryNav()
            openCategory(firstCategoryIndex())
            m.navList.setFocus(true)
            m.hintLabel.text = loc("cat_hidden_ok")
            emitSimState()
        end if
    else if action = "resetHidden"
        resetHiddenCategories(activeSectionKey())
        showCategoryNav()
        m.navList.setFocus(true)
        m.hintLabel.text = loc("cat_unhide_ok")
        emitSimState()
    else if action = "resetOrder"
        resetCategoryOrder(activeSectionKey())
        showCategoryNav()
        if m.optionRow >= 0 then navJumpTo(catNavIndex(m.optionRow))
        m.navList.setFocus(true)
        m.hintLabel.text = loc("cat_order_reset_ok")
        emitSimState()
    else if action.Left(5) = "sort:"
        applySortMode(action.Mid(5))
    end if
end sub

' Ordem nova vale para a secao inteira: as categorias ja carregadas voltam a
' ser so a espera e a aberta recarrega, do disco, ja na ordem pedida.
' Permitir re-selecionar "aleatorio" embaralha novamente.
sub applySortMode(mode as String)
    section = activeSectionKey()
    if mode = sortModeFor(section) and mode <> "aleatorio" then return
    saveSortMode(section, mode)
    ' Descarta cargas em voo desta secao para evitar que lotes da ordem antiga
    ' cheguem depois ou impecam o reload com a ordem nova.
    staleKeys = []
    for each jKey in m.categoryJobs
        job = m.categoryJobs[jKey]
        if job <> invalid and job.row <> invalid and job.row.kind = section
            staleKeys.Push(jKey)
            job.row.loading = false
            unloadRow(job.row)
        end if
    end for
    for each sKey in staleKeys
        m.categoryJobs.Delete(sKey)
    end for
    keep = []
    for each row in m.loadedRows
        if row.kind = section
            unloadRow(row)
        else
            keep.Push(row)
        end if
    end for
    m.loadedRows = keep
    if m.rawBrowseRow <> invalid and m.rawBrowseRow.subtype() = "CategoryRow" and m.rawBrowseRow.kind = section and m.rawBrowseRow.loaded
        unloadRow(m.rawBrowseRow)
    end if
    openCategory(m.browseRowIndex)
    updateBrowseBar()
    ' Pedida da grade, o foco volta a ela, no primeiro titulo da ordem nova.
    if m.optionsFrom = "list" then activeBrowseList().setFocus(true) else m.navList.setFocus(true)
end sub

' Esqueleto: enquanto a categoria aberta carrega, cartoes de vidro pulsando
' no desenho da grade (ou da lista de canais), no lugar de um item so escrito
' "Carregando...".
sub updateSkeleton()
    loading = false
    list = invalid
    if m.view = "browse" and m.browseRoot <> invalid
        list = activeBrowseList()
        row = list.content
        if list.visible and row <> invalid and row.subtype() = "CategoryRow"
            loading = (row.loading = true and not hasRealItems(row))
        end if
    end if

    if not loading
        if m.skeleton.visible
            m.skeleton.visible = false
            m.skeletonPulse.control = "stop"
        end if
        m.channelList.opacity = 1
        m.posterGrid.opacity = 1
        return
    end if

    shape = "posteres"
    if m.browseKind = "canais" or viewModeFor(m.browseKind) = "list" then shape = "canais"
    if m.skeletonShape <> shape then buildSkeleton(shape)
    list.opacity = 0
    if not m.skeleton.visible
        m.skeleton.visible = true
        m.skeletonPulse.control = "start"
    end if
end sub

sub buildSkeleton(shape as String)
    m.skeletonShape = shape
    m.skeleton.removeChildrenIndex(m.skeleton.getChildCount(), 0)
    if shape = "canais"
        for index = 0 to 8
            card = m.skeleton.CreateChild("Poster")
            card.uri = "pkg:/images/glass.9.png"
            card.translation = [0, index * 62]
            card.width = 360
            card.height = 56
            logoSlot = card.CreateChild("Rectangle")
            logoSlot.translation = [8, 8]
            logoSlot.width = 60
            logoSlot.height = 40
            logoSlot.color = "0x2C2C2EFF"
            line = card.CreateChild("Rectangle")
            line.translation = [78, 16]
            line.width = 180 - (index MOD 3) * 30
            line.height = 10
            line.color = "0x2C2C2EFF"
            line2 = card.CreateChild("Rectangle")
            line2.translation = [78, 34]
            line2.width = 110 + (index MOD 2) * 40
            line2.height = 8
            line2.color = "0x232325FF"
        end for
    else
        for index = 0 to 9
            card = m.skeleton.CreateChild("Poster")
            card.uri = "pkg:/images/glass.9.png"
            card.translation = [(index MOD 5) * 176 + 8, (index \ 5) * 262]
            card.width = 144
            card.height = 216
        end for
    end if
end sub

' A letra nao depende da tecla: a MarkupList pagina sozinha com << e >> e o
' onKeyEvent nem fica sabendo. Conta o foco: salto maior que um passo (um
' item na lista, uma linha na grade) ou passos seguidos com a tecla segurada.
sub noteScroll(index as Integer)
    elapsed = m.scrollClock.TotalMilliseconds()
    m.scrollClock.Mark()
    previousScroll = m.lastScrollIndex
    delta = Abs(index - previousScroll)
    m.lastScrollIndex = index

    list = activeBrowseList()
    ' Trocar de categoria tambem mexe no foco da lista; so conta rolagem com o
    ' usuario dentro dela.
    if not list.isInFocusChain() then return
    normalStep = 1
    if list.subtype() = "MarkupGrid" then normalStep = list.numColumns
    if delta <= normalStep and elapsed > m.fastScrollMs then return

    item = invalid
    if list.content <> invalid then item = list.content.getChild(index)
    if item = invalid or item.title = invalid or item.title = "" then return

    name = stripLeadingSymbols(item.title)
    if name = "" then return
    m.scrollLetter.text = upperPt(name.Left(1))
    m.scrollCount.text = (index + 1).ToStr() + " de " + list.content.getChildCount().ToStr()

    ' Centro da lista ativa, no alto: nao cobre a previa do canal.
    width = list.itemSize[0]
    if list.subtype() = "MarkupGrid" then width = list.numColumns * list.itemSize[0] + (list.numColumns - 1) * list.itemSpacing[0]
    origin = list.translation
    m.scrollHint.translation = [origin[0] + (width - 150) / 2, origin[1] + 150]

    m.scrollHintFade.control = "stop"
    m.scrollHint.opacity = 1
    m.scrollHintTimer.control = "stop"
    m.scrollHintTimer.control = "start"
end sub

sub onScrollHintTimer()
    m.scrollHintFade.control = "start"
end sub

sub onBrowseSelected(event as Object)
    m.currentItem = event.getData()
    activateCurrent()
end sub

' OK num item: serie abre temporadas, item de espera nao faz nada, o resto toca.
sub activateCurrent()
    item = currentNode()
    if item = invalid then return

    ' Da busca para a ficha ou a serie, a tela de busca sai da frente: ela
    ' fica por cima das duas paginas. Voltar a devolve (popView). Para o
    ' video ela fica: o video cobre tudo, e sair da tela cheia cai de volta
    ' nos resultados com o teclado ao lado.
    if item.seriesId <> invalid and item.seriesId <> ""
        if m.searchLive = true then m.searchScreen.visible = false
        openSeries(item)
        return
    end if

    if item.url = invalid or item.url = "" then return

    ' Filme de servidor Xtream abre a ficha (da grade ou da busca); da lista
    ' M3U (sem API) toca direto.
    if sectionOf(item) = "filmes" and item.streamId <> invalid and item.streamId <> "" and (m.view = "browse" or m.view = "home" or m.searchActive)
        if m.searchLive = true then m.searchScreen.visible = false
        openMovie(item)
        return
    end if

    ' Filme ou episodio pela metade: no "Continuar" retoma direto; no resto
    ' pergunta.
    if not isLivePlayback()
        entry = progressFor(mediaKey(item.url))
        if entry <> invalid
            container = currentContainer()
            if container <> invalid and container.id = "continueRow"
                playCurrent(true, entry.position)
            else
                askResume(item, entry)
            end if
            return
        end if
    end if
    playCurrent(true)
end sub
