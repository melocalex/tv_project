' PhotoMode.brs
' Fluxo: busca as fotos do estilo (PhotoTask), carrega a proxima na camada de
' tras e, so quando ela esta pronta, cruza as duas em fade e comeca o Ken
' Burns dela. Assim nunca aparece foto pela metade nem tela preta entre duas.

sub init()
    m.photoA = m.top.findNode("photoA")
    m.photoB = m.top.findNode("photoB")
    m.tint = m.top.findNode("tint")
    m.clock = m.top.findNode("clock")
    m.day = m.top.findNode("day")
    m.caption = m.top.findNode("caption")
    m.credit = m.top.findNode("credit")
    m.captionGroup = m.top.findNode("captionGroup")
    m.statusText = m.top.findNode("statusText")
    m.moodBadge = m.top.findNode("moodBadge")
    m.moodName = m.top.findNode("moodName")
    m.nextTimer = m.top.findNode("nextTimer")
    m.clockTimer = m.top.findNode("clockTimer")
    m.badgeTimer = m.top.findNode("badgeTimer")
    m.badgeFade = m.top.findNode("badgeFade")
    m.fade = { A: m.top.findNode("fadeToA"), B: m.top.findNode("fadeToB") }
    m.kenBurns = { A: m.top.findNode("kbA"), B: m.top.findNode("kbB") }
    m.kbScale = { A: m.top.findNode("kbAScale"), B: m.top.findNode("kbBScale") }
    m.kbMove = { A: m.top.findNode("kbAMove"), B: m.top.findNode("kbBMove") }
    m.layers = { A: m.photoA, B: m.photoB }

    m.photoA.observeField("loadStatus", "onLayerLoaded")
    m.photoB.observeField("loadStatus", "onLayerLoaded")
    m.nextTimer.observeField("fire", "onNextTimer")
    m.clockTimer.observeField("fire", "tickClock")
    m.badgeTimer.observeField("fire", "onBadgeTimer")

    m.photos = []
    m.photoIndex = -1
    m.front = ""
    m.pending = ""
    m.failures = 0
    m.moodIndex = 0
end sub

' Assunto, escurecimento, segundos por foto, duracao do fade e zoom final.
' Moody e Excited nos extremos: um lento e escuro, o outro rapido e forte.
function moods() as Object
    return [
        { key: "moody", name: "Moody", queries: ["nebula", "galaxy", "aurora from space"], tint: 0.35, seconds: 14, fade: 2.5, zoom: 1.08 },
        { key: "ambient", name: "Ambient", queries: ["earth from space", "earth at night", "clouds from space"], tint: 0.15, seconds: 12, fade: 2.0, zoom: 1.06 },
        { key: "light", name: "Light", queries: ["sunrise from space", "earthrise", "moon surface"], tint: 0.0, seconds: 10, fade: 1.5, zoom: 1.05 },
        { key: "excited", name: "Excited", queries: ["rocket launch", "jupiter", "solar flare"], tint: 0.1, seconds: 6, fade: 0.8, zoom: 1.12 }
    ]
end function

sub onActiveChanged()
    if m.top.active
        saved = storeRead("photoMood")
        m.moodIndex = 0
        list = moods()
        for index = 0 to list.Count() - 1
            if list[index].key = saved then m.moodIndex = index
        end for
        tickClock()
        m.clockTimer.control = "start"
        startMood()
    else
        stopAll()
    end if
end sub

' Saindo, solta as duas texturas: o modo Fotos nao pode deixar 7 MB presos.
sub stopAll()
    m.nextTimer.control = "stop"
    m.clockTimer.control = "stop"
    m.badgeTimer.control = "stop"
    for each layer in ["A", "B"]
        m.fade[layer].control = "stop"
        m.kenBurns[layer].control = "stop"
        m.layers[layer].uri = ""
        m.layers[layer].opacity = 0
    end for
    if m.task <> invalid then m.task.control = "stop"
    m.photos = []
    m.front = ""
    m.pending = ""
end sub

sub startMood()
    mood = moods()[m.moodIndex]
    m.tint.opacity = mood.tint
    showBadge(mood.name)
    m.nextTimer.control = "stop"
    if m.front = "" then m.statusText.text = "Buscando fotos..."

    task = CreateObject("roSGNode", "PhotoTask")
    task.queries = mood.queries
    task.observeField("status", "onPhotosStatus")
    if m.task <> invalid then m.task.control = "stop"
    m.task = task
    task.control = "RUN"
end sub

