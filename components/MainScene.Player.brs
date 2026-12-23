' ---------------------------------------------------------------- player

sub playCurrent(fresh as Boolean, startAt = -1 as Integer)
    item = currentNode()
    if item = invalid then return
    if item.streamFormat = "unsupported"
        m.hintLabel.text = loc("err_unsupported_fmt")
        showSimpleMessage(titleCase(item.title), loc("err_unsupported_fmt"))
        return
    end if

    if fresh
        m.retries = 0
        if m.triedBackupSwitch <> true then m.triedBackupUrls = {}
        m.triedBackupSwitch = false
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
        if m.playingItemNode <> invalid and m.playingItemNode.url <> item.url
            m.lastChannelRef = {
                name: m.playingItemNode.title,
                logo: posterOf(m.playingItemNode),
                url: m.playingItemNode.url,
                group: groupOf(m.playingItemNode),
                streamFormat: m.playingItemNode.streamFormat,
                section: sectionOf(m.playingItemNode),
                source: valueOrEmpty(m.playingItemNode.sourceId),
                streamId: valueOrEmpty(m.playingItemNode.streamId)
            }
        end if
        m.playingItemNode = item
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
    applyStreamHeaders(content, item)
    ' Retomar: a Roku comeca do segundo pedido, sem tocar o inicio antes.
    if startAt > 0 then content.PlayStart = startAt
    if fresh
        if startAt > 0 then m.lastGoodPos = startAt else m.lastGoodPos = 0
    end if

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
sub applyStreamHeaders(content as Object, item as Object)
    headers = []
    if item.httpUserAgent <> invalid and item.httpUserAgent <> "" then headers.Push("User-Agent:" + item.httpUserAgent)
    if item.httpReferrer <> invalid and item.httpReferrer <> "" then headers.Push("Referer:" + item.httpReferrer)
    if headers.Count() > 0 then content.HttpHeaders = headers
end sub

sub saveNowProgress()
    item = m.nowItem
    if item = invalid then return
    position = m.video.position
    duration = m.video.duration
    if duration <= 0 or position < 30 then return
    m.lastGoodPos = Int(position)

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
    dialog.buttons = [loc1("ui_resume_from", timeOf(entry.position)), loc("ui_restart")]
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
        buttons.Push(loc1("ui_audio_lbl", currentAudioName()))
        m.optionIds.Push("audio")
    end if
    if subtitles <> invalid and subtitles.Count() > 0
        buttons.Push(loc1("ui_cc_lbl", currentSubtitleName()))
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
    dialog.title = loc("ui_audio")
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onAudioChosen")
    dialog.observeField("wasClosed", "onPlayerDialogClosed")
    m.top.dialog = dialog
end sub

sub onAudioChosen(event as Object)
    track = m.video.availableAudioTracks[event.getData()]
    closeDialog()
    m.video.audioTrack = track.Track
    if track.Language <> invalid and track.Language <> "" then setPreferredAudioLang(track.Language)
    showOverlay(loc1("ui_audio_lbl", trackLabel(track.Language, track.Name, event.getData())), false)
end sub

sub openSubtitleChoice()
    tracks = m.video.availableSubtitleTracks
    sysMode = m.video.globalCaptionMode
    if m.deviceInfo <> invalid and FindMemberFunction(m.deviceInfo, "GetCaptionsMode") <> invalid
        gm = m.deviceInfo.GetCaptionsMode()
        if gm <> invalid and gm <> "" then sysMode = gm
    end if
    isTv = false
    if m.deviceInfo <> invalid and FindMemberFunction(m.deviceInfo, "GetModelType") <> invalid
        isTv = (m.deviceInfo.GetModelType() = "TV")
    end if

    m.captionActions = []
    buttons = []
    modes = [
        { id: "mode:Off", label: loc("cc_off"), mode: "Off" },
        { id: "mode:Instant replay", label: loc("cc_replay"), mode: "Instant replay" }
    ]
    if isTv then modes.Push({ id: "mode:When mute", label: loc("cc_mute"), mode: "When mute" })
    if tracks.Count() = 0 then modes.Push({ id: "mode:On", label: loc("cc_on"), mode: "On" })

    for each entry in modes
        lbl = entry.label
        if LCase(sysMode) = LCase(entry.mode) then lbl = "• " + lbl
        buttons.Push(lbl)
        m.captionActions.Push(entry.id)
    end for

    current = m.video.currentSubtitleTrack
    for index = 0 to tracks.Count() - 1
        label = trackLabel(tracks[index].Language, tracks[index].Description, index)
        if LCase(sysMode) = "on" and tracks[index].TrackName = current then label = "• " + label
        buttons.Push(label)
        m.captionActions.Push("track:" + index.ToStr())
    end for

    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("cc_title")
    dialog.buttons = buttons
    dialog.observeField("buttonSelected", "onSubtitleChosen")
    dialog.observeField("wasClosed", "onPlayerDialogClosed")
    m.top.dialog = dialog
