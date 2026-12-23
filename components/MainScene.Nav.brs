' ----------------------------------------------------------------- abas

' Sete abas no topo, no desenho da versao Android. O menu lateral tinha
' treze entradas, e o que saiu dele nao era destino:
'   Continuar, Favoritos e Recentes sao as linhas do Inicio;
'   Servidores, Recarregar, Fotos, Ambiente e Duas telas estao em Ajustes;
'   o Guia abre da primeira linha das categorias de Canais, e de Ajustes.
' Musica e Canais com a coluna recortada para radio e musica.
function tabEntries() as Object
    return [
        { id: "inicio", title: loc("tab_home") },
        { id: "canais", title: loc("tab_live") },
        { id: "filmes", title: loc("tab_movies") },
        { id: "series", title: loc("tab_series") },
        { id: "musica", title: loc("tab_music") },
        { id: "buscar", title: loc("tab_search") },
        { id: "ajustes", title: loc("tab_settings") }
    ]
end function

sub buildTabs()
    content = CreateObject("roSGNode", "ContentNode")
    for each entry in tabEntries()
        item = content.CreateChild("ContentNode")
        item.id = entry.id
        item.title = entry.title
    end for
    m.tabBar.content = content
    markTabActive()
end sub

' A aba aberta em vidro, como a temporada na tela. So os campos que mudam:
' cada um repinta a aba.
sub markTabActive()
    content = m.tabBar.content
    if content = invalid then return
    for index = 0 to content.getChildCount() - 1
        item = content.getChild(index)
        mark = ""
        if item.id = m.tabId then mark = "ativa"
        if item.description <> mark then item.description = mark
    end for
end sub

function tabIndexOf(id as String) as Integer
    entries = tabEntries()
    for index = 0 to entries.Count() - 1
        if entries[index].id = id then return index
    end for
    return 0
end function

' Voltar sobe um nivel por vez e chega aqui; daqui, Voltar fecha o canal.
' A previa para: com o foco nas abas ninguem esta vendo o canal.
sub focusTabs()
    m.tabTimer.control = "stop"
    stopPreview()
    m.tabBar.jumpToItem = tabIndexOf(m.tabId)
    m.tabBar.setFocus(true)
    m.hintLabel.text = tabsHint()
    emitSimState()
end sub

' A aba abre quando o foco para nela, sem OK. Passar por Canais a caminho
' de Series nao abre Canais.
sub onTabFocused(event as Object)
    m.tabTimer.control = "stop"
    if m.tabBar.isInFocusChain() then m.tabTimer.control = "start"
    emitSimState()
end sub

sub onTabTimer()
    if not m.tabBar.isInFocusChain() or m.tabBar.content = invalid then return
    entry = m.tabBar.content.getChild(m.tabBar.itemFocused)
    ' Buscar so com OK ou Baixo: abrir a busca leva o foco para o teclado.
    if entry = invalid or entry.id = "buscar" or entry.id = m.tabId then return
    selectTab(entry.id)
    ' A secao aberta escreve a dica dela; o foco continua nas abas.
    m.hintLabel.text = tabsHint()
end sub

' OK ou Baixo na aba: abre, se o foco passou rapido demais para o timer, e
' desce para o conteudo.
sub onTabSelected(event as Object)
    openFocusedTab()
end sub

sub openFocusedTab()
    if m.tabBar.content = invalid then return
    entry = m.tabBar.content.getChild(m.tabBar.itemFocused)
    if entry = invalid then return
    m.tabTimer.control = "stop"
    if entry.id <> m.tabId then selectTab(entry.id)
    enterTab()
end sub

' Troca o que esta embaixo das abas. O foco fica onde estiver: quem chama
' decide se ele desce (enterTab).
sub selectTab(id as String)
    ' Sem lista carregada so Ajustes abre: e la que se conserta o servidor.
    if m.sectionRoots = invalid and id <> "ajustes" then return
    leaveTab()
    m.tabId = id
    markTabActive()
    if id = "inicio"
        showHome()
    else if id = "buscar"
        openSearch()
    else if id = "ajustes"
        showSettings()
    else if id = "musica"
        ' Radio e canal ao vivo: a secao de Canais, com a coluna recortada.
        ' Uma secao nova obrigaria a carga, a busca e os favoritos a conhecer
        ' um quarto tipo que o provedor nao tem.
        m.navFilter = "musica"
        enterSection("canais")
    else
        enterSection(id)
    end if
end sub

' Tira da tela o que a aba de antes mostrava.
sub leaveTab()
    stopPreview()
    closeGuide()
    m.searchLive = false
    m.searchActive = false
    m.searchScreen.visible = false
    m.serverPanel.visible = false
    m.settingsList.visible = false
    m.viewStack = []
    m.rowList.visible = false
    m.channelList.visible = false
    m.posterGrid.visible = false
    m.previewPanel.visible = false
    m.vodPreviewPanel.visible = false
    m.vodPreviewTimer.control = "stop"
    m.heroPoster.visible = false
    m.browseBar.visible = false
    m.activeFilter = { kind: "", value: "", label: "" }
    m.rawBrowseRow = invalid
    m.statusLabel.text = ""
    m.view = "tab"
    m.navFilter = ""
    ' Devolve abas e rodape, e esconde a coluna: a secao a mostra de novo.
    hideSeriesInfo()
    updateSkeleton()
