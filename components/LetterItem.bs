sub init()
    m.paintState = -1
    m.frame = m.top.findNode("frame")
    m.bar = m.top.findNode("bar")
    m.label = m.top.findNode("label")
end sub

sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return
    m.label.text = content.title
    m.paintState = -1
    paint()
end sub

' Foco em pilula clara; letra sem nada fica apagada, mas ainda se escolhe (vai
' para a proxima que tem).
sub paint()
    content = m.top.itemContent
    vazia = (content <> invalid and content.description = "vazia")
    focada = (m.top.focusPercent > 0.5 and m.top.gridHasFocus)
    ' Repinta so quando o estado muda, e nao a cada quadro da animacao.
    state = 0
    if vazia then state = 1
    if focada then state = 2
    if m.paintState = state then return
    m.paintState = state
    if focada
        m.bar.uri = "pkg:/images/pill.9.png"
        m.label.color = "0x000000FF"
        m.frame.scale = [1.08, 1.08]
    else
        m.bar.uri = "pkg:/images/glass.9.png"
        m.label.color = "0xF2F2F7FF"
        if vazia then m.label.color = "0x48484AFF"
        m.frame.scale = [1, 1]
    end if
end sub
