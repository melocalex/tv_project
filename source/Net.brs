' Net.brs
' Rede e ajustes de pacote. Fica separado porque tanto a PlaylistTask quanto a
' CategoryTask precisam, e em SceneGraph cada componente so enxerga os scripts
' que ele mesmo anexa.

function fileExists(path as String) as Boolean
    return CreateObject("roFileSystem").Exists(path)
end function

function configFile() as String
    return "pkg:/config/playlist.json"
end function

function demoFile() as String
    return "pkg:/playlists/demo.m3u"
end function

' Ajustes que vem do arquivo do pacote: rede, formato e a semente de servidores.
function readConfig() as Object
    ' maxLoadedCategories: teto de categorias com itens na memoria ao mesmo
    ' tempo. Passou dele, a mais antiga volta a ser so um item de espera.
    ' maxLoadedItems: o mesmo teto contado em itens (8 categorias como a
    ' Netflix sao ~14 mil nos): vale o que estourar primeiro.
    ' expiryWarnDays / expiryAlertDays: quando o selo de validade fica ambar
    ' e vermelho. slowLatencyMs / badLatencyMs: idem para o estado do servidor.
    ' firstBatchItems / batchItems: carga progressiva de uma categoria - quantos
    ' itens aparecem primeiro, e o tamanho dos lotes seguintes.
    ' categoryCacheMinutes: validade do JSON de categoria guardado em disco.
    ' prefetchCategories: quantas categorias de Filmes e de Series vao para o
    ' disco em segundo plano logo depois de abrir. Desligado por padrao:
    ' medido na TV, baixar seis categorias ao mesmo tempo que o usuario abre
    ' uma levou a rede de 1,5 s para 8,1 s no Wi-Fi desta casa.
    ' adultKeywords: trecho de nome (sem acento, minusculo) que marca categoria
    ' adulta; ela fica escondida atras do PIN parental por padrao.
    ' tmdbToken: "Token de leitura da API" do TMDB (v4, vai no cabecalho, nao
    ' na URL). Com ele, os episodios ganham nome, sinopse, imagem e duracao.
    ' tmdbLanguage: idioma pedido; o que vier vazio e completado em ingles.
    ' tmdbCacheMinutes: validade em disco do que o TMDB devolveu (7 dias).
    ' Modo Ambiente: ambientPhraseSeconds (troca de frase e de canto),
    ' ambientPhotoMinutes (troca de foto), ambientCacheMB e ambientCacheHours
    ' (teto e validade das fotos em cachefs; o cachefs e dividido com o
    ' sistema, por isso 20 MB, ~40 fotos de 500 KB). phrasesUrl: JSON de
    ' frases opcional em algum lugar da rede; vazio = so o do pacote.
    ' searchIndexHours: o indice da busca global e refeito depois disso (o
    ' antigo continua valendo enquanto o novo e montado).
    config = { url: "", file: "", headers: {}, cacheMinutes: 120, timeoutSeconds: 20, defaultStreamFormat: "hls", sources: [], maxLoadedCategories: 8, maxLoadedItems: 6000, expiryWarnDays: 7, expiryAlertDays: 2, slowLatencyMs: 800, badLatencyMs: 2000, firstBatchItems: 60, batchItems: 300, categoryCacheMinutes: 360, prefetchCategories: 0, adultKeywords: ["adult", "+18", "18+", "xxx", "adulto", "adultos", "porn", "erotic", "erotico"], imageProxy: "", tmdbToken: "", tmdbLanguage: "en-US", tmdbCacheMinutes: 10080, ambientPhraseSeconds: 30, ambientPhotoMinutes: 10, ambientCacheMB: 20, ambientCacheHours: 12, phrasesUrl: "", searchIndexHours: 24 }

    ' Checa antes de ler: ReadAsciiFile num arquivo ausente joga uma linha de
    ' ERROR no console de depuracao, e config/playlist.json faltar e normal.
    if fileExists(configFile())
        raw = ReadAsciiFile(configFile())
        if raw <> invalid and raw <> ""
            parsed = ParseJson(raw)
            if parsed <> invalid
                if parsed.url <> invalid then config.url = parsed.url
                if parsed.file <> invalid and parsed.file <> "" then config.file = parsed.file
                if parsed.headers <> invalid then config.headers = parsed.headers
                if parsed.cacheMinutes <> invalid then config.cacheMinutes = parsed.cacheMinutes
                if parsed.timeoutSeconds <> invalid then config.timeoutSeconds = parsed.timeoutSeconds
                if parsed.defaultStreamFormat <> invalid and parsed.defaultStreamFormat <> "" then config.defaultStreamFormat = parsed.defaultStreamFormat
                if parsed.sources <> invalid and type(parsed.sources) = "roArray" then config.sources = parsed.sources
                if parsed.maxLoadedCategories <> invalid and parsed.maxLoadedCategories > 0 then config.maxLoadedCategories = parsed.maxLoadedCategories
                for each key in ["expiryWarnDays", "expiryAlertDays", "slowLatencyMs", "badLatencyMs", "firstBatchItems", "batchItems", "categoryCacheMinutes", "prefetchCategories", "tmdbToken", "tmdbLanguage", "tmdbCacheMinutes", "ambientPhraseSeconds", "ambientPhotoMinutes", "ambientCacheMB", "ambientCacheHours", "phrasesUrl", "searchIndexHours", "maxLoadedItems"]
                    if parsed[key] <> invalid then config[key] = parsed[key]
                end for
                if parsed.adultKeywords <> invalid and type(parsed.adultKeywords) = "roArray" then config.adultKeywords = parsed.adultKeywords
                if parsed.imageProxy <> invalid then config.imageProxy = parsed.imageProxy
            end if
        end if
    end if

    ' Preferencias salvas no aparelho (sem precisar de arquivo no pacote).
    regSec = CreateObject("roRegistrySection", "LibreTV")
    if regSec <> invalid
        if regSec.Exists("pref-tmdbToken")
            rval = regSec.Read("pref-tmdbToken")
            if rval <> invalid and rval <> "" then config.tmdbToken = rval
        end if
        if regSec.Exists("pref-lang")
            langVal = regSec.Read("pref-lang")
            if langVal = "pt"
                config.tmdbLanguage = "pt-BR"
            else if langVal = "es"
                config.tmdbLanguage = "es-ES"
            else if langVal = "fr"
                config.tmdbLanguage = "fr-FR"
            else if langVal = "de"
                config.tmdbLanguage = "de-DE"
            else if langVal = "en"
                config.tmdbLanguage = "en-US"
            end if
        else
            di = CreateObject("roDeviceInfo")
            if di <> invalid
                sysLocale = LCase(di.GetCurrentLocale())
                if sysLocale.Left(2) = "pt"
                    config.tmdbLanguage = "pt-BR"
                else if sysLocale.Left(2) = "es"
                    config.tmdbLanguage = "es-ES"
                else if sysLocale.Left(2) = "fr"
                    config.tmdbLanguage = "fr-FR"
                else if sysLocale.Left(2) = "de"
                    config.tmdbLanguage = "de-DE"
                end if
            end if
        end if
        if regSec.Exists("pref-adultKeywords")
            kwRaw = regSec.Read("pref-adultKeywords")
            if kwRaw <> invalid and kwRaw <> ""
                kwList = []
                for each part in kwRaw.Split(",")
                    cpart = LCase(part.Trim())
                    if cpart <> "" then kwList.Push(cpart)
                end for
                if kwList.Count() > 0 then config.adultKeywords = kwList
            end if
        end if
    end if

    return config