end sub

' Desce das abas para o conteudo da aberta.
sub enterTab()
    if m.tabId = "inicio"
        if not m.rowList.visible
            focusTabs()
            return
        end if
        m.rowList.setFocus(true)
        m.hintLabel.text = gridHint()
    else if m.tabId = "buscar"
        if m.searchKeyboard = invalid or not m.searchScreen.visible
            focusTabs()
            return
        end if
        m.searchKeyboard.setFocus(true)
        m.hintLabel.text = indexStatusText()
    else if m.tabId = "ajustes"
        m.settingsList.setFocus(true)
        m.hintLabel.text = loc("ui_settings_hint")
    else if m.view = "browse" and m.browseRoot <> invalid
        m.navList.setFocus(true)
        navJumpTo(catNavIndex(m.browseRowIndex))
        m.hintLabel.text = gridHint()
    else
        focusTabs()
    end if
    emitSimState()
end sub

' ------------------------------------------------------------------ inicio

' Inicio: o que se estava vendo, os favoritos e os recentes de todas as
' secoes numa tela so, como no Android. Uma linha por forma de cartao: logo
' deitado de canal e poster em pe de filme e serie nao dividem linha.
sub showHome()
    m.view = "home"
    setChromeVisible(true)
    m.breadcrumb.text = ""
    m.countLabel.text = ""
    root = homeContent()
    m.currentRow = 0
    m.currentItem = 0
    if root.getChildCount() = 0
        m.rowList.visible = false
        m.statusLabel.text = loc("ui_empty_home")
        return
    end if
    applyHomeShape(root)
    m.rowList.content = root
    m.rowList.visible = true
    m.rowList.jumpToRowItem = [0, 0]
end sub

' Depois de assistir, Continuar e Recentes mudaram: refaz no lugar, no mesmo
' cartao, ou no mais perto dele se a linha encolheu.
sub refreshHome(row = -1 as Integer, item = 0 as Integer)
    if row < 0 then row = m.currentRow
    root = homeContent()
    if root.getChildCount() = 0
        showHome()
        focusTabs()
        return
    end if
    applyHomeShape(root)
    m.rowList.content = root
    m.rowList.visible = true
    if row >= root.getChildCount() then row = root.getChildCount() - 1
    if row < 0 then row = 0
    last = root.getChild(row).getChildCount() - 1
    if item > last then item = last
    if item < 0 then item = 0
    m.currentRow = row
    m.currentItem = item
    m.rowList.jumpToRowItem = [row, item]
end sub

function homeContent() as Object
    root = CreateObject("roSGNode", "ContentNode")
    if m.homeSeed <> invalid
        rawProgress = m.homeSeed.progress
        favorites = m.homeSeed.favorites
        recents = m.homeSeed.recents
        m.homeSeed = invalid
        favSet = {}
        for each fEntry in favorites
            fKey = favoriteKey(fEntry)
            if fKey <> "" then favSet[fKey] = true
        end for
    else
        rawProgress = progressList()
        favorites = favoritesList()
        recents = recentsList()
        favSet = {}
        for each fEntry in favorites
            fKey = favoriteKey(fEntry)
            if fKey <> "" then favSet[fKey] = true
        end for
    end if
    shown = {}
    progress = homeEntries(rawProgress, false, shown)
    row = addHomeRow(root, loc("home_continue"), progress, "continueRow", favSet)
    if row <> invalid
        for index = 0 to row.getChildCount() - 1
            entry = progress[index]
            if entry.duration > 0 then row.getChild(index).progressPct = entry.position / entry.duration
        end for
    end if
    addHomeRow(root, loc("home_fav_live"), homeEntries(favorites, true, invalid), "canaisFavoritos", favSet)
    addHomeRow(root, loc("home_fav_vod"), homeEntries(favorites, false, invalid), "favoritos", favSet)
    addHomeRow(root, loc("wl_row"), homeEntries(watchlistList(), false, invalid), "watchlist", favSet)
    addHomeRow(root, loc("home_rec_live"), homeEntries(recents, true, invalid), "canaisRecentes", favSet)
    ' O que ja esta em Continuar nao se repete aqui.
    addHomeRow(root, loc("home_rec_vod"), homeEntries(recents, false, shown), "recentes", favSet)
    return root
end function

' channels: so canais (true) ou so filmes e series (false). shown: URLs ja
' postas em outra linha, para nao repetir; invalid nao filtra.
function homeEntries(list as Object, channels as Boolean, shown as Dynamic) as Object
    out = []
    for each entry in list
        section = entry.section
        if section = invalid or section = "" then section = "canais"
        ' Visto ou favoritado com o adulto aberto nao vaza no Inicio depois.
        ' Sem chave (serie favoritada antes de a serie ter chave propria) o
        ' cartao nao abriria nada: fica de fora.
        if (section = "canais") = channels and (m.adultUnlocked or not isAdultName(entry.group)) and favoriteKey(entry) <> ""
            if shown = invalid
                out.Push(entry)
            else
                key = favoriteKey(entry)
                if not shown.DoesExist(key)
                    shown[key] = true
                    out.Push(entry)
                end if
            end if
        end if
    end for
    return out
