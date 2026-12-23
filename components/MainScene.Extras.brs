' ----------------------------------------------------------------- fotos

' Modo Fotos (PhotoMode): tela cheia por cima de tudo, com o foco nele.
' A previa para antes, porque o Roku decodifica um video por vez e as fotos
' tambem precisam da memoria.
sub openPhotos()
    stopPreview()
    m.photoMode.visible = true
    m.photoMode.active = true
    m.photoMode.setFocus(true)
end sub

sub onPhotosClosed()
    m.photoMode.active = false
    m.photoMode.visible = false
    backToSettings("fotos")
end sub

' O mesmo modo Ambiente do protetor de tela, aberto pelo menu: para ver sem
' esperar a TV ficar ociosa.
sub openAmbient()
    stopPreview()
    m.ambientMode.visible = true
    m.ambientMode.active = true
    m.ambientMode.setFocus(true)
end sub

sub onAmbientClosed()
    m.ambientMode.active = false
    m.ambientMode.visible = false
    backToSettings("ambiente")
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
        m.radioDimTitle.text = loc("ui_audio_only")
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
    labels = [loc("ui_sleep_off_btn"), "15 min", "30 min", "60 min", "90 min"]
    for idx = 0 to m.sleepChoices.Count() - 1
        if m.sleepMinutes = m.sleepChoices[idx] and (idx > 0 or m.sleepMinutes = 0)
            labels[idx] = "• " + labels[idx]
        end if
    end for
    dialog = CreateObject("roSGNode", "StandardMessageDialog")
    dialog.title = loc("ui_sleep_title")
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
    if m.welcomeDialogOpen = true
        m.welcomeDialogOpen = false
        m.top.signalBeacon("AppDialogComplete")
    end if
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
    m.langCodes = ["pt", "es", "en", "fr", "de"]
    cur = activeLang()
    buttons = ["Português (Brasil)", "Español", "English", "Français", "Deutsch"]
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
    return "https://libretv-pair.pairing-worker.workers.dev"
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
    m.pairModeRemote = false
    m.pairActiveCode = generatePairCode()
    m.pairPolls = 0
    m.pairBusy = false
    srv = defaultPairServer()

    m.pairTitle.text = loc("pair_title")
    m.pairStep.text = loc1("pair_step", srv)
    m.pairCode.text = m.pairActiveCode.Left(3) + "   " + m.pairActiveCode.Mid(3)
    m.pairStatus.text = loc("pair_waiting")
    m.pairHint.text = loc("pair_hint")
    if m.pairQr <> invalid then m.pairQr.uri = srv + "/api/qr?code=" + m.pairActiveCode
    if m.pairQrCaption <> invalid then m.pairQrCaption.text = loc("pair_qr_caption")
    m.pairPanel.visible = true
    m.top.setFocus(true)

    m.pairTimer.control = "start"
end sub

sub closePhonePairing()
    m.pairTimer.control = "stop"
    m.pairTask = invalid
    m.pairBusy = false
    m.pairActiveCode = ""
    m.pairModeRemote = false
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
        if m.pairQr <> invalid and m.pairActiveCode <> "" then m.pairQr.uri = val + "/api/qr?code=" + m.pairActiveCode
    end if
    if m.pairPanel.visible
        m.top.setFocus(true)
        if m.pairModeRemote <> true then m.pairTimer.control = "start"
    end if
end sub

sub onPairTimer()
    if not m.pairPanel.visible or m.pairActiveCode = "" then return
    ' Uma requisicao por vez para nao perder resposta tardia (servidor apaga na 1a leitura).
    if m.pairBusy = true then return
    m.pairPolls = m.pairPolls + 1
    if m.pairPolls > 100
        closePhonePairing()
        return
    end if

    m.pairBusy = true
    task = CreateObject("roSGNode", "PairingTask")
    task.server = defaultPairServer()
    task.code = m.pairActiveCode
    task.observeField("status", "onPairStatus")
    m.pairTask = task
    task.control = "RUN"
end sub

