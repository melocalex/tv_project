sub init()
    m.frame = m.top.findNode("frame")
    m.bar = m.top.findNode("bar")
    m.icon = m.top.findNode("icon")
    m.label = m.top.findNode("label")
    m.scroller = m.top.findNode("scroller")
    m.paintState = -1
end sub

sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return

    m.label.text = content.title
    m.scroller.text = content.title

    uri = content.HDPOSTERURL
    if uri = invalid then uri = ""
    m.icon.uri = uri

    ' Categoria nao tem icone: o rotulo ocupa o espaco dele, e nome de
    ' categoria e comprido.
    if uri = ""
        place(14, 194)
    else
        place(52, 156)
    end if

    ' Item reaproveitado ou marcado como aberto: repinta.
    m.paintState = -1
    paint()
end sub

sub place(x as Integer, width as Integer)
    m.label.translation = [x, 11]
    m.label.width = width
    m.scroller.translation = [x, 11]
    m.scroller.maxWidth = width
end sub

sub onFocusChanged()
    paint()
end sub

' Tres estados que precisam se distinguir de longe:
'   focado - pilula clara e brilhante, texto preto em negrito, cresce um pouco;
'            o nome rola se nao couber
'   aberto - vidro grafite com contorno turquesa, para marcar onde se esta sem
'            competir com o foco
'   normal - sem fundo, texto prata claro o bastante para ler a 3 metros
sub paint()
    content = m.top.itemContent
    aberta = (content <> invalid and content.description = "ativa")
    focada = (m.top.focusPercent > 0.5 and m.top.listHasFocus)

    ' focusPercent muda a cada quadro da animacao do foco; os campos, so
    ' quando o estado muda.
    state = 0
    if aberta then state = 1
    if focada then state = 2
    if m.paintState = state then return
    m.paintState = state

    m.scroller.visible = focada
    m.label.visible = not focada

    ' Icone branco no PNG, tingido aqui: grafite no foco, branco aberto,
    ' prata parado. Sem cor: cor viva fica para capa, logo e estado.
    if focada
        m.bar.uri = "pkg:/images/pill.9.png"
        m.frame.scale = [1.03, 1.03]
        m.icon.blendColor = "0x1C1C1EFF"
    else if aberta
        m.bar.uri = "pkg:/images/glass_on.9.png"
        m.frame.scale = [1, 1]
        m.label.color = "0xFFFFFFFF"
        m.icon.blendColor = "0xFFFFFFFF"
    else
        m.bar.uri = ""
        m.frame.scale = [1, 1]
        ' Prata suave: o branco fica so para o que esta aberto ou em foco.
        m.label.color = "0xAEAEB2FF"
        m.icon.blendColor = "0x8E8E93FF"
    end if
end sub
