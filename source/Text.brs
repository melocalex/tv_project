' Text.brs
' Apresentacao de texto vindo do provedor.
'
' Lista de IPTV vem toda em caixa alta: "CANAIS | ESPORTES DO DIA". Em caixa
' alta o texto ocupa uns 30% a mais de largura e se le pior a distancia, que e
' como se olha uma TV. Aqui vira "Esportes do Dia", sem mexer em sigla.

' Tira o prefixo de tipo ("CANAIS | ", "FILMES | ") e poe em forma de titulo.
' O formato "🇧🇷 Brasil • Geral" do agregador fica "Brasil • Geral": o pais
' importa (sao 13 categorias repetidas em 8 paises), mas a bandeira nao, porque
' a fonte da Roku nao tem emoji e ela vira um quadrado.
function prettyCategory(title as String) as String
    bar = title.Instr("|")
    if bar >= 0 then title = title.Mid(bar + 1).Trim()
    return titleCase(stripLeadingSymbols(title))
end function

' Pula o que vem antes da primeira letra ou digito: emoji, bandeira (dois
' indicadores regionais), espaco. Acento latino fica abaixo de U+2000.
function stripLeadingSymbols(text as String) as String
    index = 0
    while index < text.Len()
        code = Asc(text.Mid(index, 1))
        if code = 32 or code >= &h2000
            index = index + 1
        else
            exit while
        end if
    end while
    return text.Mid(index)
end function

' Tabelas e regex dos auxiliares, montados uma vez por thread ou componente:
' titleCase roda por item que entra na lista, e refazer AA e roRegex a cada
' chamada custava mais que o trabalho em si.
sub textTables()
    if m.textSmall <> invalid then return
    m.textSmall = { de: true, do: true, da: true, dos: true, das: true, e: true, em: true, no: true, na: true, para: true, com: true, por: true }
    m.textKnown = { hbo: true, sbt: true, usa: true, espn: true, max: true, tv: true, hd: true, fhd: true, uhd: true, ppv: true, cnn: true, bbc: true, mtv: true, nba: true, nfl: true, ufc: true, wwe: true, f1: true, rbs: true, cbs: true, abc: true, nbc: true, fox: true }
    m.textLinking = { os: true, as: true, um: true, ao: true, no: true, na: true, do: true, da: true, de: true, em: true, ou: true }
    m.textDigitRe = CreateObject("roRegex", "[0-9+]", "")
    m.textLowerPairs = [["Á", "á"], ["À", "à"], ["Â", "â"], ["Ã", "ã"], ["É", "é"], ["Ê", "ê"], ["Í", "í"], ["Ó", "ó"], ["Ô", "ô"], ["Õ", "õ"], ["Ú", "ú"], ["Ü", "ü"], ["Ç", "ç"], ["Ñ", "ñ"]]
    m.textUpperPairs = [["á", "Á"], ["à", "À"], ["â", "Â"], ["ã", "Ã"], ["é", "É"], ["ê", "Ê"], ["í", "Í"], ["ó", "Ó"], ["ô", "Ô"], ["õ", "Õ"], ["ú", "Ú"], ["ü", "Ü"], ["ç", "Ç"], ["ñ", "Ñ"]]
    if m.textNonAscii = invalid then m.textNonAscii = CreateObject("roRegex", "[^\x00-\x7F]", "")
end sub

function titleCase(text as String) as String
    if text = "" then return text

    ' So converte o que esta inteiro em caixa alta: nome que o provedor ja
    ' escreveu misturado ("Ben-Hur: A Serie") fica como veio.
    if text <> upperPt(text) then return text

    textTables()
    small = m.textSmall
    words = text.Split(" ")
    out = ""

    for index = 0 to words.Count() - 1
        word = words[index]
        lower = lowerPt(word)

        if word = ""
            piece = ""
        else if index > 0 and small.DoesExist(lower)
            piece = lower
        else if isAcronym(word)
            piece = word
        else
            piece = upperPt(lower.Left(1)) + lower.Mid(1)
        end if

        if index > 0 then out = out + " "
        out = out + piece
    end for

    return out
end function

' Sigla fica em caixa alta: tem digito ou sinal (4K, 24H, +18, DISNEY+ fica
' de fora porque tem letra demais), ou e uma das conhecidas de TV.
function isAcronym(word as String) as Boolean
    textTables()
    if m.textKnown.DoesExist(lowerPt(word)) then return true

    ' Duas letras em nome de canal quase sempre e sigla de estado: "BAND ES
    ' HD", "GLOBO SP". So nao e quando e palavra de ligacao.
    if word.Len() = 2 and not m.textLinking.DoesExist(lowerPt(word)) then return true

    return word.Len() <= 4 and m.textDigitRe.IsMatch(word)
end function

