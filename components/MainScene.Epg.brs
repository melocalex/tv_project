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
        m.epgNow.text = loc("ui_no_epg")
        return
    end if
    ' O canal esta no lote que saiu ou no que espera a vez (requestNowWindow,
    ' logo acima, ja o pediu): onEpgReply desenha quando chegar.
    m.epgAwaitKey = key
    m.epgNow.text = loc("ui_epg_loading")
end sub

' A chave de cache inclui o servidor para evitar colisoes com servidores combinados.
function epgKeyOf(item as Object) as String
    if item = invalid then return ""
    sid = valueOrEmpty(item.sourceId)
    if item.streamId <> invalid and item.streamId <> "" then return sid + ":" + item.streamId
    if item.epgId <> invalid and item.epgId <> "" then return sid + ":" + item.epgId
    return ""
end function

function epgRawKeyOf(item as Object) as String
    if item = invalid then return ""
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
        m.epgNow.text = loc("ui_no_epg")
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
        m.epgNow.text = loc("ui_no_epg_now")
    else
        m.epgNow.text = loc1("ui_epg_now_prefix", current.title)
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
    bySource = {}
    sourceOrder = []
    for index = first to last
        item = content.getChild(index)
        key = epgKeyOf(item)
        rawKey = epgRawKeyOf(item)
        cached = invalid
        if key <> "" then cached = m.nowCache[key]
        stale = (cached = invalid)
        if not stale then stale = (cached.until < now or cached.limit < limit)
        if key <> "" and rawKey <> "" and stale
            slice = ""
            if item.streamId = invalid or item.streamId = "" then slice = epgSliceFor(item)
            ' M3U sem fatia para este tvg-id: canal sem guia, nada a pedir.
            if slice <> "" or (item.streamId <> invalid and item.streamId <> "")
                sid = valueOrEmpty(item.sourceId)
                if not bySource.DoesExist(sid)
                    bySource[sid] = []
                    sourceOrder.Push(sid)
                end if
                bySource[sid].Push({ key: rawKey, cacheKey: key, slice: slice })
            end if
        end if
    end for
    if sourceOrder.Count() = 0 then return

    if m.epgWorker = invalid then return
    sourceId = sourceOrder[0]
    keys = bySource[sourceId]
    if sourceOrder.Count() > 1
        m.nowServerQueue = []
        for sIdx = 1 to sourceOrder.Count() - 1
            qSid = sourceOrder[sIdx]
            m.nowServerQueue.Push({ sourceId: qSid, keys: bySource[qSid], content: content, first: first, last: last, limit: limit })
        end for
    end if

    m.nowSeq = m.nowSeq + 1
    m.nowBusy = true
    m.nowJob = { content: content, first: first, last: last }
    m.nowJobKeys = {}
    for each entry in keys
        m.nowJobKeys[entry.cacheKey] = true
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
    m.nowServerQueue = []
end sub

sub onEpgReply(event as Object)
    reply = event.getData()
    ' Resposta de um lote de antes de uma recarga: descarta.
    if reply = invalid or reply.id <> m.nowSeq then return
    isDone = (reply.done <> false)
    if isDone then m.nowBusy = false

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
    if isDone then m.nowJobKeys = invalid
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

    if not isDone then return

    if m.nowPending <> invalid
        pending = m.nowPending
        m.nowPending = invalid
        m.nowServerQueue = []
        requestEpgFor(pending.content, pending.first, pending.last, pending.limit)
    else if m.nowServerQueue <> invalid and m.nowServerQueue.Count() > 0
        nextBatch = m.nowServerQueue.Shift()
        if nextBatch <> invalid and m.epgWorker <> invalid
            m.nowSeq = m.nowSeq + 1
            m.nowBusy = true
            m.nowJob = { content: nextBatch.content, first: nextBatch.first, last: nextBatch.last }
            m.nowJobKeys = {}
            for each entry in nextBatch.keys
                m.nowJobKeys[entry.cacheKey] = true
            end for
            m.epgWorker.request = { id: m.nowSeq, sourceId: nextBatch.sourceId, keys: nextBatch.keys, limit: nextBatch.limit }
        end if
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
        m.hintLabel.text = loc("ui_guide_loading")
        return
    end if
    m.guidePending = false

    grid = CreateObject("roSGNode", "TimeGrid")
    if grid = invalid
        m.hintLabel.text = loc("ui_guide_unavail")
        return
    end if
    m.top.signalBeacon("EPGLaunchInitiate")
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
    title.text = loc("ui_guide") + " · " + displayCategory(row.title)
    hint = group.CreateChild("Label")
    hint.translation = [64, 676]
    hint.font = "font:SmallestSystemFont"
    hint.color = "0x8E8E93FF"
    hint.text = loc("ui_guide_hint")
    group.appendChild(grid)
    m.top.appendChild(group)

    m.guide = grid
    m.guideGroup = group
    fillGuide()
    grid.setFocus(true)
    if m.currentItem > 0 then grid.update({ jumpToChannel: m.currentItem }, false)
    m.top.signalBeacon("EPGLaunchComplete")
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
            program.title = loc("ui_no_epg_short")
            program.PLAYSTART = m.guideStart
            program.PLAYDURATION = 6 * 3600
        end if
    end for
end sub

' OK num programa: se ja comecou/terminou e o canal tiver tvArchive, abre catch-up; senao ao vivo.
sub onGuideProgramSelected()
    index = m.guide.channelFocused
    if index = invalid or index < 0 then return
    prog = invalid
    if m.guide.programFocused <> invalid and m.guide.programFocused >= 0 and m.guide.content <> invalid
        chNode = m.guide.content.getChild(index)
        if chNode <> invalid and m.guide.programFocused < chNode.getChildCount()
            prog = chNode.getChild(m.guide.programFocused)
        end if
    end if
    item = invalid
    if m.guideRow <> invalid and index < m.guideRow.getChildCount() then item = m.guideRow.getChild(index)
    nowSec = CreateObject("roDateTime").AsSeconds()
    closeGuide()
    m.currentItem = index
    m.lastScrollIndex = index
    m.channelList.jumpToItem = index
    m.channelList.setFocus(true)
    if item <> invalid and item.tvArchive = true and prog <> invalid and prog.PLAYSTART > 0 and prog.PLAYDURATION > 0 and prog.PLAYSTART < nowSec - 120
        durMin = Int(prog.PLAYDURATION / 60)
        if durMin < 5 then durMin = 60
        cuUrl = xtreamCatchupUrl(valueOrEmpty(item.sourceId), valueOrEmpty(item.streamId), Int(prog.PLAYSTART), durMin)
        if cuUrl <> ""
            cuNode = CreateObject("roSGNode", "ChannelContent")
            cuNode.setFields({
                title: titleCase(item.title) + " · " + prog.title,
                url: cuUrl,
                HDPOSTERURL: posterOf(item),
                groupName: groupOf(item),
                sectionName: "filmes",
                streamFormat: "hls",
                sourceId: valueOrEmpty(item.sourceId)
            })
            playDirectNode(cuNode, 0)
            return
        end if
    end if
    playCurrent(true)
end sub
