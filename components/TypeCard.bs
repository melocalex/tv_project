sub init()
    m.frame = m.top.findNode("frame")
    m.bar = m.top.findNode("bar")
    m.icon = m.top.findNode("icon")
    m.title = m.top.findNode("title")
    m.subtitle = m.top.findNode("subtitle")
    m.paintState = -1
end sub

sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return
    m.title.text = content.title
    m.subtitle.text = content.description
    m.icon.uri = content.HDPOSTERURL
    m.paintState = -1
    paint()
end sub

' Foco: pilula clara, texto escuro, cresce; parado, vidro com texto claro.
sub paint()
    state = 0
    if m.top.focusPercent > 0.5 and m.top.gridHasFocus then state = 1
    if m.paintState = state then return
    m.paintState = state
    if state = 1
        m.bar.uri = "pkg:/images/pill.9.png"
        m.title.color = "0x000000FF"
        m.subtitle.color = "0x3A3A3CFF"
        m.icon.blendColor = "0x1C1C1EFF"
        m.frame.scale = [1.05, 1.05]
    else
        m.bar.uri = "pkg:/images/glass.9.png"
        m.title.color = "0xFFFFFFFF"
        m.subtitle.color = "0xAEAEB2FF"
        m.icon.blendColor = "0xFFFFFFFF"
        m.frame.scale = [1, 1]
    end if
end sub