end function

' Cada entrada leva a propria secao: a linha mistura filmes e series.
function addHomeRow(root as Object, title as String, entries as Object, rowId as String, favSet as Object) as Dynamic
    if entries.Count() = 0 then return invalid
    row = root.CreateChild("ContentNode")
    row.id = rowId
    row.title = title
    for each entry in entries
        section = entry.section
        if section = invalid or section = "" then section = "canais"
        ' O servidor de origem vai junto: apagar o servidor leva o item.
        appendChannel(row, entry, favSet, "hls", section, valueOrEmpty(entry.source))
    end for
    return row
end function

' Largura toda: o Inicio nao tem coluna de categorias.
sub applyHomeShape(root as Object)
    sizes = []
    heights = []
    for index = 0 to root.getChildCount() - 1
        if root.getChild(index).id.Left(6) = "canais"
            sizes.Push([260, 140])
            heights.Push(196)
        else
            sizes.Push([160, 256])
            heights.Push(308)
        end if
    end for
    m.rowList.translation = [48, 92]
    m.rowList.showRowLabel = [true]
    m.rowList.rowItemSize = sizes
    m.rowList.rowHeights = heights
    m.rowList.rowLabelOffset = [[0, 22]]
    m.rowList.itemSize = [1184, 308]
    m.rowList.numRows = 2
end sub

' ---------------------------------------------------------------- ajustes

function settingsEntries() as Object
    remDetail = loc("set_remote_off")
    if m.remoteActive = true and m.remoteCode <> "" then remDetail = loc1("set_remote_on", m.remoteCode.Left(3) + "-" + m.remoteCode.Mid(3))
    entries = [
        { id: "servidores", title: loc("set_servers"), detail: loc("set_servers_d") },
        { id: "parear", title: loc("welcome_pair"), detail: loc("welcome_pair_d") },
        { id: "remoto", title: loc("set_remote"), detail: remDetail },
        { id: "recarregar", title: loc("set_reload"), detail: loc("set_reload_d") },
        { id: "guia", title: loc("set_guide"), detail: loc("set_guide_d") }
    ]

    timerDetail = loc("set_timer_off")
    if m.sleepMinutes > 0 then timerDetail = loc1("set_timer_on", m.sleepMinutes.ToStr())
    entries.Push({ id: "temporizador", title: loc("set_timer"), detail: timerDetail })

    lastDetail = loc("set_last_off")
    if openLastChannelEnabled() then lastDetail = loc("set_last_on")
    entries.Push({ id: "ultimocanal", title: loc("set_last"), detail: lastDetail })

    prevDetail = loc("set_preview_off")
    if livePreviewEnabled(not isLowMemoryDevice()) then prevDetail = loc("set_preview_on")
    entries.Push({ id: "previa", title: loc("set_preview"), detail: prevDetail })

    refHours = refreshIntervalHours()
    refDetail = loc("set_refresh_manual")
    if refHours > 0 then refDetail = loc1("set_refresh_h", refHours.ToStr())
    entries.Push({ id: "autorefresh", title: loc("set_refresh"), detail: refDetail })

    parDetail = loc("set_parental_locked")
    if m.adultUnlocked then parDetail = loc("set_parental_open")
    entries.Push({ id: "parental", title: loc("set_parental"), detail: parDetail })

    tmdbDetail = loc("set_tmdb_off")
    if prefRead("tmdbToken", "") <> "" or (m.config <> invalid and m.config.tmdbEnabled = true) then tmdbDetail = loc("set_tmdb_set")
    entries.Push({ id: "tmdb", title: loc("set_tmdb"), detail: tmdbDetail })

    entries.Push({ id: "idioma", title: loc("set_lang"), detail: loc1("set_lang_d", langDisplayName(activeLang())) })
    entries.Push({ id: "perfis", title: loc("set_profiles"), detail: loc1("set_profiles_d", activeProfileName()) })
    entries.Push({ id: "fotos", title: loc("set_photos"), detail: loc("set_photos_d") })
    entries.Push({ id: "ambiente", title: loc("set_ambient"), detail: loc("set_ambient_d") })
    anaDetail = loc("set_analytics_off")
    if analyticsEnabled() then anaDetail = loc("set_analytics_on")
    entries.Push({ id: "analytics", title: loc("set_analytics"), detail: anaDetail })
    entries.Push({ id: "sobre", title: loc("set_about"), detail: loc("set_about_d") })
    return entries
end function

sub showSettings()
    m.view = "settings"
    setChromeVisible(true)
    m.breadcrumb.text = loc("set_title")
    usedTenths = Int((registryBytes() * 10) / 1024)
    usedStr = (usedTenths \ 10).ToStr() + "." + (usedTenths MOD 10).ToStr()
    m.countLabel.text = loc1("set_memory", usedStr)
    content = CreateObject("roSGNode", "ContentNode")
    for each entry in settingsEntries()
        item = content.CreateChild("ContentNode")
        item.id = entry.id
        item.title = entry.title
        item.description = entry.detail
    end for
    m.settingsList.content = content
    m.settingsList.visible = true
