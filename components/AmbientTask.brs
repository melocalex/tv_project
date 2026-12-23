' AmbientTask.brs
' Conteudo e imagens do modo Ambiente. Cada camada cai de um jeito diferente,
' e a tela tem que continuar aceitavel quando qualquer uma cai: sem rede,
' fotos do disco; sem disco, a cena mostra o degrade; sem lote do Gemini,
' frases embutidas. Nunca erro na tela.

sub init()
    m.top.functionName = "work"
end sub

sub work()
    config = readConfig()
    if m.top.mode = "phrases"
        loadPhrases(config)
    else
        loadPhoto(config)
    end if
end sub

' ------------------------------------------------------------------ frases

' Duas fontes: phrasesUrl opcional ou frases embutidas por idioma (PT/ES/EN).
sub loadPhrases(config as Object)
    phrases = invalid
    copy = "cachefs:/ambient-frases.json"
    if config.phrasesUrl <> ""
        response = fetchUrl(config.phrasesUrl, {}, config.timeoutSeconds)
        phrases = phrasesOf(response.body)
        if phrases <> invalid
            WriteAsciiFile(copy, response.body)
        else
            phrases = phrasesOf(readIfExists(copy))
        end if
    end if
    if phrases = invalid then phrases = phrasesOf(readIfExists("pkg:/content/frases.json"))
    if phrases = invalid then phrases = ["Take a deep breath: everything else can wait."]

    m.top.settings = {
        phraseSeconds: config.ambientPhraseSeconds,
        photoMinutes: config.ambientPhotoMinutes
    }
    m.top.phrases = phrases
    m.top.status = "ok"
end sub

function currentAmbientLang() as String
    reg = CreateObject("roRegistrySection", "LibreTV")
    if reg <> invalid and reg.Exists("pref-lang")
        v = reg.Read("pref-lang")
        if v = "pt" or v = "es" or v = "en" then return v
    end if
    di = CreateObject("roDeviceInfo")
    if di <> invalid
        loc = LCase(di.GetCurrentLocale())
        if loc.Left(2) = "pt" then return "pt"
        if loc.Left(2) = "es" then return "es"
    end if
    return "en"
end function

function phrasesOf(text as String) as Dynamic
    if text = "" then return invalid
    parsed = ParseJson(text)
    if parsed = invalid then return invalid
    list = parsed
    if type(parsed) = "roAssociativeArray"
        lang = currentAmbientLang()
        if parsed[lang] <> invalid and type(parsed[lang]) = "roArray"
            list = parsed[lang]
        else if parsed.phrases <> invalid
            list = parsed.phrases
        else if parsed.en <> invalid
            list = parsed.en
        end if
    end if
    if list = invalid or type(list) <> "roArray" or list.Count() = 0 then return invalid
    return list
end function

function readIfExists(path as String) as String
    if not fileExists(path) then return ""
    text = ReadAsciiFile(path)
    if text = invalid then return ""
    return text
end function

' ------------------------------------------------------------------ fotos

function ambientDir() as String
    return "cachefs:/ambient"
end function

function userAgent() as String
    ' Wikimedia recusa (403) download sem User-Agent.
    return "LibreTV/1.0 (Roku; open source)"
end function

' Foto nova primeiro. So depois dela estar inteira em disco o acervo velho
' pode sair: apagar sem rede deixaria a TV sem nada para mostrar, e o
' download que deu certo e o sinal de que apagar e seguro.
sub loadPhoto(config as Object)
    fs = CreateObject("roFileSystem")
    if not fs.Exists(ambientDir()) then fs.CreateDirectory(ambientDir())
    index = readIndex(fs)

    fresh = downloadNew(m.top.theme, index, fs, config)
    if fresh <> invalid
        dropExpired(index, fs, config, fresh)
        dropOverflow(index, fs, config, fresh)
        writeIndex(index)
        m.top.credit = index[fresh].credit
        m.top.photoPath = ambientDir() + "/" + fresh
        m.top.status = "ok"
        return
    end if

    ' Sem rede: sorteia do acervo, nunca a que ja esta na tela.
    pick = randomCached(index, fs)
    if pick <> ""
        m.top.credit = index[pick].credit
        m.top.photoPath = ambientDir() + "/" + pick
        m.top.status = "cache"
        return
    end if
    m.top.status = "vazio"
