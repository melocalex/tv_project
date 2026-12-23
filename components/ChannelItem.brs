sub init()
    m.frame = m.top.findNode("frame")
    m.shadow = m.top.findNode("shadow")
    m.glow = m.top.findNode("glow")
    m.card = m.top.findNode("card")
    m.logo = m.top.findNode("logo")
    m.star = m.top.findNode("star")
    m.name = m.top.findNode("name")
    m.title = m.top.findNode("title")
    m.bigNumber = m.top.findNode("bigNumber")
    m.strip = m.top.findNode("strip")
    m.progressTrack = m.top.findNode("progressTrack")
    m.progressFill = m.top.findNode("progressFill")
    m.badge = m.top.findNode("badge")
    m.badgeText = m.top.findNode("badgeText")
    m.shape = ""
    m.hasStill = false
    m.litState = -1
    m.logo.observeField("loadStatus", "onLogoStatus")
end sub

sub onItemContentChanged()
    content = m.top.itemContent
    if content = invalid then return

    section = content.sectionName
    if content.episodeNumber <> invalid and content.episodeNumber <> ""
        applyEpisodeShape()
    else if section = "filmes" or section = "series"
        applyPosterShape()
    else
        applyTileShape()
    end if

    ' Episodio nao tem selo: o nome dele e "Episodio 4".
    quality = { name: content.title, label: "" }
    if m.shape <> "episode" then quality = qualityOf(content.title)
    if m.shape = "poster" and quality.label <> "4K" then quality = { name: content.title, label: "" }
    m.badge.visible = (quality.label <> "")
    m.badgeText.text = quality.label
    if m.shape = "poster" then m.badge.translation = [14, 6] else m.badge.translation = [8, 6]
    m.name.text = quality.name
    m.title.text = quality.name

    uri = content.HDGRIDPOSTERURL
    if uri = invalid or uri = "" then uri = content.HDPOSTERURL
    if uri = invalid or uri = "" then uri = "pkg:/images/placeholder_logo.png"
    if m.shape = "episode"
        m.bigNumber.text = content.episodeNumber
        uri = applyEpisodeStill(content)
    end if
    m.logo.uri = uri

    m.star.visible = (content.favorite = true)
    applyProgress(content)
    onLogoStatus()
    ' Conteudo novo (a celula e reaproveitada): repinta mesmo sem mudar o foco.
    m.litState = -1
    onFocusChanged()
end sub

' Barra fina no pe do poster ou do cartao de episodio; canal nao tem.
sub applyProgress(content as Object)
    amount = content.progressPct
    if amount = invalid or amount <= 0 or m.shape = "tile"
        m.progressTrack.visible = false
        return
    end if
    if amount > 1 then amount = 1

    if m.shape = "poster"
        m.progressTrack.translation = [14, 206]
        m.progressTrack.width = 132
    else
        m.progressTrack.translation = [12, 124]
        m.progressTrack.width = 228
    end if
    ' Minimo de 6 px: 35 s de um filme de 1h30 dao 0,6% e a barra sumiria,
    ' mas "comecado" tem que aparecer.
    fill = Int(m.progressTrack.width * amount)
    if fill < 6 then fill = 6
    m.progressFill.width = fill
    m.progressTrack.visible = true
end sub

' O RowList reaproveita a mesma instancia entre linhas e entre secoes, por isso
' a forma e reaplicada a cada conteudo - e so quando muda de fato.
sub applyTileShape()
    if m.shape = "tile" then return
    m.shape = "tile"

    m.frame.scale = [1, 1]
    m.frame.scaleRotateCenter = [126, 66]
    m.shadow.visible = false
    m.glow.visible = false
    m.title.visible = false

    m.card.width = 252
    m.card.height = 132
    m.card.uri = "pkg:/images/glass.9.png"

    m.logo.translation = [8, 8]
    m.logo.width = 236
    m.logo.height = 88
    m.logo.loadWidth = 236
    m.logo.loadHeight = 88
    m.logo.loadDisplayMode = "scaleToFit"

    m.star.translation = [222, 6]

    m.name.translation = [8, 100]
    m.name.width = 236
    m.name.height = 26
    m.name.horizAlign = "center"
    m.name.wrap = false
    m.name.visible = true
    m.logo.visible = true
    m.bigNumber.visible = false
    m.strip.visible = false
    m.hasStill = false
    m.logo.opacity = 1
end sub