end sub

sub onSettingFocused()
    emitSimState()
end sub

sub onWelcomeFocused()
    emitSimState()
end sub

sub onSettingSelected(event as Object)
    activateSettingIndex(event.getData())
end sub

sub activateSettingIndex(idx as Integer)
    item = m.settingsList.content.getChild(idx)
    if item = invalid then return
    action = item.id
    if action = "servidores"
        openServers()
    else if action = "parear"
        openPhonePairing()
    else if action = "remoto"
        togglePhoneRemote(idx)
    else if action = "recarregar"
        loadPlaylist(true)
    else if action = "guia"
        selectTab("canais")
        openGuide()
    else if action = "temporizador"
        openSleepTimerDialog(false)
    else if action = "ultimocanal"
        setOpenLastChannel(not openLastChannelEnabled())
        showSettings()
        m.settingsList.jumpToItem = idx
        m.settingsList.setFocus(true)
    else if action = "previa"
        setLivePreviewEnabled(not livePreviewEnabled(not isLowMemoryDevice()))
        showSettings()
        m.settingsList.jumpToItem = idx
        m.settingsList.setFocus(true)
    else if action = "autorefresh"
        openAutoRefreshDialog()
    else if action = "parental"
        openParentalControl()
    else if action = "tmdb"
        openTmdbDialog()
    else if action = "idioma"
        openLanguagePicker(false)
    else if action = "perfis"
        openProfilesDialog()
    else if action = "fotos"
        openPhotos()
    else if action = "ambiente"
        trackEvent("feature_use", "ambient")
        openAmbient()
    else if action = "analytics"
        setAnalyticsEnabled(not analyticsEnabled())
        showSettings()
        m.settingsList.jumpToItem = idx
        m.settingsList.setFocus(true)
    else if action = "sobre"
        trackEvent("feature_use", "about")
        openAboutPanel()
    end if
end sub

sub openAutoRefreshDialog()
    m.refreshChoices = [0, 6, 12, 24, 48]
    cur = refreshIntervalHours()
    buttons = []
    for each h in m.refreshChoices
        if h = 0 then lbl = loc("set_refresh_manual") else lbl = loc1("set_refresh_h", h.ToStr())
        if h = cur then lbl = "• " + lbl
        buttons.Push(lbl)
    end for
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("set_refresh")
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onAutoRefreshChosen")
    m.top.dialog = dialog
end sub

sub onAutoRefreshChosen(event as Object)
    hours = m.refreshChoices[event.getData()]
    closeDialog()
    setRefreshIntervalHours(hours)
    showSettings()
    m.settingsList.setFocus(true)
end sub

sub openProfilesDialog()
    m.profileActions = []
    buttons = []
    curId = activeProfileId()
    for each prof in profilesList()
        lbl = prof.name
        if prof.id = curId then lbl = "• " + lbl
        buttons.Push(lbl)
        m.profileActions.Push("use:" + prof.id)
    end for
    if profilesList().Count() < 4
        buttons.Push(loc("prof_new"))
        m.profileActions.Push("new")
    end if
    if curId <> ""
        buttons.Push(loc("prof_delete"))
        m.profileActions.Push("delete")
    end if
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("set_profiles")
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onProfileChosen")
    m.top.dialog = dialog
end sub

sub onProfileChosen(event as Object)
    action = m.profileActions[event.getData()]
    closeDialog()
    if action = "new"
        kd = CreateObject("roSGNode", "StandardKeyboardDialog")
        kd.title = loc("prof_name_prompt")
        kd.buttons = ["OK", "Cancel"]
        kd.observeField("buttonSelected", "onProfileNameDone")
        m.fieldDialog = kd
        m.top.dialog = kd
    else if action = "delete"
        deleteProfile(activeProfileId())
        showSettings()
        m.settingsList.setFocus(true)
    else if action.Left(4) = "use:"
        setActiveProfile(action.Mid(4))
        showSettings()
        m.settingsList.setFocus(true)
    end if
end sub

sub onProfileNameDone(event as Object)
    choice = event.getData()
    name = m.fieldDialog.text.Trim()
    closeDialog()
    if choice = 0 and name <> ""
        newId = createProfile(name)
        if newId <> "" then setActiveProfile(newId)
    end if
    showSettings()
    m.settingsList.setFocus(true)
end sub

' Volta para os Ajustes com o foco no cartao de onde se saiu.
sub backToSettings(id as String)
    selectTab("ajustes")
    content = m.settingsList.content
    for index = 0 to content.getChildCount() - 1
        if content.getChild(index).id = id then m.settingsList.jumpToItem = index
    end for
    enterTab()
end sub

' ----------------------------------------------------------------- secoes

