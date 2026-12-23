' Settings.brs
' As listas do usuario. Varias, cada uma ligavel ou desligavel, e o canal
' carrega todas as ligadas de uma vez, juntando por grupo.
'
' Mora no registry porque pkg:/ e somente leitura em execucao: a TV nao
' escreve no proprio pacote. O config/playlist.json que vai no zip serve de
' semente para quem prefere configurar pelo Mac; o registry vence.
'
' Formato de uma fonte:
'   { id, name, mode: "xtream" | "m3u", host, user, pass, url, enabled }

' epgUrl: so lista M3U. Indice de EPG fatiado por canal (o do agregador,
' docs/epg/index.json); vazio = lista sem programacao.
function sourceTemplate() as Object
    return { id: "", name: "", mode: "m3u", host: "", user: "", pass: "", url: "", epgUrl: "", enabled: true }
end function

function newSource(name as String, mode as String) as Object
    source = sourceTemplate()
    ' Segundos sozinhos colidem se dois forem criados no mesmo segundo; o id
    ' tambem nomeia o arquivo de cache, entao nao pode repetir.
    source.id = CreateObject("roDateTime").AsSeconds().ToStr() + "-" + Rnd(99999).ToStr()
    source.name = name
    source.mode = mode
    return source
end function

' Normaliza o que veio do registry: campo que falta ganha o padrao, para uma
' entrada velha nao derrubar a leitura.
function normalizeSource(raw as Object) as Object
    source = sourceTemplate()
    if raw = invalid then return source

    for each key in source
        if raw[key] <> invalid then source[key] = raw[key]
    end for

    if source.id = "" then source.id = Rnd(2147483647).ToStr()
    if source.name = "" then source.name = sourceLabel(source)

    return source
end function

function sourceList() as Object
    list = []

    raw = storeRead("sources")
    if raw <> ""
        parsed = ParseJson(raw)
        if parsed <> invalid and type(parsed) = "roArray"
            for each entry in parsed
                list.Push(normalizeSource(entry))
            end for
        end if
    end if

    return list
end function

sub saveSourceList(list as Object)
    storeWrite("sources", FormatJson(list))
end sub

' O registry da TV nao pode ser escrito pelo Mac, entao os servidores do
' config/playlist.json do pacote sao copiados para ele. O registry e a fonte
' de verdade e a tela de Servidores edita la; daqui so entra servidor cujo id
' a TV ainda nao conhece. Editar um servidor na TV nao e desfeito por isto, e
' um que o usuario removeu fica em removedSeeds e nao volta.
sub seedSources(seed as Object)
    if seed = invalid or type(seed) <> "roArray" or seed.Count() = 0 then return

    list = sourceList()
    known = {}
    for each source in list
        known[source.id] = true
    end for
    blocked = {}
    for each id in storeReadList("removedSeeds")
        blocked[id] = true
    end for

    changed = false
    for each raw in seed
        if raw.id <> invalid and raw.id <> "" and not known.DoesExist(raw.id) and not blocked.DoesExist(raw.id)
            list.Push(normalizeSource(raw))
            changed = true
        end if
    end for

    if changed then saveSourceList(list)
end sub

function findSource(id as String) as Dynamic
    for each source in sourceList()
        if source.id = id then return source
    end for
    return invalid
end function

' Troca rapida: liga so este e desliga os outros.
sub soloSource(id as String)
    list = sourceList()
    for each source in list
        source.enabled = (source.id = id)
    end for
    saveSourceList(list)
end sub

sub setAllSources(enabled as Boolean)
    list = sourceList()
    for each source in list
        source.enabled = enabled
    end for
    saveSourceList(list)
end sub

' Liga ou desliga um sem mexer nos outros: e assim que se juntam servidores.
sub toggleSource(id as String)
    list = sourceList()
    for each source in list
        if source.id = id then source.enabled = not source.enabled
    end for
    saveSourceList(list)
end sub

sub removeSource(id as String)
    kept = []
    for each source in sourceList()
        if source.id <> id then kept.Push(source)
    end for
    saveSourceList(kept)

    ' Lapide: se o id vier do config do pacote, a semente nao o traz de volta.
    removed = storeReadList("removedSeeds")
    removed.Push(id)
    storeWriteList("removedSeeds", removed)
end sub

' Grava a fonte editada no lugar dela, ou acrescenta no fim se for nova.
sub upsertSource(edited as Object)
    list = sourceList()
    replaced = false
    for index = 0 to list.Count() - 1
        if list[index].id = edited.id
            list[index] = edited
            replaced = true
        end if
    end for
    if not replaced then list.Push(edited)
    saveSourceList(list)
end sub

function allSourcesEnabled(list as Object) as Boolean
    for each source in list
        if not source.enabled then return false
    end for
    return list.Count() > 0
end function

function enabledSources() as Object
    out = []
    for each source in sourceList()
        if source.enabled and sourceUrlFor(source) <> "" then out.Push(source)
    end for
    return out
end function

' URL efetiva da lista, ou "" quando a fonte ainda nao da para usar.
' So em Task: cria roUrlTransfer, que a Roku proibe na thread de render.
function sourceUrlFor(source as Object) as String
    if source.mode = "xtream"
        if source.host = "" or source.user = "" then return ""

        base = source.host
        while base.Len() > 0 and base.Right(1) = "/"
            base = base.Left(base.Len() - 1)
        end while

        ' output=m3u8 devolve HLS. O padrao de muitos paineis e ts cru, que o
        ' Video node da Roku engasga.
        escaper = CreateObject("roUrlTransfer")
        return base + "/get.php?username=" + escaper.Escape(source.user) + "&password=" + escaper.Escape(source.pass) + "&type=m3u_plus&output=m3u8"
    end if

    return source.url
end function

' Como mostrar a fonte na tela, sem vazar a senha.
function sourceLabel(source as Object) as String
    if source.mode = "xtream"
        if source.host = "" then return "Xtream (sem servidor)"
        return "Xtream · " + source.host
    end if
    if source.url = "" then return "Lista sem URL"
    return source.url
end function
