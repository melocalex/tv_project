' ------------------------------------------------------------ busca global

' A consulta fica de pe numa Task desde a carga; o indice e montado 20 s
' depois, por tras, quando a tela ja abriu e o primeiro uso passou.
sub startSearch()
    if m.searchTask = invalid
        m.searchTask = CreateObject("roSGNode", "SearchTask")
        m.searchTask.mode = "query"
        m.searchTask.observeField("results", "onSearchResults")
        m.searchTask.observeField("indexInfo", "onIndexInfo")
        m.searchTask.control = "RUN"
    else
        m.searchTask.reload = true
    end if
    m.indexTimer.control = "stop"
    m.indexTimer.control = "start"
end sub

' A PlaylistTask gravou o indice das listas M3U (depois da grade): a
' consulta relê.
sub onM3uIndexReady()
    if m.searchTask <> invalid then m.searchTask.reload = true
end sub

sub onIndexTimer()
    if m.indexTask <> invalid then return
    task = CreateObject("roSGNode", "SearchTask")
    task.mode = "build"
    task.observeField("status", "onIndexBuilt")
    task.observeField("progress", "onIndexProgress")
    task.observeField("progressInfo", "onIndexProgressInfo")
    task.observeField("partial", "onIndexPartial")
    m.indexTask = task
    updateIndexPause()
    task.control = "RUN"
end sub

sub onIndexBuilt(event as Object)
    if event.getData() <> "ok" then return
    m.indexTask = invalid
    if m.searchTask <> invalid then m.searchTask.reload = true
end sub

' Parte do indice ja gravada: a consulta relê, no maximo a cada 15 s (reler
' custa ~0,7 s na Task, e a tela nao espera por isso).
sub onIndexPartial()
    if m.searchTask = invalid then return
    if m.partialClock = invalid
        m.partialClock = CreateObject("roTimespan")
    else if m.partialClock.TotalMilliseconds() < 15000
        return
    end if
    m.partialClock.Mark()
    m.searchTask.reload = true
end sub

sub onIndexProgress(event as Object)
    m.indexProgress = event.getData()
    if not m.searchActive then searchStatus(indexStatusText())
end sub

sub onIndexProgressInfo(event as Object)
    info = event.getData()
    if info = invalid then return
    state = valueOrEmpty(info.state)
    pct = 0
    if info.pct <> invalid then pct = info.pct
    done = 0
    if info.done <> invalid then done = info.done
    total = 0
    if info.total <> invalid then total = info.total
    kind = valueOrEmpty(info.kind)

    m.dbStatusHideTimer.control = "stop"
    if state = "done"
        count = indexTotal()
        if info.indexed <> invalid and info.indexed > count then count = info.indexed
        m.dbStatusLabel.color = "0x30D158FF"
        m.dbStatusLabel.text = loc1("db_ready", thousands(count))
        m.dbStatusBar.color = "0x30D158FF"
        m.dbStatusBar.width = 244
        m.dbStatusPill.visible = (m.videoMode <> "full")
        m.dbStatusHideTimer.control = "start"
        return
    end if

    if state = "paused"
        m.dbStatusLabel.color = "0xF5B342FF"
        m.dbStatusLabel.text = loc2("db_paused", done.ToStr(), total.ToStr())
        m.dbStatusBar.color = "0xF5B342FF"
    else if kind = "init" or total = 0
        m.dbStatusLabel.color = "0x38BDF8FF"
        m.dbStatusLabel.text = loc("db_init")
        m.dbStatusBar.color = "0x00D8FFFF"
    else
        kindLabel = kind
        if kind = "filmes" then kindLabel = loc("tab_movies")
        if kind = "series" then kindLabel = loc("tab_series")
        if kind = "canais" then kindLabel = loc("tab_live")
        m.dbStatusLabel.color = "0x38BDF8FF"
        m.dbStatusLabel.text = loc2("db_building", kindLabel, done.ToStr()).Replace("%3", total.ToStr()).Replace("%4", pct.ToStr())
        m.dbStatusBar.color = "0x00D8FFFF"
    end if
    m.dbStatusBar.width = Int((244 * pct) / 100)
    m.dbStatusPill.visible = (m.videoMode <> "full")
end sub

sub onDbStatusHide()
    if m.indexTask = invalid then m.dbStatusPill.visible = false
end sub