sub showSection(index as Integer)
    if m.sectionRoots = invalid then return
    if index < 0 or index >= m.sectionList.Count() then return

    m.sectionIndex = index
    section = m.sectionList[index]
    m.playlistContent = m.sectionRoots[section.key]
    m.searchActive = false
    m.viewStack = []
    m.currentRow = 0
    m.currentItem = 0
    m.countLabel.text = summaryText()
    m.breadcrumb.text = ""

    if m.playlistContent = invalid or m.playlistContent.getChildCount() = 0
        m.rowList.visible = false
        m.channelList.visible = false
        m.posterGrid.visible = false
        m.heroPoster.visible = false
        m.browseBar.visible = false
        m.previewPanel.visible = false
        m.vodPreviewPanel.visible = false
        m.vodPreviewTimer.control = "stop"
        m.statusLabel.text = "Esta lista não tem nada em " + section.label + "."
        return
    end if

    m.statusLabel.text = ""
    enterBrowse()
end sub

' Canal tem logo deitado, filme e serie tem poster em pe. A celula muda de
' forma junto, em ChannelItem.brs. Altura total cabe em 720 nos dois casos.
' Largura 984: a grade comeca em x=272, depois da barra lateral, e acaba
' antes da borda de 1280.
sub applyShapeFor(key as String)
    m.rowList.translation = [272, 96]
    m.rowList.showRowLabel = [true]
    if key = "episodios"
        ' Uma linha so de cartoes 16:9, abaixo das abas de temporada, na
        ' largura toda (a pagina da serie nao tem barra lateral). O nome da
        ' temporada ja esta na aba: sem rotulo na linha.
        m.rowList.translation = [64, 376]
        m.rowList.showRowLabel = [false]
        m.rowList.rowItemSize = [[260, 140]]
        m.rowList.rowHeights = [160]
        m.rowList.itemSize = [1152, 160]
        m.rowList.numRows = 1
    else if key = "filmes" or key = "series"
        ' 256 de altura: poster 216 + titulo do item em foco, que a grade
        ' cortaria se passasse da celula.
        m.rowList.rowItemSize = [[160, 256]]
        m.rowList.rowHeights = [286]
        m.rowList.itemSize = [984, 286]
        m.rowList.numRows = 2
    else
        m.rowList.rowItemSize = [[260, 140]]
        m.rowList.rowHeights = [176]
        m.rowList.itemSize = [984, 176]
        m.rowList.numRows = 3
    end if
end sub

' Lista só de filmes nao deveria abrir numa aba vazia.
function firstFilledSection() as Integer
    for index = 0 to m.sectionList.Count() - 1
        root = m.sectionRoots[m.sectionList[index].key]
        if root <> invalid and root.getChildCount() > 0 then return index
    end for
    return 0
end function

function activeSectionKey() as String
    return m.sectionList[m.sectionIndex].key
end function

function summaryText() as String
    ' Na aba Musica, a fatia: as 50 categorias de Canais nao estao na tela.
    if m.navFilter <> "" and m.navOrder <> invalid then return m.navOrder.Count().ToStr() + " categorias de rádio e música"
    section = m.sectionList[m.sectionIndex]
    items = 0
    groups = 0

    counts = m.task.counts
    if counts <> invalid and counts[section.key] <> invalid
        items = counts[section.key].items
        groups = counts[section.key].groups
    end if

    ' Xtream nao diz quantos itens tem antes de abrir cada categoria: ali so
    ' vale o numero de categorias.
    if items > 0
        text = Str(items).Trim() + " " + section.noun + "  ·  " + Str(groups).Trim() + " categorias"
    else
        text = Str(groups).Trim() + " categorias"
    end if
    if m.task.fromCache then text = text + "  ·  do cache"
    return text
end function

' Favoritos e Recentes entram como linhas no topo de cada secao, com os itens
' daquela secao. Recentes so e remontada na proxima carga, para os indices das
' linhas nao mudarem embaixo do usuario.
sub addSyntheticRows()
    recents = recentsList()
    favorites = favoritesList()
    favSet = favoritesSet()

    for each section in m.sectionList
        root = m.sectionRoots[section.key]
        if root <> invalid and root.getChildCount() > 0
            mine = entriesForSection(recents, section.key)
            if mine.Count() > 0
                root.insertChild(buildRow("Recentes", mine, "recentsRow", section.key, favSet), 0)
            end if

            mine = entriesForSection(favorites, section.key)
            if mine.Count() > 0
                root.insertChild(buildRow("Favoritos", mine, "favoritesRow", section.key, favSet), 0)
            end if

            row = continueRowFor(section.key)
            if row <> invalid then root.insertChild(row, 0)
        end if
    end for
end sub

' "Continuar": o que ficou pela metade nesta secao, com a barra de progresso.
' So filmes e series; canal ao vivo nao tem onde parar.
function continueRowFor(sectionKey as String) as Dynamic
    if sectionKey <> "filmes" and sectionKey <> "series" then return invalid
    entries = entriesForSection(progressList(), sectionKey)
    if entries.Count() = 0 then return invalid
    row = buildRow("Continuar", entries, "continueRow", sectionKey)
    for index = 0 to row.getChildCount() - 1
        entry = entries[index]
        if entry.duration > 0 then row.getChild(index).progressPct = entry.position / entry.duration
    end for
    return row
