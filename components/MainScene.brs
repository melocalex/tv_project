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
    m.pairQr = m.top.findNode("pairQr")
    m.pairQrCaption = m.top.findNode("pairQrCaption")
    m.pairTimer = m.top.findNode("pairTimer")
    m.pairTimer.observeField("fire", "onPairTimer")
    m.remoteTimer = m.top.findNode("remoteTimer")
    m.remoteTimer.observeField("fire", "onRemoteTimer")
    m.remoteSessionTimer = m.top.findNode("remoteSessionTimer")
    m.remoteSessionTimer.observeField("fire", "onRemoteSessionTimer")
    m.pairTask = invalid
    m.pairActiveCode = ""
    m.pairPolls = 0
    m.pairModeRemote = false
    m.remoteActive = false
    m.remoteCode = ""
    m.remoteToken = ""
    m.remoteBusy = false
    m.remoteIdleTicks = 0
    m.remoteLastItems = []
    m.remoteTask = invalid
    m.remoteSessionTask = invalid
    m.remoteResultsTask = invalid
    m.remoteSeriesTask = invalid
    m.remoteSeriesReqTitle = ""
    m.remoteSearchPending = false
    m.remotePendingQuery = ""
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

sub signalLaunchDone()
    if m.launchSignaled = true then return
    m.launchSignaled = true
    m.top.signalBeacon("AppLaunchComplete")
    trackEvent("app_launch", activeLang())
end sub

sub onPlaylistStatus(event as Object)
    status = event.getData()
    if status = "" then return
    hideLoadingPanel()

    if status = "onboarding"
        if m.task.uiConfig <> invalid then m.config = m.task.uiConfig
        if m.welcomeDialogOpen <> true
            m.welcomeDialogOpen = true
            m.top.signalBeacon("AppDialogInitiate")
        end if
        signalLaunchDone()
        showWelcome()
        applyLaunchArgs()
        return
    end if

    if status <> "ok"
        m.statusLabel.text = status + Chr(10) + loc("load_err_hint")
        m.rowList.visible = false
        signalLaunchDone()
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
    if isLowMemoryDevice()
        if m.maxLoaded > 4 then m.maxLoaded = 4
        if m.maxLoadedItems > 2000 then m.maxLoadedItems = 2000
    end if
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
    ' A Roku mede a abertura do canal ate aqui (console: AppLaunchComplete).
    if m.launchSignaled <> true
        signalLaunchDone()
        print "[registry] " + registryBytes().ToStr() + " de 16384 bytes"
    end if

    if m.task.warning <> "" then m.hintLabel.text = m.task.warning

    ' Numa secao, o foco vai para as categorias, com a aberta marcada: a
    ' lista de categorias e o mapa da secao. No Inicio, para a primeira linha.
    enterTab()

    applyLaunchArgs()
    if m.pendingDeepLink <> invalid
        pendingDl = m.pendingDeepLink
        m.pendingDeepLink = invalid
        handleDeepLink(pendingDl)
    end if
    autoStartLastChannel()
end sub

function isLowMemoryDevice() as Boolean
    if m.lowMemChecked = true then return m.isLowMem
    m.lowMemChecked = true
    m.isLowMem = false
    memMon = CreateObject("roAppMemoryMonitor")
    if memMon <> invalid
        if FindMemberFunction(memMon, "GetChannelMemoryLimit") <> invalid
            lim = memMon.GetChannelMemoryLimit()
            if lim <> invalid and lim.maxForegroundMemory <> invalid and lim.maxForegroundMemory > 0
                ' Trata tanto retorno em KB (512 MB ~<= 260000 KB) quanto em MB (<= 260 MB).
                if lim.maxForegroundMemory < 2048
                    m.isLowMem = (lim.maxForegroundMemory <= 260)
                else
                    m.isLowMem = (lim.maxForegroundMemory <= 260000)
                end if
                return m.isLowMem
            end if
        end if
        if FindMemberFunction(memMon, "GetChannelAvailableMemory") <> invalid
            availKb = memMon.GetChannelAvailableMemory()
            if availKb <> invalid and availKb > 0 and availKb < 160000
                m.isLowMem = true
            end if
        end if
    end if
    return m.isLowMem