sub onPairStatus(event as Object)
    status = event.getData()
    if status = "" then return
    task = event.getRoSGNode()
    if m.pairTask <> invalid and not task.isSameNode(m.pairTask) then return
    m.pairBusy = false
    if not m.pairPanel.visible then return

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

        pairedCode = m.pairActiveCode
        pairedTok = valueOrEmpty(p.companionToken)

        m.pairStatus.text = loc("pair_received")
        trackEvent("pair_success", mode)
        m.pairPanel.visible = false
        hideWelcome()
        m.serverPanel.visible = false
        loadPlaylist(true)

        if pairedCode <> "" and pairedTok <> ""
            startPhoneRemote(pairedCode, pairedTok)
        end if
    end if
end sub

' ------------------------------------------------- Companheiro Mobile Autenticado

function generateCompanionToken() as String
    chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789"
    out = ""
    for i = 1 to 24
        out = out + Mid(chars, Rnd(chars.Len()), 1)
    end for
    return out
end function

function tvDeviceName() as String
    if m.deviceInfo <> invalid
        if FindMemberFunction(m.deviceInfo, "GetModelDisplayName") <> invalid
            nm = m.deviceInfo.GetModelDisplayName()
            if nm <> invalid and nm <> "" then return nm
        end if
        if FindMemberFunction(m.deviceInfo, "GetModel") <> invalid
            mdl = m.deviceInfo.GetModel()
            if mdl <> invalid and mdl <> "" then return "Roku " + mdl
        end if
    end if
    return "Roku TV"
end function

sub togglePhoneRemote(settingsIdx as Integer)
    if m.remoteActive = true
        stopPhoneRemote()
        m.hintLabel.text = loc("ui_remote_off")
        showSettings()
        m.settingsList.jumpToItem = settingsIdx
        m.settingsList.setFocus(true)
        return
    end if
    code = generatePairCode()
    tok = generateCompanionToken()
    startPhoneRemote(code, tok)
    m.pairReturnToWelcome = false
    m.pairModeRemote = true
    m.pairActiveCode = code
    srv = defaultPairServer()
    m.pairTitle.text = loc("pair_remote_title")
    m.pairStep.text = loc1("pair_remote_step", srv)
    m.pairCode.text = code.Left(3) + "   " + code.Mid(3)
    m.pairStatus.text = loc("pair_remote_status")
    m.pairHint.text = loc("pair_hint")
    if m.pairQr <> invalid then m.pairQr.uri = srv + "/api/qr?code=" + code + "&tab=remote&t=" + tok
    if m.pairQrCaption <> invalid then m.pairQrCaption.text = loc("pair_qr_caption")
    m.pairPanel.visible = true
    m.top.setFocus(true)
end sub

sub startPhoneRemote(code as String, token as String)
    if code = "" or token = "" then return
    m.remoteActive = true
    m.remoteCode = code
    m.remoteToken = token
    m.remoteBusy = false
    m.remoteIdleTicks = 0
    m.remoteTimer.control = "start"
    m.remoteSessionTimer.control = "start"
    postRemoteSession(true)
    m.hintLabel.text = loc1("ui_remote_on", code.Left(3) + "-" + code.Mid(3))
end sub

sub stopPhoneRemote()
    wasCode = m.remoteCode
    wasTok = m.remoteToken
    m.remoteActive = false
    m.remoteBusy = false
    m.remoteCode = ""
    m.remoteToken = ""
    m.remoteTask = invalid
    m.remoteSeriesTask = invalid
    m.remoteSearchPending = false
    m.remoteTimer.control = "stop"
    m.remoteSessionTimer.control = "stop"
    if wasCode <> "" and wasTok <> ""
        task = CreateObject("roSGNode", "RemoteTask")
        task.mode = "session"
        task.server = defaultPairServer()
        task.code = wasCode
        task.token = wasTok
        task.bodyJson = FormatJson({ active: false })
        m.remoteSessionTask = task
        task.control = "RUN"
    end if
end sub

function buildNowPlayingPayload() as Dynamic
    if m.video = invalid then return invalid
    st = valueOrEmpty(m.video.state)
    if st = "" or st = "none" or st = "stopped" then return invalid
    item = currentNode()
    if item = invalid then return invalid
    return {
        title: valueOrEmpty(item.title),
        section: sectionOf(item),
        state: st,
        pos: Int(m.video.position),
        dur: Int(m.video.duration),
        poster: posterOf(item)
    }
end function