end function

' Assincrono de proposito: GetToString() bloqueia para sempre quando o servidor
' aceita a conexao e nao responde, e a tela fica em "Carregando" ate o usuario
' desistir. Devolve { body, code }, com code 0 para falha de conexao e -1 para
' estouro de tempo.
function fetchUrl(url as String, headers as Object, timeoutSeconds as Integer) as Object
    result = { body: "", code: 0 }

    port = CreateObject("roMessagePort")
    transfer = CreateObject("roUrlTransfer")
    transfer.SetMessagePort(port)
    transfer.SetUrl(url)
    transfer.SetRequest("GET")
    ' Sem estas duas linhas todo https falha no Roku.
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()
    transfer.EnableEncodings(true)

    if headers <> invalid
        for each name in headers
            transfer.AddHeader(name, headers[name])
        end for
    end if

    if not transfer.AsyncGetToString() then return result

    event = wait(timeoutSeconds * 1000, port)
    if event = invalid
        transfer.AsyncCancel()
        result.code = -1
        return result
    end if

    if type(event) = "roUrlEvent"
        result.code = event.GetResponseCode()
        if result.code = 200 then result.body = event.GetString()
    end if

    return result
end function

function downloadErrorText(code as Integer, timeoutSeconds as Integer) as String
    if code = -1 then return "não respondeu em " + Str(timeoutSeconds).Trim() + " s"
    if code <= 0 then return "não consegui conectar"
    return "HTTP " + Str(code).Trim()
end function
