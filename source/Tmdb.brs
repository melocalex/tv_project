' Tmdb.brs
' Nome, sinopse, imagem e duracao de cada episodio, que o provedor Xtream nao
' manda (medido: tmdb_id vazio em todas as series). So em Task: usa fetchUrl.
'
' A serie e achada por nome + ano. Quando a capa do provedor vem do proprio
' TMDB (image.tmdb.org/.../<arquivo>.jpg), o resultado com a mesma capa
' desempata: dois "Seguidores" de anos proximos nao se confundem.
'
' Resultado: { "<temporada>": { "<episodio>": { name, overview, still, runtime } } }

function tmdbEpisodes(meta as Object, seriesName as String, seasons as Object, config as Object) as Object
    headers = { Authorization: "Bearer " + config.tmdbToken, accept: "application/json" }

    id = tmdbFindSeries(tmdbCleanName(seriesName), valueOrBlank(meta.year), tmdbPosterFile(valueOrBlank(meta.cover)), headers, config)
    if id = "" then return {}

    out = {}
    for each season in seasons
        number = Val(season).ToStr()
        episodes = tmdbSeason(id, number, config.tmdbLanguage, headers, config)
        ' Sinopse vazia no idioma pedido: completa com a de ingles.
        if config.tmdbLanguage <> "en-US" and tmdbHasGaps(episodes)
            english = tmdbSeason(id, number, "en-US", headers, config)
            for each key in episodes
                local = episodes[key]
                other = english[key]
                if other <> invalid
                    if local.overview = "" then local.overview = other.overview
                    if local.name = "" then local.name = other.name
                end if
            end for
        end if
        if episodes.Count() > 0 then out[number] = episodes
    end for
    return out
end function

function tmdbFindSeries(name as String, year as String, posterFile as String, headers as Object, config as Object) as String
    if name = "" then return ""
    escaper = CreateObject("roUrlTransfer")
    base = "https://api.themoviedb.org/3/search/tv?language=" + config.tmdbLanguage + "&query=" + escaper.Escape(name)

    for each url in [base + "&first_air_date_year=" + year, base]
        if year <> "" or url = base
            parsed = tmdbGet(url, headers, config)
            if parsed <> invalid and parsed.results <> invalid and parsed.results.Count() > 0
                if posterFile <> ""
                    for each result in parsed.results
                        if result.poster_path <> invalid and result.poster_path = "/" + posterFile then return result.id.ToStr()
                    end for
                end if
                ' Busca sem o ano (a com ano veio vazia) e o provedor diz o ano:
                ' vale a do mesmo ano; senao so a de nome igual. O primeiro
                ' resultado qualquer trazia episodios de outra serie.
                if year <> "" and url = base
                    for each result in parsed.results
                        if valueOrBlank(result.first_air_date).Left(4) = year then return result.id.ToStr()
                    end for
                    for each result in parsed.results
                        if sortKeyOf(valueOrBlank(result.name)) = sortKeyOf(name) or sortKeyOf(valueOrBlank(result.original_name)) = sortKeyOf(name) then return result.id.ToStr()
                    end for
                    return ""
                end if
                return parsed.results[0].id.ToStr()
            end if
        end if
    end for
    return ""
end function

function tmdbSeason(id as String, number as String, language as String, headers as Object, config as Object) as Object
    episodes = {}
    parsed = tmdbGet("https://api.themoviedb.org/3/tv/" + id + "/season/" + number + "?language=" + language, headers, config)
    if parsed = invalid or parsed.episodes = invalid then return episodes

    if m.tmdbGenericRe = invalid then m.tmdbGenericRe = CreateObject("roRegex", "^(Episódio|Episodio|Episode)\s+\d+$", "i")
    for each episode in parsed.episodes
        if episode.episode_number <> invalid
            name = valueOrBlank(episode.name)
            ' "Episódio 4" e o que o TMDB poe quando nao ha nome traduzido.
            if m.tmdbGenericRe.IsMatch(name) then name = ""
            still = ""
            if episode.still_path <> invalid and episode.still_path <> "" then still = "https://image.tmdb.org/t/p/w300" + episode.still_path
            runtime = 0
            if episode.runtime <> invalid then runtime = episode.runtime
            episodes[episode.episode_number.ToStr()] = { name: name, overview: valueOrBlank(episode.overview), still: still, runtime: runtime }
        end if
    end for
    return episodes
end function

function tmdbHasGaps(episodes as Object) as Boolean
    for each key in episodes
        if episodes[key].overview = "" or episodes[key].name = "" then return true
    end for
    return false
end function

function tmdbGet(url as String, headers as Object, config as Object) as Dynamic
    response = fetchUrl(url, headers, config.timeoutSeconds)
    if response.body = "" then return invalid
    return ParseJson(response.body)
end function