sub postRemoteSession(isActive as Boolean)
    if m.remoteCode = "" or m.remoteToken = "" then return
    counts = { canais: 0, filmes: 0, series: 0 }
    if m.sectionCounts <> invalid
        if m.sectionCounts.canais <> invalid then counts.canais = m.sectionCounts.canais.items
        if m.sectionCounts.filmes <> invalid then counts.filmes = m.sectionCounts.filmes.items
        if m.sectionCounts.series <> invalid then counts.series = m.sectionCounts.series.items
    end if
    profs = []
    for each pf in profilesList()
        profs.Push({ id: pf.id, name: pf.name })
    end for
    body = {
        active: isActive,
        deviceName: tvDeviceName(),
        view: m.view,
        activeProfileId: activeProfileId(),
        profiles: profs,
        canais: counts.canais,
        filmes: counts.filmes,
        series: counts.series
    }
    np = buildNowPlayingPayload()
    if np <> invalid then body.nowPlaying = np
    task = CreateObject("roSGNode", "RemoteTask")
    task.mode = "session"
    task.server = defaultPairServer()
    task.code = m.remoteCode
    task.token = m.remoteToken
    task.bodyJson = FormatJson(body)
    m.remoteSessionTask = task
    task.control = "RUN"
end sub

sub onRemoteSessionTimer()
    if m.remoteActive <> true then return
    postRemoteSession(true)
end sub

sub onRemoteTimer()
    if m.remoteActive <> true or m.remoteCode = "" or m.remoteToken = "" then return
    if m.remoteBusy = true then return
    m.remoteIdleTicks = m.remoteIdleTicks + 1
    ' Para sozinho apos ~15 min sem comandos (360 x 2.5s) para poupar rede e RAM.
    if m.remoteIdleTicks > 360
        stopPhoneRemote()
        return
    end if
    m.remoteBusy = true
    task = CreateObject("roSGNode", "RemoteTask")
    task.mode = "poll"
    task.server = defaultPairServer()
    task.code = m.remoteCode
    task.token = m.remoteToken
    task.observeField("status", "onRemoteCmdStatus")
    m.remoteTask = task
    task.control = "RUN"
end sub

sub onRemoteCmdStatus(event as Object)
    status = event.getData()
    if status = "" then return
    task = event.getRoSGNode()
    if m.remoteTask <> invalid and not task.isSameNode(m.remoteTask) then return
    m.remoteBusy = false
    if status = "unauthorized"
        stopPhoneRemote()
        return
    end if
    if status = "command" and task.payload <> invalid
        m.remoteIdleTicks = 0
        handleRemoteCmd(task.payload)
    end if
end sub

sub handleRemoteCmd(cmd as Object)
    action = valueOrEmpty(cmd.action)
    if action = "disconnect"
        stopPhoneRemote()
        return
    else if action = "select_profile"
        pid = valueOrEmpty(cmd.profileId)
        setActiveProfile(pid)
        if m.view = "home" then showHome()
        postRemoteSession(true)
        return
    else if action = "create_profile"
        nm = valueOrEmpty(cmd.name).Trim()
        if nm <> ""
            newId = createProfile(nm)
            if newId <> "" then setActiveProfile(newId)
        end if
        postRemoteSession(true)
        return
    else if action = "delete_profile"
        delId = valueOrEmpty(cmd.profileId)
        if delId <> ""
            deleteProfile(delId)
            if activeProfileId() = delId then setActiveProfile("")
        end if
        postRemoteSession(true)
        return
    else if action = "browse"
        handleRemoteBrowse(cmd)
        return
    else if action = "series_detail"
        handleRemoteSeriesDetail(cmd)
        return
    else if action = "key"
        k = valueOrEmpty(cmd.key)
        if k = "play_pause"
            onKeyEvent("play", true)
        else if k = "pause" and m.video <> invalid
            m.video.control = "pause"
        else if k = "resume" and m.video <> invalid
            m.video.control = "resume"
        else if k = "ch_up"
            zap(-1)
        else if k = "ch_down"
            zap(1)
        else if k = "fwd" and m.video <> invalid and not isLivePlayback()
            m.video.seek = m.video.position + 15
        else if k = "up" or k = "down" or k = "left" or k = "right" or k = "ok" or k = "back" or k = "replay"
            onKeyEvent(k, true)
        end if
        postRemoteSession(true)
        return
    else if action = "search"
        q = valueOrEmpty(cmd.query).Trim()
        if q.Len() < 2 then return
        m.remotePendingQuery = q
        if indexTotal() > 0
            startSearch()
            m.remoteSearchPending = true
            m.searchTask.firstKind = "filmes"
            m.searchTask.query = LCase(q)
        else
            publishRemoteResults(q, collectLocalRemoteItems(LCase(q), 24))
        end if
        return
    else if action = "play"
        playRemoteItem(cmd)
        postRemoteSession(true)
        return
    end if
