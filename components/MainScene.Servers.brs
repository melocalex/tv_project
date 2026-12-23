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