' LCase/UCase do BrightScript so trocam ASCII: "LANÇAMENTOS" viraria
' "lanÇamentos". Estes completam com as letras acentuadas do portugues e do
' espanhol, que sao as que as listas trazem. Texto so ASCII nao passa pelas
' trocas.
function lowerPt(text as String) as String
    out = LCase(text)
    textTables()
    if not m.textNonAscii.IsMatch(out) then return out
    for each pair in m.textLowerPairs
        out = out.Replace(pair[0], pair[1])
    end for
    return out
end function

function upperPt(text as String) as String
    out = UCase(text)
    textTables()
    if not m.textNonAscii.IsMatch(out) then return out
    for each pair in m.textUpperPairs
        out = out.Replace(pair[0], pair[1])
    end for
    return out
end function

' Chave de ordem alfabetica: minuscula, sem acento e sem simbolo na frente,
' para "Ágata" ficar no A e "#Alive" tambem. Ordenar e pular por letra usam a
' mesma chave, senao o salto cai no lugar errado.
' Titulo so com ASCII (a maioria) nao passa pelas trocas: ordenar 1.792
' series levava 440 ms na TV com as 38 trocas em todo titulo.
function sortKeyOf(text as String) as String
    out = LCase(stripLeadingSymbols(text))
    ' Pela propria tabela: o regex pode ja existir (textTables o cria).
    if m.textFold = invalid
        if m.textNonAscii = invalid then m.textNonAscii = CreateObject("roRegex", "[^\x00-\x7F]", "")
        m.textFold = [["á", "a"], ["à", "a"], ["â", "a"], ["ã", "a"], ["ä", "a"], ["Á", "a"], ["À", "a"], ["Â", "a"], ["Ã", "a"], ["é", "e"], ["è", "e"], ["ê", "e"], ["ë", "e"], ["É", "e"], ["Ê", "e"], ["í", "i"], ["ì", "i"], ["î", "i"], ["ï", "i"], ["Í", "i"], ["ó", "o"], ["ò", "o"], ["ô", "o"], ["õ", "o"], ["ö", "o"], ["Ó", "o"], ["Ô", "o"], ["Õ", "o"], ["ú", "u"], ["ù", "u"], ["û", "u"], ["ü", "u"], ["Ú", "u"], ["Ü", "u"], ["ç", "c"], ["Ç", "c"], ["ñ", "n"], ["Ñ", "n"]]
    end if
    if not m.textNonAscii.IsMatch(out) then return out
    for each pair in m.textFold
        out = out.Replace(pair[0], pair[1])
    end for
    return out
end function

' "A".."Z", ou "#" para numero e o resto.
function initialOf(text as String) as String
    first = sortKeyOf(text).Left(1)
    if first >= "a" and first <= "z" then return UCase(first)
    return "#"
end function

' Qualidade no fim do nome vira selo: "GLOBO SP FHD" -> { name: "GLOBO SP",
' label: "FHD" }. 4K e UHD viram "4K"; FULL HD, "FHD". Sem qualidade no fim,
' label vazio e o nome como veio.
function qualityOf(title as String) as Object
    if m.qualityRe = invalid then m.qualityRe = CreateObject("roRegex", "^(.*?)[\s\-\|\[\(]+(4K|UHD|FHD|FULL ?HD|HD)[\]\)]?\s*$", "i")
    name = title
    label = ""
    rank = { HD: 1, FHD: 2, "4K": 3 }
    for attempt = 1 to 2
        match = m.qualityRe.Match(name)
        if match.Count() < 3 then exit for
        token = UCase(match[2]).Replace(" ", "")
        if token = "UHD" then token = "4K"
        if token = "FULLHD" then token = "FHD"
        if label = "" or rank[token] > rank[label] then label = token
        name = match[1]
    end for
    if name.Trim() = "" then return { name: title, label: "" }
    return { name: name.Trim(), label: label }
end function

' Verdadeiro se duas palavras ja normalizadas diferem por no maximo 1 edicao
' (insercao, remocao ou troca de 1 letra). Usado no fallback da busca.
function isFuzzyMatch(candidate as String, term as String) as Boolean
    la = candidate.Len()
    lb = term.Len()
    if la < 3 or lb < 3 then return false
    if Abs(la - lb) > 1 then return false
    if candidate = term then return true
    if la = lb
        diffs = 0
        for i = 0 to la - 1
            if candidate.Mid(i, 1) <> term.Mid(i, 1)
                diffs = diffs + 1
                if diffs > 1 then return false
            end if
        end for
        return diffs <= 1
    end if
    shorter = candidate
    longer = term
    if la > lb
        shorter = term
        longer = candidate
    end if
    si = 0
    li = 0
    skipped = false
    while si < shorter.Len() and li < longer.Len()
        if shorter.Mid(si, 1) = longer.Mid(li, 1)
            si = si + 1
            li = li + 1
        else if not skipped
            skipped = true
            li = li + 1
        else
            return false
        end if
    end while
    return true
end function
