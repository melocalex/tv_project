' RemoteTask.brs
' Comunicacao autenticada (X-Companion-Token) entre a TV e o companheiro mobile.
' Nenhuma credencial ou URL de reproducao sai da TV.

sub init()
    m.top.functionName = "runRemoteTask"
end sub

sub runRemoteTask()
    server = m.top.server
    code = m.top.code
    mode = m.top.mode
    token = m.top.token
    if server = invalid or server = "" or code = invalid or code = "" or token = invalid or token = ""
        m.top.status = "idle"
        return
    end if
    while server.Right(1) = "/"
        server = server.Left(server.Len() - 1)
    end while

    headers = { "X-Companion-Token": token }

    if mode = "session"
        postRemoteJson(server + "/api/session/" + code, m.top.bodyJson, token, 6)
        m.top.status = "sent"
        return
    else if mode = "results"
        postRemoteJson(server + "/api/results/" + code, m.top.bodyJson, token, 8)
        m.top.status = "sent"
        return
    end if

    res = fetchUrl(server + "/api/cmd/" + code, headers, 8)
    if res.code = 204 or res.code = 404
        m.top.status = "idle"
        return
    end if
    if res.code = 401
        m.top.status = "unauthorized"
        return
    end if
    if res.code <> 200 or res.body = ""
        m.top.status = "error"
        return
    end if

    parsed = ParseJson(res.body)
    if parsed = invalid or type(parsed) <> "roAssociativeArray"
        m.top.status = "error"
        return
    end if
    m.top.payload = parsed
    m.top.status = "command"
end sub

function postRemoteJson(url as String, bodyStr as String, token as String, timeoutSeconds as Integer) as Integer
    port = CreateObject("roMessagePort")
    transfer = CreateObject("roUrlTransfer")
    transfer.SetMessagePort(port)
    transfer.SetUrl(url)
    transfer.SetRequest("POST")
    transfer.AddHeader("Content-Type", "application/json")
    transfer.AddHeader("X-Companion-Token", token)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()

    if not transfer.AsyncPostFromString(bodyStr) then return 0
    event = wait(timeoutSeconds * 1000, port)
    if event = invalid
        transfer.AsyncCancel()
        return -1
    end if
    if type(event) = "roUrlEvent" then return event.GetResponseCode()
    return 0
end function