end function

' Depois de assistir: a linha "Continuar" da secao e refeita no lugar. Se ela
' aparece ou some, as linhas abaixo andam uma posicao, e a categoria aberta
' anda junto.
sub refreshContinueRows()
    for each key in ["filmes", "series"]
        root = m.sectionRoots[key]
        if root <> invalid
            had = (root.getChildCount() > 0 and root.getChild(0).id = "continueRow")
            row = continueRowFor(key)
            shift = 0
            if row <> invalid and had
                root.replaceChild(row, 0)
            else if row <> invalid
                root.insertChild(row, 0)
                shift = 1
            else if had
                root.removeChildIndex(0)
                shift = -1
            end if
            if shift <> 0 and key = activeSectionKey() and m.browseRoot <> invalid and m.browseRoot.isSameNode(root)
                m.browseRowIndex = m.browseRowIndex + shift
                if m.browseRowIndex < 0 then m.browseRowIndex = 0
                if m.navMode = "categories" then showCategoryNav()
            end if
        end if
    end for
end sub

' Entrada salva antes das secoes existirem nao tem o campo: vira canal.
function entriesForSection(list as Object, key as String) as Object
    out = []
    for each entry in list
        entrySection = entry.section
        if entrySection = invalid or entrySection = "" then entrySection = "canais"
        ' Visto ou favoritado com o adulto aberto nao vaza em Recentes depois.
        ' Sem chave o item nao abriria nada (ver homeEntries).
        if entrySection = key and (m.adultUnlocked or not isAdultName(entry.group)) and favoriteKey(entry) <> "" then out.Push(entry)
    end for
    return out
end function

' favSet vem pronto de quem monta varias linhas de uma vez (a abertura monta
' ate 9): ler e fazer parse do registry uma vez so.
function buildRow(title as String, entries as Object, rowId as String, sectionKey as String, favSet = invalid as Dynamic) as Object
    row = CreateObject("roSGNode", "ContentNode")
    row.id = rowId
    row.title = title

    if favSet = invalid then favSet = favoritesSet()
    for each entry in entries
        ' O servidor de origem vai junto: apagar o servidor leva o item.
        appendChannel(row, entry, favSet, "hls", sectionKey, valueOrEmpty(entry.source))
    end for

    return row
end function

' ----------------------------------------------------------------- grade

sub onItemFocused(event as Object)
    index = event.getData()
    if index = invalid or index.Count() < 2 then return
    m.currentRow = index[0]
    m.currentItem = index[1]
    if m.view = "series" then updateEpisodeInfo()
    curNode = currentNode()
    if curNode <> invalid and valueOrEmpty(curNode.reasonText) <> ""
        m.hintLabel.text = curNode.reasonText + "  ·  OK abre  ·  Voltar sai"
    end if

    ' A linha em foco e a de baixo: quando o usuario desce, a proxima ja esta
    ' pronta e a tela nao para em "Carregando".
    ensureRowLoaded(m.currentRow)
    ensureRowLoaded(m.currentRow + 1)
end sub

sub onItemSelected(event as Object)
    index = event.getData()
    if index = invalid or index.Count() < 2 then return
    m.currentRow = index[0]
    m.currentItem = index[1]
    activateCurrent()
end sub

' ------------------------------------------------ carga tardia por categoria

sub ensureRowLoaded(rowIndex as Integer)
    if m.searchActive or m.viewStack.Count() > 0 then return

    content = m.rowList.content
    if content = invalid or rowIndex < 0 or rowIndex >= content.getChildCount() then return

    ensureLoaded(content.getChild(rowIndex))
end sub

sub ensureLoaded(row as Object)
    if row = invalid or row.subtype() <> "CategoryRow" then return
    if row.loaded or row.loading then return

    row.loading = true

    task = CreateObject("roSGNode", "CategoryTask")
    task.mode = "category"
    task.sourceId = row.sourceId
    task.kind = row.kind
    task.categoryId = row.categoryId
    task.categoryName = row.title
    task.sortMode = sortModeFor(row.kind)
    task.observeField("chunkCount", "onCategoryChunk")
    task.observeField("progress", "onCategoryProgress")
    task.observeField("status", "onCategoryStatus")

    ' consumed: quantos lotes do outbox ja foram pendurados na linha.
    m.categoryJobs[jobKey(row.sourceId, row.kind, row.categoryId)] = { task: task, row: row, consumed: 0 }
    updateIndexPause()
    task.control = "RUN"
end sub

sub onCategoryProgress(event as Object)
    msg = event.getData()
    task = event.getRoSGNode()
    key = jobKey(task.sourceId, task.kind, task.categoryId)
    job = m.categoryJobs[key]
    if job = invalid or m.view <> "browse" then return
    if job.row.isSameNode(activeBrowseList().content)
        m.catProgress = msg
        if msg <> "" then m.countLabel.text = msg
    end if
end sub

sub onCategoryChunk(event as Object)
    task = event.getRoSGNode()
    job = m.categoryJobs[jobKey(task.sourceId, task.kind, task.categoryId)]
    if job <> invalid then drainCategoryJob(job)
end sub

