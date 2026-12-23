' MainScene.brs
' Grade de canais, player, favoritos, recentes, busca e zapping.
'
' Estado que importa:
'   m.playlistContent - arvore completa (linhas sinteticas + grupos da lista)
'   m.searchActive    - o RowList esta mostrando resultado de busca
'   m.currentRow / m.currentItem - posicao corrente, usada tambem no zapping,
'                       porque durante o video o foco e do Video node

sub init()
    ' Preto puro, sem imagem: a profundidade vem dos paineis grafite
    ' translucidos e da sombra do poster em foco, no estilo tvOS. A URI vazia
    ' tem que ser explicita: sem ela a Scene desenha a imagem padrao do tema
    ' da Roku (cinza-azulado) e ignora a cor.
    m.top.backgroundURI = ""
    m.top.backgroundColor = "0x000000FF"

    m.countLabel = m.top.findNode("countLabel")
    m.breadcrumb = m.top.findNode("breadcrumb")
    m.browseBar = m.top.findNode("browseBar")
    m.barSortBtn = m.top.findNode("barSortBtn")
    m.barSortLabel = m.top.findNode("barSortLabel")
    m.barFilterBtn = m.top.findNode("barFilterBtn")
    m.barFilterLabel = m.top.findNode("barFilterLabel")
    m.barViewBtn = m.top.findNode("barViewBtn")
    m.barViewLabel = m.top.findNode("barViewLabel")
    m.barRandomBtn = m.top.findNode("barRandomBtn")
    m.barRandomLabel = m.top.findNode("barRandomLabel")
    m.barFavBtn = m.top.findNode("barFavBtn")
    m.barFavLabel = m.top.findNode("barFavLabel")
    m.seriesFavBtn = m.top.findNode("seriesFavBtn")
    m.seriesFavLabel = m.top.findNode("seriesFavLabel")
    m.vodPreviewPanel = m.top.findNode("vodPreviewPanel")
    m.vodBackdrop = m.top.findNode("vodBackdrop")
    m.vodPoster = m.top.findNode("vodPoster")
    m.vodTitle = m.top.findNode("vodTitle")
    m.vodMeta = m.top.findNode("vodMeta")
    m.vodDirector = m.top.findNode("vodDirector")
    m.vodCast = m.top.findNode("vodCast")
    m.vodStatus = m.top.findNode("vodStatus")
    m.vodPlotHeader = m.top.findNode("vodPlotHeader")
    m.vodPlot = m.top.findNode("vodPlot")
    m.vodFooter = m.top.findNode("vodFooter")
    m.vodPreviewTimer = m.top.findNode("vodPreviewTimer")
    m.vodPreviewTimer.observeField("fire", "onVodPreviewTimer")
    m.vodMetaCache = {}
    m.vodMetaTask = invalid
    m.rawBrowseRow = invalid
    m.activeFilter = { kind: "", value: "", label: "" }
    m.tabBar = m.top.findNode("tabBar")
    m.tabTimer = m.top.findNode("tabTimer")
    m.tabTimer.observeField("fire", "onTabTimer")
    m.settingsList = m.top.findNode("settingsList")
    m.settingsList.observeField("itemSelected", "onSettingSelected")
    m.settingsList.observeField("itemFocused", "onSettingFocused")
    ' Aba aberta, e a categoria em que cada secao ficou: ir de Canais a
    ' Filmes e voltar reabre a mesma categoria de Canais.
    m.tabId = "inicio"
    m.sectionCategory = {}
    m.navList = m.top.findNode("navList")
    m.rowList = m.top.findNode("rowList")
    m.statusLabel = m.top.findNode("statusLabel")
    m.hintLabel = m.top.findNode("hintLabel")
    m.video = m.top.findNode("video")
    m.nowPlaying = m.top.findNode("nowPlaying")
    m.searchLive = false
    m.searchFilter = ""
    m.searchKeyboard = invalid
    m.searchScreen = m.top.findNode("searchScreen")
    m.searchKeyboardHolder = m.top.findNode("searchKeyboardHolder")
    m.searchCount = m.top.findNode("searchCount")
    m.groupPanel = m.top.findNode("groupPanel")
    m.groupList = m.top.findNode("groupList")
    m.overlayTimer = m.top.findNode("overlayTimer")
    m.retryTimer = m.top.findNode("retryTimer")
    m.sleepTimer = m.top.findNode("sleepTimer")
    m.sleepTimer.observeField("fire", "onSleepTimer")
    m.sleepMinutes = 0
    m.radioDim = m.top.findNode("radioDim")
    m.radioDimBox = m.top.findNode("radioDimBox")
    m.radioDimClock = m.top.findNode("radioDimClock")
    m.radioDimTitle = m.top.findNode("radioDimTitle")
    m.radioDimHint = m.top.findNode("radioDimHint")
    m.radioDimTimer = m.top.findNode("radioDimTimer")
    m.radioDimTimer.observeField("fire", "onRadioDimTimer")
    m.radioDimCorner = 0
    m.bgSeasonsRoot = invalid
    m.bgNextTask = invalid
    m.directPlayItem = invalid
    m.welcomePanel = m.top.findNode("welcomePanel")
    m.welcomeTitle = m.top.findNode("welcomeTitle")
    m.welcomeBody = m.top.findNode("welcomeBody")
    m.welcomeDisclaimer = m.top.findNode("welcomeDisclaimer")
    m.welcomeList = m.top.findNode("welcomeList")
    m.welcomeList.observeField("itemSelected", "onWelcomeSelected")
    m.welcomeList.observeField("itemFocused", "onWelcomeFocused")
    m.welcomeTux = m.top.findNode("welcomeTux")
    m.welcomeEyesHalf = m.top.findNode("welcomeEyesHalf")
    m.welcomeEyesClosed = m.top.findNode("welcomeEyesClosed")
    m.welcomeTuxBob = m.top.findNode("welcomeTuxBob")
    m.welcomeBlinkTimer = m.top.findNode("welcomeBlinkTimer")
    m.welcomeBlinkTimer.observeField("fire", "onWelcomeBlinkTimer")
    m.welcomeBlinkStep = 0
    m.welcomeBlinkCount = 0
    m.welcomeTuxLoaded = false
    m.pairPanel = m.top.findNode("pairPanel")
    m.pairTitle = m.top.findNode("pairTitle")
    m.pairStep = m.top.findNode("pairStep")
    m.pairCode = m.top.findNode("pairCode")
    m.pairStatus = m.top.findNode("pairStatus")
    m.pairHint = m.top.findNode("pairHint")
    m.pairTimer = m.top.findNode("pairTimer")
    m.pairTimer.observeField("fire", "onPairTimer")
    m.pairTask = invalid
    m.pairActiveCode = ""
    m.pairPolls = 0
    m.aboutPanel = m.top.findNode("aboutPanel")
    m.aboutTitle = m.top.findNode("aboutTitle")
    m.aboutMission = m.top.findNode("aboutMission")
    m.aboutDedication = m.top.findNode("aboutDedication")
    m.aboutOss = m.top.findNode("aboutOss")
    m.aboutLegal = m.top.findNode("aboutLegal")
    m.aboutHint = m.top.findNode("aboutHint")
    m.loadingPanel = m.top.findNode("loadingPanel")
    m.loadingTitle = m.top.findNode("loadingTitle")
    m.loadingStage = m.top.findNode("loadingStage")
    m.loadingMeta = m.top.findNode("loadingMeta")
    m.loadingBarSweep = m.top.findNode("loadingBarSweep")
    m.loadingBarFill = m.top.findNode("loadingBarFill")
    m.loadingSweepAnim = m.top.findNode("loadingSweepAnim")
    m.loadingElapsedTimer = m.top.findNode("loadingElapsedTimer")
    m.loadingElapsedTimer.observeField("fire", "onLoadingElapsedTick")
    m.loadingElapsedSec = 0
    m.loadingPct = -1
    m.loadingSource = ""
    m.introOverlay = m.top.findNode("introOverlay")
    m.introAurora = m.top.findNode("introAurora")
    m.introEmblemWrap = m.top.findNode("introEmblemWrap")
    m.introEmblem = m.top.findNode("introEmblem")
    m.introEyesHalf = m.top.findNode("introEyesHalf")
    m.introEyesClosed = m.top.findNode("introEyesClosed")
    m.introWordmark = m.top.findNode("introWordmark")
    m.introEnterAnim = m.top.findNode("introEnterAnim")
    m.introBobAnim = m.top.findNode("introBobAnim")
    m.introExitAnim = m.top.findNode("introExitAnim")
    m.introExitAnim.observeField("state", "onIntroExitState")
    m.introBlinkTimer = m.top.findNode("introBlinkTimer")
    m.introBlinkTimer.observeField("fire", "onIntroBlinkTimer")
    m.introBlinkStep = 0
    m.introHoldTimer = m.top.findNode("introHoldTimer")
    m.introHoldTimer.observeField("fire", "onIntroHoldDone")
    m.introDone = false
    m.analyticsTasks = []
    m.homeSeed = invalid
    m.clockDt = invalid
    m.channelList = m.top.findNode("channelList")
    m.posterGrid = m.top.findNode("posterGrid")
    m.previewPanel = m.top.findNode("previewPanel")
    m.previewLogo = m.top.findNode("previewLogo")
    m.heroPoster = m.top.findNode("heroPoster")
    m.upNext = m.top.findNode("upNext")
    m.upNextTitle = m.top.findNode("upNextTitle")
    m.upNextCount = m.top.findNode("upNextCount")
    m.upNextStill = m.top.findNode("upNextStill")
    m.upNextTimer = m.top.findNode("upNextTimer")
    m.upNextTimer.observeField("fire", "onUpNextTimer")
    m.upNextTarget = invalid
    m.pendingRecent = invalid
    m.recentTimer = m.top.findNode("recentTimer")
    m.recentTimer.observeField("fire", "onRecentTimer")
    m.previewName = m.top.findNode("previewName")
    m.previewMeta = m.top.findNode("previewMeta")
    m.epgNow = m.top.findNode("epgNow")
    m.epgTime = m.top.findNode("epgTime")
    m.epgDesc = m.top.findNode("epgDesc")
    m.epgNext = m.top.findNode("epgNext")
    m.backdrop = m.top.findNode("backdrop")
    m.seriesInfo = m.top.findNode("seriesInfo")
    m.heroShade = m.top.findNode("heroShade")
    m.seriesTitleLabel = m.top.findNode("seriesTitle")
    m.seasonTabs = m.top.findNode("seasonTabs")
    m.episodeInfo = m.top.findNode("episodeInfo")
    m.episodeTitle = m.top.findNode("episodeTitle")
    m.episodeOverview = m.top.findNode("episodeOverview")
    m.movieActions = m.top.findNode("movieActions")
    m.movieActions.observeField("itemSelected", "onMovieAction")
    m.progressTimer = m.top.findNode("progressTimer")
    m.progressTimer.observeField("fire", "onProgressTimer")
    m.nowItem = invalid
    m.progressDirty = false
    ' "Agora" e Guia: chave EPG do canal -> { listings, until, limit }.
    m.nowCache = {}
    m.nowBusy = false
    m.nowSeq = 0
    m.epgWorker = invalid
    m.nowPending = invalid
    m.guide = invalid
    m.guidePending = false
    m.skeleton = m.top.findNode("skeleton")
    m.skeletonPulse = m.top.findNode("skeletonPulse")
    m.skeletonShape = ""
    m.dbStatusPill = m.top.findNode("dbStatusPill")
    m.dbStatusLabel = m.top.findNode("dbStatusLabel")
    m.dbStatusBar = m.top.findNode("dbStatusBar")
    m.dbStatusHideTimer = m.top.findNode("dbStatusHideTimer")
    m.dbStatusHideTimer.observeField("fire", "onDbStatusHide")
    m.catProgress = ""
    m.typePanel = m.top.findNode("typePanel")
    m.typeGrid = m.top.findNode("typeGrid")
    m.typeGrid.observeField("itemSelected", "onServerTypeCard")
    m.letterPanel = m.top.findNode("letterPanel")
    m.letterTitle = m.top.findNode("letterTitle")
    m.letterGrid = m.top.findNode("letterGrid")
    m.letterGrid.observeField("itemSelected", "onLetterChosen")
    m.letterTarget = "nav"
    m.navLast = -1
    m.navClock = CreateObject("roTimespan")
    m.searchTask = invalid
    m.indexTask = invalid
    m.indexInfo = invalid
    m.indexProgress = ""
    m.searchTerm = ""
    m.indexTimer = m.top.findNode("indexTimer")
    m.indexTimer.observeField("fire", "onIndexTimer")
    m.letterJump = invalid
    m.letterJumpTimer = m.top.findNode("letterJumpTimer")
    m.letterJumpTimer.observeField("fire", "onLetterJumpTimer")
    m.photoMode = m.top.findNode("photoMode")
    m.photoMode.observeField("closed", "onPhotosClosed")
    m.ambientMode = m.top.findNode("ambientMode")
    m.ambientMode.observeField("closed", "onAmbientClosed")
    m.seasonTabs.observeField("itemFocused", "onSeasonTabFocused")
    m.seasonTabs.observeField("itemSelected", "onSeasonTabSelected")
    m.seriesMetaLine = m.top.findNode("seriesMetaLine")
    m.seriesPlot = m.top.findNode("seriesPlot")
    m.seriesCast = m.top.findNode("seriesCast")
    m.epgProgress = m.top.findNode("epgProgress")
    m.epgTimer = m.top.findNode("epgTimer")
    m.clock = m.top.findNode("clock")
    m.netLabel = m.top.findNode("netLabel")
    m.deviceInfo = CreateObject("roDeviceInfo")
    m.clockTimer = m.top.findNode("clockTimer")
    m.clockTimer.observeField("fire", "tickClock")
    m.clockTimer.control = "start"
    tickClock()

    m.channelList.observeField("itemFocused", "onBrowseFocused")
    m.channelList.observeField("itemSelected", "onBrowseSelected")
    m.posterGrid.observeField("itemFocused", "onBrowseFocused")
    m.posterGrid.observeField("itemSelected", "onBrowseSelected")
    m.epgTimer.observeField("fire", "onEpgTimer")

    ' Letra da rolagem rapida. Duas mudancas de foco em menos de 250 ms so
    ' acontecem com a tecla segurada; toque a toque, a letra nao aparece.
    m.scrollHint = m.top.findNode("scrollHint")
    m.scrollLetter = m.top.findNode("scrollLetter")
    m.scrollCount = m.top.findNode("scrollCount")
    m.scrollHintFade = m.top.findNode("scrollHintFade")
    m.scrollHintTimer = m.top.findNode("scrollHintTimer")
    m.scrollHintTimer.observeField("fire", "onScrollHintTimer")
    m.scrollClock = CreateObject("roTimespan")
    m.fastScrollMs = 250
    m.lastScrollIndex = 0
    ' Primeira linha visivel da lista/grade, para o "Mostrando 11-20 de 245".
    m.viewTopRow = 0

    ' Conteudo adulto: secao -> categorias adultas dela. Escondidas ate o PIN,
    ' e de novo a cada abertura do app.
    m.adultRows = {}
    m.adultUnlocked = false

    m.serverPanel = m.top.findNode("serverPanel")
    m.serverList = m.top.findNode("serverList")
    m.srvDot = m.top.findNode("srvDot")
    m.srvStatus = m.top.findNode("srvStatus")
    m.srvExpiryBox = m.top.findNode("srvExpiryBox")
    m.srvExpiryEdge = m.top.findNode("srvExpiryEdge")
    m.srvExpiry = m.top.findNode("srvExpiry")
    m.srvExpiryDate = m.top.findNode("srvExpiryDate")
    m.srvScreensBox = m.top.findNode("srvScreensBox")
    m.srvScreens = m.top.findNode("srvScreens")
    m.srvKeys = m.top.findNode("srvKeys")
    m.serverList.observeField("itemSelected", "onServerSelected")
    m.serverList.observeField("itemFocused", "onServerFocused")
    m.accounts = {}
    m.accountTasks = []
    ' sourceId -> { tvg-id: URL da fatia de EPG }, para listas M3U com EPG.
    m.epgIndexes = {}
    m.epgIndexTasks = []

    ' Limites de cor do estado e da validade vem do config, nao do codigo. A
    ' cena nao pode ler arquivo (roFileSystem e so de Task), entao a
    ' PlaylistTask le e entrega pronto em uiConfig; ate la, invalid.
    m.config = invalid

    ' Dialogos nativos (teclado, confirmacoes) com a paleta do MeloPlayer em
    ' vez do tema do sistema. O teclado continua o da Roku: e ele que aceita
    ' digitacao pelo app Roku do celular, muito mais rapida que o controle.
    m.top.palette = dialogPalette()

    m.previewHint = m.top.findNode("previewHint")
    m.previewTimer = m.top.findNode("previewTimer")
    m.previewTimer.observeField("fire", "onPreviewTimer")

    ' Um Video node so, com dois tamanhos: "preview" (mudo, na caixa, sem
    ' foco) e "full" (tela cheia, com som, com foco). A Roku decodifica um
    ' video por vez, entao nao da para ter dois.
    m.videoMode = "off"
    m.previewUrl = ""

    ' "browse":   coluna de categorias e a categoria aberta no meio.
    ' "home":     Inicio, RowList com Continuar, Favoritos e Recentes.
    ' "settings": Ajustes, a lista de cartoes.
    ' "rows":     RowList, usado na busca.
    ' "series":   pagina da serie, sem abas: abas de temporada e uma linha de episodios.
    m.view = "browse"
    ' "categories" quando a coluna mostra as categorias de uma secao.
    m.navMode = "none"
    m.navHead = 0
    ' "musica": a coluna de Canais so com as categorias de radio e musica.
    m.navFilter = ""
    m.browseRoot = invalid
    m.browseKind = "canais"
    m.browseRowIndex = 0

    m.sectionList = sectionDefs()
    m.sectionRoots = invalid
    m.sectionIndex = 0

    buildTabs()
    m.tabBar.observeField("itemFocused", "onTabFocused")
    m.tabBar.observeField("itemSelected", "onTabSelected")
    m.navList.observeField("itemSelected", "onNavSelected")
    m.navList.observeField("itemFocused", "onNavFocused")
    m.groupList.observeField("itemSelected", "onGroupSelected")
    m.rowList.observeField("rowItemFocused", "onItemFocused")
    m.rowList.observeField("rowItemSelected", "onItemSelected")
    m.video.observeField("state", "onVideoState")
    m.overlayTimer.observeField("fire", "onOverlayTimer")
    m.retryTimer.observeField("fire", "onRetryTimer")

    m.playlistContent = invalid
    m.searchActive = false
    m.currentRow = 0
    m.currentItem = 0
    m.retries = 0
    m.maxRetries = 3

    ' Carga tardia das categorias Xtream. categoryJobs segura a referencia de
    ' cada task em voo (sem isso ela pode ser coletada no meio); loadedRows e a
    ' fila de categorias com itens na memoria, da mais antiga para a mais nova.
    m.categoryJobs = {}
    m.loadedRows = []
    m.maxLoaded = 8
    m.maxLoadedItems = 6000
    m.loadedItems = 0

    ' Pilha de telas para o Voltar: abrir uma serie empilha a grade anterior.
    m.viewStack = []

    ' O que esta tocando e o que tocava antes, para a tecla de canal anterior.
    m.playingRow = -1
    m.playingItem = -1
    m.lastRow = -1
    m.lastItem = -1

    m.hintLabel.text = gridHint()
    m.top.setFocus(true)
    startIntroSplash()
    loadPlaylist()
