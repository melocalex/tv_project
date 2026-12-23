sub init()
    m.logo = m.top.findNode("logo")
    m.name = m.top.findNode("name")
    m.meta = m.top.findNode("meta")
    m.epgLine = m.top.findNode("epgLine")
    m.sleepBadge = m.top.findNode("sleepBadge")
    m.noteLabel = m.top.findNode("noteLabel")
end sub

sub onInfoChanged()
    info = m.top.info
    if info = invalid then return

    m.name.text = valueOr(info.name, "")

    logo = valueOr(info.logo, "")
    if logo = "" then logo = "pkg:/images/placeholder_logo.png"
    m.logo.uri = logo

    group = valueOr(info.group, "")
    position = valueOr(info.position, "")
    count = valueOr(info.count, "")
    if position <> "" and count <> ""
        m.meta.text = group + "  ·  " + position + " de " + count
    else
        m.meta.text = group
    end if
    m.epgLine.text = valueOr(info.epg, "")
    m.sleepBadge.text = valueOr(info.sleep, "")
end sub

sub onNoteChanged()
    m.noteLabel.text = m.top.note
end sub

function valueOr(value as Dynamic, fallback as String) as String
    if value = invalid then return fallback
    return value
end function