sub onIndexInfo(event as Object)
    m.indexInfo = event.getData()
    if not m.searchActive then searchStatus(indexStatusText())
    if m.indexTask = invalid and indexTotal() > 0
        m.dbStatusLabel.color = "0x30D158FF"
        m.dbStatusLabel.text = loc1("db_ready", thousands(indexTotal()))
        m.dbStatusBar.color = "0x30D158FF"
        m.dbStatusBar.width = 244
        m.dbStatusPill.visible = (m.videoMode <> "full")
        m.dbStatusHideTimer.control = "stop"
        m.dbStatusHideTimer.control = "start"
    end if
end sub

' Montar o indice baixa o catalogo inteiro: espera enquanto uma categoria
' carrega ou um video toca em tela cheia, para nao disputar a rede da casa.
sub updateIndexPause()
    if m.indexTask = invalid then return
    m.indexTask.paused = (m.categoryJobs.Count() > 0 or m.videoMode = "full")
end sub

function indexTotal() as Integer
    if m.indexInfo = invalid then return 0
    total = 0
    for each kind in m.indexInfo
        total = total + m.indexInfo[kind]
    end for
    return total
end function

function indexStatusText() as String
    building = ""
    if m.indexProgress <> invalid and m.indexProgress <> "" then building = "montando o índice: " + m.indexProgress
    if indexTotal() = 0
        if building <> "" then return building
        return "índice da busca ainda não montado"
    end if
    text = thousands(m.indexInfo.filmes) + " filmes · " + thousands(m.indexInfo.series) + " séries · " + thousands(m.indexInfo.canais) + " canais"
    if building <> "" then text = text + "  ·  " + building
    return text
end function

' 34137 vira "34.137".
function thousands(value as Dynamic) as String
    if value = invalid then return "0"
    text = value.ToStr()
    out = ""
    while text.Len() > 3
        out = "." + text.Right(3) + out
        text = text.Left(text.Len() - 3)
    end while
    return text + out
end function

' Tela propria de busca, como a da Roku: o teclado padrao (DynamicMiniKeyboard,
' o mesmo estilo do teclado do endereco do servidor) embutido a esquerda e os
' resultados a direita, mudando enquanto se digita. Direita sai do teclado
' para os resultados; Esquerda no primeiro resultado volta ao teclado.
sub openSearch()
    ' A lista carregada, nao uma secao aberta: aberto pelo Inicio, nenhuma
    ' secao foi mostrada ainda e playlistContent continua vazio.
    if m.sectionRoots = invalid then return
    stopPreview()
    closeGuide()
    if m.searchTask = invalid then startSearch()
    if m.searchKeyboard = invalid then m.searchKeyboard = createSearchKeyboard()
    m.searchLive = true
    m.view = "search"
    m.channelList.visible = false
    m.posterGrid.visible = false
    m.previewPanel.visible = false
    ' Sem coluna nem sobrelinha; as abas ficam.
    setChromeVisible(false)
    m.tabBar.visible = true
    m.searchScreen.visible = true
    m.searchKeyboard.setFocus(true)
    m.hintLabel.text = indexStatusText()
    ' O texto de antes continua no teclado: refaz a busca dele.
    if m.searchKeyboard.text <> "" then runSearch(m.searchKeyboard.text)
end sub

' DynamicMiniKeyboard e de Roku OS 10 em diante; sem ele (simulador), o
' MiniKeyboard antigo.
function createSearchKeyboard() as Object
    keyboard = CreateObject("roSGNode", "DynamicMiniKeyboard")
    if keyboard = invalid then keyboard = CreateObject("roSGNode", "MiniKeyboard")
    palette = CreateObject("roSGNode", "RSGPalette")
    palette.colors = {
        PrimaryTextColor: "0xF2F2F7FF",
        SecondaryTextColor: "0xAEAEB2FF",
        InputFieldColor: "0x000000FF",
        KeyboardColor: "0x1C1C1EFF",
        FocusColor: "0xF2F2F7FF",
        FocusItemColor: "0x000000FF"
    }
    keyboard.palette = palette
    keyboard.observeField("text", "onSearchTyping")
    m.searchKeyboardHolder.appendChild(keyboard)
    return keyboard
end function

' Situacao da busca (contagem, indice) no rodape.
sub searchStatus(text as String)
    if m.searchLive = true then m.hintLabel.text = text
end sub