end sub

sub startIntroSplash()
    if m.introOverlay = invalid then return
    m.introDone = false
    m.introBlinkStep = 0
    m.introEyesHalf.visible = false
    m.introEyesClosed.visible = false
    m.introOverlay.visible = true
    m.introOverlay.opacity = 1.0
    m.introEnterAnim.control = "start"
    m.introBobAnim.control = "start"
    m.introBlinkTimer.duration = 0.92
    m.introBlinkTimer.control = "start"
    m.introHoldTimer.control = "start"
end sub

sub onIntroBlinkTimer()
    if m.introDone = true then return
    stepIdx = m.introBlinkStep
    m.introBlinkStep = stepIdx + 1
    if stepIdx = 0
        m.introEyesHalf.visible = true
        m.introEyesClosed.visible = false
        m.introBlinkTimer.duration = 0.055
        m.introBlinkTimer.control = "start"
    else if stepIdx = 1
        m.introEyesHalf.visible = false
        m.introEyesClosed.visible = true
        m.introBlinkTimer.duration = 0.115
        m.introBlinkTimer.control = "start"
    else if stepIdx = 2
        m.introEyesClosed.visible = false
        m.introEyesHalf.visible = true
        m.introBlinkTimer.duration = 0.055
        m.introBlinkTimer.control = "start"
    else if stepIdx = 3
        m.introEyesHalf.visible = false
        m.introEyesClosed.visible = false
        m.introBlinkTimer.duration = 0.36
        m.introBlinkTimer.control = "start"
    else if stepIdx = 4
        m.introEyesClosed.visible = true
        m.introBlinkTimer.duration = 0.095
        m.introBlinkTimer.control = "start"
    else
        m.introEyesHalf.visible = false
        m.introEyesClosed.visible = false
    end if
end sub

sub onIntroHoldDone()
    if m.introDone = true then return
    m.introBobAnim.control = "stop"
    m.introExitAnim.control = "start"
end sub

sub onIntroExitState(event as Object)
    if event.getData() = "stopped" then finishIntroSplash()
end sub

sub finishIntroSplash()
    if m.introDone = true then return
    m.introDone = true
    m.introHoldTimer.control = "stop"
    m.introBlinkTimer.control = "stop"
    m.introEnterAnim.control = "stop"
    m.introBobAnim.control = "stop"
    m.introExitAnim.control = "stop"
    m.introEyesHalf.visible = false
    m.introEyesClosed.visible = false
    m.introOverlay.visible = false
    ' Libera as texturas da abertura da RAM assim que o app abre.
    m.introAurora.uri = ""
    m.introEmblem.uri = ""
    m.introEyesHalf.uri = ""
    m.introEyesClosed.uri = ""
    m.introWordmark.uri = ""
    emitSimState()
end sub

' As tres secoes de topo. A classificacao de cada grupo acontece no parse,
' em sectionFor() de M3U.brs.
function sectionDefs() as Object
    return [
        { key: "canais", label: "Canais", noun: "canais" },
        { key: "filmes", label: "Filmes", noun: "filmes" },
        { key: "series", label: "Séries", noun: "séries" }
    ]
end function

' Com o foco nas abas a dica e a delas, mesmo quando uma categoria aberta por
' tras termina de carregar e pede a dica da grade.
function tabsHint() as String
    return loc("hint_tabs")
end function

function gridHint() as String
    if m.tabBar.isInFocusChain() then return tabsHint()
    if m.view = "browse" and m.navMode = "categories" and m.navList.isInFocusChain()
        return loc("hint_categories")
    end if
    if m.view = "browse" and m.browseKind <> "canais"
        return loc("hint_vod_grid")
    end if
    if m.view = "home" then return loc("hint_home")
    if m.view = "rows" and m.searchLive = true then return searchResultsHint()
    return loc("hint_live_list")
end function

' O favorito da serie fica escrito: um * sem resposta na tela e um recurso
' que ninguem descobre.
function seriesHint() as String
    star = "* favorita a série"
    if m.seriesNode <> invalid and m.seriesNode.favorite = true then star = "★ nos favoritos (* tira)"
    return "OK toca o episódio  ·  " + star + "  ·  Cima: temporadas  ·  Voltar sai"
end function

function playerHint() as String
    if not isLivePlayback() then return loc("hint_player_vod")
    return loc("hint_player_live")
end function

function groupsHint() as String
    return "OK pula para o grupo  ·  Voltar sai"
end function

' ----------------------------------------------------------------- carga

sub loadPlaylist(forceRefresh = false as Boolean)
    m.statusLabel.text = ""
    m.countLabel.text = ""
    m.rowList.visible = false
    hideWelcome()
    m.searchActive = false
    showLoadingPanel()

    m.task = CreateObject("roSGNode", "PlaylistTask")
    m.task.forceRefresh = forceRefresh
    m.task.observeField("status", "onPlaylistStatus")
    m.task.observeField("progress", "onPlaylistProgress")
    m.task.observeField("progressInfo", "onPlaylistProgressInfo")
    m.task.observeField("m3uIndexReady", "onM3uIndexReady")
    m.task.control = "RUN"
end sub

sub showLoadingPanel()
    m.loadingElapsedSec = 0
    m.loadingPct = -1
    m.loadingSource = ""
    m.loadingTitle.text = loc("load_title")
    m.loadingStage.text = loc("loading_list")
    m.loadingMeta.text = "0 s  ·  " + loc("load_hint")
    m.loadingBarFill.visible = false
    m.loadingBarFill.width = 0
    m.loadingBarSweep.visible = true
    m.loadingPanel.visible = true
    m.loadingSweepAnim.control = "start"
    m.loadingElapsedTimer.control = "start"
end sub

sub hideLoadingPanel()
    m.loadingElapsedTimer.control = "stop"
    m.loadingSweepAnim.control = "stop"
    m.loadingPanel.visible = false
end sub

sub onLoadingElapsedTick()
    if not m.loadingPanel.visible then return
    m.loadingElapsedSec = m.loadingElapsedSec + 1
    if m.loadingPct < 0 and m.loadingSource <> ""
        if m.loadingElapsedSec >= 4
            m.loadingStage.text = loc2("load_downloading_slow", m.loadingSource, m.loadingElapsedSec.ToStr())
        else
            m.loadingStage.text = loc2("load_downloading", m.loadingSource, m.loadingElapsedSec.ToStr())
        end if
    end if
    m.loadingMeta.text = m.loadingElapsedSec.ToStr() + " s  ·  " + loc("load_hint")
end sub

' Progresso estruturado da PlaylistTask: etapa, contagem e barra real.
sub onPlaylistProgressInfo(event as Object)
    info = event.getData()
    if info = invalid or not m.loadingPanel.visible then return
    stage = valueOrEmpty(info.stage)
    src = valueOrEmpty(info.source)
    if src <> "" then m.loadingSource = src
    done = 0
    if info.done <> invalid then done = info.done
    total = 0
    if info.total <> invalid then total = info.total
    pct = -1
    if info.pct <> invalid then pct = info.pct
    m.loadingPct = pct

    if stage = "download"
        sec = m.loadingElapsedSec
        if done > sec then sec = done
        if sec >= 4
            m.loadingStage.text = loc2("load_downloading_slow", m.loadingSource, sec.ToStr())
        else
            m.loadingStage.text = loc2("load_downloading", m.loadingSource, sec.ToStr())
        end if
    else if stage = "categories"
        m.loadingStage.text = loc2("load_categories", m.loadingSource, done.ToStr())
    else if stage = "parse"
        m.loadingStage.text = loc1("load_parsing", done.ToStr())
    else if stage = "build"
        m.loadingStage.text = loc2("load_building", done.ToStr(), total.ToStr())
    end if

    if pct >= 0
        if pct > 100 then pct = 100
        m.loadingSweepAnim.control = "stop"
        m.loadingBarSweep.visible = false
        m.loadingBarFill.visible = true
        m.loadingBarFill.width = Int((620 * pct) / 100)
    else
        m.loadingBarFill.visible = false
        m.loadingBarSweep.visible = true
        if m.loadingSweepAnim.state <> "running" then m.loadingSweepAnim.control = "start"
    end if
end sub

' Lista grande demora. Mantem texto de fallback mesmo durante recargas.
sub onPlaylistProgress(event as Object)
    text = event.getData()
    if text = "" then return
    if m.loadingPanel.visible
        if m.loadingSource = "" then m.loadingStage.text = text
    else if not m.rowList.visible
        m.statusLabel.text = text
    end if
end sub

sub onPlaylistStatus(event as Object)
    status = event.getData()
    if status = "" then return
    hideLoadingPanel()

    if status = "onboarding"
        if m.task.uiConfig <> invalid then m.config = m.task.uiConfig
        if m.launchSignaled <> true
            m.launchSignaled = true
            m.top.signalBeacon("AppLaunchComplete")
            trackEvent("app_launch", activeLang())
        end if
        showWelcome()
        applyLaunchArgs()
        return
    end if

    if status <> "ok"
        m.statusLabel.text = status
        m.rowList.visible = false
        focusTabs()
        return
    end if

    m.sectionRoots = {
        canais: m.task.contentCanais,
        filmes: m.task.contentFilmes,
        series: m.task.contentSeries
    }
    if m.task.maxLoadedCategories > 0 then m.maxLoaded = m.task.maxLoadedCategories
    if m.task.maxLoadedItems > 0 then m.maxLoadedItems = m.task.maxLoadedItems
    m.loadedItems = 0
    if m.task.uiConfig <> invalid then m.config = m.task.uiConfig
    m.epgIndexes = {}
    fetchEpgIndexes(m.task.epgSources)
    m.loadedRows = []
    m.categoryJobs = {}
    m.viewStack = []
    m.nowCache = {}
    m.searchServerList = invalid

    collectAdultRows()
    addSyntheticRows()
    startEpgWorker()
    m.sectionIndex = firstFilledSection()
    m.sectionCategory = {}
    ' Le as 3 listas do registry uma unica vez no boot (antes lia e fazia
    ' ParseJson duas vezes seguidas ao abrir na aba Inicio).
    seedProgress = progressList()
    seedFavorites = favoritesList()
    seedRecents = recentsList()
    if seedProgress.Count() + seedFavorites.Count() + seedRecents.Count() > 0
        m.homeSeed = { progress: seedProgress, favorites: seedFavorites, recents: seedRecents }
        selectTab("inicio")
    else
        selectTab(m.sectionList[m.sectionIndex].key)
    end if
    startSearch()
    ' A Roku mede a abertura do canal ate aqui (console: AppLaunchComplete).
    if m.launchSignaled <> true
        m.launchSignaled = true
        m.top.signalBeacon("AppLaunchComplete")
        trackEvent("app_launch", activeLang())
        print "[registry] " + registryBytes().ToStr() + " de 16384 bytes"
    end if

    if m.task.warning <> "" then m.hintLabel.text = m.task.warning

    ' Numa secao, o foco vai para as categorias, com a aberta marcada: a
    ' lista de categorias e o mapa da secao. No Inicio, para a primeira linha.
    enterTab()

    applyLaunchArgs()
    autoStartLastChannel()
end sub

sub autoStartLastChannel()
    if m.autoStarted = true then return
    m.autoStarted = true
    args = m.top.launchArgs
    if args <> invalid and args.view <> invalid and args.view <> "" then return
    if not openLastChannelEnabled() then return
    saved = lastLiveChannel()
    if saved = invalid then return

    node = CreateObject("roSGNode", "ChannelContent")
    node.setFields({
        title: valueOrEmpty(saved.name),
        url: valueOrEmpty(saved.url),
        HDPOSTERURL: valueOrEmpty(saved.logo),
        groupName: valueOrEmpty(saved.group),
        sectionName: "canais",
        streamFormat: valueOrEmpty(saved.streamFormat),
        sourceId: valueOrEmpty(saved.source)
    })
    if node.streamFormat = "" then node.streamFormat = "hls"
    playDirectNode(node, -1)
end sub

' So na primeira carga: depois de trocar de servidor, o deep link ja foi usado.
sub applyLaunchArgs()
    args = m.top.launchArgs
    if args = invalid or m.launchApplied = true then return
    m.launchApplied = true
    handleDeepLink(args)
end sub

sub onInputArgs(event as Object)
    args = event.getData()
    if args = invalid then return
    if args.ptr <> invalid and args.ptr <> ""
        handlePointerInput(args)
        return
    end if
    handleDeepLink(args)
end sub

' Alerta de memoria (roAppMemoryMonitor / roDeviceInfoEvent): libera caches e
' categorias fora da tela para evitar encerramento pelo sistema em TVs de 512 MB.
sub onMemoryWarning(event as Object)
    info = event.getData()
    if info = invalid then return
    print "[mem] aviso de memoria: " + FormatJson(info)
    if m.view <> "search"
        m.searchTask = invalid
        m.indexInfo = invalid
    end if
    m.nowCache = {}
    m.vodMetaCache = {}
    m.seasonClones = {}
    curRow = invalid
    if m.view = "browse" then curRow = m.rawBrowseRow
    keep = []
    if m.loadedRows <> invalid
        for each row in m.loadedRows
            if curRow <> invalid and row.isSameNode(curRow)
                keep.Push(row)
            else
                unloadRow(row)
            end if
        end for
    end if
    m.loadedRows = keep
    if m.view <> "browse" then m.vodPreviewTimer.control = "stop"
end sub

' Entrada direta de ponteiro/mouse via roInputEvent (usada pelo simulador;
' hardware Roku real so envia teclas de controle remoto).
sub handlePointerInput(args as Object)
    cmd = args.ptr
    if m.introOverlay <> invalid and m.introOverlay.visible
        finishIntroSplash()
        return
    end if

    if cmd = "back"
        if m.aboutPanel.visible
            closeAboutPanel()
        else if m.pairPanel.visible
            closePhonePairing()
        else if m.letterPanel.visible
            closeLetterPicker()
        else if m.typePanel.visible
            closeTypePanel()
        else
            goHome()
        end if
        emitSimState()
        return
    end if

    if cmd = "tab"
        tabId = valueOrEmpty(args.id)
        if tabId = "inicio" or tabId = "canais" or tabId = "filmes" or tabId = "series" or tabId = "musica" or tabId = "buscar" or tabId = "ajustes"
            if m.aboutPanel.visible then closeAboutPanel()
            if m.pairPanel.visible then closePhonePairing()
            if m.view = "servers" then closeServers()
            selectTab(tabId)
            enterTab()
            emitSimState()
        end if
        return
    end if

    if cmd = "welcome"
        if not m.welcomePanel.visible or m.welcomeList.content = invalid then return
        idx = valueOrEmpty(args.index).ToInt()
        if idx >= 0 and idx < m.welcomeList.content.getChildCount()
            m.welcomeList.jumpToItem = idx
            m.welcomeList.setFocus(true)
            activateWelcomeIndex(idx)
        end if
        emitSimState()
        return
    end if

    if cmd = "setting"
        if m.view <> "settings" or m.settingsList.content = invalid then return
        idx = valueOrEmpty(args.index).ToInt()
        if idx >= 0 and idx < m.settingsList.content.getChildCount()
            m.settingsList.jumpToItem = idx
            m.settingsList.setFocus(true)
            activateSettingIndex(idx)
        end if
        emitSimState()
        return
    end if

    if cmd = "server"
        if m.view <> "servers" or m.serverList.content = invalid then return
        idx = valueOrEmpty(args.index).ToInt()
        if idx >= 0 and idx < m.serverList.content.getChildCount()
            m.serverList.jumpToItem = idx
            m.serverList.setFocus(true)
            activateServerIndex(idx)
        end if
        emitSimState()
        return
    end if

    if cmd = "nav"
        if m.view <> "browse" or m.navList.content = invalid then return
        idx = valueOrEmpty(args.index).ToInt()
        if idx >= 0 and idx < m.navList.content.getChildCount()
            navJumpTo(idx)
            m.navList.setFocus(true)
            action = m.navList.content.getChild(idx).id
            if action = "guia"
                openGuide()
            else if action = "adult:toggle"
                toggleAdult()
            else if action.Left(4) = "cat:"
                openCategory(action.Mid(4).ToInt())
                updateCount()
            end if
        end if
        emitSimState()
        return
    end if

    if cmd = "list"
        if m.view <> "browse" then return
        list = activeBrowseList()
        if list = invalid or list.content = invalid then return
        idx = valueOrEmpty(args.index).ToInt()
        if idx >= 0 and idx < list.content.getChildCount()
            m.currentItem = idx
            list.jumpToItem = idx
            list.setFocus(true)
            updateCount()
            updatePreview()
            activateCurrent()
        end if
        emitSimState()
        return
    end if

    if cmd = "watch"
        if m.view = "browse" and m.browseKind = "canais" then activateCurrent()
        emitSimState()
        return
    end if

    if cmd = "bar"
        if m.view <> "browse" or m.browseRoot = invalid then return
        barId = valueOrEmpty(args.id)
        if barId = "sort" and (m.browseKind = "filmes" or m.browseKind = "series")
            openSortDialog()
        else if barId = "filter" and (m.browseKind = "filmes" or m.browseKind = "series")
            openFilterDialog()
        else if barId = "view" and (m.browseKind = "filmes" or m.browseKind = "series")
            toggleViewMode()
        else if barId = "random"
            pickRandomTitle(true)
        else if barId = "fav"
            toggleFavoriteForCurrent()
            updateBrowseBar()
        end if
        emitSimState()
        return
    end if

    if cmd = "seriesfav"
        if m.view = "series"
            toggleSeriesFavorite()
            emitSimState()
        end if
        return
    end if

    if cmd = "scroll"
        target = valueOrEmpty(args.target)
        delta = valueOrEmpty(args.delta).ToInt()
        if delta = 0 then return
        if target = "nav" and m.view = "browse" and m.navList.content <> invalid
            count = m.navList.content.getChildCount()
            if count <= 0 then return
            if m.simNavTop = invalid then m.simNavTop = 0
            vis = 10
            newTop = m.simNavTop + delta
            if newTop < 0 then newTop = 0
            if count > vis and newTop > count - vis then newTop = count - vis
            if count <= vis then newTop = 0
            if newTop <> m.simNavTop
                m.simNavTop = newTop
                ' Move the scroll window without yanking focus away from the list.
                edge = newTop
                if delta > 0 then edge = newTop + vis - 1
                if edge >= count then edge = count - 1
                m.navClock.Mark()
                m.navLast = edge
                m.navList.jumpToItem = edge
                emitSimState()
            end if
        else if target = "list" and m.view = "browse"
            list = activeBrowseList()
            if list = invalid or list.content = invalid then return
            count = list.content.getChildCount()
            if count <= 0 then return
            cols = 1
            if list.subtype() = "MarkupGrid" then cols = list.numColumns
            rows = list.numRows
            totalRows = Int((count + cols - 1) / cols)
            newTop = m.viewTopRow + delta
            if newTop < 0 then newTop = 0
            if totalRows > rows and newTop > totalRows - rows then newTop = totalRows - rows
            if totalRows <= rows then newTop = 0
            if newTop <> m.viewTopRow
                m.viewTopRow = newTop
                edgeRow = newTop
                if delta > 0 then edgeRow = newTop + rows - 1
                edgeIdx = edgeRow * cols
                if edgeIdx >= count then edgeIdx = count - 1
                m.currentItem = edgeIdx
                list.jumpToItem = edgeIdx
                emitSimState()
            end if
        else if target = "settings" and m.view = "settings" and m.settingsList.content <> invalid
            count = m.settingsList.content.getChildCount()
            if count <= 0 then return
            if m.simSetTop = invalid then m.simSetTop = 0
            vis = 7
            newTop = m.simSetTop + delta
            if newTop < 0 then newTop = 0
            if count > vis and newTop > count - vis then newTop = count - vis
            if count <= vis then newTop = 0
            if newTop <> m.simSetTop
                m.simSetTop = newTop
                edge = newTop
                if delta > 0 then edge = newTop + vis - 1
                if edge >= count then edge = count - 1
                m.settingsList.jumpToItem = edge
                emitSimState()
            end if
        else if target = "tab"
            curIdx = tabIndexOf(m.tabId)
            nextIdx = curIdx + delta
            entries = tabEntries()
            if nextIdx >= 0 and nextIdx < entries.Count()
                selectTab(entries[nextIdx].id)
                emitSimState()
            end if
        end if
    end if