sub onPhotosStatus(event as Object)
    status = event.getData()
    if status = "" or not m.top.active then return
    if status <> "ok"
        m.statusText.text = "Sem fotos agora: a biblioteca da NASA não respondeu."
        return
    end if
    m.photos = event.getRoSGNode().photos
    m.photoIndex = -1
    m.failures = 0
    showNext(1)
end sub

' Carrega a proxima (ou a anterior) na camada que esta atras.
sub showNext(stepBy as Integer)
    count = m.photos.Count()
    if count = 0 then return
    m.nextTimer.control = "stop"
    m.photoIndex = (m.photoIndex + stepBy + count) MOD count

    layer = "A"
    if m.front = "A" then layer = "B"
    m.kenBurns[layer].control = "stop"
    m.pending = layer
    m.layers[layer].uri = m.photos[m.photoIndex].url
    ' Ja carregada (mesma URL de antes): o loadStatus nao muda sozinho.
    if m.pending = layer and m.layers[layer].loadStatus = "ready" then revealPending()
end sub

sub onLayerLoaded(event as Object)
    layer = "B"
    if event.getRoSGNode().isSameNode(m.photoA) then layer = "A"
    if layer <> m.pending then return

    status = event.getData()
    if status = "ready"
        revealPending()
    else if status = "failed"
        ' Foto sem ~medium ou fora do ar: pula, ate desistir de uma volta inteira.
        m.failures = m.failures + 1
        if m.failures >= m.photos.Count()
            m.statusText.text = "Sem fotos agora: nenhuma abriu."
            return
        end if
        showNext(1)
    end if
end sub

sub revealPending()
    ' O loadStatus pode chegar antes do teste em showNext (o simulador avisa
    ' na hora em que a URL muda): a segunda chamada nao tem o que mostrar.
    if m.pending = "" then return
    layer = m.pending
    m.pending = ""
    m.failures = 0
    m.statusText.text = ""
    mood = moods()[m.moodIndex]
    photo = m.photos[m.photoIndex]

    ' Zoom de 1 ate o do estilo, derivando para um lado sorteado; a margem do
    ' zoom cobre a deriva, entao a borda da foto nunca aparece.
    poster = m.layers[layer]
    poster.scale = [1, 1]
    poster.translation = [0, 0]
    reach = (mood.zoom - 1) * 0.45
    dx = Int((Rnd(0) * 2 - 1) * 640 * reach)
    dy = Int((Rnd(0) * 2 - 1) * 360 * reach)
    m.kbScale[layer].keyValue = [[1.0, 1.0], [mood.zoom, mood.zoom]]
    m.kbMove[layer].keyValue = [[0, 0], [dx, dy]]
    m.kenBurns[layer].duration = mood.seconds + mood.fade
    m.kenBurns[layer].control = "start"

    m.fade[layer].duration = mood.fade
    m.fade[layer].control = "start"
    m.front = layer

    m.caption.text = photo.title
    m.credit.text = photo.credit

    m.nextTimer.duration = mood.seconds
    m.nextTimer.control = "start"
end sub

sub onNextTimer()
    showNext(1)
end sub

sub showBadge(name as String)
    m.moodName.text = name
    m.badgeFade.control = "stop"
    m.moodBadge.opacity = 1
    m.badgeTimer.control = "stop"
    m.badgeTimer.control = "start"
end sub

sub onBadgeTimer()
    m.badgeFade.control = "start"
end sub

sub tickClock()
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    m.clock.text = Right("0" + now.GetHours().ToStr(), 2) + ":" + Right("0" + now.GetMinutes().ToStr(), 2)
    days = ["domingo", "segunda-feira", "terça-feira", "quarta-feira", "quinta-feira", "sexta-feira", "sábado"]
    months = ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]
    m.day.text = days[now.GetDayOfWeek()] + ", " + now.GetDayOfMonth().ToStr() + " de " + months[now.GetMonth() - 1]
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press or not m.top.active then return false

    if key = "back"
        m.top.closed = true
    else if key = "up" or key = "down"
        count = moods().Count()
        delta = 1
        if key = "up" then delta = -1
        m.moodIndex = (m.moodIndex + delta + count) MOD count
        storeWrite("photoMood", moods()[m.moodIndex].key)
        startMood()
    else if key = "right" or key = "fastforward"
        showNext(1)
    else if key = "left" or key = "rewind"
        showNext(-1)
    else if key = "OK"
        ' Sem legenda nem relogio: so a foto.
        m.captionGroup.visible = not m.captionGroup.visible
        m.clock.visible = m.captionGroup.visible
        m.day.visible = m.captionGroup.visible
    end if
    return true
end function