sub onSearchTyping(event as Object)
    runSearch(event.getData())
end sub

function searchResultsHint() as String
    if searchServers().Count() > 1 then return "OK abre  ·  Esquerda volta ao teclado  ·  * nova busca ou servidor  ·  Voltar: abas"
    return "OK abre  ·  Esquerda volta ao teclado  ·  * nova busca  ·  Voltar: abas"
end function

' Nova busca: teclado limpo e com o foco.
sub newSearch()
    if m.searchKeyboard = invalid then return
    m.searchKeyboard.text = ""
    clearSearchResults()
    m.searchKeyboard.setFocus(true)
    m.hintLabel.text = indexStatusText()
end sub

' Sem resultado (texto curto, ou nada achado): a tela de busca continua, so
' sem as linhas.
sub clearSearchResults()
    m.searchActive = false
    m.rowList.visible = false
    m.searchCount.text = ""
    if m.searchLive = true then m.view = "search"
end sub

' Com indice, a busca e do catalogo inteiro (Filmes, Series e Canais, a
' secao aberta primeiro). Sem indice ainda, cai no que ja esta carregado.
sub runSearch(text as String)
    term = LCase(text)
    term = term.Trim()
    m.searchTerm = term

    if term.Len() < 2
        searchStatus(indexStatusText())
        clearSearchResults()
        return
    end if

    if indexTotal() > 0 and m.searchTask <> invalid
        m.searchTask.firstKind = activeSectionKey()
        m.searchTask.query = term
        return
    end if

    ' Sem indice ainda (montando): o que ja esta carregado na secao aberta.
    row = findChannels(term, 120)
    found = row.getChildCount()
    ' A busca vale dentro da secao aberta, nao na lista inteira.
    searchStatus(Str(found).Trim() + " em " + m.sectionList[m.sectionIndex].label + "  ·  " + indexStatusText())

    if found = 0
        clearSearchResults()
        return
    end if

    row.id = activeSectionKey()
    root = CreateObject("roSGNode", "ContentNode")
    root.appendChild(row)
    showSearchRows(root)
end sub

sub onSearchResults(event as Object)
    task = event.getRoSGNode()
    if m.remoteSearchPending = true and task.resultsFor = LCase(valueOrEmpty(m.remotePendingQuery))
        m.remoteSearchPending = false
        rRoot = event.getData()
        rNodes = []
        if rRoot <> invalid
            for rr = 0 to rRoot.getChildCount() - 1
                rRow = rRoot.getChild(rr)
                if rRow <> invalid
                    for ri = 0 to rRow.getChildCount() - 1
                        rItem = rRow.getChild(ri)
                        if rItem <> invalid and valueOrEmpty(rItem.title) <> ""
                            rNodes.Push(rItem)
                            if rNodes.Count() >= 20 then exit for
                        end if
                    end for
                end if
                if rNodes.Count() >= 20 then exit for
            end for
        end if
        publishRemoteResults(m.remotePendingQuery, rNodes)
        if m.searchLive <> true then return
    end if
    ' Resposta de uma tecla que ja ficou para tras, ou de uma busca ja
    ' fechada.
    if m.searchLive <> true or task.resultsFor <> m.searchTerm then return
    root = event.getData()
    if root = invalid then root = CreateObject("roSGNode", "ContentNode")
    if root.getChildCount() = 0
        searchStatus("Nada com " + Chr(34) + m.searchTerm + Chr(34))
        clearSearchResults()
        return
    end if

    parts = []
    for index = 0 to root.getChildCount() - 1
        parts.Push(root.getChild(index).title)
    end for
    searchStatus(joinParts(parts, "  ·  ") + "  ·  Direita vê")
    showSearchRows(root)
end sub

' Servidores em que a busca procura: todo Xtream cadastrado (o indice cobre
' ate o que nao esta em uso) e as listas M3U ligadas.
' Guardada ate a proxima carga: chamada a cada tecla, e sourceList() le o
' registry e faz parse de JSON.
function searchServers() as Object
    if m.searchServerList <> invalid then return m.searchServerList
    out = []
    for each source in sourceList()
        if source.mode = "xtream" or (source.mode = "m3u" and source.enabled = true) then out.Push({ id: source.id, name: source.name })
    end for
    m.searchServerList = out
    return out
end function