' Pendura na linha os lotes completos que ainda nao entraram. Pelo indice, e
' nao pela notificacao: se duas chegarem juntas, nenhum lote se perde.
sub drainCategoryJob(job as Object)
    outbox = job.task.outbox
    if outbox = invalid then return

    ready = job.task.chunkCount
    while job.consumed < ready
        holder = outbox.getChild(job.consumed)
        if holder = invalid then exit while

        ' Primeiro lote: sai o "Carregando...".
        if job.consumed = 0 then job.row.removeChildrenIndex(job.row.getChildCount(), 0)

        ' Em lote: duas chamadas nativas em vez de tres por item. Item a item,
        ' medido na TV, eram 456 ms com a tela parada para 1.792 series.
        children = holder.getChildren(-1, 0)
        holder.removeChildrenIndex(children.Count(), 0)
        job.row.appendChildren(children)
        job.consumed = job.consumed + 1

        if job.consumed = 1
            ' A categoria aberta acabou de ganhar itens: a previa sai do vazio.
            if m.view = "browse" and job.row.isSameNode(activeBrowseList().content) then updatePreview()
        end if
    end while

    ' O total do "Mostrando ... de N" cresce a cada lote da categoria aberta.
    if m.view = "browse" and job.row.isSameNode(activeBrowseList().content)
        updateListPoster()
        updateBrowseBar()
        updateCount()
        updateSkeleton()
    end if
end sub

function jobKey(sourceId as String, kind as String, categoryId as String) as String
    return sourceId + "|" + kind + "|" + categoryId
end function

sub onCategoryStatus(event as Object)
    status = event.getData()
    if status = "" then return

    task = event.getRoSGNode()
    key = jobKey(task.sourceId, task.kind, task.categoryId)
    job = m.categoryJobs[key]
    if job = invalid then return

    ' Lotes cuja notificacao ainda nao chegou entram antes de fechar.
    if status = "ok" then drainCategoryJob(job)
    m.categoryJobs.Delete(key)
    updateIndexPause()

    row = job.row
    row.loading = false
    if status = "ok" and task.seriesMeta <> invalid and row.subtype() = "CategoryRow"
        row.metaCaps = task.seriesMeta
    end if
    if m.view = "browse" and row.isSameNode(activeBrowseList().content)
        m.catProgress = ""
        updateBrowseBar()
        updateCount()
    end if
    updateSkeleton()

    if status <> "ok"
        setPlaceholderText(row, placeholderFor(status))
        ' Vazia e definitivo; erro de rede tenta de novo quando o usuario voltar.
        if status = "vazio" then row.loaded = true
        return
    end if

    row.loaded = true
    rememberLoaded(row)

    ' O Guia pedido antes da categoria chegar abre agora.
    if m.guidePending = true and row.isSameNode(m.channelList.content) then openGuide()
end sub

function placeholderFor(status as String) as String
    if status = "vazio" then return "Categoria vazia"
    return "Falhou · passe de novo"
end function

sub setPlaceholderText(row as Object, text as String)
    if row.getChildCount() = 0 then return
    row.getChild(0).title = text
end sub

' Teto de memoria: passou de m.maxLoaded categorias com itens, a mais antiga
' volta a ser so o item de espera. A linha em foco nunca e a descartada,
' porque acabou de entrar no fim da fila.
' Tambem em itens (m.maxLoadedItems): poucas categorias grandes ja pesam.
' A que acabou de abrir nunca sai, mesmo sozinha passando do teto.
sub rememberLoaded(row as Object)
    m.loadedRows.Push(row)
    m.loadedItems = m.loadedItems + row.getChildCount()
    while m.loadedRows.Count() > 1 and (m.loadedRows.Count() > m.maxLoaded or m.loadedItems > m.maxLoadedItems)
        unloadRow(m.loadedRows.Shift())
    end while
end sub

sub unloadRow(row as Object)
    m.loadedItems = m.loadedItems - row.getChildCount()
    if m.loadedItems < 0 then m.loadedItems = 0
    row.removeChildrenIndex(row.getChildCount(), 0)
    addPlaceholder(row, row.kind, "Carregando...")
    row.loaded = false
end sub

' ------------------------------------------------------------- favoritos

sub toggleFavoriteForCurrent()
    toggleFavoriteOf(currentNode())
end sub

' Devolve true quando o item passou a ser favorito. Serie vai com o id: e
' ele que reabre a pagina dela a partir do Inicio.
function toggleFavoriteOf(item as Dynamic) as Boolean
    if item = invalid then return false

    srcId = valueOrEmpty(item.sourceId)
    stId = valueOrEmpty(item.streamId)
    sec = sectionOf(item)
    entry = { name: item.title, logo: posterOf(item), group: groupOf(item), streamFormat: item.streamFormat, section: sec, source: srcId }
    if valueOrEmpty(item.seriesId) <> ""
        entry.seriesId = item.seriesId
    else if srcId <> "" and stId <> ""
        ' Nao grava credenciais Xtream (usuario/senha na URL) no registry.
        entry.streamId = stId
        ext = urlExtOf(valueOrEmpty(item.url))
        if ext <> "" then entry.ext = ext
    else
        entry.url = item.url
    end if
    nowFavorite = toggleFavorite(entry, valueOrEmpty(item.url))
    if m.storeWriteFailed = true
        m.storeWriteFailed = false
        m.hintLabel.text = loc("ui_fav_full")
    end if

    syncFavoriteFlag(favoriteKey(entry), nowFavorite)
    if m.activeFilter <> invalid and m.activeFilter.kind <> "" and item <> invalid
        item.favorite = nowFavorite
    end if
    if not m.searchActive then refreshFavoritesRow()
    updateListPoster()
    updateBrowseBar()
    return nowFavorite
