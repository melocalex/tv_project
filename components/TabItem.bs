sub init()
    m.paintState = -1
    m.bar = m.top.findNode("bar")
    m.label = m.top.findNode("label")
end sub

sub resize()
    if m.top.width > 0
        m.bar.width = m.top.width
        m.label.width = m.top.width
    end if
    if m.top.height > 0
        m.bar.height = m.top.height
        m.label.height = m.top.height
    end if
end sub

sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return
    m.label.text = content.title
    m.paintState = -1
    paint()
end sub

' Mesmos tres estados da barra lateral: foco em pilula clara, a temporada
' que esta na tela em vidro com contorno, as outras so o texto prata.
sub paint()
    content = m.top.itemContent
    aberta = (content <> invalid and content.description = "ativa")
    focada = (m.top.focusPercent > 0.5 and m.top.gridHasFocus)
    ' Repinta so quando o estado muda, e nao a cada quadro da animacao.
    state = 0
    if aberta then state = 1
    if focada then state = 2
    if m.paintState = state then return
    m.paintState = state

    if focada
        m.bar.uri = "pkg:/images/pill.9.png"
        m.label.color = "0x000000FF"
    else if aberta
        m.bar.uri = "pkg:/images/glass_on.9.png"
        m.label.color = "0xFFFFFFFF"
    else
        m.bar.uri = ""
        m.label.color = "0xAEAEB2FF"
    end if
end sub