end sub

sub handleDeepLink(args as Object)
    ' Roku Channel Store certification: contentId + mediaType deep linking.
    if args.contentId <> invalid and args.contentId <> ""
        playPublicDemoStream(args.contentId)
        return
    end if

    view = args.view
    if view = "servers"
        hideWelcome()
        selectTab("ajustes")
        openServers()
    else if view = "about"
        openAboutPanel()
    else if view = "pair"
        openPhonePairing()
    else if view = "inicio" or view = "canais" or view = "filmes" or view = "series" or view = "musica" or view = "ajustes" or view = "buscar"
        hideWelcome()
        selectTab(view)
        enterTab()
    else if view = "guia"
        hideWelcome()
        selectTab("canais")
        openGuide()
    else if view = "ambiente"
        hideWelcome()
        selectTab("ajustes")
        openAmbient()
    else if view = "fotos"
        hideWelcome()
        selectTab("ajustes")
        openPhotos()
    end if
end sub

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
        m.hintLabel.text = "OK abre  ·  Voltar: abas"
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
        m.statusLabel.text = "Nada assistido ainda" + Chr(10) + "O que você assistir aparece aqui, para continuar de onde parou."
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
    row = addHomeRow(root, "Continuar assistindo", progress, "continueRow", favSet)
    if row <> invalid
        for index = 0 to row.getChildCount() - 1
            entry = progress[index]
            if entry.duration > 0 then row.getChild(index).progressPct = entry.position / entry.duration
        end for
    end if
    addHomeRow(root, "Canais favoritos", homeEntries(favorites, true, invalid), "canaisFavoritos", favSet)
    addHomeRow(root, "Filmes e séries favoritos", homeEntries(favorites, false, invalid), "favoritos", favSet)
    addHomeRow(root, "Canais recentes", homeEntries(recents, true, invalid), "canaisRecentes", favSet)
    ' O que ja esta em Continuar nao se repete aqui.
    addHomeRow(root, "Vistos recentemente", homeEntries(recents, false, shown), "recentes", favSet)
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
            heights.Push(176)
        else
            sizes.Push([160, 256])
            heights.Push(286)
        end if
    end for
    m.rowList.translation = [48, 96]
    m.rowList.showRowLabel = [true]
    m.rowList.rowItemSize = sizes
    m.rowList.rowHeights = heights
    m.rowList.itemSize = [1184, 286]
    m.rowList.numRows = 2
end sub

' ---------------------------------------------------------------- ajustes

function settingsEntries() as Object
    entries = [
        { id: "servidores", title: loc("set_servers"), detail: loc("set_servers_d") },
        { id: "parear", title: loc("welcome_pair"), detail: loc("welcome_pair_d") },
        { id: "recarregar", title: loc("set_reload"), detail: loc("set_reload_d") },
        { id: "guia", title: loc("set_guide"), detail: loc("set_guide_d") }
    ]

    timerDetail = loc("set_timer_off")
    if m.sleepMinutes > 0 then timerDetail = loc1("set_timer_on", m.sleepMinutes.ToStr())
    entries.Push({ id: "temporizador", title: loc("set_timer"), detail: timerDetail })

    lastDetail = loc("set_last_off")
    if openLastChannelEnabled() then lastDetail = loc("set_last_on")
    entries.Push({ id: "ultimocanal", title: loc("set_last"), detail: lastDetail })

    parDetail = loc("set_parental_locked")
    if m.adultUnlocked then parDetail = loc("set_parental_open")
    entries.Push({ id: "parental", title: loc("set_parental"), detail: parDetail })

    tmdbDetail = loc("set_tmdb_off")
    if prefRead("tmdbToken", "") <> "" or (m.config <> invalid and m.config.tmdbEnabled = true) then tmdbDetail = loc("set_tmdb_set")
    entries.Push({ id: "tmdb", title: loc("set_tmdb"), detail: tmdbDetail })

    entries.Push({ id: "idioma", title: loc("set_lang"), detail: loc1("set_lang_d", langDisplayName(activeLang())) })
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
    else if action = "parental"
        openParentalControl()
    else if action = "tmdb"
        openTmdbDialog()
    else if action = "idioma"
        openLanguagePicker(false)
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

' Volta para os Ajustes com o foco no cartao de onde se saiu.
sub backToSettings(id as String)
    selectTab("ajustes")
    content = m.settingsList.content
    for index = 0 to content.getChildCount() - 1
        if content.getChild(index).id = id then m.settingsList.jumpToItem = index
    end for
    enterTab()
end sub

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
        m.statusLabel.text = "Nenhuma categoria de rádio ou música nesta lista."
        return
    end if
    applyBrowseViewMode()
    openCategory(firstCategoryIndex())
end sub

' Coluna recortada (aba Musica): a linha entra? Sem recorte, todas.
function navAccepts(row as Object) as Boolean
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
    ' Na aba Musica nao: radio nao tem grade de programacao.
    if activeSectionKey() = "canais" and m.navFilter = ""
        guide = content.CreateChild("ContentNode")
        guide.id = "guia"
        guide.title = "Guia"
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
        if m.adultUnlocked then entry.title = "Bloquear adultos +18" else entry.title = "Adultos +18 (bloqueado)"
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
            m.countLabel.text = "Mostrando " + first.ToStr() + "–" + last.ToStr() + " de " + total.ToStr()
            emitSimState()
            return
        end if
        if m.navMode = "categories" and m.navList.isInFocusChain()
            ' So as categorias da coluna: sem o Guia do topo nem o Adultos do
            ' fim, e na aba Musica so as do recorte.
            index = navPosition() - m.navHead
            count = m.navOrder.Count()
            if index >= 0 and index < count
                m.countLabel.text = "Categoria " + (index + 1).ToStr() + " de " + count.ToStr()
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
    m.letterTitle.text = "Ir para a letra"
    if target = "list" then m.letterTitle.text = "Títulos pela letra"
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
            end if
        end if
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
        m.hintLabel.text = "Não coube: a TV guarda 16 KB por app."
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
    else if action = "surprise"
        pickRandomTitle(true)
    else if action = "toggleView"
        toggleViewMode()
    else if action = "filter"
        openFilterDialog()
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

' ------------------------------------------------------------- servidores

' Aberta pelos Ajustes; Voltar volta para eles.
sub openServers()
    stopPreview()
    m.view = "servers"
    m.settingsList.visible = false
    m.rowList.visible = false
    m.channelList.visible = false
    m.posterGrid.visible = false
    m.previewPanel.visible = false
    m.vodPreviewPanel.visible = false
    m.vodPreviewTimer.control = "stop"
    m.heroPoster.visible = false
    m.browseBar.visible = false
    m.statusLabel.text = ""
    m.serverPanel.visible = true
    updateSkeleton()

    setChromeVisible(true)
    m.breadcrumb.text = "SERVIDORES"
    m.countLabel.text = ""
    m.hintLabel.text = "OK usa só este  ·  * mais opções  ·  Voltar: Ajustes"

    refreshServerList()
    m.serverList.setFocus(true)
    fetchAccounts()
end sub

function dialogPalette() as Object
    palette = CreateObject("roSGNode", "RSGPalette")
    palette.colors = {
        DialogBackgroundColor: "0x161618F5",
        DialogItemColor: "0x1C1C1EFF",
        DialogTextColor: "0xF2F2F7FF",
        DialogSecondaryTextColor: "0xAEAEB2FF",
        DialogFocusColor: "0xF2F2F7FF",
        DialogFocusItemColor: "0x000000FF",
        DialogSecondaryItemColor: "0x2C2C2EFF",
        DialogInputFieldColor: "0x000000FF",
        DialogKeyboardColor: "0x1C1C1EFF",
        DialogFootprintColor: "0xFFFFFF33"
    }
    return palette
end function

sub onServerFocused()
    updateServerCard()
end sub

' Preenche o cartao da direita para a linha em foco.
sub updateServerCard()
    content = m.serverList.content
    if content = invalid or m.config = invalid then return
    item = content.getChild(m.serverList.itemFocused)
    if item = invalid then return

    if item.action = "add"
        fillCard("muted", "Novo servidor", "Xtream ou lista M3U", "Uma pergunta por vez", "", "OK  começa o cadastro")
        return
    end if

    if item.action = "combine"
        state = "Desligado"
        if item.active then state = "Ligado"
        fillCard("muted", "Combinar catálogos: " + state, "Todos numa grade só", "Cada conta abre a sua própria conexão", "", "OK  liga ou desliga")
        return
    end if

    source = findSource(item.sourceId)
    if source = invalid then return

    keys = "OK  usar só este" + chr(10) + "*  editar, desligar ou remover"

    if source.mode <> "xtream"
        fillCard("muted", "Lista M3U", "Sem validade informada", "A lista não informa", "", keys)
        return
    end if

    account = m.accounts[source.id]
    if account = invalid
        fillCard("muted", "Verificando...", "", "", "", keys)
        return
    end if

    if not account.reachable
        fillCard("alert", "Offline", "Sem resposta do servidor", "", "", keys)
        return
    end if

    level = "ok"
    if account.latencyMs >= m.config.badLatencyMs
        level = "alert"
    else if account.latencyMs >= m.config.slowLatencyMs
        level = "warn"
    end if
    statusText = "Online  ·  " + Str(account.latencyMs).Trim() + " ms"

    screens = ""
    if account.maxConnections = "1"
        screens = "1 tela simultânea"
    else if account.maxConnections <> ""
        screens = account.maxConnections + " telas simultâneas"
    end if

    expiry = expiryInfo(account.expDate, m.config)
    fillCard(level, statusText, expiry.text, expiry.date, screens, keys, expiry.level)
end sub

' level: "ok" | "warn" | "alert" | "muted". O selo de validade tem o proprio
' nivel, independente do estado da conexao.
sub fillCard(level as String, status as String, expiry as String, expiryDate as String, screens as String, keys as String, expiryLevel = "muted" as String)
    m.srvDot.color = levelColor(level)
    m.srvStatus.text = status

    m.srvExpiry.text = expiry
    m.srvExpiryDate.text = expiryDate
    m.srvExpiryEdge.color = levelColor(expiryLevel)
    m.srvExpiryBox.visible = (expiry <> "")

    m.srvScreens.text = screens
    m.srvScreensBox.visible = (screens <> "")

    m.srvKeys.text = keys
end sub

function levelColor(level as String) as String
    if level = "ok" then return "0x30D158FF"
    if level = "warn" then return "0xF5B342FF"
    if level = "alert" then return "0xF0605DFF"
    return "0x8E8E93FF"
end function

' Dias ate vencer, com nivel de cor pelos limites do config.
function expiryInfo(expDate as Integer, config as Object) as Object
    if expDate <= 0 then return { text: "Sem data de validade", date: "", level: "muted" }

    now = CreateObject("roDateTime").AsSeconds()
    days = Int((expDate - now) / 86400)
    date = dateOf(expDate)

    if days < 0 then return { text: "Venceu há " + Str(-days).Trim() + " dias", date: date, level: "alert" }
    if days = 0 then return { text: "Vence hoje", date: date, level: "alert" }

    level = "ok"
    if days <= config.expiryAlertDays
        level = "alert"
    else if days <= config.expiryWarnDays
        level = "warn"
    end if

    noun = " dias"
    if days = 1 then noun = " dia"
    return { text: "Vence em " + Str(days).Trim() + noun, date: date, level: level }
end function

' Sai sem ter mudado nada: volta para a secao que estava aberta.
sub closeServers()
    m.serverPanel.visible = false
    backToSettings("servidores")
end sub

sub refreshServerList()
    focused = m.serverList.itemFocused
    list = sourceList()
    content = CreateObject("roSGNode", "ContentNode")

    ' Liga/desliga de verdade, em vez de uma explicacao: so faz sentido com
    ' mais de um servidor.
    if list.Count() > 1
        combine = content.CreateChild("ServerContent")
        combine.action = "combine"
        combine.title = "Combinar catálogos"
        combine.description = "Os canais de todos os servidores numa grade só"
        combine.active = allSourcesEnabled(list)
        if combine.active
            combine.badge = "LIGADO"
        else
            combine.badge = "DESLIGADO"
        end if
    end if

    for each source in list
        item = content.CreateChild("ServerContent")
        item.action = "source"
        item.sourceId = source.id
        item.title = source.name
        item.description = serverDetail(source)
        item.active = source.enabled
        if source.enabled then item.badge = "EM USO"
    end for

    pairRow = content.CreateChild("ServerContent")
    pairRow.action = "pair"
    pairRow.title = loc("welcome_pair")
    pairRow.description = loc("welcome_pair_d")

    add = content.CreateChild("ServerContent")
    add.action = "add"
    add.title = loc("welcome_add")
    add.description = "Xtream / M3U"

    m.serverList.content = content
    if focused >= 0 and focused < content.getChildCount() then m.serverList.jumpToItem = focused
    updateServerCard()
end sub

' Nunca mostra senha, e de URL de M3U so o host: a query da URL costuma
' carregar usuario e senha.
function serverDetail(source as Object) as String
    parts = []
    if source.mode = "xtream"
        parts.Push("Xtream · " + shortHost(source.host))
        account = accountText(m.accounts[source.id])
        if account <> "" then parts.Push(account)
    else
        parts.Push("Lista M3U · " + shortHost(source.url))
    end if
    return joinParts(parts, "  ·  ")
end function

function shortHost(url as String) as String
    out = url
    if out.Left(7) = "http://" then out = out.Mid(7)
    if out.Left(8) = "https://" then out = out.Mid(8)
    slash = out.Instr("/")
    if slash > 0 then out = out.Left(slash)
    return out
end function

function accountText(account as Dynamic) as String
    if account = invalid then return ""
    parts = []
    if account.status <> "" and account.status <> "Active" then parts.Push("conta " + LCase(account.status))
    if account.expDate > 0 then parts.Push("vence " + dateOf(account.expDate))
    if account.maxConnections = "1"
        parts.Push("1 tela")
    else if account.maxConnections <> ""
        parts.Push(account.maxConnections + " telas")
    end if
    return joinParts(parts, "  ·  ")
end function

function dateOf(seconds as Integer) as String
    moment = CreateObject("roDateTime")
    moment.FromSeconds(seconds)
    moment.ToLocalTime()
    day = Right("0" + Str(moment.GetDayOfMonth()).Trim(), 2)
    month = Right("0" + Str(moment.GetMonth()).Trim(), 2)
    return day + "/" + month + "/" + Str(moment.GetYear()).Trim()
end function

function joinParts(parts as Object, separator as String) as String
    out = ""
    for each part in parts
        if out <> "" then out = out + separator
        out = out + part
    end for
    return out
end function

' Validade e telas de cada conta Xtream, em paralelo; a lista atualiza
' conforme as respostas chegam.
sub fetchAccounts()
    m.accountTasks = []
    for each source in sourceList()
        if source.mode = "xtream"
            task = CreateObject("roSGNode", "CategoryTask")
            task.mode = "account"
            task.sourceId = source.id
            task.observeField("status", "onAccountStatus")
            m.accountTasks.Push(task)
            task.control = "RUN"
        end if
    end for
end sub

sub onAccountStatus(event as Object)
    if event.getData() <> "ok" then return
    task = event.getRoSGNode()
    m.accounts[task.sourceId] = task.account
    if m.view = "servers" then refreshServerList()
