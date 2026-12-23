sub init()
    m.frame = m.top.findNode("frame")
    m.bar = m.top.findNode("bar")
    m.title = m.top.findNode("title")
    m.detail = m.top.findNode("detail")
    m.paintState = -1
end sub

' O titulo vem em title e a linha de baixo em description.
sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return
    m.title.text = content.title
    m.detail.text = content.description
    m.paintState = -1
    paint()
end sub

' Dois estados: focado e uma pilula clara com texto preto e cresce um pouco;
' parado e vidro grafite com texto claro.
sub paint()
    focada = (m.top.focusPercent > 0.5 and m.top.listHasFocus)
    ' Repinta so quando o estado muda, e nao a cada quadro da animacao.
    state = 0
    if focada then state = 1
    if m.paintState = state then return
    m.paintState = state

    if focada
        m.bar.uri = "pkg:/images/pill.9.png"
        m.frame.scale = [1.02, 1.02]
        m.title.color = "0x000000FF"
        m.detail.color = "0x3A3A3CFF"
    else
        m.bar.uri = "pkg:/images/glass.9.png"
        m.frame.scale = [1.0, 1.0]
        m.title.color = "0xF2F2F7FF"
        m.detail.color = "0xAEAEB2FF"
    end if
end sub
