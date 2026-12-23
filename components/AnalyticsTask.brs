' AnalyticsTask.brs
' Fire-and-forget anonymous counter ping. Zero PII, zero URLs, zero titles.

sub init()
    m.top.functionName = "sendEvent"
end sub

sub sendEvent()
    server = m.top.server
    ev = m.top.eventName
    if server = invalid or server = "" or ev = invalid or ev = "" then return
    while server.Right(1) = "/"
        server = server.Left(server.Len() - 1)
    end while

    payload = {
        event: ev,
        bucket: m.top.bucket
    }

    port = CreateObject("roMessagePort")
    transfer = CreateObject("roUrlTransfer")
    transfer.SetMessagePort(port)
    transfer.SetUrl(server + "/api/event")
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()
    transfer.AddHeader("Content-Type", "application/json")
    if transfer.AsyncPostFromString(FormatJson(payload))
        Wait(4000, port)
    end if
end sub