end sub

sub onServerSelected(event as Object)
    activateServerIndex(event.getData())
end sub

sub activateServerIndex(idx as Integer)
    item = m.serverList.content.getChild(idx)
    if item = invalid then return

    if item.action = "pair"
        openPhonePairing()
    else if item.action = "add"
        startServerWizard(invalid)
    else if item.action = "combine"
        ' Desligar a combinacao deixa em uso o primeiro servidor da lista.
        if item.active
            soloSource(sourceList()[0].id)
        else
            setAllSources(true)
        end if
        applySourceChange()
    else
        soloSource(item.sourceId)
        applySourceChange()
    end if
end sub

' Servidor mudou: recarrega do zero. Xtream busca as categorias de novo, o
' que e rapido; nada do servidor antigo fica na memoria.
sub applySourceChange()
    m.serverPanel.visible = false
    m.view = "browse"
    m.loadedRows = []
    m.loadedItems = 0
    m.categoryJobs = {}
    loadPlaylist(true)
end sub

sub openServerOptions()
    item = m.serverList.content.getChild(m.serverList.itemFocused)
    if item = invalid or item.action <> "source" then return

    source = findSource(item.sourceId)
    if source = invalid then return

    toggle = "Juntar com os outros"
    if source.enabled then toggle = "Desligar este"

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = source.name
    dialog.message = [serverDetail(source)]
    dialog.buttons = ["Editar", toggle, "Remover", "Cancelar"]
    dialog.observeField("buttonSelected", "onServerOption")
    m.optionsFor = source.id
    m.top.dialog = dialog
end sub

sub onServerOption(event as Object)
    choice = event.getData()
    closeDialog()

    source = findSource(m.optionsFor)
    if source = invalid then return

    if choice = 0
        startServerWizard(source)
    else if choice = 1
        toggleSource(source.id)
        applySourceChange()
    else if choice = 2
        confirmRemove(source)
    end if
end sub

sub confirmRemove(source as Object)
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Remover " + source.name + "?"
    dialog.message = ["O servidor e a senha dele saem desta TV. Para voltar, cadastre de novo."]
    dialog.buttons = ["Remover", "Cancelar"]
    dialog.observeField("buttonSelected", "onRemoveConfirmed")
    m.removeFor = source.id
    m.top.dialog = dialog
end sub

sub onRemoveConfirmed(event as Object)
    choice = event.getData()
    closeDialog()
    if choice <> 0 then return

    ' Apagar o servidor apaga o que ele deixou: cache, indice da busca e os
    ' favoritos, recentes e progresso que apontam para ele (numa Task: o
    ' cachefs so se lista e apaga fora da thread da tela).
    prefix = ""
    for each source in sourceList()
        if source.id = m.removeFor and source.mode = "xtream"
            prefix = source.host
            if prefix.Right(1) <> "/" then prefix = prefix + "/"
        end if
    end for
    purge = CreateObject("roSGNode", "CategoryTask")
    purge.mode = "purge"
    purge.sourceId = m.removeFor
    purge.purgePrefix = prefix
    m.purgeTask = purge
    purge.control = "RUN"

    removeSource(m.removeFor)
    m.accounts.Delete(m.removeFor)
    applySourceChange()
end sub

' Assistente: uma pergunta por vez. Digitar com o controle ja e lento, e um
' formulario com cinco campos na tela so confunde.
sub startServerWizard(existing as Dynamic)
    if existing = invalid
        m.draft = newSource("", "xtream")
        m.draftIsNew = true
    else
        m.draft = existing
        m.draftIsNew = false
    end if

    ' Dois cartoes grandes, no lugar de um dialogo de texto: o tipo e a
    ' primeira decisao e a que mais confunde quem nunca configurou IPTV.
    cards = CreateObject("roSGNode", "ContentNode")
    xtream = cards.CreateChild("ContentNode")
    xtream.title = "Xtream"
    xtream.description = "Servidor, usuário e senha, como no IPTV Smarters"
    xtream.HDPOSTERURL = "pkg:/images/icon_servidores.png"
    m3u = cards.CreateChild("ContentNode")
    m3u.title = "Lista M3U"
    m3u.description = "Um link pronto para a lista, de qualquer lugar"
    m3u.HDPOSTERURL = "pkg:/images/icon_lista.png"
    m.typeGrid.content = cards
    if m.draft.mode = "m3u" then m.typeGrid.jumpToItem = 1 else m.typeGrid.jumpToItem = 0
    m.typePanel.visible = true
    m.typeGrid.setFocus(true)
end sub

sub closeTypePanel()
    m.typePanel.visible = false
    m.serverList.setFocus(true)
end sub

sub onServerTypeCard(event as Object)
    choice = event.getData()
    m.typePanel.visible = false
    m.serverList.setFocus(true)
    chooseServerType(choice)
end sub

sub chooseServerType(choice as Integer)
    if choice = 0
        m.draft.mode = "xtream"
        m.wizardSteps = ["host", "user", "pass", "name"]
    else if choice = 1
        m.draft.mode = "m3u"
        m.wizardSteps = ["url", "epgUrl", "name"]
    else
        return
    end if

    m.wizardIndex = 0
    askNextField()
end sub

function wizardLabels() as Object
    return {
        host: "Endereço do servidor (ex.: http://servidor.com:8080)",
        user: "Usuário",
        pass: "Senha",
        url: "Link da lista M3U",
        epgUrl: loc("wiz_epg"),
        name: "Nome para este servidor"
    }
end function

sub askNextField()
    if m.wizardIndex >= m.wizardSteps.Count()
        saveDraft()
        return
    end if

    field = m.wizardSteps[m.wizardIndex]
    value = m.draft[field]
    if value = invalid then value = ""
    if field = "host" and value = "" then value = "http://"
    if field = "name" and value = "" then value = defaultServerName(m.draft)

    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = wizardLabels()[field]
    dialog.text = value
    ' Mascara a senha na tela: a TV pode estar sendo vista por outros.
    if field = "pass" then dialog.keyboardDomain = "password"
    dialog.buttons = ["OK", "Cancelar"]
    dialog.observeField("buttonSelected", "onWizardField")
    m.fieldDialog = dialog
    m.top.dialog = dialog
end sub

sub onWizardField(event as Object)
    choice = event.getData()
    text = m.fieldDialog.text
    closeDialog()

    ' Cancelar em qualquer passo descarta o rascunho inteiro.
    if choice <> 0 then return

    m.draft[m.wizardSteps[m.wizardIndex]] = text.Trim()
    m.wizardIndex = m.wizardIndex + 1
    askNextField()
end sub

function defaultServerName(draft as Object) as String
    if draft.mode = "xtream" then return shortHost(draft.host)
    return shortHost(draft.url)
end function

sub saveDraft()
    draft = m.draft

    if draft.mode = "xtream"
        if draft.host = "" or draft.host = "http://" or draft.user = ""
            showNotice("Faltou o endereço ou o usuário. Nada foi salvo.")
            return
        end if
        if draft.host.Left(4) <> "http" then draft.host = "http://" + draft.host
    else if draft.url.Left(4) <> "http"
        showNotice("O link da lista precisa começar com http:// ou https://. Nada foi salvo.")
        return
    end if

    if draft.name = "" then draft.name = defaultServerName(draft)
    draft.enabled = true
    upsertSource(draft)

    ' Servidor novo entra em uso sozinho: quem acabou de cadastrar quer ver.
    ' Editar nao mexe em quais estao ligados.
    if m.draftIsNew then soloSource(draft.id)
    applySourceChange()
end sub

sub showNotice(text as String)
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Servidores"
    dialog.message = [text]
    dialog.buttons = ["OK"]
    dialog.observeField("buttonSelected", "onNoticeClosed")
    m.top.dialog = dialog
end sub

sub onNoticeClosed()
    closeDialog()
end sub

sub closeDialog()
    if m.top.dialog <> invalid then m.top.dialog.close = true
end sub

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
    m.hintLabel.text = "OK escolhe  ·  * favorita  ·  Voltar sai"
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
        addMovieAction(content, "resume", "Continuar de " + timeOf(entry.position))
        addMovieAction(content, "restart", "Do começo")
    else
        addMovieAction(content, "play", "Assistir")
    end if
    if item.favorite = true
        addMovieAction(content, "favorite", loc("opt_fav_rem"))
    else
        addMovieAction(content, "favorite", loc("opt_fav_add"))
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

' ----------------------------------------------------------------- fotos

' Modo Fotos (PhotoMode): tela cheia por cima de tudo, com o foco nele.
' A previa para antes, porque o Roku decodifica um video por vez e as fotos
' tambem precisam da memoria.
sub openPhotos()
    stopPreview()
    keepAwake(true)
    m.photoMode.visible = true
    m.photoMode.active = true
    m.photoMode.setFocus(true)
end sub

sub onPhotosClosed()
    m.photoMode.active = false
    m.photoMode.visible = false
    keepAwake(false)
    backToSettings("fotos")
end sub

' O mesmo modo Ambiente do protetor de tela, aberto pelo menu: para ver sem
' esperar a TV ficar ociosa.
sub openAmbient()
    stopPreview()
    keepAwake(true)
    m.ambientMode.visible = true
    m.ambientMode.active = true
    m.ambientMode.setFocus(true)
end sub

sub onAmbientClosed()
    m.ambientMode.active = false
    m.ambientMode.visible = false
    keepAwake(false)
    backToSettings("ambiente")
end sub

' A Roku liga o descanso de tela por ociosidade sempre que nao ha video
' tocando, e nao da API para um canal desligar isso. Com Fotos ou Ambiente
' abertos, toca em loop um video preto de 2 s (2,4 KB, do pacote, sem rede),
' invisivel e mudo: a Roku ve reproducao e nao entra no descanso, e a foto,
' o relogio e as frases continuam por cima trocando normalmente. Contra marca
' na tela, o bloco do relogio ja troca de canto a cada frase.
sub keepAwake(on as Boolean)
    if not on
        if m.videoMode <> "awake" then return
        m.video.control = "stop"
        m.video.content = invalid
        m.video.loop = false
        m.videoMode = "off"
        return
    end if

    content = CreateObject("roSGNode", "ContentNode")
    content.url = "pkg:/content/acordado.mp4"
    content.streamFormat = "mp4"
    m.videoMode = "awake"
    m.video.visible = false
    m.video.mute = true
    m.video.loop = true
    m.video.content = content
    m.video.control = "play"
end sub

' -------------------------------------------------------- conteudo adulto

' Categoria adulta pelo nome, com as palavras do config (adultKeywords).
function isAdultName(name as Dynamic) as Boolean
    if name = invalid or m.config = invalid or m.config.adultKeywords = invalid then return false
    text = normalizeText(name)
    for each word in m.config.adultKeywords
        if text.Instr(LCase(word)) >= 0 then return true
    end for
    return false
end function

' Separa as categorias adultas de cada secao e, bloqueado, tira da arvore.
' Fora dela, somem da barra lateral, da busca, de Grupos e da contagem sem
' filtro espalhado por cada tela.
sub collectAdultRows()
    m.adultRows = {}
    for each key in m.sectionRoots
        root = m.sectionRoots[key]
        found = []
        if root <> invalid
            for index = 0 to root.getChildCount() - 1
                row = root.getChild(index)
                if isAdultName(row.title) then found.Push(row)
            end for
            if not m.adultUnlocked
                for each row in found
                    root.removeChild(row)
                end for
            end if
        end if
        m.adultRows[key] = found
    end for
end sub

sub toggleAdult()
    if m.adultUnlocked
        setAdultVisible(false)
    else if storeRead("adultPin") = ""
        askPin("Crie um PIN para o conteúdo adulto (4 dígitos ou mais)", "create")
    else
        waitSec = pinLockRemaining()
        if waitSec > 0
            showSimpleMessage("Conteúdo adulto bloqueado", "Muitas tentativas erradas. Aguarde " + waitSec.ToStr() + " s.")
            return
        end if
        askPin("PIN do conteúdo adulto", "check")
    end if
end sub

' Teclado mascarado, o mesmo da senha do servidor: quem esta na sala nao ve
' o PIN.
sub askPin(title as String, stage as String)
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = title
    dialog.keyboardDomain = "password"
    dialog.buttons = ["OK", "Cancelar"]
    dialog.observeField("buttonSelected", "onPinEntered")
    m.pinStage = stage
    m.fieldDialog = dialog
    m.top.dialog = dialog
end sub

sub onPinEntered(event as Object)
    choice = event.getData()
    pin = m.fieldDialog.text.Trim()
    closeDialog()
    if choice <> 0 then return

    if m.pinStage = "create"
        if pin.Len() < 4
            askPin("O PIN precisa de 4 dígitos ou mais", "create")
            return
        end if
        m.pinDraft = pin
        askPin("Repita o PIN", "confirm")
    else if m.pinStage = "confirm"
        if pin <> m.pinDraft
            askPin("Os dois não bateram. Crie o PIN de novo", "create")
            return
        end if
        salt = Rnd(2147483647).ToStr()
        storeWrite("adultPinSalt", salt)
        storeWrite("adultPin", pinHash(salt, pin))
        setAdultVisible(true)
    else
        if pinHash(storeRead("adultPinSalt"), pin) <> storeRead("adultPin")
            lockSec = recordPinFailure()
            if lockSec > 0
                showSimpleMessage("Conteúdo adulto bloqueado", "3 erros seguidos. Tente de novo em " + lockSec.ToStr() + " s.")
            else
                askPin("PIN errado. Tente de novo", "check")
            end if
            return
        end if
        clearPinFailures()
        setAdultVisible(true)
    end if
end sub

' FNV-1a de 32 bits sobre sal e PIN. Nao e cofre: so evita o PIN em claro
' no registry. BrightScript puro, sem objeto de criptografia, para nao
' arriscar um componente que a Roku proiba na thread de render.
function pinHash(salt as String, pin as String) as String
    h = 2166136261&
    text = salt + ":" + pin
    for index = 0 to text.Len() - 1
        c = Asc(text.Mid(index, 1))
        h = (h Or c) And Not (h And c)
        h = (h * 16777619&) And &hFFFFFFFF&
    end for
    return h.ToStr()
end function

sub setAdultVisible(visible as Boolean)
    m.adultUnlocked = visible
    for each key in m.adultRows
        root = m.sectionRoots[key]
        if root <> invalid
            for each row in m.adultRows[key]
                if visible then root.appendChild(row) else root.removeChild(row)
            end for
        end if
    end for

    ' A categoria aberta pode ter acabado de sumir; desbloqueado, ja abre a
    ' primeira adulta da secao.
    stopPreview()
    m.countLabel.text = summaryText()
    showCategoryNav()
    target = firstCategoryIndex()
    rows = m.adultRows[activeSectionKey()]
    if visible and rows <> invalid and rows.Count() > 0
        for index = 0 to m.browseRoot.getChildCount() - 1
            if m.browseRoot.getChild(index).isSameNode(rows[0]) then target = index
        end for
    end if
    openCategory(target)
    navJumpTo(catNavIndex(target))
    m.navList.setFocus(true)
end sub

' --------------------------------------------------------- previa e EPG

sub updatePreview()
    if m.view <> "browse" or m.browseKind <> "canais" then return

    clearEpg()
    m.epgTimer.control = "stop"
    m.previewHint.color = "0x8E8E93FF"
    m.previewHint.text = loc("ok_watch")

    item = currentNode()
    if item = invalid or item.url = invalid or item.url = ""
        m.previewName.text = ""
        m.previewMeta.text = ""
        m.previewLogo.visible = false
        stopPreview()
        return
    end if

    schedulePreview()

    ' O logo grande so entra quando o foco para (onEpgTimer): com a tecla
    ' segurada, um download por canal disputava a rede da casa.
    m.previewLogo.visible = false

    container = currentContainer()
    m.previewName.text = titleCase(item.title)
    m.previewMeta.text = displayCategory(container.title) + "  ·  " + Str(m.currentItem + 1).Trim() + " de " + Str(container.getChildCount()).Trim()

    ' Espera o foco parar antes de pedir EPG: passar o direcional pela lista
    ' nao pode virar uma requisicao por canal.
    m.epgTimer.control = "start"
end sub

sub clearEpg()
    m.epgNow.text = ""
    m.epgTime.text = ""
    m.epgDesc.text = ""
    m.epgNext.text = ""
    m.epgProgress.width = 0
end sub

sub tickClock()
    nowText = clockOf(CreateObject("roDateTime").AsSeconds())
    m.clock.text = nowText
    if m.radioDimClock <> invalid then m.radioDimClock.text = nowText
    kind = m.deviceInfo.GetConnectionType()
    if kind = "WiFiConnection"
        m.netLabel.text = loc("net_wifi")
    else if kind = "WiredConnection"
        m.netLabel.text = loc("net_wired")
    else
        m.netLabel.text = loc("net_none")
    end if
end sub

' Duas fontes de EPG: Xtream (get_short_epg pelo streamId) e lista M3U com
' indice fatiado (fatia pelo tvg-id). Sem nenhuma das duas, o canal nao tem
' guia - e isso e o normal, nao erro: no agregador, 85% dos canais estao assim.
sub onEpgTimer()
    requestNowWindow()
    item = currentNode()
    if item = invalid then return

    ' Logo do canal na caixa da previa, ate o video tocar de fato.
    if m.videoMode <> "preview" or m.previewUrl <> item.url or not m.video.visible
        logo = posterOf(item)
        m.previewLogo.uri = logo
        m.previewLogo.visible = (logo <> "")
    end if

    ' O lote do "Agora" ja traz a programacao do canal em foco: sem pedido
    ' proprio quando ela esta guardada, ou quando o lote que acabou de sair a
    ' inclui (onEpgReply desenha quando chegar).
    key = epgKeyOf(item)
    m.epgAwaitKey = ""
    cached = invalid
    if key <> "" then cached = m.nowCache[key]
    if cached <> invalid and cached.until > CreateObject("roDateTime").AsSeconds()
        renderEpg(cached.listings)
        return
    end if
    hasGuide = (item.streamId <> invalid and item.streamId <> "") or epgSliceFor(item) <> ""
    if key = "" or not hasGuide
        m.epgNow.text = "Sem programação para este canal"
        return
    end if
    ' O canal esta no lote que saiu ou no que espera a vez (requestNowWindow,
    ' logo acima, ja o pediu): onEpgReply desenha quando chegar.
    m.epgAwaitKey = key
    m.epgNow.text = "Carregando programação..."
