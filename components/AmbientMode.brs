' AmbientMode.brs
' Apresentacao do modo Ambiente: so decide como se le. De onde vem a frase e
' a foto e com a AmbientTask.

sub init()
    m.photoA = m.top.findNode("photoA")
    m.photoB = m.top.findNode("photoB")
    m.overlay = m.top.findNode("overlay")
    m.scrims = { A: m.top.findNode("scrimA"), B: m.top.findNode("scrimB") }
    m.scrimFade = { A: m.top.findNode("scrimToA"), B: m.top.findNode("scrimToB") }
    m.scrimFront = ""
    m.block = m.top.findNode("block")
    m.clock = m.top.findNode("clock")
    m.greeting = m.top.findNode("greeting")
    m.phrase = m.top.findNode("phrase")
    m.credit = m.top.findNode("credit")
    m.phraseTimer = m.top.findNode("phraseTimer")
    m.photoTimer = m.top.findNode("photoTimer")
    m.clockTimer = m.top.findNode("clockTimer")
    m.overlayIn = m.top.findNode("overlayIn")
    m.fade = { A: m.top.findNode("fadeToA"), B: m.top.findNode("fadeToB") }
    m.layers = { A: m.photoA, B: m.photoB }

    m.photoA.observeField("loadStatus", "onLayerLoaded")
    m.photoB.observeField("loadStatus", "onLayerLoaded")
    m.phraseTimer.observeField("fire", "onPhraseTimer")
    m.photoTimer.observeField("fire", "onPhotoTimer")
    m.clockTimer.observeField("fire", "updateTime")

    m.phrases = []
    m.order = []
    m.phraseIndex = 0
    m.corner = -1
    m.front = ""
    m.pending = ""
    m.pendingCredit = ""
    m.shownPath = ""
end sub

sub onActiveChanged()
    if m.top.active
        updateTime()
        m.clockTimer.control = "start"
        m.phrase.text = ""
        moveTo(Rnd(4) - 1)
        m.overlay.opacity = 1
        loadPhrases()
        loadPhoto()
    else
        m.phraseTimer.control = "stop"
        m.photoTimer.control = "stop"
        m.clockTimer.control = "stop"
        for each layer in ["A", "B"]
            m.fade[layer].control = "stop"
            ' Solta a textura: duas fotos 1280x720 sao ~7 MB.
            m.layers[layer].uri = ""
            m.layers[layer].opacity = 0
        end for
        m.front = ""
        m.pending = ""
        for each layer in ["A", "B"]
            m.scrimFade[layer].control = "stop"
            m.scrims[layer].opacity = 0
        end for
        m.scrimFront = ""
    end if
end sub

' ------------------------------------------------------------------ frases

sub loadPhrases()
    task = CreateObject("roSGNode", "AmbientTask")
    task.mode = "phrases"
    task.observeField("status", "onPhrasesStatus")
    m.phraseTask = task
    task.control = "RUN"
end sub

sub onPhrasesStatus(event as Object)
    if event.getData() <> "ok" or not m.top.active then return
    task = event.getRoSGNode()
    m.phrases = task.phrases
    m.settings = task.settings
    m.phraseTimer.duration = m.settings.phraseSeconds
    m.photoTimer.duration = m.settings.photoMinutes * 60
    shufflePhrases()
    m.phrase.text = nextPhrase()
    moveTo(m.corner)
    m.phraseTimer.control = "start"
end sub

' Embaralha e percorre; ao recomecar, a primeira nunca e a ultima mostrada.
sub shufflePhrases()
    last = ""
    if m.order.Count() > 0 then last = m.phrases[m.order[m.order.Count() - 1]]
    m.order = []
    for index = 0 to m.phrases.Count() - 1
        m.order.Push(index)
    end for
    for index = m.order.Count() - 1 to 1 step -1
        other = Rnd(index + 1) - 1
        keep = m.order[index]
        m.order[index] = m.order[other]
        m.order[other] = keep
    end for
    if m.order.Count() > 1 and m.phrases[m.order[0]] = last
        keep = m.order[0]
        m.order[0] = m.order[1]
        m.order[1] = keep
    end if
    m.phraseIndex = 0
end sub

function nextPhrase() as String
    if m.phrases.Count() = 0 then return ""
    if m.phraseIndex >= m.order.Count() then shufflePhrases()
    text = m.phrases[m.order[m.phraseIndex]]
    m.phraseIndex = m.phraseIndex + 1
    return text
end function

' Troca de frase: o texto sai na hora e entra com fade no canto novo; o
' degrade cruza de um canto para o outro no mesmo tempo, sem clarear a foto.
sub onPhraseTimer()
    if not m.top.active then return
    m.overlayIn.control = "stop"
    m.overlay.opacity = 0
    ' Frase antes do canto: a altura dela decide onde o bloco encosta.
    m.phrase.text = nextPhrase()
    moveTo(otherCorner())
    updateTime()
    m.overlayIn.control = "start"
    m.phraseTimer.control = "start"
end sub

function otherCorner() as Integer
    corner = Rnd(3) - 1
    if corner >= m.corner then corner = corner + 1
    return corner
