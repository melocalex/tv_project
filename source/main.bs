sub Main(args as Dynamic)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.setMessagePort(port)

    input = CreateObject("roInput")
    input.SetMessagePort(port)

    memMon = CreateObject("roAppMemoryMonitor")
    memOk = false
    if memMon <> invalid
        memMon.SetMessagePort(port)
        memOk = (memMon.EnableMemoryWarningEvent(true) = true)
    end if
    devInfo = invalid
    if not memOk
        devInfo = CreateObject("roDeviceInfo")
        if devInfo <> invalid
            devInfo.SetMessagePort(port)
            devInfo.EnableLowGeneralMemoryEvent(true)
        end if
    end if

    scene = screen.CreateScene("MainScene")
    screen.show()

    ' Deep linking at launch (Roku certification: contentId / mediaType / view).
    if args <> invalid then scene.launchArgs = args

    while true
        msg = wait(0, port)
        msgType = type(msg)
        if msgType = "roSGScreenEvent"
            if msg.isScreenClosed() then return
        else if msgType = "roInputEvent"
            info = msg.GetInfo()
            if info <> invalid then scene.inputArgs = info
        else if msgType = "roAppMemoryNotificationEvent"
            info = msg.GetInfo()
            if info <> invalid then scene.memoryWarning = info
        else if msgType = "roDeviceInfoEvent"
            info = msg.GetInfo()
            if info <> invalid and info.generalMemoryLevel <> invalid
                if info.generalMemoryLevel = "low" or info.generalMemoryLevel = "critical"
                    scene.memoryWarning = { level: info.generalMemoryLevel }
                end if
            end if
        end if
    end while
end sub