end sub

' A chave que identifica o pedido de EPG: streamId no Xtream, tvg-id na M3U.
function epgKeyOf(item as Object) as String
    if item.streamId <> invalid and item.streamId <> "" then return item.streamId
    if item.epgId <> invalid then return item.epgId
    return ""
end function

function epgSliceFor(item as Object) as String
    if item.epgId = invalid or item.epgId = "" then return ""
    index = m.epgIndexes[item.sourceId]
    if index = invalid then return ""
    url = index[item.epgId]
    if url = invalid then return ""
    return url
end function

' Um indice por servidor M3U com EPG fatiado. 31 KB, buscado uma vez por carga.
sub fetchEpgIndexes(sources as Dynamic)
    m.epgIndexTasks = []
    if sources = invalid then return
    for each entry in sources
        task = CreateObject("roSGNode", "CategoryTask")
        task.mode = "epgindex"
        task.sourceId = entry.sourceId
        task.epgUrl = entry.epgUrl
        task.observeField("status", "onEpgIndexStatus")
        m.epgIndexTasks.Push(task)
        task.control = "RUN"
    end for
end sub

sub onEpgIndexStatus(event as Object)
    if event.getData() <> "ok" then return
    task = event.getRoSGNode()
    m.epgIndexes[task.sourceId] = task.epgIndex
    ' O canal em foco pode ter chegado antes do indice: pede o EPG de novo.
    if m.view = "browse" and m.browseKind = "canais" then updatePreview()
end sub

' Programa no ar, faixa de horario, progresso, sinopse e os dois proximos.
sub renderEpg(listings as Object)
    if listings.Count() = 0
        m.epgNow.text = "Sem programação para este canal"
        return
    end if
    now = CreateObject("roDateTime").AsSeconds()
    upcoming = []
    current = invalid
    for each entry in listings
        if entry.startAt <= now and now < entry.endAt
            current = entry
        else if entry.startAt > now and upcoming.Count() < 2
            upcoming.Push(clockOf(entry.startAt) + "   " + entry.title)
        end if
    end for

    if current = invalid
        m.epgNow.text = "Sem programa no ar agora"
    else
        m.epgNow.text = "AGORA   " + current.title
        m.epgTime.text = clockOf(current.startAt) + " – " + clockOf(current.endAt)
        m.epgDesc.text = current.description
        span = current.endAt - current.startAt
        if span > 0 then m.epgProgress.width = Int(584 * (now - current.startAt) / span)
    end if
    m.epgNext.text = joinLines(upcoming)
end sub

function clockOf(seconds as Integer) as String
    if m.clockDt = invalid then m.clockDt = CreateObject("roDateTime")
    m.clockDt.FromSeconds(seconds)
    m.clockDt.ToLocalTime()
    return Right("0" + m.clockDt.GetHours().ToStr(), 2) + ":" + Right("0" + m.clockDt.GetMinutes().ToStr(), 2)
end function

function joinLines(lines as Object) as String
    out = ""
    for each line in lines
        if out <> "" then out = out + chr(10)
        out = out + line
    end for
    return out
end function

' ------------------------------------------------------------ agora e guia

' "Agora" embaixo do nome de cada canal visivel. Pede so a janela em volta do
' foco, um lote por vez, e guarda por canal ate o programa no ar acabar:
' rolar de volta nao pede de novo.
sub requestNowWindow()
    if m.view <> "browse" or m.browseKind <> "canais" then return
    requestEpgFor(m.channelList.content, m.currentItem - 2, m.currentItem + 9, 4)
end sub

sub requestEpgFor(content as Dynamic, first as Integer, last as Integer, limit as Integer)
    if content = invalid then return
    if first < 0 then first = 0
    if last > content.getChildCount() - 1 then last = content.getChildCount() - 1
    applyNow(content, first, last)
    if m.nowBusy = true
        m.nowPending = { content: content, first: first, last: last, limit: limit }
        return
    end if

    now = CreateObject("roDateTime").AsSeconds()
    keys = []
    sourceId = ""
    for index = first to last
        item = content.getChild(index)
        key = epgKeyOf(item)
        cached = invalid
        if key <> "" then cached = m.nowCache[key]
        stale = (cached = invalid)
        if not stale then stale = (cached.until < now or cached.limit < limit)
        if key <> "" and stale
            slice = ""
            if item.streamId = invalid or item.streamId = "" then slice = epgSliceFor(item)
            ' M3U sem fatia para este tvg-id: canal sem guia, nada a pedir.
            if slice <> "" or (item.streamId <> invalid and item.streamId <> "")
                keys.Push({ key: key, slice: slice })
                if sourceId = "" then sourceId = item.sourceId
            end if
        end if
    end for
    if keys.Count() = 0 then return

    if m.epgWorker = invalid then return
    m.nowSeq = m.nowSeq + 1
    m.nowBusy = true
    m.nowJob = { content: content, first: first, last: last }
    m.nowJobKeys = {}
    for each entry in keys
        m.nowJobKeys[entry.key] = true
    end for
    m.epgWorker.request = { id: m.nowSeq, sourceId: sourceId, keys: keys, limit: limit }
end sub

' A EpgTask fica de pe desde a carga (startEpgWorker); a cada nova carga
' relê configuracao e servidores.
sub startEpgWorker()
    if m.epgWorker = invalid
        m.epgWorker = CreateObject("roSGNode", "EpgTask")
        m.epgWorker.observeField("reply", "onEpgReply")
        m.epgWorker.control = "RUN"
    else
        m.epgWorker.reload = true
    end if
    m.nowBusy = false
    m.nowPending = invalid
end sub

sub onEpgReply(event as Object)
    reply = event.getData()
    ' Resposta de um lote de antes de uma recarga: descarta.
    if reply = invalid or reply.id <> m.nowSeq then return
    m.nowBusy = false

    now = CreateObject("roDateTime").AsSeconds()
    batch = reply.data
    if batch <> invalid
        for each key in batch
            listings = batch[key]
            ' Vale ate o programa no ar acabar; sem programa, meia hora.
            until = now + 1800
            for each entry in listings
                if entry.startAt <= now and now < entry.endAt then until = entry.endAt
            end for
            m.nowCache[key] = { listings: listings, until: until, limit: reply.limit }
        end for
        ' Limita o cache de EPG para nao crescer sem fim em TVs com 450 MB de RAM.
        if m.nowCache.Count() > 250
            for each cKey in m.nowCache.Keys()
                if m.nowCache[cKey].until < now then m.nowCache.Delete(cKey)
            end for
            if m.nowCache.Count() > 220 then m.nowCache = {}
        end if
    end if

    job = m.nowJob
    m.nowJobKeys = invalid
    applyNow(job.content, job.first, job.last)
    if m.guide <> invalid and job.content.isSameNode(m.guideRow) then fillGuide(job.first, job.last)

    ' A previa esperava por este lote (ou pelo que ainda espera a vez).
    if m.epgAwaitKey <> invalid and m.epgAwaitKey <> ""
        item = currentNode()
        cached = m.nowCache[m.epgAwaitKey]
        if item = invalid or epgKeyOf(item) <> m.epgAwaitKey
            m.epgAwaitKey = ""
        else if cached <> invalid
            renderEpg(cached.listings)
            m.epgAwaitKey = ""
        end if
    end if

    if m.nowPending <> invalid
        pending = m.nowPending
        m.nowPending = invalid
        requestEpgFor(pending.content, pending.first, pending.last, pending.limit)
    end if
end sub

sub applyNow(content as Object, first as Integer, last as Integer)
    now = CreateObject("roDateTime").AsSeconds()
    for index = first to last
        item = content.getChild(index)
        if item <> invalid
            text = ""
            cached = m.nowCache[epgKeyOf(item)]
            if cached <> invalid
                for each entry in cached.listings
                    if entry.startAt <= now and now < entry.endAt then text = entry.title
                end for
            end if
            ' Item de espera ("Carregando...") nao e ChannelContent: sem o campo.
            if item.nowText <> invalid and item.nowText <> text then item.nowText = text
        end if
    end for
end sub

' Guia: canais da categoria aberta em Canais x horario, no TimeGrid da Roku.
' Abre pela barra lateral; se a categoria ainda nao carregou, espera por ela.
sub openGuide()
    if m.sectionRoots = invalid then return
    if m.browseKind <> "canais" or m.view <> "browse" then enterSection("canais")
    row = m.channelList.content
    if row = invalid or m.browseKind <> "canais" then return
    if row.subtype() = "CategoryRow" and not row.loaded
        m.guidePending = true
        ensureLoaded(row)
        m.hintLabel.text = "Carregando os canais do guia..."
        return
    end if
    m.guidePending = false

    grid = CreateObject("roSGNode", "TimeGrid")
    if grid = invalid
        m.hintLabel.text = "Guia indisponível neste aparelho"
        return
    end if
    stopPreview()

    now = CreateObject("roDateTime").AsSeconds()
    start = now - (now MOD 1800)
    m.guideStart = start
    m.guideRow = row
    root = CreateObject("roSGNode", "ContentNode")
    for index = 0 to row.getChildCount() - 1
        item = row.getChild(index)
        ' So o nome: o logo, na coluna do TimeGrid da TV, sai maior que a
        ' linha e cobre a de baixo.
        channel = root.CreateChild("ContentNode")
        channel.title = titleCase(qualityOf(item.title).name)
    end for

    ' Campo que esta versao do TimeGrid nao tenha e ignorado (update sem
    ' criar campo), em vez de derrubar a tela.
    grid.update({
        translation: [40, 140],
        contentStartTime: start,
        leftEdgeTargetTime: start,
        duration: 10800,
        maxDays: 1,
        numRows: 8,
        channelInfoWidth: 260,
        fillProgramGaps: true,
        automaticLoadingDataFeedback: false,
        programTitleColor: "0xF2F2F7FF",
        programTitleFocusedColor: "0x000000FF",
        timeLabelColor: "0x8E8E93FF",
        channelInfoTitleColor: "0xF2F2F7FF",
        focusBitmapUri: "pkg:/images/pill.9.png",
        programBackgroundBitmapUri: "pkg:/images/glass.9.png",
        channelInfoBackgroundBitmapUri: "pkg:/images/glass.9.png",
        nowBarBlendColor: "0xFFFFFFFF"
    }, false)
    grid.content = root
    grid.observeField("channelFocused", "onGuideChannelFocused")
    grid.observeField("programSelected", "onGuideProgramSelected")

    group = CreateObject("roSGNode", "Group")
    shade = group.CreateChild("Rectangle")
    shade.width = 1280
    shade.height = 720
    shade.color = "0x000000FF"
    title = group.CreateChild("Label")
    title.translation = [64, 32]
    title.font = "font:LargeBoldSystemFont"
    title.color = "0xFFFFFFFF"
    title.text = "Guia · " + displayCategory(row.title)
    hint = group.CreateChild("Label")
    hint.translation = [64, 676]
    hint.font = "font:SmallestSystemFont"
    hint.color = "0x8E8E93FF"
    hint.text = "OK assiste o canal  ·  Esquerda/Direita anda no horário  ·  Voltar sai"
    group.appendChild(grid)
    m.top.appendChild(group)

    m.guide = grid
    m.guideGroup = group
    fillGuide()
    grid.setFocus(true)
    if m.currentItem > 0 then grid.update({ jumpToChannel: m.currentItem }, false)
    requestEpgFor(row, m.currentItem - 3, m.currentItem + 10, 12)
end sub

sub closeGuide()
    m.guidePending = false
    if m.guide = invalid then return
    m.top.removeChild(m.guideGroup)
    m.guide = invalid
    m.guideGroup = invalid
end sub

sub onGuideChannelFocused(event as Object)
    index = event.getData()
    requestEpgFor(m.guideRow, index - 3, index + 10, 12)
end sub

' Programas do cache nos canais do guia. Canal ja buscado e sem programacao
' ganha um bloco "Sem programação", em vez de ficar vazio para sempre.
sub fillGuide(first = 0 as Integer, last = -1 as Integer)
    root = m.guide.content
    ' Por lote, so os canais dele; sem faixa (abertura do Guia), todos.
    if last < 0 or last > m.guideRow.getChildCount() - 1 then last = m.guideRow.getChildCount() - 1
    if first < 0 then first = 0
    for index = first to last
        cached = m.nowCache[epgKeyOf(m.guideRow.getChild(index))]
        channel = root.getChild(index)
        if cached <> invalid and channel <> invalid and channel.getChildCount() < cached.listings.Count()
            channel.removeChildrenIndex(channel.getChildCount(), 0)
            for each entry in cached.listings
                if entry.endAt > m.guideStart
                    program = channel.CreateChild("ContentNode")
                    program.title = entry.title
                    program.description = entry.description
                    program.PLAYSTART = entry.startAt
                    program.PLAYDURATION = entry.endAt - entry.startAt
                end if
            end for
        end if
        if cached <> invalid and channel <> invalid and channel.getChildCount() = 0
            program = channel.CreateChild("ContentNode")
            program.title = "Sem programação"
            program.PLAYSTART = m.guideStart
            program.PLAYDURATION = 6 * 3600
        end if
    end for
end sub

' OK num programa: assiste o canal dele, agora.
sub onGuideProgramSelected()
    index = m.guide.channelFocused
    if index = invalid or index < 0 then return
    closeGuide()
    m.currentItem = index
    m.lastScrollIndex = index
    m.channelList.jumpToItem = index
    m.channelList.setFocus(true)
    playCurrent(true)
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
    m.hintLabel.text = "Abrindo " + item.title + "..."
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
    m.breadcrumb.text = "SÉRIES  ›  " + UCase(m.seriesTitle)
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

' ---------------------------------------------------------------- player

sub playCurrent(fresh as Boolean, startAt = -1 as Integer)
    item = currentNode()
    if item = invalid then return

    if fresh
        m.retries = 0
        ' Recente so depois de 5 s tocando (recentTimer): zapear passava por
        ' canal que ninguem viu, e cada um gravava no registry.
        m.pendingRecent = { name: item.title, logo: posterOf(item), url: item.url, group: groupOf(item), streamFormat: item.streamFormat, section: sectionOf(item), source: valueOrEmpty(item.sourceId) }
        m.recentTimer.control = "stop"
        m.recentTimer.control = "start"

        changed = (m.playingRow <> m.currentRow or m.playingItem <> m.currentItem)
        if m.playingRow >= 0 and changed
            m.lastRow = m.playingRow
            m.lastItem = m.playingItem
        end if
        m.playingRow = m.currentRow
        m.playingItem = m.currentItem
    end if

    m.previewTimer.control = "stop"

    ' A previa ja esta tocando este canal: so amplia. Sem reabrir a stream,
    ' a tela cheia e instantanea, sem buffer de novo.
    if m.videoMode = "preview" and m.previewUrl = item.url
        placeVideo("full")
        ' A previa pode estar invisivel, ainda carregando.
        m.video.visible = true
        m.video.setFocus(true)
        m.hintLabel.text = playerHint()
        showOverlay("", false)
        return
    end if

    content = CreateObject("roSGNode", "ContentNode")
    content.title = titleCase(item.title)
    content.url = item.url
    content.streamFormat = item.streamFormat
    ' Retomar: a Roku comeca do segundo pedido, sem tocar o inicio antes.
    if startAt > 0 then content.PlayStart = startAt

    placeVideo("full")
    m.video.content = content
    m.video.visible = true
    m.video.setFocus(true)
    m.video.control = "play"
    m.previewUrl = item.url
    trackEvent("playback_start", sectionOf(item))

    ' Filme e episodio guardam a posicao; canal ao vivo nao tem onde parar.
    m.nowItem = invalid
    m.bgSeasonsRoot = invalid
    if not isLivePlayback()
        m.nowItem = item
        m.progressTimer.control = "start"
        if m.view <> "series" and sectionOf(item) = "series" and valueOrEmpty(item.parentSeriesId) <> "" and valueOrEmpty(item.sourceId) <> ""
            preloadNextEpisode(item)
        end if
    end if

    m.hintLabel.text = playerHint()
    showOverlay("", false)
end sub

' Posicao do filme ou episodio tocando agora. Ate 30 s nao conta (era so
' uma olhada); passou de 95%, e visto e sai do "Continuar".
sub saveNowProgress()
    item = m.nowItem
    if item = invalid then return
    position = m.video.position
    duration = m.video.duration
    if duration <= 0 or position < 30 then return

    key = mediaKey(item.url)
    if position / duration > 0.95
        markWatched(key)
        clearProgress(key)
    else
        name = item.title
        parentSid = valueOrEmpty(item.parentSeriesId)
        if sectionOf(item) = "series" and m.seriesTitle <> invalid and m.view = "series"
            name = titleCase(m.seriesTitle) + " · " + item.title
            if m.seriesNode <> invalid and valueOrEmpty(m.seriesNode.seriesId) <> "" then parentSid = m.seriesNode.seriesId
        end if
        saveProgress({
            key: key,
            url: item.url,
            name: name,
            logo: posterOf(item),
            group: groupOf(item),
            section: sectionOf(item),
            streamFormat: item.streamFormat,
            source: valueOrEmpty(item.sourceId),
            parentSeriesId: parentSid,
            position: Int(position),
            duration: Int(duration)
        })
    end if
    m.progressDirty = true
end sub

sub onProgressTimer()
    saveNowProgress()
end sub

' Retomar ou comecar do zero: o mesmo dialogo para filme (fora da ficha) e
' episodio.
sub askResume(item as Object, entry as Object)
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = titleCase(item.title)
    dialog.message = ["Parou em " + timeOf(entry.position) + " de " + timeOf(entry.duration) + "."]
    dialog.buttons = ["Continuar de " + timeOf(entry.position), "Do começo"]
    dialog.observeField("buttonSelected", "onResumeChosen")
    m.resumeEntry = entry
    m.top.dialog = dialog
end sub

sub onResumeChosen(event as Object)
    choice = event.getData()
    closeDialog()
    startAt = 0
    if choice = 0 then startAt = m.resumeEntry.position
    playCurrent(true, startAt)
end sub

sub onRecentTimer()
    if m.pendingRecent <> invalid and m.videoMode = "full"
        pushRecent(m.pendingRecent)
        if m.pendingRecent.section = "canais" then saveLastLiveChannel(m.pendingRecent)
    end if
    m.pendingRecent = invalid
end sub

' ------------------------------------------------------ proximo episodio

