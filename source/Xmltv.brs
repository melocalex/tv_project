' Xmltv.brs
' Parser leve de EPG XMLTV (.xml) para listas M3U que nao usam JSON fatiado.
' Filtra pela janela proxima ao horario atual para caber em TVs de 512 MB.

function xmltvEpoch(stamp as String) as Integer
    if stamp = invalid or stamp.Len() < 14 then return 0
    yr = stamp.Mid(0, 4).ToInt()
    mo = stamp.Mid(4, 2).ToInt()
    dy = stamp.Mid(6, 2).ToInt()
    hr = stamp.Mid(8, 2).ToInt()
    mn = stamp.Mid(10, 2).ToInt()
    sc = stamp.Mid(12, 2).ToInt()
    if yr < 2000 then return 0
    iso = yr.ToStr() + "-" + Right("0" + mo.ToStr(), 2) + "-" + Right("0" + dy.ToStr(), 2) + "T" + Right("0" + hr.ToStr(), 2) + ":" + Right("0" + mn.ToStr(), 2) + ":" + Right("0" + sc.ToStr(), 2) + "Z"
    dt = CreateObject("roDateTime")
    dt.FromISO8601String(iso)
    utc = dt.AsSeconds()
    ' Ajusta pelo offset opcional [+-]HHMM (ex.: "20261223200000 -0300").
    if stamp.Len() >= 19
        tail = stamp.Mid(14).Trim()
        if tail.Len() >= 5 and (tail.Left(1) = "+" or tail.Left(1) = "-")
            sign = 1
            if tail.Left(1) = "-" then sign = -1
            oh = tail.Mid(1, 2).ToInt()
            om = tail.Mid(3, 2).ToInt()
            utc = utc - (sign * (oh * 3600 + om * 60))
        end if
    end if
    return utc
end function

function xmlUnescape(text as String) as String
    if text = "" then return ""
    return text.Replace("&amp;", "&").Replace("&lt;", "<").Replace("&gt;", ">").Replace("&quot;", Chr(34)).Replace("&apos;", "'")
end function

' Retorna mapa channelId -> [{ title, description, startAt, endAt }].
function parseXmltv(xml as String, nowEpoch = 0 as Integer, maxEntriesPerChannel = 12 as Integer) as Object
    out = {}
    if xml = invalid or xml = "" then return out
    if xml.Len() > 6000000 then return out
    if nowEpoch <= 0 then nowEpoch = CreateObject("roDateTime").AsSeconds()
    winStart = nowEpoch - 21600
    winEnd = nowEpoch + 86400

    reProg = CreateObject("roRegex", "<programme\s+([^>]+)>([\s\S]*?)</programme>", "i")
    reAttrStart = CreateObject("roRegex", "start=" + Chr(34) + "([^" + Chr(34) + "]+)" + Chr(34), "i")
    reAttrStop = CreateObject("roRegex", "stop=" + Chr(34) + "([^" + Chr(34) + "]+)" + Chr(34), "i")
    reAttrChan = CreateObject("roRegex", "channel=" + Chr(34) + "([^" + Chr(34) + "]+)" + Chr(34), "i")
    reTitle = CreateObject("roRegex", "<title[^>]*>([^<]+)</title>", "i")
    reDesc = CreateObject("roRegex", "<desc[^>]*>([^<]+)</desc>", "i")

    for each mProg in reProg.MatchAll(xml)
        attrs = mProg[1]
        body = mProg[2]
        mCh = reAttrChan.Match(attrs)
        mSt = reAttrStart.Match(attrs)
        mSp = reAttrStop.Match(attrs)
        if mCh.Count() > 1 and mSt.Count() > 1 and mSp.Count() > 1
            chId = mCh[1]
            sAt = xmltvEpoch(mSt[1])
            eAt = xmltvEpoch(mSp[1])
            if sAt > 0 and eAt > sAt and eAt >= winStart and sAt <= winEnd
                bucket = out[chId]
                if bucket = invalid
                    bucket = []
                    out[chId] = bucket
                end if
                if bucket.Count() < maxEntriesPerChannel
                    t = ""
                    d = ""
                    mT = reTitle.Match(body)
                    if mT.Count() > 1 then t = xmlUnescape(mT[1].Trim())
                    mD = reDesc.Match(body)
                    if mD.Count() > 1 then d = xmlUnescape(mD[1].Trim())
                    bucket.Push({ title: t, description: d, startAt: sAt, endAt: eAt })
                end if
            end if
        end if
    end for
    return out
end function