end sub

sub handleRemoteBrowse(cmd as Object)
    sec = valueOrEmpty(cmd.section)
    if sec = "" then sec = "filmes"
    if sec = "favorites" or sec = "recents" or sec = "continue"
        entries = []
        if sec = "favorites" then entries = favoritesList()
        if sec = "recents" then entries = recentsList()
        if sec = "continue" then entries = progressList()
        nodes = []
        items = []
        holder = CreateObject("roSGNode", "ContentNode")
        for each entry in entries
            node = appendChannel(holder, entry, invalid, "hls", valueOrEmpty(entry.section), valueOrEmpty(entry.source))
            nodes.Push(node)
            items.Push(remoteMetaOf(node))
            if items.Count() >= 24 then exit for
        end for
        m.remoteLastItems = nodes
        postRemotePayload({ kind: "items", section: sec, items: items })
        return
    end if

    rootSec = sec
    musicOnly = false
    if sec = "musica"
        rootSec = "canais"
        musicOnly = true
    end if
    if m.sectionRoots = invalid or m.sectionRoots[rootSec] = invalid
        postRemotePayload({ kind: "categories", section: sec, categories: [] })
        return
    end if
    root = m.sectionRoots[rootSec]
    catIdx = -1
    if cmd.categoryIdx <> invalid then catIdx = cmd.categoryIdx

    if catIdx < 0
        cats = []
        for i = 0 to root.getChildCount() - 1
            row = root.getChild(i)
            if row <> invalid
                if not musicOnly or isMusicCategory(row.title)
                    cnt = row.getChildCount()
                    if row.categoryTotal <> invalid and row.categoryTotal > cnt then cnt = row.categoryTotal
                    cats.Push({ idx: i, title: valueOrEmpty(row.title), count: cnt })
                    if cats.Count() >= 80 then exit for
                end if
            end if
        end for
        postRemotePayload({ kind: "categories", section: sec, categories: cats })
        return
    end if

    if catIdx >= root.getChildCount()
        postRemotePayload({ kind: "items", section: sec, items: [] })
        return
    end if
    row = root.getChild(catIdx)
    nodes = []
    items = []
    for i = 0 to row.getChildCount() - 1
        node = row.getChild(i)
        if node <> invalid and valueOrEmpty(node.title) <> "" and (valueOrEmpty(node.url) <> "" or valueOrEmpty(node.seriesId) <> "")
            nodes.Push(node)
            items.Push(remoteMetaOf(node))
            if items.Count() >= 36 then exit for
        end if
    end for
    m.remoteLastItems = nodes
    postRemotePayload({ kind: "items", section: sec, title: valueOrEmpty(row.title), items: items })
end sub

sub handleRemoteSeriesDetail(cmd as Object)
    sid = valueOrEmpty(cmd.seriesId)
    if sid = "" then return
    m.remoteSeriesReqTitle = valueOrEmpty(cmd.title)
    task = CreateObject("roSGNode", "CategoryTask")
    task.mode = "series"
    task.sourceId = valueOrEmpty(cmd.sourceId)
    task.kind = "series"
    task.seriesId = sid
    task.observeField("status", "onRemoteSeriesStatus")
    m.remoteSeriesTask = task
    task.control = "RUN"
end sub