end sub

sub setSystemCaptionMode(mode as String)
    m.video.globalCaptionMode = mode
    if m.deviceInfo <> invalid and FindMemberFunction(m.deviceInfo, "SetCaptionsMode") <> invalid
        m.deviceInfo.SetCaptionsMode(mode)
    end if
end sub

sub onSubtitleChosen(event as Object)
    choice = event.getData()
    closeDialog()
    if m.captionActions = invalid or choice < 0 or choice >= m.captionActions.Count() then return
    action = m.captionActions[choice]
    if action.Left(5) = "mode:"
        mode = action.Mid(5)
        if mode = "Off" then setPreferredSubtitleLang("off")
        setSystemCaptionMode(mode)
        showOverlay(loc("cc_title") + ": " + mode, false)
        return
    end if
    trackIdx = action.Mid(6).ToInt()
    track = m.video.availableSubtitleTracks[trackIdx]
    if track <> invalid
        m.video.subtitleTrack = track.TrackName
        if track.Language <> invalid and track.Language <> "" then setPreferredSubtitleLang(track.Language)
        setSystemCaptionMode("On")
        showOverlay(loc("cc_title") + ": " + trackLabel(track.Language, track.Description, trackIdx), false)
    end if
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
    if not isSystemAutoPlayAllowed() or not livePreviewEnabled(not isLowMemoryDevice()) then return
    ' Com a busca aberta a caixa da previa nem aparece. Com o foco nas abas,
    ' Canais aberto pela passagem do foco nao gasta a tela da conta.
    if m.searchLive = true or m.tabBar.isInFocusChain() then return
    m.previewTimer.control = "start"
end sub

sub onPreviewTimer()
    if m.videoMode = "full" or m.videoMode = "awake" or m.searchLive = true then return
    if not isSystemAutoPlayAllowed() or not livePreviewEnabled(not isLowMemoryDevice()) then return

    item = currentNode()
    if item = invalid or item.url = invalid or item.url = "" then return
    if m.videoMode = "preview" and m.previewUrl = item.url then return

    content = CreateObject("roSGNode", "ContentNode")
    content.title = titleCase(item.title)
    content.url = item.url
    content.streamFormat = item.streamFormat
    applyStreamHeaders(content, item)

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
        showOverlay(loc("ui_only_channel"), false)
        return
    end if

    if m.directPlayItem <> invalid
        dpUrl = valueOrEmpty(m.directPlayItem.url)
        for dIdx = 0 to count - 1
            cNode = container.getChild(dIdx)
            if cNode <> invalid and cNode.url = dpUrl
                m.currentItem = dIdx
                exit for
            end if
        end for
        m.directPlayItem = invalid
    end if

    m.currentItem = (m.currentItem + delta + count) MOD count
    if m.view = "browse"
        activeBrowseList().jumpToItem = m.currentItem
    else
        m.rowList.jumpToRowItem = [m.currentRow, m.currentItem]
    end if
    playCurrent(true)
end sub

