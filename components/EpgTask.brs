' EpgTask.brs
' Duas fontes de EPG: Xtream (get_short_epg pelo streamId) e lista M3U com
' indice fatiado (a fatia pelo tvg-id). Quem decide o que esta no ar e o
' relogio da TV, na cena: a fatia e gerada uma vez por dia.

sub init()
    m.top.functionName = "serve"
end sub

sub serve()
    port = CreateObject("roMessagePort")
    m.top.observeField("request", port)
    m.top.observeField("reload", port)
    loadSetup()
    while true
        msg = wait(0, port)
        if type(msg) = "roSGNodeEvent"
            if msg.getField() = "reload" then loadSetup()
            if msg.getField() = "request" then answer(msg.getData())
        end if
    end while
end sub

sub loadSetup()
    m.config = readConfig()
    m.sources = {}
    for each source in sourceList()
        m.sources[source.id] = source
    end for
end sub

' Um canal por vez, na ordem pedida: a tela pede so os visiveis, uns 12.
sub answer(request as Object)
    source = m.sources[request.sourceId]
    out = {}
    for each entry in request.keys
        outKey = entry.cacheKey
        if outKey = invalid or outKey = "" then outKey = entry.key
        if entry.slice <> invalid and entry.slice <> ""
            out[outKey] = epgSliceListings(entry.slice, m.config)
        else if source <> invalid and source.mode = "xtream"
            out[outKey] = xtreamShortEpg(source, entry.key, m.config, request.limit)
        else
            out[outKey] = []
        end if
    end for
    m.top.reply = { id: request.id, limit: request.limit, sourceId: request.sourceId, data: out }
end sub

' Fatia de um canal: s/e em epoch UTC, t titulo, d descricao.
function epgSliceListings(url as String, config as Object) as Object
    out = []
    response = fetchUrl(url, config.headers, config.timeoutSeconds)
    parsed = invalid
    if response.body <> "" then parsed = ParseJson(response.body)
    if parsed = invalid or parsed.programmes = invalid then return out

    for each programme in parsed.programmes
        description = programme.d
        if description = invalid then description = ""
        out.Push({ title: programme.t, description: description, startAt: programme.s, endAt: programme.e })
    end for
    return out
end function