sub preloadNextEpisode(item as Object)
    task = CreateObject("roSGNode", "CategoryTask")
    task.mode = "series"
    task.sourceId = item.sourceId
    task.seriesId = item.parentSeriesId
    task.seriesLogo = posterOf(item)
    task.observeField("status", "onBgSeriesStatus")
    m.bgNextTask = task
    task.control = "RUN"
end sub

sub onBgSeriesStatus(event as Object)
    task = event.getRoSGNode()
    if event.getData() <> "ok" or not task.isSameNode(m.bgNextTask) then return
    m.bgSeasonsRoot = task.items
end sub

' O episodio depois do que acabou: funciona tanto na pagina da serie quanto
' ao retomar um episodio pelo Continuar do Inicio (via m.bgSeasonsRoot).
function nextEpisode() as Dynamic
    if m.view = "series" and m.seasonsRoot <> invalid and m.rowList.content <> invalid
        row = m.rowList.content.getChild(0)
        if row <> invalid and m.playingItem + 1 < row.getChildCount()
            return { season: m.seasonIndex, index: m.playingItem + 1, item: row.getChild(m.playingItem + 1), fromBg: false }
        end if
        if m.seasonIndex + 1 < m.seasonsRoot.getChildCount()
            following = m.seasonsRoot.getChild(m.seasonIndex + 1)
            if following.getChildCount() > 0 then return { season: m.seasonIndex + 1, index: 0, item: following.getChild(0), fromBg: false }
        end if
        return invalid
    end if

    if m.bgSeasonsRoot = invalid or m.nowItem = invalid then return invalid
    curKey = mediaKey(m.nowItem.url)
    for sIdx = 0 to m.bgSeasonsRoot.getChildCount() - 1
        sRow = m.bgSeasonsRoot.getChild(sIdx)
        for eIdx = 0 to sRow.getChildCount() - 1
            ep = sRow.getChild(eIdx)
            if ep.url = m.nowItem.url or mediaKey(ep.url) = curKey
                if eIdx + 1 < sRow.getChildCount()
                    nxt = sRow.getChild(eIdx + 1)
                    nxt.parentSeriesId = valueOrEmpty(m.nowItem.parentSeriesId)
                    return { season: sIdx, index: eIdx + 1, item: nxt, fromBg: true }
                end if
                if sIdx + 1 < m.bgSeasonsRoot.getChildCount()
                    nextSeason = m.bgSeasonsRoot.getChild(sIdx + 1)
                    if nextSeason.getChildCount() > 0
                        nxt = nextSeason.getChild(0)
                        nxt.parentSeriesId = valueOrEmpty(m.nowItem.parentSeriesId)
                        return { season: sIdx + 1, index: 0, item: nxt, fromBg: true }
                    end if
                end if
                return invalid
            end if
        end for
    end for
    return invalid
end function

sub showUpNext(upcoming as Object)
    hideOverlay()
    m.upNextTarget = upcoming
    m.upNextLeft = 10
    item = upcoming.item
    rootRef = m.seasonsRoot
    if upcoming.fromBg = true then rootRef = m.bgSeasonsRoot
    season = ""
    if rootRef <> invalid and upcoming.season < rootRef.getChildCount()
        season = rootRef.getChild(upcoming.season).title.Replace("Temporada ", "T") + " · "
    end if
    m.upNextTitle.text = season + item.title
    still = item.stillUrl
    if still = invalid or still = "" then still = posterOf(item)
    m.upNextStill.uri = still
    m.upNextCount.text = "Começa em 10 s"
    m.upNext.visible = true
    m.upNextTimer.control = "start"
end sub

sub onUpNextTimer()
    m.upNextLeft = m.upNextLeft - 1
    if m.upNextLeft <= 0
        playUpNext()
    else
        m.upNextCount.text = "Começa em " + m.upNextLeft.ToStr() + " s"
    end if
end sub

sub closeUpNext()
    m.upNextTimer.control = "stop"
    m.upNext.visible = false
end sub

' Toca o seguinte, na temporada dele, e de onde parou se ja foi comecado.
sub playUpNext()
    target = m.upNextTarget
    closeUpNext()
    if target = invalid then return
    startAt = -1
    entry = progressFor(mediaKey(target.item.url))
    if entry <> invalid then startAt = entry.position
    if target.fromBg = true
        playDirectNode(target.item, startAt)
        return
    end if
    if target.season <> m.seasonIndex
        selectSeason(target.season)
        m.seasonTabs.jumpToItem = target.season
    end if
    m.rowList.jumpToRowItem = [0, target.index]
    m.currentRow = 0
    m.currentItem = target.index
    updateEpisodeInfo()
    playCurrent(true, startAt)
end sub

' ------------------------------------------------------ audio e legenda

' * ou Baixo/Direita no player: audio, legenda, tela escura, temporizador e favorito.
sub openPlayerOptions()
    audio = m.video.availableAudioTracks
    subtitles = m.video.availableSubtitleTracks
    m.optionIds = []
    buttons = []
    if isLivePlayback()
        buttons.Push(loc("opt_dim"))
        m.optionIds.Push("dim")
    end if
    if audio <> invalid and audio.Count() > 1
        buttons.Push("Áudio: " + currentAudioName())
        m.optionIds.Push("audio")
    end if
    if subtitles <> invalid and subtitles.Count() > 0
        buttons.Push("Legenda: " + currentSubtitleName())
        m.optionIds.Push("legenda")
    end if

    timerBtn = loc("opt_sleep_off")
    if m.sleepMinutes > 0 then timerBtn = loc1("opt_sleep_on", m.sleepMinutes.ToStr())
    buttons.Push(timerBtn)
    m.optionIds.Push("sleep")

    item = currentNode()
    if item <> invalid and item.favorite = true
        buttons.Push(loc("opt_fav_rem"))
    else
        buttons.Push(loc("opt_fav_add"))
    end if
    m.optionIds.Push("favorito")

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("opt_title")
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onPlayerOption")
    dialog.observeField("wasClosed", "onPlayerDialogClosed")
    m.top.dialog = dialog
end sub

sub onPlayerOption(event as Object)
    id = m.optionIds[event.getData()]
    if id = "dim"
        closeDialog()
        enterRadioDim()
    else if id = "sleep"
        openSleepTimerDialog(true)
    else if id = "audio"
        openAudioChoice()
    else if id = "legenda"
        openSubtitleChoice()
    else
        closeDialog()
        toggleFavoriteForCurrent()
        showOverlay("", false)
    end if
end sub

' A faixa em uso vem marcada com um ponto.
sub openAudioChoice()
    tracks = m.video.availableAudioTracks
    current = m.video.currentAudioTrack
    buttons = []
    for index = 0 to tracks.Count() - 1
        label = trackLabel(tracks[index].Language, tracks[index].Name, index)
        if tracks[index].Track = current then label = "• " + label
        buttons.Push(label)
    end for
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Áudio"
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onAudioChosen")
    dialog.observeField("wasClosed", "onPlayerDialogClosed")
    m.top.dialog = dialog
end sub

sub onAudioChosen(event as Object)
    track = m.video.availableAudioTracks[event.getData()]
    closeDialog()
    m.video.audioTrack = track.Track
    showOverlay("Áudio: " + trackLabel(track.Language, track.Name, event.getData()), false)
end sub

sub openSubtitleChoice()
    tracks = m.video.availableSubtitleTracks
    captionsOn = (m.video.globalCaptionMode <> "Off")
    current = m.video.currentSubtitleTrack
    off = "Desligada"
    if not captionsOn then off = "• " + off
    buttons = [off]
    for index = 0 to tracks.Count() - 1
        label = trackLabel(tracks[index].Language, tracks[index].Description, index)
        if captionsOn and tracks[index].TrackName = current then label = "• " + label
        buttons.Push(label)
    end for
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Legenda"
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onSubtitleChosen")
    dialog.observeField("wasClosed", "onPlayerDialogClosed")
    m.top.dialog = dialog
end sub

sub onSubtitleChosen(event as Object)
    choice = event.getData()
    closeDialog()
    if choice = 0
        m.video.globalCaptionMode = "Off"
        showOverlay("Legenda desligada", false)
        return
    end if
    track = m.video.availableSubtitleTracks[choice - 1]
    m.video.subtitleTrack = track.TrackName
    m.video.globalCaptionMode = "On"
    showOverlay("Legenda: " + trackLabel(track.Language, track.Description, choice - 1), false)
end sub

' Fechado por escolha ou pelo Voltar: o controle volta para o video. Um
' dialogo trocado por outro (Opcoes -> Audio) tambem fecha, e ai o foco e
' do novo.
sub onPlayerDialogClosed(event as Object)
    if m.videoMode <> "full" then return
    if m.top.dialog <> invalid and not m.top.dialog.isSameNode(event.getRoSGNode()) then return
    m.video.setFocus(true)
end sub

function currentAudioName() as String
    tracks = m.video.availableAudioTracks
    current = m.video.currentAudioTrack
    for index = 0 to tracks.Count() - 1
        if tracks[index].Track = current then return trackLabel(tracks[index].Language, tracks[index].Name, index)
    end for
    return trackLabel(tracks[0].Language, tracks[0].Name, 0)
end function

function currentSubtitleName() as String
    if m.video.globalCaptionMode = "Off" then return "desligada"
    tracks = m.video.availableSubtitleTracks
    current = m.video.currentSubtitleTrack
    for index = 0 to tracks.Count() - 1
        if tracks[index].TrackName = current then return trackLabel(tracks[index].Language, tracks[index].Description, index)
    end for
    return "ligada"
end function

' "por" + "Dublado" vira "Português · Dublado"; sem idioma, "Faixa 2".
function trackLabel(language as Dynamic, name as Dynamic, index as Integer) as String
    label = languageName(valueOrEmpty(language))
    extra = valueOrEmpty(name)
    if label = "" then label = extra
    if label = "" then return "Faixa " + (index + 1).ToStr()
    if extra <> "" and LCase(extra) <> LCase(label) and LCase(extra) <> LCase(valueOrEmpty(language)) then label = label + " · " + extra
    return label
end function

function languageName(code as String) as String
    names = {
        por: "Português", pt: "Português", "pt-br": "Português", pob: "Português",
        eng: "Inglês", en: "Inglês",
        spa: "Espanhol", es: "Espanhol",
        fre: "Francês", fra: "Francês", fr: "Francês",
        ita: "Italiano", it: "Italiano",
        ger: "Alemão", deu: "Alemão", de: "Alemão",
        jpn: "Japonês", ja: "Japonês",
        kor: "Coreano", ko: "Coreano"
    }
    key = LCase(code)
    if key = "" or key = "und" then return ""
    if names.DoesExist(key) then return names[key]
    return UCase(code)
end function

' Voltar no player. Em Canais a transmissao continua, encolhida na caixa de
' previa: e o comportamento de TV, e evita reabrir a stream ao voltar.
sub exitFullScreen()
    m.retryTimer.control = "stop"
    m.hintLabel.text = gridHint()
    saveNowProgress()

    if m.view = "browse" and m.browseKind = "canais" and m.video.state = "playing"
        placeVideo("preview")
        activeBrowseList().setFocus(true)
    else
        stopPlayback()
    end if
end sub

' Parada de verdade: erro sem volta ou saida de uma tela sem previa.
sub stopPlayback()
    if m.radioDim.visible then exitRadioDim()
    if m.upNext.visible then closeUpNext()
    m.recentTimer.control = "stop"
    m.pendingRecent = invalid
    m.directPlayItem = invalid
    m.bgSeasonsRoot = invalid
    ' Antes de parar: depois do stop a posicao some.
    saveNowProgress()
    m.progressTimer.control = "stop"
    m.nowItem = invalid
    hideOverlay()
    m.retryTimer.control = "stop"
    m.previewTimer.control = "stop"
    m.video.control = "stop"
    m.video.content = invalid
    m.video.visible = false
    m.videoMode = "off"
    updateIndexPause()
    m.previewUrl = ""
    m.hintLabel.text = gridHint()
    focusContent()

    ' O que acabou de ser visto muda o "Continuar", a barra dos episodios e
    ' os botoes da ficha.
    if m.progressDirty = true
        m.progressDirty = false
        refreshContinueRows()
        if m.view = "series" then refreshSeriesProgress()
        if m.view = "movie" then buildMovieActions()
    end if
    ' O Inicio muda tambem com um canal visto (Recentes), nao so com
    ' progresso.
    if m.view = "home" then refreshHome()
end sub

sub focusContent()
    if m.view = "browse"
        activeBrowseList().setFocus(true)
    else if m.view = "movie"
        m.movieActions.setFocus(true)
    else
        m.rowList.setFocus(true)
    end if
end sub

' ------------------------------------------------------------ previa ao vivo

sub placeVideo(mode as String)
    m.videoMode = mode
    updateIndexPause()
    if mode = "full"
        m.video.translation = [0, 0]
        m.video.width = 1280
        m.video.height = 720
        m.video.mute = false
        m.video.enableUI = true
    else
        ' Mesma caixa do previewBox: [652, 96], 584 x 328.
        m.video.translation = [652, 96]
        m.video.width = 584
        m.video.height = 328
        m.video.mute = true
        ' Sem a barra de buffer da Roku desenhada dentro da caixa.
        m.video.enableUI = false
    end if
end sub

sub schedulePreview()
    m.previewTimer.control = "stop"
    ' "awake": Fotos ou Ambiente abertos por cima. A lista carregando por tras
    ' pedia previa, que trocava o video de manter acordado por um canal - e
    ' gastava a tela da conta sem ninguem ver.
    if m.view <> "browse" or m.browseKind <> "canais" or m.videoMode = "full" or m.videoMode = "awake" then return
    ' Com a busca aberta a caixa da previa nem aparece. Com o foco nas abas,
    ' Canais aberto pela passagem do foco nao gasta a tela da conta.
    if m.searchLive = true or m.tabBar.isInFocusChain() then return
    m.previewTimer.control = "start"
end sub

sub onPreviewTimer()
    if m.videoMode = "full" or m.videoMode = "awake" or m.searchLive = true then return

    item = currentNode()
    if item = invalid or item.url = invalid or item.url = "" then return
    if m.videoMode = "preview" and m.previewUrl = item.url then return

    content = CreateObject("roSGNode", "ContentNode")
    content.title = titleCase(item.title)
    content.url = item.url
    content.streamFormat = item.streamFormat

    placeVideo("preview")
    m.previewUrl = item.url
    m.video.content = content
    ' Invisivel ate tocar: enquanto carrega, a caixa mostra o logo do canal, e
    ' nao um retangulo preto (onVideoState mostra no "playing").
    m.video.visible = false
    ' Sem setFocus: o foco fica na lista, a previa so mostra.
    m.video.control = "play"
end sub

sub stopPreview()
    m.previewTimer.control = "stop"
    if m.videoMode <> "preview" then return
    m.video.control = "stop"
    m.video.content = invalid
    m.video.visible = false
    m.videoMode = "off"
    m.previewUrl = ""
end sub

sub zap(delta as Integer)
    container = currentContainer()
    if container = invalid then return

    count = container.getChildCount()
    if count = 0 then return
    ' Um canal so (resultado unico da busca): Cima/Baixo reabria o mesmo
    ' stream, uma reconexao por tecla numa conta de uma tela. Mostra a faixa.
    if count = 1
        showOverlay("Só este canal aqui  ·  Voltar e escolha outro", false)
        return
    end if

    m.currentItem = (m.currentItem + delta + count) MOD count
    if m.view = "browse"
        activeBrowseList().jumpToItem = m.currentItem
    else
        m.rowList.jumpToRowItem = [m.currentRow, m.currentItem]
    end if
    playCurrent(true)
end sub

sub onVideoState(event as Object)
    state = event.getData()

    ' Previa nao reconecta nem mostra faixa: so avisa na caixa e para. Fora da
    ' tela cheia nada mais conta: erro atrasado de uma previa ja parada (modo
    ' "off") virava reconexao de tela cheia e, no fim, puxava o foco da barra
    ' lateral para a lista.
    if m.videoMode <> "full"
        if m.videoMode = "preview" and state = "playing"
            m.video.visible = true
            m.previewLogo.visible = false
        end if
        if m.videoMode = "preview" and (state = "error" or state = "finished")
            errTxt = LCase(valueOrEmpty(m.video.errorMsg))
            isOffline = (errTxt.Instr("404") >= 0 or errTxt.Instr("not found") >= 0 or errTxt.Instr("http") >= 0 or errTxt.Instr("network") >= 0)
            stopPreview()
            if isOffline
                m.previewHint.color = "0xF0605DFF"
                m.previewHint.text = loc("offline_preview")
            else
                m.previewHint.color = "0x8E8E93FF"
                m.previewHint.text = loc("ok_watch")
            end if
        end if
        return
    end if

    if state = "buffering"
        showOverlay("Carregando...", false)
    else if state = "playing"
        m.retries = 0
        ' Em filme e serie, a faixa ensina onde estao audio, legenda e timer.
        note = ""
        if not isLivePlayback() then note = "Baixo: áudio, legenda e temporizador"
        showOverlay(note, false)
    else if state = "error"
        scheduleRetry(videoErrorText())
    else if state = "finished"
        ' Em HLS ao vivo a duracao e 0, entao "finished" ali quer dizer que a
        ' transmissao caiu, nao que o conteudo acabou.
        if m.video.duration = 0
            scheduleRetry("A transmissão caiu")
        else
            ' Filme ou episodio ate o fim: visto, e sai do "Continuar".
            if m.nowItem <> invalid
                key = mediaKey(m.nowItem.url)
                markWatched(key)
                clearProgress(key)
                m.nowItem = invalid
                m.progressDirty = true
            end if
            ' Episodio com outro depois dele: o seguinte comeca sozinho.
            upcoming = nextEpisode()
            if upcoming <> invalid
                showUpNext(upcoming)
            else
                stopPlayback()
            end if
        end if
    end if
end sub

' Erro de rede na stream com conta de uma tela so quase sempre e outra tela
' usando a conexao, ou a anterior ainda presa no provedor. Diz isso, em vez de
' so repetir o "Network or HTTP error" do sistema.
function videoErrorText() as String
    message = m.video.errorMsg
    if message = invalid or message = "" then message = "erro desconhecido"

    item = currentNode()
    if item <> invalid and item.sourceId <> invalid
        account = m.accounts[item.sourceId]
        isNetwork = (LCase(message).Instr("network") >= 0 or LCase(message).Instr("http") >= 0)
        if account <> invalid and account.maxConnections = "1" and isNetwork
            return "A stream não respondeu. A conta aceita 1 tela: outra pode estar usando, ou a conexão anterior ainda não foi liberada"
        end if
    end if

    return "Não consegui tocar (" + message + ")"