' Ficha de filme: completa so o que o provedor deixou vazio. Pelo tmdb_id do
' provedor quando ha; senao, busca por nome e ano, com a capa desempatando.
sub tmdbMovieFill(meta as Object, name as String, year as String, config as Object)
    headers = { Authorization: "Bearer " + config.tmdbToken, accept: "application/json" }
    id = valueOrBlank(meta.tmdbId)
    if id = "" or id = "0"
        id = tmdbFindMovie(tmdbCleanName(name), year, tmdbPosterFile(valueOrBlank(meta.cover)), headers, config)
    end if
    if id = "" then return

    details = tmdbGet("https://api.themoviedb.org/3/movie/" + id + "?append_to_response=credits&language=" + config.tmdbLanguage, headers, config)
    if details = invalid then return
    overview = valueOrBlank(details.overview)
    if overview = "" and config.tmdbLanguage <> "en-US"
        english = tmdbGet("https://api.themoviedb.org/3/movie/" + id + "?language=en-US", headers, config)
        if english <> invalid then overview = valueOrBlank(english.overview)
    end if

    if valueOrBlank(meta.plot) = "" then meta.plot = overview
    if valueOrBlank(meta.year) = "" then meta.year = valueOrBlank(details.release_date).Left(4)
    if valueOrBlank(meta.genre) = "" and details.genres <> invalid
        names = []
        for each genre in details.genres
            if names.Count() < 3 then names.Push(genre.name)
        end for
        meta.genre = joinWith(names, ", ")
    end if
    if (valueOrBlank(meta.rating) = "" or valueOrBlank(meta.rating) = "0") and details.vote_average <> invalid and details.vote_average > 0
        ' A escala do TMDB e 0-10; a ficha mostra 0-5, como a do provedor.
        meta.rating = ratingFive(details.vote_average)
    end if
    if valueOrBlank(meta.duration) = "" and details.runtime <> invalid and details.runtime > 0 then meta.duration = details.runtime.ToStr() + " min"
    if valueOrBlank(meta.backdrop) = "" and details.backdrop_path <> invalid then meta.backdrop = "https://image.tmdb.org/t/p/w1280" + details.backdrop_path
    if details.credits <> invalid
        if valueOrBlank(meta.cast) = "" and details.credits.cast <> invalid
            names = []
            for each person in details.credits.cast
                if names.Count() < 4 then names.Push(person.name)
            end for
            meta.cast = joinWith(names, ", ")
        end if
        if valueOrBlank(meta.director) = "" and details.credits.crew <> invalid
            for each person in details.credits.crew
                if person.job = "Director"
                    meta.director = person.name
                    exit for
                end if
            end for
        end if
    end if
end sub

' Com a capa do provedor vinda do proprio TMDB, so vale o resultado com a
' mesma capa: "#Natal [L]" (Natal em Alto Mar) casava com um terror de 2013
' chamado Natal, o primeiro da busca, e a ficha mostrava o filme errado.
' Ficha so com o que o provedor tem e melhor que ficha de outro filme.
function tmdbFindMovie(name as String, year as String, posterFile as String, headers as Object, config as Object) as String
    if name = "" then return ""
    base = "https://api.themoviedb.org/3/search/movie?language=" + config.tmdbLanguage + "&query=" + CreateObject("roUrlTransfer").Escape(name)
    for each url in [base + "&year=" + year, base]
        if year <> "" or url = base
            parsed = tmdbGet(url, headers, config)
            if parsed <> invalid and parsed.results <> invalid and parsed.results.Count() > 0
                if posterFile = "" then return parsed.results[0].id.ToStr()
                for each result in parsed.results
                    if result.poster_path <> invalid and result.poster_path = "/" + posterFile then return result.id.ToStr()
                end for
            end if
        end if
    end for
    return ""
end function

function joinWith(parts as Object, separator as String) as String
    out = ""
    for each part in parts
        if out <> "" then out = out + separator
        out = out + part
    end for
    return out
end function

' "A Escuta (2002) [L]" vira "A Escuta": marcas do provedor atrapalham a busca.
function tmdbCleanName(name as String) as String
    if m.tmdbClean1Re = invalid
        m.tmdbClean1Re = CreateObject("roRegex", "\[[^\]]*\]|\(\d{4}\)", "")
        m.tmdbClean2Re = CreateObject("roRegex", "\s+-\s+(dublado|legendado|nacional)$|\s+(4k|fhd|hd|uhd)$", "i")
    end if
    clean = m.tmdbClean1Re.ReplaceAll(name, "")
    ' "Filme - Dublado", "Filme 4K": sufixo de versao tambem atrapalha.
    clean = m.tmdbClean2Re.ReplaceAll(clean.Trim(), "")
    return clean.Trim()
end function

function tmdbPosterFile(cover as String) as String
    if cover.Instr("image.tmdb.org") < 0 then return ""
    if m.tmdbPosterRe = invalid then m.tmdbPosterRe = CreateObject("roRegex", "/([A-Za-z0-9]+\.(jpg|png))$", "")
    match = m.tmdbPosterRe.Match(cover)
    if match.Count() > 1 then return match[1]
    return ""
end function

function valueOrBlank(value as Dynamic) as String
    if value = invalid then return ""
    if type(value) = "roString" or type(value) = "String" then return value
    return value.ToStr()
end function