end function

' 0 alto-esquerda, 1 alto-direita, 2 baixo-esquerda, 3 baixo-direita. O
' assunto da foto costuma estar no meio: canto nao o cobre. Texto alinhado a
' borda em que encosta, senao sobra margem torta contra a tela.
sub moveTo(corner as Integer)
    m.corner = corner
    onRight = (corner = 1 or corner = 3)
    onBottom = (corner >= 2)

    ' Credito logo abaixo da frase, pela altura real dela: com altura fixa,
    ' frase de uma linha deixava um buraco antes do credito.
    phraseHeight = 0
    if m.phrase.text <> "" then phraseHeight = m.phrase.boundingRect().height
    m.credit.translation = [0, 154 + phraseHeight + 14]
    blockHeight = 154 + phraseHeight + 14 + 24

    x = 72
    if onRight then x = 1280 - 72 - 640
    y = 56
    if onBottom then y = 720 - 56 - blockHeight
    m.block.translation = [x, y]

    align = "left"
    if onRight then align = "right"
    for each label in [m.clock, m.greeting, m.phrase, m.credit]
        label.horizAlign = align
    end for

    names = ["tl", "tr", "bl", "br"]
    setScrim("pkg:/images/scrim_" + names[corner] + ".png")
end sub

' Primeira vez: so aparece. Depois: a camada de tras recebe o canto novo e
' cruza com a da frente.
sub setScrim(uri as String)
    if m.scrimFront = ""
        m.scrims.A.uri = uri
        m.scrims.A.opacity = 1
        m.scrimFront = "A"
        return
    end if
    if m.scrims[m.scrimFront].uri = uri then return
    back = "A"
    if m.scrimFront = "A" then back = "B"
    m.scrims[back].uri = uri
    m.scrimFade[back].control = "start"
    m.scrimFront = back
end sub

sub updateTime()
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    hour = now.GetHours()
    m.clock.text = Right("0" + hour.ToStr(), 2) + ":" + Right("0" + now.GetMinutes().ToStr(), 2)

    hello = "Boa noite"
    if hour >= 5 and hour < 12
        hello = "Bom dia"
    else if hour >= 12 and hour < 18
        hello = "Boa tarde"
    end if
    days = ["domingo", "segunda-feira", "terça-feira", "quarta-feira", "quinta-feira", "sexta-feira", "sábado"]
    months = ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]
    m.greeting.text = hello + "  ·  " + days[now.GetDayOfWeek()] + ", " + now.GetDayOfMonth().ToStr() + " de " + months[now.GetMonth() - 1]
end sub

' ------------------------------------------------------------------- fotos

' Tema pela hora e pela estacao do hemisferio sul: outubro e primavera aqui,
' e o calendario do norte poria neve na tela em novembro.
function ambientTheme() as String
    now = CreateObject("roDateTime")
    now.ToLocalTime()
    hour = now.GetHours()
    if hour >= 19 or hour < 5 then return "starry night sky"
    if hour < 8 then return "sunrise landscape"

    month = now.GetMonth()
    themes = ["winter mountains", "mountain lake"]
    if month >= 9 and month <= 11
        themes = ["spring flowers field", "colorful flowers garden"]
    else if month = 12 or month <= 2
        themes = ["summer beach", "tropical beach sunny"]
    else if month >= 3 and month <= 5
        themes = ["autumn forest", "golden hour landscape"]
    end if
    return themes[Rnd(themes.Count()) - 1]
end function

sub loadPhoto()
    task = CreateObject("roSGNode", "AmbientTask")
    task.mode = "photo"
    task.theme = ambientTheme()
    task.lastShown = m.shownPath
    task.observeField("status", "onPhotoStatus")
    m.photoTask = task
    task.control = "RUN"
end sub

sub onPhotoStatus(event as Object)
    if not m.top.active then return
    status = event.getData()
    task = event.getRoSGNode()
    if status = "ok" or status = "cache"
        layer = "A"
        if m.front = "A" then layer = "B"
        m.pending = layer
        m.pendingCredit = task.credit
        m.pendingPath = task.photoPath
        m.layers[layer].uri = task.photoPath
        if m.pending = layer and m.layers[layer].loadStatus = "ready" then revealPending()
    end if
    ' Sem foto nenhuma, o degrade fica e a proxima tentativa vem no ciclo.
    m.photoTimer.control = "start"
end sub

sub onLayerLoaded(event as Object)
    layer = "B"
    if event.getRoSGNode().isSameNode(m.photoA) then layer = "A"
    if layer <> m.pending then return
    if event.getData() = "ready" then revealPending()
end sub

sub revealPending()
    if m.pending = "" then return
    layer = m.pending
    m.pending = ""
    m.fade[layer].control = "start"
    m.front = layer
    m.shownPath = m.pendingPath
    m.credit.text = m.pendingCredit
    ' A camada que saiu recebe a proxima foto: ficam duas texturas, nunca tres.
end sub

sub onPhotoTimer()
    loadPhoto()
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press or not m.top.handleKeys or not m.top.active then return false
    if key = "back" then m.top.closed = true
    return true
end function
