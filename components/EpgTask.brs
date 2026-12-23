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
            if msg.getField() = "request" then answer(msg.getData(), port)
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

' Envia em pequenos lotes com timeout curto e cancela se chegar pedido mais novo.
sub answer(request as Object, port as Object)
    source = m.sources[request.sourceId]
    epgCfg = {}
    for each k in m.config
        epgCfg[k] = m.config[k]
    end for
    if epgCfg.timeoutSeconds = invalid or epgCfg.timeoutSeconds > 5 then epgCfg.timeoutSeconds = 5

    out = {}
    sent = 0
    total = request.keys.Count()
    for idx = 0 to total - 1
        entry = request.keys[idx]
        outKey = entry.cacheKey
        if outKey = invalid or outKey = "" then outKey = entry.key
        if entry.slice <> invalid and entry.slice <> ""
            out[outKey] = epgSliceListings(entry.slice, epgCfg)
        else if source <> invalid and source.mode = "xtream"
            out[outKey] = xtreamShortEpg(source, entry.key, epgCfg, request.limit)
        else
            out[outKey] = []
        end if
        sent = sent + 1

        pending = port.GetMessage()
        if pending <> invalid and type(pending) = "roSGNodeEvent"
            if pending.getField() = "request"
                m.top.reply = { id: request.id, limit: request.limit, sourceId: request.sourceId, data: out, done: true }
                answer(pending.getData(), port)
                return
            else if pending.getField() = "reload"
                loadSetup()
            end if
        end if

        if sent MOD 3 = 0 and idx < total - 1
            m.top.reply = { id: request.id, limit: request.limit, sourceId: request.sourceId, data: out, done: false }
            out = {}
        end if
    end for
    m.top.reply = { id: request.id, limit: request.limit, sourceId: request.sourceId, data: out, done: true }
end sub

' Fatia de um canal: s/e em epoch UTC, t titulo, d descricao.
function epgSliceListings(url as String, config as Object) as Object
    out = []
    body = ""
    if url.Left(8) = "cachefs:"
        raw = ReadAsciiFile(url)
        if raw <> invalid then body = raw
    else
        response = fetchUrl(url, config.headers, config.timeoutSeconds)
        body = response.body
    end if
    parsed = invalid
    if body <> "" then parsed = ParseJson(body)
    if parsed = invalid or parsed.programmes = invalid then return out

    for each programme in parsed.programmes
        description = programme.d
        if description = invalid then description = ""
        out.Push({ title: programme.t, description: description, startAt: programme.s, endAt: programme.e })
    end for
    return out
end function