' Cartao de vidro 16:9 com o numero grande e "Episodio 4" embaixo; mesmo
' tamanho do tile, entao o RowList usa o rowItemSize do tile.
sub applyEpisodeShape()
    if m.shape = "episode" then return
    applyTileShape()
    m.shape = "episode"

    m.name.horizAlign = "left"
end sub

' A celula e reaproveitada entre episodios com e sem imagem: a variante se
' decide a cada conteudo, nao uma vez so como a forma.
' Com imagem do TMDB: a imagem enche o cartao, recuada 4 px para a pilula do
' foco aparecer como moldura, e o nome vai numa faixa escura. Sem: numero.
function applyEpisodeStill(content as Object) as String
    still = content.stillUrl
    m.hasStill = (still <> invalid and still <> "")
    ' Imagem da serie no lugar da do episodio: escurecida, e o numero volta.
    seriesImage = (m.hasStill and content.stillDim = true)
    m.bigNumber.visible = (not m.hasStill) or seriesImage
    m.strip.visible = m.hasStill
    m.logo.visible = m.hasStill
    m.logo.opacity = 1
    if seriesImage then m.logo.opacity = 0.45

    if m.hasStill
        m.logo.translation = [4, 4]
        m.logo.width = 244
        m.logo.height = 124
        m.logo.loadWidth = 244
        m.logo.loadHeight = 124
        m.logo.loadDisplayMode = "scaleToZoom"
        m.name.translation = [12, 96]
        m.name.width = 228
        return still
    end if

    m.name.translation = [16, 92]
    m.name.width = 220
    return ""
end function

sub applyPosterShape()
    if m.shape = "poster" then return
    m.shape = "poster"

    m.frame.scaleRotateCenter = [80, 108]
    m.shadow.visible = true
    m.glow.visible = true
    m.logo.visible = true
    m.bigNumber.visible = false
    m.strip.visible = false
    m.hasStill = false
    m.logo.opacity = 1

    m.card.width = 160
    m.card.height = 216
    m.card.uri = ""

    m.logo.translation = [8, 0]
    m.logo.width = 144
    m.logo.height = 216
    ' Decodifica no tamanho da celula (ja com o crescimento do foco), nao no do
    ' arquivo: capa do TMDB vem 600x900, ~2,1 MB de textura cada; assim fica
    ' perto de 0,14 MB.
    m.logo.loadWidth = 152
    m.logo.loadHeight = 228
    ' Poster de filme e 2:3 e deve preencher o tile, nem que corte um pouco.
    m.logo.loadDisplayMode = "scaleToZoom"

    m.star.translation = [122, 6]

    ' Sem capa, o nome vai por cima do placeholder: senao o item fica anonimo.
    m.name.translation = [14, 140]
    m.name.width = 132
    m.name.height = 70
    m.name.wrap = true
    m.name.color = "0xF2F2F7FF"
    m.name.visible = false
end sub

sub onLogoStatus()
    if m.shape <> "poster" then return
    m.name.visible = (m.logo.loadStatus = "failed" or m.logo.uri = "pkg:/images/placeholder_logo.png")
end sub

sub onFocusChanged()
    focused = ((m.top.rowHasFocus and m.top.rowListHasFocus) or m.top.gridHasFocus)

    if m.shape = "poster"
        amount = 0.0
        if focused then amount = m.top.focusPercent
        grow = 1 + 0.06 * amount
        m.frame.scale = [grow, grow]
        m.glow.opacity = amount
        m.shadow.opacity = amount
        m.title.visible = (amount > 0.5)
        return
    end if

    ' Tile e episodio so tem dois estados: o foco anima focusPercent a cada
    ' quadro, mas os campos so mudam quando o estado muda.
    state = 0
    if m.top.focusPercent > 0.5 and focused then state = 1
    if m.litState = state then return
    m.litState = state
    if state = 1
        m.card.uri = "pkg:/images/pill.9.png"
        m.name.color = "0x000000FF"
        ' Na faixa escura da imagem do episodio o nome continua branco, e o
        ' numero sobre a imagem escurecida tambem.
        if m.hasStill then m.name.color = "0xFFFFFFFF"
        m.bigNumber.color = "0x000000FF"
        if m.hasStill then m.bigNumber.color = "0xFFFFFFFF"
        m.frame.scale = [1.04, 1.04]
    else
        m.card.uri = "pkg:/images/glass.9.png"
        m.name.color = "0xF2F2F7FF"
        m.bigNumber.color = "0xF2F2F7FF"
        m.frame.scale = [1, 1]
    end if
end sub