end function

' Respeita Ajustes > Acessibilidade > Reproducao automatica do Roku (OS 12.5.5+).
function isSystemAutoPlayAllowed() as Boolean
    if m.deviceInfo = invalid then return true
    if FindMemberFunction(m.deviceInfo, "isAutoPlayEnabled") = invalid then return true
    return m.deviceInfo.isAutoPlayEnabled()
end function

sub autoStartLastChannel()
    if m.autoStarted = true then return
    m.autoStarted = true
    if not isSystemAutoPlayAllowed() then return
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

function findKnownDeepLinkItem(contentId as String) as Dynamic
    for each entry in progressList()
        if entry.key = contentId or (entry.seriesId <> invalid and entry.seriesId = contentId)
            resolved = resolveFavoriteUrl(entry)
            if resolved <> ""
                out = {}
                for each k in entry
                    out[k] = entry[k]
                end for
                out.url = resolved
                return out
            end if
        end if
    end for
    for each entry in favoritesList()
        resolved = resolveFavoriteUrl(entry)
        if resolved <> "" and (mediaKey(resolved) = contentId or (entry.streamId <> invalid and entry.streamId = contentId))
            out = {}
            for each k in entry
                out[k] = entry[k]
            end for
            out.url = resolved
            return out
        end if
    end for
    return invalid
end function

sub onInputArgs(event as Object)
    args = event.getData()
    if args = invalid then return
    if args.ptr <> invalid and args.ptr <> ""
        handlePointerInput(args)
        return
    end if
    if m.sectionRoots = invalid and not m.welcomePanel.visible
        m.pendingDeepLink = args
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
    if m.remoteActive = true then stopPhoneRemote()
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
    if args = invalid then return
    ' Roku Channel Store certification: validate contentId + mediaType.
    if (args.contentId <> invalid and args.contentId <> "") or (args.mediaType <> invalid and args.mediaType <> "")
        dl = validateDeepLink(args)
        if not dl.ok
            if m.sectionRoots <> invalid
                hideWelcome()
                selectTab("inicio")
                enterTab()
            end if
            m.hintLabel.text = loc("deeplink_invalid")
            return
        end if
        if LCase(dl.contentId) = "demo" and dl.mediaType = "livefeed"
            playPublicDemoStream(dl.contentId)
            return
        end if
        ' Procura item conhecido em progresso/favoritos para retomar sem dialogo.
        saved = findKnownDeepLinkItem(dl.contentId)
        if saved <> invalid
            hideWelcome()
            node = CreateObject("roSGNode", "ChannelContent")
            node.setFields({
                title: valueOrEmpty(saved.name),
                url: valueOrEmpty(saved.url),
                HDPOSTERURL: valueOrEmpty(saved.logo),
                groupName: valueOrEmpty(saved.group),
                sectionName: valueOrEmpty(saved.section),
                streamFormat: valueOrEmpty(saved.streamFormat),
                sourceId: valueOrEmpty(saved.source)
            })
            if node.sectionName = "" then node.sectionName = "filmes"
            if node.streamFormat = "" then node.streamFormat = "hls"
            startAt = 0
            if saved.position <> invalid and saved.position > 0 then startAt = saved.position
            playDirectNode(node, startAt)
            return
        end if
        if m.sectionRoots <> invalid
            hideWelcome()
            selectTab("inicio")
            enterTab()
        end if
        m.hintLabel.text = loc("deeplink_invalid")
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
            if not isLivePlayback()
                targetPos = m.video.position - 15
                if targetPos < 0 then targetPos = 0
                m.video.seek = targetPos
                showOverlay(loc("replay_back_15"), false)
                return true
            end if
            showOverlay(loc("replay_live"), false)
            return true
        else if key = "options"
            ' Regra 4.4: * pertence ao Roku durante o video, exceto com UI do app visivel.
            if m.nowPlaying.visible
                openPlayerOptions()
                return true
            end if
            return false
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
            m.hintLabel.text = loc("ui_search_right")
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

' Estado compacto para clique direto no simulador (no-op em builds de TV real).
sub emitSimState()
    if m.config = invalid or valueOrEmpty(m.config.imageProxy) = "" then return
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