' * nos resultados: nova busca, ou buscar so num servidor.
sub openSearchOptions()
    servers = searchServers()
    ' Um servidor so: nao ha o que escolher, vai direto ao teclado.
    if servers.Count() < 2
        newSearch()
        return
    end if
    m.searchActions = ["new"]
    buttons = ["Nova busca"]
    if servers.Count() > 1
        label = "Todos os servidores"
        if m.searchFilter = "" then label = "• " + label
        buttons.Push(label)
        m.searchActions.Push("")
        for each server in servers
            label = "Só " + server.name
            if m.searchFilter = server.id then label = "• " + label
            buttons.Push(label)
            m.searchActions.Push(server.id)
        end for
    end if
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("ui_search_title")
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onSearchOption")
    m.top.dialog = dialog
end sub

sub onSearchOption(event as Object)
    action = m.searchActions[event.getData()]
    closeDialog()
    if action = "new"
        newSearch()
        return
    end if
    m.searchFilter = action
    if m.searchTask <> invalid then m.searchTask.sourceFilter = action
    m.rowList.setFocus(true)
    runSearch(m.searchTerm)
end sub

' Uma linha por secao, cada uma na forma dela: poster em Filmes e Series,
' tile em Canais, a direita do teclado da tela de busca. Duas linhas na tela;
' Cima e Baixo andam entre elas.
sub showSearchRows(root as Object)
    stopPreview()
    m.searchActive = true
    m.view = "rows"
    m.channelList.visible = false
    m.posterGrid.visible = false
    m.previewPanel.visible = false
    hideSeriesInfo()
    ' A tela de busca e sem sobrelinha; as abas ficam.
    if m.searchScreen.visible
        setChromeVisible(false)
        m.tabBar.visible = true
    end if

    sizes = []
    heights = []
    total = 0
    for index = 0 to root.getChildCount() - 1
        row = root.getChild(index)
        total = total + row.getChildCount()
        if row.id = "canais"
            sizes.Push([260, 140])
            heights.Push(176)
        else
            sizes.Push([160, 256])
            heights.Push(286)
        end if
    end for
    m.rowList.translation = [472, 96]
    m.rowList.showRowLabel = [true]
    m.rowList.rowItemSize = sizes
    m.rowList.rowHeights = heights
    m.rowList.itemSize = [780, 286]
    m.rowList.numRows = 2
    m.searchCount.text = total.ToStr() + " resultados"

    ' O foco fica onde esta (no teclado, digitando): Direita leva a eles.
    keepFocus = m.rowList.isInFocusChain()
    m.currentRow = 0
    m.currentItem = 0
    m.rowList.content = root
    m.rowList.visible = true
    m.rowList.jumpToRowItem = [0, 0]
    if keepFocus then m.rowList.setFocus(true)
end sub

' Varre a arvore em vez de manter um indice paralelo: nada e copiado entre
' threads e uma lista de milhares de canais ainda filtra sem travar.
function findChannels(term as String, limit as Integer) as Object
    row = CreateObject("roSGNode", "ContentNode")
    row.title = loc("ui_results")
    if m.playlistContent = invalid then return row

    for rowIndex = 0 to m.playlistContent.getChildCount() - 1
        source = m.playlistContent.getChild(rowIndex)
        if source.id <> "favoritesRow" and source.id <> "recentsRow"
            for itemIndex = 0 to source.getChildCount() - 1
                node = source.getChild(itemIndex)
                ' Item de espera ("Carregando...") nao e resultado.
                playable = (node.url <> invalid and node.url <> "") or (node.seriesId <> invalid and node.seriesId <> "")
                if playable and LCase(node.title).Instr(term) >= 0
                    copy = row.CreateChild("ChannelContent")
                    copy.title = node.title
                    copy.url = node.url
                    copy.streamFormat = node.streamFormat
                    copy.HDPOSTERURL = node.HDPOSTERURL
                    copy.HDGRIDPOSTERURL = node.HDGRIDPOSTERURL
                    copy.groupName = node.groupName
                    copy.favorite = node.favorite
                    ' Sem estes, resultado de serie nao abriria temporada e
                    ' resultado de filme perderia o formato de poster.
                    copy.sectionName = node.sectionName
                    copy.seriesId = node.seriesId
                    copy.streamId = node.streamId
                    copy.sourceId = node.sourceId
                    if row.getChildCount() >= limit then return row
                end if
            end for
        end if
    end for

    return row
end function
