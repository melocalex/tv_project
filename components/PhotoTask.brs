' PhotoTask.brs
' Uma busca por termo do estilo, juntas e embaralhadas. A busca devolve a
' miniatura (~thumb, ~small...); a foto usada e a ~medium, com 1280 px de
' largura, o tamanho da tela da TV. Foto sem ~medium falha no Poster e a
' sessao pula para a proxima.

sub init()
    m.top.functionName = "loadPhotos"
end sub

sub loadPhotos()
    m.imageProxy = readConfig().imageProxy
    photos = []
    for each query in m.top.queries
        url = "https://images-api.nasa.gov/search?media_type=image&page_size=60&q=" + CreateObject("roUrlTransfer").Escape(query)
        response = fetchUrl(url, {}, 20)
        parsed = invalid
        if response.body <> "" then parsed = ParseJson(response.body)
        if parsed <> invalid and parsed.collection <> invalid and parsed.collection.items <> invalid
            for each item in parsed.collection.items
                photo = photoOf(item)
                if photo <> invalid then photos.Push(photo)
            end for
        end if
    end for

    if photos.Count() = 0
        m.top.status = "vazio"
        return
    end if

    ' Fisher-Yates: cada sessao numa ordem nova.
    for index = photos.Count() - 1 to 1 step -1
        other = Rnd(index + 1) - 1
        keep = photos[index]
        photos[index] = photos[other]
        photos[other] = keep
    end for

    m.top.photos = photos
    m.top.status = "ok"
end sub

function photoOf(item as Object) as Dynamic
    if item.links = invalid or item.links.Count() = 0 or item.data = invalid or item.data.Count() = 0 then return invalid
    href = item.links[0].href
    if href = invalid then return invalid
    cut = href.InStr("~")
    if cut < 0 then return invalid

    data = item.data[0]
    title = data.title
    if title = invalid then title = ""
    ' O acervo mistura paisagem com foto de evento e grafico; o titulo
    ' entrega quase sempre qual e qual.
    if m.notScenery = invalid then m.notScenery = CreateObject("roRegex", "conference|briefing|meeting|portrait|award|ceremony|logo|diagram|chart|graph|poster|press|visit|interview|panel|workshop|artist|concept|illustration|rendering", "i")
    if m.notScenery.IsMatch(title) then return invalid
    credit = "NASA"
    if data.center <> invalid and data.center <> "" then credit = "NASA · " + data.center

    url = href.Left(cut) + "~medium.jpg"
    if m.imageProxy <> "" then url = m.imageProxy + CreateObject("roUrlTransfer").Escape(url)
    return { url: url, title: title, credit: credit }
end function