end function

' Marca a estrela na categoria aberta e nas linhas sinteticas (sem varrer todas
' as categorias carregadas).
sub syncFavoriteFlag(key as String, value as Boolean)
    if m.playlistContent = invalid or key = "" then return

    isSeries = (key.Left(6) = "serie:")
    isXt = (key.Left(3) = "xt:")
    rows = []
    if m.rawBrowseRow <> invalid then rows.Push(m.rawBrowseRow)
    for rowIndex = 0 to m.playlistContent.getChildCount() - 1
        r = m.playlistContent.getChild(rowIndex)
        rid = r.id
        if m.rawBrowseRow = invalid or rid = "favoritesRow" or rid = "recentsRow" or rid = "continueRow"
            rows.Push(r)
        end if
    end for
    for each row in rows
        for itemIndex = 0 to row.getChildCount() - 1
            node = row.getChild(itemIndex)
            if isSeries
                if valueOrEmpty(node.seriesId) <> "" and seriesFavoriteKey(node.sourceId, node.seriesId) = key then node.favorite = value
            else if isXt
                if valueOrEmpty(node.streamId) <> "" and xtreamFavoriteKey(node.sourceId, sectionOf(node), node.streamId) = key then node.favorite = value
            else if node.url = key
                node.favorite = value
            end if
        end for
    end for
end sub

' A linha Favoritos fica entre as sinteticas do topo, depois do Continuar
' quando ele existe (antes procurava so na posicao 0, onde em Filmes e Series
' esta o Continuar, e criava uma linha Favoritos a mais). Se ela aparece ou
' some, as linhas de baixo andam uma posicao e a categoria aberta anda junto.
sub refreshFavoritesRow()
    if m.playlistContent = invalid then return
    root = m.playlistContent

    at = -1
    insertAt = 0
    for index = 0 to root.getChildCount() - 1
        rowId = root.getChild(index).id
        if rowId = "favoritesRow" then at = index
        if rowId = "continueRow" then insertAt = index + 1
        if rowId <> "favoritesRow" and rowId <> "continueRow" and rowId <> "recentsRow" then exit for
    end for

    key = activeSectionKey()
    favorites = entriesForSection(favoritesList(), key)
    shift = 0
    if favorites.Count() = 0
        if at >= 0
            root.removeChildIndex(at)
            shift = -1
        end if
    else if at >= 0
        root.replaceChild(buildRow("Favoritos", favorites, "favoritesRow", key), at)
    else
        at = insertAt
        root.insertChild(buildRow("Favoritos", favorites, "favoritesRow", key), at)
        shift = 1
    end if
    if shift = 0 then return

    if m.currentRow >= at then m.currentRow = m.currentRow + shift
    if m.currentRow < 0 then m.currentRow = 0
    if m.view = "browse" and m.browseRoot <> invalid and m.browseRoot.isSameNode(root)
        if shift < 0 and m.browseRowIndex = at
            ' A propria linha Favoritos sumiu: a tela continua nela (o no
            ' segue vivo), a barra volta para a primeira categoria.
            m.browseRowIndex = firstCategoryIndex()
        else if m.browseRowIndex >= at
            m.browseRowIndex = m.browseRowIndex + shift
        end if
        if m.navMode = "categories"
            showCategoryNav()
            if m.navList.isInFocusChain() then navJumpTo(catNavIndex(m.browseRowIndex))
        end if
    end if
end sub

' ------------------------------------------------------------------ busca

' ----------------------------------------------------------------- grupos

sub openGroups()
    if m.playlistContent = invalid or m.searchActive then return

    content = CreateObject("roSGNode", "ContentNode")
    for index = 0 to m.playlistContent.getChildCount() - 1
        row = m.playlistContent.getChild(index)
        entry = content.CreateChild("ContentNode")
        entry.title = row.title + "   (" + Str(row.getChildCount()).Trim() + ")"
    end for
    m.groupList.content = content

    m.groupPanel.visible = true
    m.groupList.jumpToItem = m.currentRow
    m.groupList.setFocus(true)
    m.hintLabel.text = groupsHint()
end sub

sub closeGroups()
    m.groupPanel.visible = false
    m.hintLabel.text = gridHint()
    m.rowList.setFocus(true)
end sub

sub onGroupSelected(event as Object)
    index = event.getData()
    closeGroups()
    if index = invalid then return

    m.currentRow = index
    m.currentItem = 0
    m.rowList.jumpToRowItem = [m.currentRow, m.currentItem]
end sub