sub applyPreferredTracks()
    if m.video.content = invalid then return
    curUrl = valueOrEmpty(m.video.content.url)
    if curUrl = "" or m.tracksAppliedForUrl = curUrl then return
    m.tracksAppliedForUrl = curUrl

    wantAudio = preferredAudioLang()
    if wantAudio <> "" and m.video.availableAudioTracks <> invalid
        for each trk in m.video.availableAudioTracks
            if trk.Language <> invalid and LCase(trk.Language).Left(2) = wantAudio.Left(2)
                m.video.audioTrack = trk.Track
                exit for
            end if
        end for
    end if

    wantSub = preferredSubtitleLang()
    if wantSub = "off"
        setSystemCaptionMode("Off")
    else if wantSub <> "" and m.video.availableSubtitleTracks <> invalid
        for each strk in m.video.availableSubtitleTracks
            if strk.Language <> invalid and LCase(strk.Language).Left(2) = wantSub.Left(2)
                m.video.subtitleTrack = strk.TrackName
                setSystemCaptionMode("On")
                exit for
            end if
        end for
    end if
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
        showOverlay(loc("ui_loading_short"), false)
    else if state = "playing"
        m.retries = 0
        applyPreferredTracks()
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
        if isLivePlayback() and trySiblingBackupChannel(item) then return
        stopPlayback()
        name = ""
        if item <> invalid then name = titleCase(item.title) + ": "
        m.hintLabel.text = name + reason + "  ·  desisti depois de " + Str(m.maxRetries).Trim() + " tentativas"
        return
    end if

    m.retries = m.retries + 1
    showOverlay(reason + "  ·  reconectando " + Str(m.retries).Trim() + "/" + Str(m.maxRetries).Trim(), true)

    if not isLivePlayback() and m.video.position > 0 then m.lastGoodPos = Int(m.video.position)
    m.video.control = "stop"
    m.retryTimer.control = "stop"
    m.retryTimer.control = "start"
end sub

function trySiblingBackupChannel(item as Dynamic) as Boolean
    if item = invalid then return false
    container = currentContainer()
    if container = invalid then return false
    if m.triedBackupUrls = invalid then m.triedBackupUrls = {}
    m.triedBackupUrls[valueOrEmpty(item.url)] = true
    baseName = sortKeyOf(qualityOf(item.title).name)
    if baseName.Len() < 3 then return false
    for idx = 0 to container.getChildCount() - 1
        cand = container.getChild(idx)
        if cand <> invalid and valueOrEmpty(cand.url) <> "" and not m.triedBackupUrls.DoesExist(cand.url)
            if sortKeyOf(qualityOf(cand.title).name) = baseName
                m.triedBackupUrls[cand.url] = true
                m.triedBackupSwitch = true
                m.currentItem = idx
                if m.view = "browse" then activeBrowseList().jumpToItem = idx
                playCurrent(true)
                showOverlay(loc1("ui_backup_switch", titleCase(cand.title)), false)
                return true
            end if
        end if
    end for
    return false
end function

sub onRetryTimer()
    resumeAt = -1
    if not isLivePlayback() and m.lastGoodPos <> invalid and m.lastGoodPos > 0 then resumeAt = m.lastGoodPos
    playCurrent(false, resumeAt)
end sub

' Volta para o canal anterior por identidade estavel (servidor + URL/id),
' com fallback para a posicao antiga em memoria (m.lastRow/m.lastItem).
sub lastChannel()
    if m.lastChannelRef <> invalid and valueOrEmpty(m.lastChannelRef.url) <> ""
        ref = m.lastChannelRef
        container = currentContainer()
        if container <> invalid
            for idx = 0 to container.getChildCount() - 1
                cand = container.getChild(idx)
                sameSrc = (valueOrEmpty(cand.sourceId) = valueOrEmpty(ref.source))
                if sameSrc and (cand.url = ref.url or (valueOrEmpty(ref.streamId) <> "" and valueOrEmpty(cand.streamId) = valueOrEmpty(ref.streamId)))
                    m.directPlayItem = invalid
                    m.currentItem = idx
                    if m.view = "browse"
                        activeBrowseList().jumpToItem = idx
                    else
                        m.rowList.jumpToRowItem = [m.currentRow, idx]
                    end if
                    playCurrent(true)
                    return
                end if
            end for
        end if
        node = CreateObject("roSGNode", "ChannelContent")
        node.setFields({
            title: valueOrEmpty(ref.name),
            url: valueOrEmpty(ref.url),
            HDPOSTERURL: valueOrEmpty(ref.logo),
            groupName: valueOrEmpty(ref.group),
            sectionName: valueOrEmpty(ref.section),
            streamFormat: valueOrEmpty(ref.streamFormat),
            sourceId: valueOrEmpty(ref.source),
            streamId: valueOrEmpty(ref.streamId)
        })
        if node.sectionName = "" then node.sectionName = "canais"
        if node.streamFormat = "" then node.streamFormat = "hls"
        playDirectNode(node, -1)
        return
    end if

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
