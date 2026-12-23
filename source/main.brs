sub Main(args as Dynamic)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.setMessagePort(port)

    input = CreateObject("roInput")
    input.SetMessagePort(port)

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
        end if
    end while
end sub