end function

sub scheduleRetry(reason as String)
    if m.retries >= m.maxRetries
        ' Fora da tela cheia a faixa do player nao pode ficar: ela tem a
        ' largura da tela e cobria a barra lateral. O aviso vai para o rodape.
        item = currentNode()
        stopPlayback()
        name = ""
        if item <> invalid then name = titleCase(item.title) + ": "
        m.hintLabel.text = name + reason + "  ·  desisti depois de " + Str(m.maxRetries).Trim() + " tentativas"
        return
    end if

    m.retries = m.retries + 1
    showOverlay(reason + "  ·  reconectando " + Str(m.retries).Trim() + "/" + Str(m.maxRetries).Trim(), true)

    m.video.control = "stop"
    m.retryTimer.control = "stop"
    m.retryTimer.control = "start"
end sub

sub onRetryTimer()
    playCurrent(false)
end sub

' Volta para o canal anterior, como o botao de canal anterior de TV.
sub lastChannel()
    if m.searchActive or m.lastRow < 0 then return

    keepRow = m.currentRow
    keepItem = m.currentItem
    m.currentRow = m.lastRow
    m.currentItem = m.lastItem

    if currentNode() = invalid
        m.currentRow = keepRow
        m.currentItem = keepItem
        return
    end if

    m.rowList.jumpToRowItem = [m.currentRow, m.currentItem]
    playCurrent(true)
end sub

' --------------------------------------------------------------- overlay

sub showOverlay(note as String, persist as Boolean)
    item = currentNode()
    if item = invalid then return

    row = currentContainer()
    if row = invalid then return

    ' Filme e serie: o tempo assistido, que e o que interessa ali.
    if note = "" and not isLivePlayback() and m.video.duration > 0
        note = timeOf(m.video.position) + " de " + timeOf(m.video.duration)
    end if

    epgSummary = ""
    if isLivePlayback() then epgSummary = liveOverlayEpg(item)
    sleepText = ""
    if m.sleepMinutes > 0 then sleepText = "⏱ " + m.sleepMinutes.ToStr() + " min"

    groupTitle = displayCategory(groupOf(item))
    posText = ""
    cntText = ""
    if m.directPlayItem = invalid and row <> invalid
        groupTitle = displayCategory(row.title)
        posText = Str(m.currentItem + 1).Trim()
        cntText = Str(row.getChildCount()).Trim()
    end if

    m.nowPlaying.info = {
        name: titleCase(item.title),
        logo: posterOf(item),
        group: groupTitle,
        position: posText,
        count: cntText,
        epg: epgSummary,
        sleep: sleepText
    }
    m.nowPlaying.note = note
    m.nowPlaying.visible = true

    m.overlayTimer.control = "stop"
    if not persist then m.overlayTimer.control = "start"
end sub

function isLivePlayback() as Boolean
    item = currentNode()
    if item = invalid then return true
    section = item.sectionName
    return section = invalid or section = "" or section = "canais"
end function

' 1:02:15 ou 42:07.
function timeOf(seconds as Float) as String
    total = Int(seconds)
    hours = Int(total / 3600)
    minutes = Int((total MOD 3600) / 60)
    secs = total MOD 60
    tail = Right("0" + Str(minutes).Trim(), 2) + ":" + Right("0" + Str(secs).Trim(), 2)
    if hours > 0 then return Str(hours).Trim() + ":" + tail
    return Str(minutes).Trim() + ":" + Right("0" + Str(secs).Trim(), 2)
end function

sub onOverlayTimer()
    m.nowPlaying.visible = false
end sub

sub hideOverlay()
    m.overlayTimer.control = "stop"
    m.nowPlaying.visible = false
end sub

' ------------------------------------------------------------- favoritos

sub toggleFavoriteForCurrent()
    toggleFavoriteOf(currentNode())
end sub

' Devolve true quando o item passou a ser favorito. Serie vai com o id: e
' ele que reabre a pagina dela a partir do Inicio.
function toggleFavoriteOf(item as Dynamic) as Boolean
    if item = invalid then return false

    entry = { name: item.title, logo: posterOf(item), url: item.url, group: groupOf(item), streamFormat: item.streamFormat, section: sectionOf(item), source: valueOrEmpty(item.sourceId) }
    if valueOrEmpty(item.seriesId) <> "" then entry.seriesId = item.seriesId
    nowFavorite = toggleFavorite(entry)
    if m.storeWriteFailed = true
        m.storeWriteFailed = false
        m.hintLabel.text = "Não coube: a TV guarda 16 KB por app e os favoritos encheram. Tire algum para entrar outro."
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

' Marca a estrela em toda copia do mesmo item, inclusive na linha Favoritos.
sub syncFavoriteFlag(key as String, value as Boolean)
    if m.playlistContent = invalid or key = "" then return

    ' Ate milhares de itens carregados: comparacao direta da URL, e a chave
    ' de serie montada so quando a chave procurada e de serie.
    isSeries = (key.Left(6) = "serie:")
    for rowIndex = 0 to m.playlistContent.getChildCount() - 1
        row = m.playlistContent.getChild(rowIndex)
        for itemIndex = 0 to row.getChildCount() - 1
            node = row.getChild(itemIndex)
            if isSeries
                if valueOrEmpty(node.seriesId) <> "" and seriesFavoriteKey(node.sourceId, node.seriesId) = key then node.favorite = value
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
    m.searchTask.reload = true
end sub

' Parte do indice ja gravada: a consulta relê, no maximo a cada 15 s (reler
' custa ~0,7 s na Task, e a tela nao espera por isso).
sub onIndexPartial()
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
    dialog.title = "Busca"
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
    row.title = "Resultados"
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

' ------------------------------------------------------------------ teclas

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false

    if m.introOverlay <> invalid and m.introOverlay.visible
        finishIntroSplash()
        return true
    end if

    ' So a tela cheia captura as teclas: na previa o video esta visivel, mas o
    ' foco e da lista.
    ' Proximo episodio na tela: OK (ou Play) assiste ja, Voltar sai.
    if m.aboutPanel.visible
        if key = "back"
            closeAboutPanel()
        end if
        return true
    end if

    if m.pairPanel.visible
        if key = "back"
            closePhonePairing()
        else if key = "options" or key = "play"
            askPairServerUrl()
        end if
        return true
    end if

    if m.welcomePanel.visible
        if key = "back" then return false
        return false
    end if

    if m.upNext.visible
        if key = "OK" or key = "play"
            playUpNext()
        else if key = "back"
            ' Um nivel acima: a pagina da serie.
            closeUpNext()
            stopPlayback()
        end if
        return true
    end if

    if m.videoMode = "full"
        if m.radioDim.visible
            exitRadioDim()
            return true
        end if
        if key = "back"
            ' Um nivel acima: a lista, a ficha ou a serie de onde se veio.
            hideOverlay()
            exitFullScreen()
            return true
        else if key = "up" or key = "down"
            ' Zapear e coisa de canal ao vivo. Em filme e serie, Cima mostra o
            ' titulo e o tempo, e Baixo abre audio, legenda e temporizador: na TV
            ' Roku o * com video na tela abre o menu da propria TV e nunca
            ' chega ao canal.
            if isLivePlayback()
                if key = "up" then zap(-1) else zap(1)
            else if key = "down"
                openPlayerOptions()
            else
                showOverlay("", false)
            end if
            return true
        else if key = "right" and isLivePlayback()
            openPlayerOptions()
            return true
        else if key = "instantreplay"
            lastChannel()
            return true
        else if key = "options"
            openPlayerOptions()
            return true
        end if
        ' Qualquer outra tecla (OK, avancar, voltar o tempo) traz a faixa com o
        ' titulo de volta, e o Video node segue tratando a tecla.
        showOverlay("", false)
        return false
    end if

    ' Teclado de letras: Voltar so fecha ele.
    if m.letterPanel.visible
        if key = "back" then closeLetterPicker()
        return true
    end if
    ' Tipo de servidor: Voltar cancela o assistente.
    if m.typePanel.visible
        if key = "back" then closeTypePanel()
        return true
    end if

    if key = "back" then return goHome()

    ' O TimeGrid trata as setas e o OK; o resto nao vaza para a tela de tras.
    if m.guide <> invalid then return true

    ' Abas: Baixo entra na aberta, como o OK.
    if m.tabBar.isInFocusChain()
        if key = "down"
            openFocusedTab()
            return true
        end if
        return false
    end if

    ' Cima no topo de qualquer tela sobe para as abas.
    if key = "up" and atTopOfContent()
        focusTabs()
        return true
    end if

    ' Coluna de categorias circular: Cima no topo vai ao fim, Baixo no fim
    ' volta ao topo. Com oitenta categorias, a ultima fica a um toque, nao a
    ' oitenta. Voltar continua sendo a saida para as abas.
    if m.navList.isInFocusChain() and m.navList.content <> invalid and m.view = "browse"
        last = m.navList.content.getChildCount() - 1
        if key = "up" and navPosition() = 0 and last > 0
            navJumpTo(last)
            return true
        else if key = "down" and navPosition() = last and last > 0
            navJumpTo(0)
            return true
        end if
    end if

    ' Tela de busca: Direita sai do teclado para os resultados, Esquerda no
    ' primeiro resultado volta ao teclado; * nos resultados abre nova busca
    ' e o filtro de servidor.
    if m.searchLive = true and m.searchScreen.visible
        if key = "right" and m.searchKeyboard.isInFocusChain() and m.searchActive
            m.rowList.setFocus(true)
            m.hintLabel.text = searchResultsHint()
            return true
        else if key = "left" and m.rowList.isInFocusChain()
            m.searchKeyboard.setFocus(true)
            m.hintLabel.text = "Direita vê os resultados  ·  Voltar: abas"
            return true
        else if key = "options" and m.rowList.isInFocusChain()
            openSearchOptions()
            return true
        end if
        return false
    end if
    if m.groupPanel.visible then return false

    if m.nowPlaying.visible then hideOverlay()

    if m.view = "servers"
        if key = "options" and m.serverList.isInFocusChain()
            openServerOptions()
            return true
        end if
        return false
    end if

    ' Ajustes: so a lista; favorito e Play nao tem o que fazer aqui.
    if m.view = "settings" then return false

    ' Ficha de filme: so os botoes; Voltar (acima) vai ao menu.
    if m.view = "movie"
        if key = "options"
            toggleFavoriteForCurrent()
            buildMovieActions()
            return true
        else if key = "play"
            playCurrent(true, 0)
            return true
        end if
        return false
    end if

    ' Pagina da serie: Cima vai das episodios para as abas, Baixo volta. Sem
    ' barra lateral aqui, entao Esquerda no primeiro episodio nao leva a ela.
    if m.view = "series"
        if key = "up" and m.rowList.isInFocusChain()
            m.seasonTabs.setFocus(true)
            return true
        else if key = "down" and m.seasonTabs.isInFocusChain()
            m.rowList.setFocus(true)
            return true
        else if key = "options"
            openSeriesOptions()
            return true
        else if key = "play" and m.rowList.isInFocusChain()
            playCurrent(true)
            return true
        end if
        return false
    end if

    ' Navegacao por categoria: Esquerda abre as categorias; Voltar (acima)
    ' sobe para as abas.
    if m.view = "browse"
        list = activeBrowseList()
        inCategories = (m.navList.isInFocusChain() and m.navMode = "categories")
        if (key = "fastforward" or key = "rewind") and list.isInFocusChain()
            pageJump(list, key = "fastforward")
            return true
        else if key = "options" and list.isInFocusChain() and m.browseKind <> "canais"
            openItemOptions()
            return true
        else if (key = "fastforward" or key = "rewind") and inCategories
            jumpNavLetter(key = "fastforward", navPosition())
            return true
        else if key = "play" and inCategories
            openLetterPicker("nav")
            return true
        else if key = "options" and inCategories
            openCategoryOptions()
            return true
        else if key = "left" and list.isInFocusChain() and isFirstColumn()
            m.navList.setFocus(true)
            updateCount()
            return true
        else if key = "right" and m.navList.isInFocusChain() and list.visible
            list.setFocus(true)
            updateCount()
            return true
        end if
    end if

    if key = "options"
        toggleFavoriteForCurrent()
        return true
    else if key = "instantreplay"
        loadPlaylist(true)
        return true
    else if key = "play"
        playCurrent(true)
        return true
    else if key = "left" and m.rowList.isInFocusChain() and m.currentItem = 0 and m.navList.visible
        ' isInFocusChain e nao hasFocus: quem segura o foco e a celula dentro
        ' do RowList, nao o RowList.
        m.navList.setFocus(true)
        return true
    else if key = "right" and m.navList.isInFocusChain() and m.rowList.visible
        m.rowList.setFocus(true)
        return true
    end if

    return false
end function

' ------------------------------------------------- helpers: player, timer, IA e Beta

sub playDirectNode(node as Object, startAt = -1 as Integer)
    if node = invalid then return
    m.directPlayItem = node
    playCurrent(true, startAt)
end sub

function liveOverlayEpg(item as Object) as String
    if item = invalid then return ""
    key = epgKeyOf(item)
    if key = "" then return ""
    cached = m.nowCache[key]
    if cached = invalid or cached.listings = invalid then return ""
    nowSec = CreateObject("roDateTime").AsSeconds()
    curProg = invalid
    nxtProg = invalid
    for each entry in cached.listings
        if entry.startAt <= nowSec and nowSec < entry.endAt
            curProg = entry
        else if entry.startAt > nowSec and nxtProg = invalid
            nxtProg = entry
        end if
    end for
    if curProg = invalid then return ""
    line = "Agora: " + curProg.title + " (" + clockOf(curProg.startAt) + "–" + clockOf(curProg.endAt) + ")"
    if nxtProg <> invalid then line = line + "  ·  Depois: " + nxtProg.title
    return line
end function

sub showSimpleMessage(title as String, msg as String)
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = title
    dialog.message = [msg]
    dialog.buttons = ["OK"]
    dialog.observeField("buttonSelected", "closeDialog")
    m.top.dialog = dialog
end sub

' ------------------------------------------------- tela escura (modo radio / noite)

sub enterRadioDim()
    item = currentNode()
    m.radioDimClock.text = clockOf(CreateObject("roDateTime").AsSeconds())
    if item <> invalid
        m.radioDimTitle.text = titleCase(item.title)
    else
        m.radioDimTitle.text = "Só áudio"
    end if
    hideOverlay()
    m.radioDim.visible = true
    m.radioDimCorner = 0
    placeRadioDimBox()
    m.radioDimTimer.control = "start"
    m.top.setFocus(true)
end sub

sub exitRadioDim()
    m.radioDimTimer.control = "stop"
    m.radioDim.visible = false
    if m.videoMode = "full"
        m.video.setFocus(true)
        showOverlay("", false)
    end if
end sub

sub onRadioDimTimer()
    m.radioDimCorner = (m.radioDimCorner + 1) MOD 4
    placeRadioDimBox()
end sub

sub placeRadioDimBox()
    corners = [[80, 520], [740, 520], [740, 90], [80, 90]]
    coord = corners[m.radioDimCorner]
    m.radioDimBox.translation = coord
    m.radioDimClock.text = clockOf(CreateObject("roDateTime").AsSeconds())
end sub

' ------------------------------------------------- temporizador (sleep timer)

sub openSleepTimerDialog(fromPlayer as Boolean)
    m.sleepFromPlayer = fromPlayer
    m.sleepChoices = [0, 15, 30, 60, 90]
    labels = ["Desligar temporizador", "15 minutos", "30 minutos", "60 minutos", "90 minutos"]
    for idx = 0 to m.sleepChoices.Count() - 1
        if m.sleepMinutes = m.sleepChoices[idx] and (idx > 0 or m.sleepMinutes = 0)
            labels[idx] = "• " + labels[idx]
        end if
    end for
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = "Temporizador"
    dialog.message = ["Para a reprodução automaticamente após o tempo escolhido."]
    dialog.buttons = labels
    dialog.observeField("buttonSelected", "onSleepTimerChosen")
    if fromPlayer then dialog.observeField("wasClosed", "onPlayerDialogClosed")
    m.top.dialog = dialog
end sub

sub onSleepTimerChosen(event as Object)
    mins = m.sleepChoices[event.getData()]
    closeDialog()
    m.sleepMinutes = mins
    m.sleepTimer.control = "stop"
    if mins > 0
        m.sleepTimer.control = "start"
        if m.sleepFromPlayer = true
            showOverlay("Temporizador: encerra em " + mins.ToStr() + " min", false)
        else
            showSettings()
            m.settingsList.setFocus(true)
            m.hintLabel.text = "Temporizador ligado: encerra em " + mins.ToStr() + " min"
        end if
    else
        if m.sleepFromPlayer = true
            showOverlay("Temporizador desligado", false)
        else
            showSettings()
            m.settingsList.setFocus(true)
            m.hintLabel.text = "Temporizador desligado"
        end if
    end if
end sub

sub onSleepTimer()
    if m.sleepMinutes <= 0
        m.sleepTimer.control = "stop"
        return
    end if
    m.sleepMinutes = m.sleepMinutes - 1
    if m.sleepMinutes = 1 and m.videoMode = "full"
        showOverlay("Temporizador: encerra em 1 min  ·  Direita/Baixo cancela", true)
    else if m.sleepMinutes <= 0
        m.sleepTimer.control = "stop"
        if m.videoMode = "full"
            stopPlayback()
            m.hintLabel.text = "Reprodução encerrada pelo temporizador"
        else if m.view = "settings"
            showSettings()
        end if
    end if
end sub

' ------------------------------------------------- me surpreenda (sorteio)

