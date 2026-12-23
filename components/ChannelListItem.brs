sub init()
    m.frame = m.top.findNode("frame")
    m.card = m.top.findNode("card")
    m.logo = m.top.findNode("logo")
    m.number = m.top.findNode("number")
    m.name = m.top.findNode("name")
    m.now = m.top.findNode("now")
    m.star = m.top.findNode("star")
    m.badge = m.top.findNode("badge")
    m.badgeText = m.top.findNode("badgeText")
    m.paintState = -1
    m.lastTitle = ""
    m.nameWidth = 248

    ' tvg-logo/stream_icon de provedor quebra muito: URL presente nao quer
    ' dizer imagem. Se o download falhar, cai para o numero do canal em vez de
    ' deixar a caixa vazia.
    m.logo.observeField("loadStatus", "onLogoStatus")
end sub

sub onLogoStatus()
    if m.logo.loadStatus <> "failed" then return
    showBadge()
end sub

sub showBadge()
    m.logo.visible = false
    m.number.text = badgeFor(m.top.itemContent)
    m.number.visible = true
end sub

sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return

    ' Selo e caixa do nome so quando o titulo muda: o "Agora" que chega muda
    ' o conteudo do mesmo canal, e refazer titleCase por isso so pesa.
    if m.lastTitle <> content.title
        m.lastTitle = content.title
        quality = qualityOf(content.title)
        m.name.text = titleCase(quality.name)
        m.badge.visible = (quality.label <> "")
        m.badgeText.text = quality.label
        m.nameWidth = 248
        if quality.label <> "" then m.nameWidth = 204
    end if
    nameWidth = m.nameWidth
    m.star.visible = (content.favorite = true)

    nowText = content.nowText
    if nowText = invalid then nowText = ""
    m.now.text = nowText
    m.now.visible = (nowText <> "")
    m.name.width = nameWidth
    m.now.width = 248
    if nowText <> ""
        m.name.translation = [78, 6]
        m.name.height = 22
        m.name.maxLines = 1
        m.name.vertAlign = "top"
        m.badge.translation = [288, 6]
    else
        m.name.translation = [78, 6]
        m.name.height = 44
        m.name.maxLines = 2
        m.name.vertAlign = "center"
        m.badge.translation = [288, 17]
    end if

    uri = content.HDGRIDPOSTERURL
    if uri = invalid or uri = "" then uri = content.HDPOSTERURL
    if uri = invalid then uri = ""

    if uri <> ""
        m.number.visible = false
        m.logo.visible = true
        m.logo.uri = uri
    else
        showBadge()
    end if
end sub

' Numero do canal quando o provedor manda; senao as iniciais do nome.
function badgeFor(content as Object) as String
    if content = invalid then return ""
    number = content.channelNumber
    if number <> invalid and number <> "" and number <> "0" then return number

    title = content.title
    if title = invalid or title = "" then return ""
    return UCase(title.Left(2))
end function

' Tres estados: focado (lista com foco), selecionado (item corrente com o foco
' na barra lateral, para nao perder a referencia) e normal.
sub onFocusChanged()
    corrente = m.top.focusPercent > 0.5
    ' focusPercent muda a cada quadro da animacao; os campos, so na troca
    ' de estado (2 focado, 1 corrente, 0 normal).
    state = 0
    if corrente then state = 1
    if corrente and m.top.listHasFocus then state = 2
    if m.paintState = state then return
    m.paintState = state
    if state = 2
        m.card.uri = "pkg:/images/pill.9.png"
        m.name.color = "0x000000FF"
        m.now.color = "0x3A3A3CFF"
        m.frame.scale = [1.03, 1.03]
    else if state = 1
        m.card.uri = "pkg:/images/glass_on.9.png"
        m.name.color = "0xFFFFFFFF"
        m.now.color = "0x8E8E93FF"
        m.frame.scale = [1, 1]
    else
        m.card.uri = "pkg:/images/glass.9.png"
        m.name.color = "0xF2F2F7FF"
        m.now.color = "0x8E8E93FF"
        m.frame.scale = [1, 1]
    end if
end sub