sub onRemoteSeriesStatus(event as Object)
    st = event.getData()
    if st = "" then return
    task = event.getRoSGNode()
    if m.remoteSeriesTask = invalid or not task.isSameNode(m.remoteSeriesTask) then return
    if st <> "ok" or task.seasons = invalid
        postRemotePayload({ kind: "series", title: m.remoteSeriesReqTitle, items: [] })
        return
    end if
    nodes = []
    items = []
    seasonsNode = task.seasons
    for sIdx = 0 to seasonsNode.getChildCount() - 1
        sRow = seasonsNode.getChild(sIdx)
        if sRow <> invalid
            sTitle = valueOrEmpty(sRow.title)
            for eIdx = 0 to sRow.getChildCount() - 1
                ep = sRow.getChild(eIdx)
                if ep <> invalid and valueOrEmpty(ep.url) <> ""
                    nodes.Push(ep)
                    meta = remoteMetaOf(ep)
                    meta.season = sTitle
                    meta.episode = valueOrEmpty(ep.episodeNumber)
                    meta.duration = valueOrEmpty(ep.durationText)
                    items.Push(meta)
                    if items.Count() >= 30 then exit for
                end if
            end for
        end if
        if items.Count() >= 30 then exit for
    end for
    m.remoteLastItems = nodes
    sMeta = task.seriesMeta
    plot = ""
    poster = ""
    if sMeta <> invalid
        plot = valueOrEmpty(sMeta.plot)
        poster = valueOrEmpty(sMeta.cover)
    end if
    postRemotePayload({ kind: "series", title: m.remoteSeriesReqTitle, plot: plot, poster: poster, items: items })
end sub

function remoteMetaOf(node as Object) as Object
    sec = sectionOf(node)
    nowTxt = valueOrEmpty(node.nowText)
    if sec = "canais" and nowTxt = "" and m.nowCache <> invalid
        k = epgKeyOf(node)
        if m.nowCache[k] <> invalid then nowTxt = valueOrEmpty(m.nowCache[k])
    end if
    return {
        title: valueOrEmpty(node.title),
        section: sec,
        sourceId: valueOrEmpty(node.sourceId),
        streamId: valueOrEmpty(node.streamId),
        seriesId: valueOrEmpty(node.seriesId),
        poster: posterOf(node),
        year: valueOrEmpty(node.yearText),
        rating: valueOrEmpty(node.ratingText),
        plot: valueOrEmpty(node.plotText),
        group: groupOf(node),
        nowText: nowTxt
    }
end function

function collectLocalRemoteItems(term as String, cap as Integer) as Object
    out = []
    if m.sectionRoots = invalid then return out
    for each secKey in ["filmes", "series", "canais"]
        root = m.sectionRoots[secKey]
        if root <> invalid
            for r = 0 to root.getChildCount() - 1
                row = root.getChild(r)
                if row <> invalid
                    for i = 0 to row.getChildCount() - 1
                        item = row.getChild(i)
                        if item <> invalid and valueOrEmpty(item.title) <> "" and LCase(item.title).Instr(term) >= 0
                            out.Push(item)
                            if out.Count() >= cap then return out
                        end if
                    end for
                end if
            end for
        end if
    end for
    return out
end function

sub publishRemoteResults(query as String, nodes as Object)
    m.remoteLastItems = nodes
    items = []
    for each node in nodes
        items.Push(remoteMetaOf(node))
    end for
    postRemotePayload({ kind: "items", query: query, items: items })
end sub

sub postRemotePayload(payload as Object)
    if m.remoteCode = "" or m.remoteToken = "" then return
    task = CreateObject("roSGNode", "RemoteTask")
    task.mode = "results"
    task.server = defaultPairServer()
    task.code = m.remoteCode
    task.token = m.remoteToken
    task.bodyJson = FormatJson(payload)
    m.remoteResultsTask = task
    task.control = "RUN"
end sub

sub playRemoteItem(cmd as Object)
    target = invalid
    wantStream = valueOrEmpty(cmd.streamId)
    wantSeries = valueOrEmpty(cmd.seriesId)
    wantTitle = LCase(valueOrEmpty(cmd.title))
    if m.remoteLastItems <> invalid
        for each node in m.remoteLastItems
            if wantStream <> "" and valueOrEmpty(node.streamId) = wantStream
                target = node
                exit for
            else if wantSeries <> "" and valueOrEmpty(node.seriesId) = wantSeries
                target = node
                exit for
            else if wantTitle <> "" and LCase(valueOrEmpty(node.title)) = wantTitle
                target = node
                exit for
            end if
        end for
    end if
    if target = invalid and wantTitle <> ""
        found = collectLocalRemoteItems(wantTitle, 1)
        if found.Count() > 0 then target = found[0]
    end if
    if target = invalid then return

    if m.pairPanel.visible then closePhonePairing()
    hideWelcome()
    sec = sectionOf(target)
    if sec = "series" or valueOrEmpty(target.seriesId) <> ""
        openSeries(target)
    else if valueOrEmpty(target.url) <> ""
        m.directPlayItem = target
        playCurrent(true)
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