sub pickRandomTitle(autoPlay = false as Boolean)
    list = activeBrowseList()
    if list = invalid or list.content = invalid or not hasRealItems(list.content)
        m.hintLabel.text = "Abra a categoria antes de sortear"
        return
    end if
    container = list.content
    total = container.getChildCount()
    if total <= 0 then return

    unwatched = []
    for idx = 0 to total - 1
        candidate = container.getChild(idx)
        if candidate.progressPct < 0.95 then unwatched.Push(idx)
    end for

    if unwatched.Count() > 0
        chosenIdx = unwatched[Rnd(unwatched.Count()) - 1]
    else
        chosenIdx = Rnd(total) - 1
    end if

    m.currentItem = chosenIdx
    list.jumpToItem = chosenIdx
    picked = container.getChild(chosenIdx)
    if picked = invalid then return

    if valueOrEmpty(picked.seriesId) <> ""
        openSeries(picked)
    else if autoPlay and valueOrEmpty(picked.url) <> ""
        startAt = -1
        if m.browseKind = "filmes" then startAt = 0
        playDirectNode(picked, startAt)
    else if m.browseKind = "filmes" and valueOrEmpty(picked.streamId) <> ""
        openMovie(picked)
    else
        list.setFocus(true)
        m.hintLabel.text = "Sorteado: " + titleCase(picked.title) + "  ·  OK assiste"
    end if
end sub

' ------------------------------------------------- boas-vindas (BYOC onboarding)

sub showWelcome()
    stopPreview()
    setChromeVisible(false)
    m.statusLabel.text = ""
    m.hintLabel.text = ""
    m.welcomeTitle.text = loc("welcome_title")
    m.welcomeBody.text = loc("welcome_body")
    m.welcomeDisclaimer.text = loc("welcome_disclaimer")

    content = CreateObject("roSGNode", "ContentNode")
    rows = [
        { id: "pair", title: loc("welcome_pair"), desc: loc("welcome_pair_d") },
        { id: "add", title: loc("welcome_add"), desc: "Xtream Codes / M3U / M3U8" },
        { id: "demo", title: loc("welcome_demo"), desc: "Public Domain HLS (Mux Test Stream)" },
        { id: "lang", title: loc("welcome_lang"), desc: "Português (BR) · Español · English" },
        { id: "about", title: loc("welcome_about"), desc: loc("set_about_d") }
    ]
    for each entry in rows
        node = content.CreateChild("ContentNode")
        node.id = entry.id
        node.title = entry.title
        node.description = entry.desc
    end for
    m.welcomeList.content = content
    if m.welcomeTuxLoaded <> true
        m.welcomeTux.uri = "pkg:/images/intro_emblem.png"
        m.welcomeEyesHalf.uri = "pkg:/images/intro_eyes_half.png"
        m.welcomeEyesClosed.uri = "pkg:/images/intro_eyes_closed.png"
        m.welcomeTuxLoaded = true
    end if
    m.welcomeEyesHalf.visible = false
    m.welcomeEyesClosed.visible = false
    m.welcomeBlinkStep = 0
    m.welcomeBlinkTimer.duration = 2.6
    m.welcomeBlinkTimer.control = "start"
    m.welcomeTuxBob.control = "start"
    m.welcomePanel.visible = true
    m.welcomeList.setFocus(true)
end sub

sub hideWelcome()
    m.welcomePanel.visible = false
    m.welcomeBlinkTimer.control = "stop"
    m.welcomeTuxBob.control = "stop"
    m.welcomeEyesHalf.visible = false
    m.welcomeEyesClosed.visible = false
    if m.welcomeTuxLoaded = true
        m.welcomeTux.uri = ""
        m.welcomeEyesHalf.uri = ""
        m.welcomeEyesClosed.uri = ""
        m.welcomeTuxLoaded = false
    end if
end sub

sub onWelcomeBlinkTimer()
    if not m.welcomePanel.visible then return
    stepIdx = m.welcomeBlinkStep
    if stepIdx = 0
        m.welcomeEyesHalf.visible = true
        m.welcomeEyesClosed.visible = false
        m.welcomeBlinkStep = 1
        m.welcomeBlinkTimer.duration = 0.055
    else if stepIdx = 1
        m.welcomeEyesHalf.visible = false
        m.welcomeEyesClosed.visible = true
        m.welcomeBlinkStep = 2
        m.welcomeBlinkTimer.duration = 0.115
    else if stepIdx = 2
        m.welcomeEyesClosed.visible = false
        m.welcomeEyesHalf.visible = true
        m.welcomeBlinkStep = 3
        m.welcomeBlinkTimer.duration = 0.055
    else if stepIdx = 3
        m.welcomeEyesHalf.visible = false
        m.welcomeEyesClosed.visible = false
        m.welcomeBlinkCount = m.welcomeBlinkCount + 1
        if (m.welcomeBlinkCount MOD 3) = 0
            ' Piscada dupla ocasional para dar vida ao mascote.
            m.welcomeBlinkStep = 4
            m.welcomeBlinkTimer.duration = 0.28
        else
            m.welcomeBlinkStep = 0
            m.welcomeBlinkTimer.duration = 3.2
        end if
    else if stepIdx = 4
        m.welcomeEyesClosed.visible = true
        m.welcomeBlinkStep = 5
        m.welcomeBlinkTimer.duration = 0.095
    else
        m.welcomeEyesHalf.visible = false
        m.welcomeEyesClosed.visible = false
        m.welcomeBlinkStep = 0
        m.welcomeBlinkTimer.duration = 3.4
    end if
    m.welcomeBlinkTimer.control = "start"
end sub

sub onWelcomeSelected(event as Object)
    activateWelcomeIndex(event.getData())
end sub

sub activateWelcomeIndex(idx as Integer)
    item = m.welcomeList.content.getChild(idx)
    if item = invalid then return
    action = item.id
    if action = "pair"
        openPhonePairing()
    else if action = "add"
        hideWelcome()
        openServers()
        startServerWizard(invalid)
    else if action = "demo"
        playPublicDemoStream("demo")
    else if action = "lang"
        openLanguagePicker(true)
    else if action = "about"
        openAboutPanel()
    end if
end sub

' Public-domain Mux test stream for Roku Store QA deep linking & first-run preview.
sub playPublicDemoStream(contentId as String)
    hideWelcome()
    node = CreateObject("roSGNode", "ChannelContent")
    node.setFields({
        title: "LibreTV Public Demo (" + contentId + ")",
        url: "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
        groupName: "Demo",
        sectionName: "canais",
        streamFormat: "hls"
    })
    playDirectNode(node, -1)
end sub

' ------------------------------------------------- Sobre o LibreTV (About)

sub openAboutPanel()
    m.aboutReturnToWelcome = m.welcomePanel.visible
    m.aboutTitle.text = loc("about_title")
    m.aboutMission.text = loc("about_mission")
    m.aboutDedication.text = loc("about_dedication")
    m.aboutOss.text = loc("about_oss")
    m.aboutLegal.text = loc("about_legal")
    m.aboutHint.text = loc("about_hint")
    m.aboutPanel.visible = true
    m.top.setFocus(true)
end sub

sub closeAboutPanel()
    m.aboutPanel.visible = false
    if m.aboutReturnToWelcome = true
        m.welcomeList.setFocus(true)
    else if m.view = "settings"
        m.settingsList.setFocus(true)
    else
        focusContent()
    end if
end sub

' ------------------------------------------------- Controle Parental (+18)

sub openParentalControl()
    hasPin = (storeRead("adultPin") <> "")
    m.parActions = []
    buttons = []

    if m.adultUnlocked
        buttons.Push(loc("par_lock"))
        m.parActions.Push("lock")
    else
        if hasPin
            buttons.Push(loc("par_unlock"))
            m.parActions.Push("unlock")
        else
            buttons.Push(loc("par_create_pin"))
            m.parActions.Push("create")
        end if
    end if

    if hasPin
        buttons.Push(loc("par_change_pin"))
        m.parActions.Push("change")
    end if

    buttons.Push(loc("par_keywords"))
    m.parActions.Push("keywords")

    if hasPin
        buttons.Push(loc("par_reset_pin"))
        m.parActions.Push("reset")
    end if

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("par_title")
    dialog.message = [loc("par_msg")]
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onParentalOption")
    m.top.dialog = dialog
end sub

sub onParentalOption(event as Object)
    action = m.parActions[event.getData()]
    closeDialog()
    if action = "lock"
        setAdultVisible(false)
        showSettings()
        m.settingsList.setFocus(true)
    else if action = "unlock"
        toggleAdult()
    else if action = "create" or action = "change"
        askPin(loc("par_create_pin"), "create")
    else if action = "keywords"
        askParentalKeywords()
    else if action = "reset"
        dialog = CreateObject("roSGNode", "StandardMessageDialog")
        dialog.title = loc("par_reset_pin")
        dialog.message = [loc("par_msg")]
        dialog.buttons = ["OK", "Cancel"]
        dialog.observeField("buttonSelected", "onResetPinConfirm")
        m.top.dialog = dialog
    end if
end sub

sub onResetPinConfirm(event as Object)
    choice = event.getData()
    closeDialog()
    if choice <> 0 then return
    resetAdultPin()
    if m.adultUnlocked then setAdultVisible(false)
    showSettings()
    m.settingsList.setFocus(true)
    m.hintLabel.text = loc("par_pin_reset_ok")
end sub

sub askParentalKeywords()
    cur = storeRead("pref-adultKeywords")
    if cur = ""
        cur = adultKeywordsDefault().Join(", ")
    end if
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = loc("par_kw_title")
    dialog.text = cur
    dialog.buttons = ["OK", "Cancel"]
    dialog.observeField("buttonSelected", "onParentalKeywordsDone")
    m.fieldDialog = dialog
    m.top.dialog = dialog
end sub

sub onParentalKeywordsDone(event as Object)
    choice = event.getData()
    val = m.fieldDialog.text.Trim()
    closeDialog()
    if choice <> 0 then return
    saveAdultKeywords(val)
    if m.config <> invalid then m.config.adultKeywords = adultKeywordsList()
    showSimpleMessage(loc("par_title"), loc("par_kw_saved"))
    if sourceList().Count() > 0 then loadPlaylist(false)
end sub

' ------------------------------------------------- Idioma (PT-BR / ES / EN)

sub openLanguagePicker(fromWelcome as Boolean)
    m.langFromWelcome = fromWelcome
    m.langCodes = ["pt", "es", "en"]
    cur = activeLang()
    buttons = ["Português (Brasil)", "Español", "English"]
    for idx = 0 to m.langCodes.Count() - 1
        if m.langCodes[idx] = cur then buttons[idx] = "• " + buttons[idx]
    end for
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("set_lang")
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onLanguageChosen")
    m.top.dialog = dialog
end sub

sub onLanguageChosen(event as Object)
    code = m.langCodes[event.getData()]
    closeDialog()
    setActiveLang(code)
    buildTabs()
    tickClock()
    if m.langFromWelcome = true
        showWelcome()
    else
        showSettings()
        m.settingsList.setFocus(true)
    end if
end sub

' ------------------------------------------------- Token TMDB (opcional)

sub openTmdbDialog()
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = loc("set_tmdb")
    dialog.keyboardDomain = "password"
    dialog.buttons = ["OK", "Cancel"]
    dialog.observeField("buttonSelected", "onTmdbDone")
    m.fieldDialog = dialog
    m.top.dialog = dialog
end sub

sub onTmdbDone(event as Object)
    choice = event.getData()
    val = m.fieldDialog.text.Trim()
    closeDialog()
    if choice <> 0 then return
    prefWrite("tmdbToken", val)
    if m.config <> invalid then m.config.tmdbEnabled = (val <> "")
    showSettings()
    m.settingsList.setFocus(true)
end sub

' ------------------------------------------------- Pareamento pelo Celular

function defaultPairServer() as String
    saved = prefRead("pairServer", "")
    if saved <> "" then return saved
    return "https://libretv-pair.workers.dev"
end function

function generatePairCode() as String
    chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    out = ""
    for i = 1 to 6
        out = out + Mid(chars, Rnd(chars.Len()), 1)
    end for
    return out
end function

sub openPhonePairing()
    m.pairReturnToWelcome = m.welcomePanel.visible
    m.pairActiveCode = generatePairCode()
    m.pairPolls = 0
    srv = defaultPairServer()

    m.pairTitle.text = loc("pair_title")
    m.pairStep.text = loc1("pair_step", srv)
    m.pairCode.text = m.pairActiveCode.Left(3) + "   " + m.pairActiveCode.Mid(3)
    m.pairStatus.text = loc("pair_waiting")
    m.pairHint.text = loc("pair_hint")
    m.pairPanel.visible = true
    m.top.setFocus(true)

    m.pairTimer.control = "start"
end sub

sub closePhonePairing()
    m.pairTimer.control = "stop"
    m.pairTask = invalid
    m.pairActiveCode = ""
    m.pairPanel.visible = false
    if m.pairReturnToWelcome = true
        m.welcomeList.setFocus(true)
    else if m.view = "servers"
        m.serverList.setFocus(true)
    else if m.view = "settings"
        m.settingsList.setFocus(true)
    end if
end sub

sub askPairServerUrl()
    m.pairTimer.control = "stop"
    dialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    dialog.title = loc("pair_srv_title")
    dialog.text = defaultPairServer()
    dialog.buttons = ["OK", "Cancel"]
    dialog.observeField("buttonSelected", "onPairServerDone")
    m.fieldDialog = dialog
    m.top.dialog = dialog
end sub

sub onPairServerDone(event as Object)
    choice = event.getData()
    val = m.fieldDialog.text.Trim()
    closeDialog()
    if choice = 0 and val <> ""
        prefWrite("pairServer", val)
        m.pairStep.text = loc1("pair_step", val)
    end if
    if m.pairPanel.visible
        m.top.setFocus(true)
        m.pairTimer.control = "start"
    end if
end sub

sub onPairTimer()
    if not m.pairPanel.visible or m.pairActiveCode = "" then return
    m.pairPolls = m.pairPolls + 1
    if m.pairPolls > 100
        closePhonePairing()
        return
    end if

    task = CreateObject("roSGNode", "PairingTask")
    task.server = defaultPairServer()
    task.code = m.pairActiveCode
    task.observeField("status", "onPairStatus")
    m.pairTask = task
    task.control = "RUN"
end sub

sub onPairStatus(event as Object)
    status = event.getData()
    if status = "" or not m.pairPanel.visible then return
    task = event.getRoSGNode()
    if not task.isSameNode(m.pairTask) then return

    if status = "paired" and task.payload <> invalid
        m.pairTimer.control = "stop"
        p = task.payload
        mode = "m3u"
        if p.mode = "xtream" then mode = "xtream"
        name = valueOrEmpty(p.name)
        if name = ""
            if mode = "xtream" then name = shortHost(valueOrEmpty(p.host)) else name = shortHost(valueOrEmpty(p.url))
        end if
        if name = "" then name = "Playlist"

        src = newSource(name, mode)
        src.host = valueOrEmpty(p.host)
        src.user = valueOrEmpty(p.user)
        src.pass = valueOrEmpty(p.pass)
        src.url = valueOrEmpty(p.url)
        src.epgUrl = valueOrEmpty(p.epgUrl)
        src.enabled = true

        list = sourceList()
        list.Push(src)
        saveSourceList(list)

        if valueOrEmpty(p.tmdbToken) <> "" then prefWrite("tmdbToken", p.tmdbToken)

        m.pairStatus.text = loc("pair_received")
        trackEvent("pair_success", mode)
        m.pairPanel.visible = false
        hideWelcome()
        m.serverPanel.visible = false
        loadPlaylist(true)
    end if
end sub

' ------------------------------------------------- Estatisticas anonimas (opt-out)

sub trackEvent(eventName as String, bucket = "default" as String)
    if not analyticsEnabled() then return
    srv = defaultPairServer()
    if srv = "" then return
    if m.analyticsTasks = invalid then m.analyticsTasks = []
    ' Mantem referencias ativas para eventos seguidos nao se cancelarem no GC.
    kept = []
    for each t in m.analyticsTasks
        if t.state <> "stop" then kept.Push(t)
    end for
    if kept.Count() >= 6 then kept.Shift()
    task = CreateObject("roSGNode", "AnalyticsTask")
    task.server = srv
    task.eventName = eventName
    task.bucket = bucket
    kept.Push(task)
    m.analyticsTasks = kept
    task.control = "RUN"
end sub

' Estado compacto para clique direto no simulador (sem efeito na TV real).
sub emitSimState()
    f = "other"
    if m.introOverlay <> invalid and m.introOverlay.visible
        f = "intro"
    else if m.aboutPanel.visible
        f = "about"
    else if m.pairPanel.visible
        f = "pair"
    else if m.welcomePanel.visible
        f = "welcome"
    else if m.videoMode = "full"
        f = "video"
    else if m.tabBar.isInFocusChain()
        f = "tabs"
    else if m.navList.isInFocusChain() and m.view = "browse"
        f = "nav"
    else if m.settingsList.isInFocusChain()
        f = "settings"
    else if m.serverList.isInFocusChain()
        f = "servers"
    else if m.view = "browse" and activeBrowseList().isInFocusChain()
        f = "list"
    else if m.view = "home" and m.rowList.isInFocusChain()
        f = "home"
    end if
    ti = tabIndexOf(m.tabId)
    if m.tabBar.isInFocusChain() and m.tabBar.itemFocused >= 0 then ti = m.tabBar.itemFocused
    ni = navPosition()
    if ni < 0 then ni = 0
    if m.simNavTop = invalid then m.simNavTop = 0
    if ni < m.simNavTop then m.simNavTop = ni
    if ni > m.simNavTop + 9 then m.simNavTop = ni - 9
    si = m.settingsList.itemFocused
    if si < 0 then si = 0
    if m.simSetTop = invalid then m.simSetTop = 0
    if si < m.simSetTop then m.simSetTop = si
    if si > m.simSetTop + 6 then m.simSetTop = si - 6
    wi = m.welcomeList.itemFocused
    if wi < 0 then wi = 0
    srv = m.serverList.itemFocused
    if srv < 0 then srv = 0
    vm = "g"
    if m.browseKind = "canais" or viewModeFor(m.browseKind) = "list" then vm = "l"
    sf = "0"
    if m.view = "series" and m.seriesFavBtn <> invalid and m.seriesFavBtn.visible then sf = "1"
    line = f + "," + m.view + "," + m.tabId + "," + m.browseKind + "," + ti.ToStr() + "," + ni.ToStr() + "," + m.simNavTop.ToStr() + "," + m.currentItem.ToStr() + "," + m.viewTopRow.ToStr() + "," + si.ToStr() + "," + m.simSetTop.ToStr() + "," + wi.ToStr() + "," + srv.ToStr() + "," + vm + "," + sf
    if m.lastSimLine = line then return
    m.lastSimLine = line
    print "[sim] " + line
end sub