end sub

function downloadNew(theme as String, index as Object, fs as Object, config as Object) as Dynamic
    escaper = CreateObject("roUrlTransfer")
    ' Pagina sorteada: senao as mesmas vinte fotos voltam sempre.
    url = "https://api.openverse.org/v1/images/?license=cc0,pdm,by&source=wikimedia&aspect_ratio=wide&size=large&page_size=20"
    url = url + "&page=" + Rnd(5).ToStr() + "&q=" + escaper.Escape(theme)
    response = fetchUrl(url, { "User-Agent": userAgent() }, config.timeoutSeconds)
    parsed = invalid
    if response.body <> "" then parsed = ParseJson(response.body)
    if parsed = invalid or parsed.results = invalid then return invalid

    results = parsed.results
    tries = 0
    for each choice in shuffled(results)
        name = valueText(choice.id) + ".jpg"
        source = photoSource(choice)
        if source <> "" and not index.DoesExist(name)
            tries = tries + 1
            if fetchToFile(source, name, fs, config)
                index[name] = { credit: creditOf(choice), savedAt: nowSeconds(), bytes: fileSize(fs, name) }
                return name
            end if
            ' Tres tentativas por ciclo: rede ruim nao segura o fluxo.
            if tries >= 3 then return invalid
        end if
    end for
    return invalid
end function

' 1280 px: e a largura da tela da Roku (ui_resolutions=hd). Original de 4000
' px pesaria 1-5 MB para nada; menor que 1280 seria ampliado e borraria ceu
' e degrade, justo o que mais aparece em paisagem.
function photoSource(choice as Object) as String
    url = valueText(choice.url)
    if m.wikimediaRe = invalid then m.wikimediaRe = CreateObject("roRegex", "^https://upload\.wikimedia\.org/wikipedia/commons/(\w)/(\w\w)/([^/]+\.(jpe?g|png))$", "i")
    match = m.wikimediaRe.Match(url)
    if match.Count() < 4 then return ""
    width = 0
    if choice.width <> invalid then width = choice.width
    if width <= 1280 then return url
    return "https://upload.wikimedia.org/wikipedia/commons/thumb/" + match[1] + "/" + match[2] + "/" + match[3] + "/1280px-" + match[3]
end function

' Baixa para .part e so renomeia no fim: conexao que cai no meio deixaria
' meia imagem, que ocupa espaco, passa na checagem de existencia e aparece
' quebrada.
function fetchToFile(url as String, name as String, fs as Object, config as Object) as Boolean
    finalPath = ambientDir() + "/" + name
    partPath = finalPath + ".part"
    if fs.Exists(partPath) then fs.Delete(partPath)

    port = CreateObject("roMessagePort")
    transfer = CreateObject("roUrlTransfer")
    transfer.SetMessagePort(port)
    transfer.SetUrl(url)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()
    transfer.AddHeader("User-Agent", userAgent())
    if not transfer.AsyncGetToFile(partPath) then return false

    msg = wait(config.timeoutSeconds * 1000 * 2, port)
    if type(msg) <> "roUrlEvent"
        transfer.AsyncCancel()
        fs.Delete(partPath)
        return false
    end if
    code = msg.GetResponseCode()
    stat = fs.Stat(partPath)
    ' Abaixo de 20 KB nao e foto: e pagina de erro gravada como imagem.
    if code <> 200 or stat = invalid or stat.size = invalid or stat.size < 20000
        print "[melo] ambiente: download recusado codigo=" + code.ToStr()
        fs.Delete(partPath)
        return false
    end if
    if fs.Exists(finalPath) then fs.Delete(finalPath)
    return fs.Rename(partPath, finalPath)
