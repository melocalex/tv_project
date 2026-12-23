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
