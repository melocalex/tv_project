sub init()
    m.paintState = -1
    m.frame = m.top.findNode("frame")
    m.card = m.top.findNode("card")
    m.dot = m.top.findNode("dot")
    m.name = m.top.findNode("name")
    m.detail = m.top.findNode("detail")
    m.badge = m.top.findNode("badge")
end sub

sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return

    m.name.text = content.title
    m.detail.text = content.description
    m.badge.text = content.badge
    m.dot.visible = content.active
    m.paintState = -1
    paint()
end sub

sub onFocusChanged()
    paint()
end sub

' Repinta so quando o estado do foco muda, e nao a cada quadro da animacao.
sub paint()
    focada = m.top.focusPercent > 0.5 and m.top.listHasFocus
    state = 0
    if focada then state = 1
    if m.paintState = state then return
    m.paintState = state
    if focada
        m.card.uri = "pkg:/images/pill.9.png"
        m.frame.scale = [1.02, 1.02]
        m.name.color = "0x000000FF"
        m.detail.color = "0x3A3A3CFF"
        m.badge.color = "0x000000FF"
        m.dot.color = "0x000000FF"
    else
        m.card.uri = "pkg:/images/glass.9.png"
        m.frame.scale = [1, 1]
        m.name.color = "0xFFFFFFFF"
        m.detail.color = "0xAEAEB2FF"
        m.badge.color = "0xF2F2F7FF"
        m.dot.color = "0xF2F2F7FF"
    end if
end sub