end function

sub dropExpired(index as Object, fs as Object, config as Object, keep as String)
    limit = nowSeconds() - config.ambientCacheHours * 3600
    for each name in index.Keys()
        if name <> keep and name <> baseName(m.top.lastShown) and index[name].savedAt < limit
            fs.Delete(ambientDir() + "/" + name)
            index.Delete(name)
        end if
    end for
end sub

' Passou do teto: sai a mais antiga, ate caber. Encher o disco de uma TV nao
' degrada, trava.
sub dropOverflow(index as Object, fs as Object, config as Object, keep as String)
    cap = config.ambientCacheMB * 1024 * 1024
    while totalBytes(index) > cap
        oldest = ""
        for each name in index
            if name <> keep and name <> baseName(m.top.lastShown)
                if oldest = "" or index[name].savedAt < index[oldest].savedAt then oldest = name
            end if
        end for
        if oldest = "" then return
        fs.Delete(ambientDir() + "/" + oldest)
        index.Delete(oldest)
    end while
end sub

function randomCached(index as Object, fs as Object) as String
    candidates = []
    for each name in index
        ' O cachefs pode ser esvaziado pelo sistema: o indice pode apontar para
        ' arquivo que nao existe mais.
        if fs.Exists(ambientDir() + "/" + name) and name <> baseName(m.top.lastShown) then candidates.Push(name)
    end for
    if candidates.Count() = 0 then return ""
    return candidates[Rnd(candidates.Count()) - 1]
end function

function readIndex(fs as Object) as Object
    path = ambientDir() + "/index.json"
    if fs.Exists(path)
        parsed = ParseJson(ReadAsciiFile(path))
        if parsed <> invalid then return parsed
    end if
    return {}
end function

sub writeIndex(index as Object)
    WriteAsciiFile(ambientDir() + "/index.json", FormatJson(index))
end sub

function totalBytes(index as Object) as Double
    total# = 0
    for each name in index
        total# = total# + index[name].bytes
    end for
    return total#
end function

function fileSize(fs as Object, name as String) as Integer
    stat = fs.Stat(ambientDir() + "/" + name)
    if stat = invalid or stat.size = invalid then return 0
    return stat.size
end function

' "Foto: Fulano · CC BY · Wikimedia Commons": CC BY exige o credito na tela.
function creditOf(choice as Object) as String
    license = LCase(valueText(choice.license))
    names = { cc0: "CC0", pdm: "Domínio público", by: "CC BY" }
    label = names[license]
    if label = invalid then label = UCase(license)
    if m.htmlTagRe = invalid then m.htmlTagRe = CreateObject("roRegex", "<[^>]*>", "")
    creator = m.htmlTagRe.ReplaceAll(valueText(choice.creator), "").Trim()
    if creator <> "" then return "Foto: " + creator + "  ·  " + label + "  ·  Wikimedia Commons"
    return label + "  ·  Wikimedia Commons"
end function

function shuffled(list as Object) as Object
    out = []
    for each item in list
        out.Push(item)
    end for
    for index = out.Count() - 1 to 1 step -1
        other = Rnd(index + 1) - 1
        keep = out[index]
        out[index] = out[other]
        out[other] = keep
    end for
    return out
end function

function baseName(path as String) as String
    cut = path.Instr("/ambient/")
    if cut < 0 then return path
    return path.Mid(cut + 9)
end function

function nowSeconds() as Integer
    return CreateObject("roDateTime").AsSeconds()
end function

function valueText(value as Dynamic) as String
    if value = invalid then return ""
    if type(value) = "roString" or type(value) = "String" then return value
    return value.ToStr()
end function
