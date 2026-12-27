local soxBin = "/opt/homebrew/bin/sox"
if not hs.fs.attributes(soxBin) then
    soxBin = "/usr/local/bin/sox"
end
local base = os.getenv("HOME") .. "/whisper"
local config = assert(hs.json.read(base .. "/config.json"), "请检查 ~/whisper/config.json")
local dictateScript = base .. "/bin/whisper_dictate.sh"
local tempWav, restoreTimer, targetWindow
local recorder, transcriber, panel, meterTimer
local stopping = false
local segments = 18
local silenceSeconds = config.silencePromptSeconds or 10
local chooser, switchTo
local clips = {}
local startRecording

-- SoX writes mono 16-bit PCM at 16 kHz. Only read newly flushed samples.
local function readLevel(offset)
    local file = io.open(tempWav, "rb")
    if not file then return 0, offset end
    local size = file:seek("end")
    if not size or size <= offset then
        file:close()
        return 0, offset
    end
    file:seek("set", math.max(offset, size - 8192))
    local data = file:read(8192) or ""
    file:close()
    local peak = 0
    for i = 1, #data - 1, 2 do
        local sample = string.unpack("<i2", data, i)
        peak = math.max(peak, math.abs(sample))
    end
    local db = 20 * math.log(peak / 32768, 10)
    return math.max(0, math.min(1, (db + 60) / 60)), size, db
end

local function shortcutLabel()
    local symbols = {
        ctrl = "⌃", control = "⌃", option = "⌥", alt = "⌥",
        cmd = "⌘", command = "⌘", shift = "⇧", fn = "fn"
    }
    local parts = {}
    for _, modifier in ipairs(config.modifiers) do
        table.insert(parts, symbols[modifier:lower()] or modifier)
    end
    local key = tostring(config.key)
    return table.concat(parts) .. (key:lower() == "space" and "Space" or key:upper())
end

local preferredName = config.preferredMicrophone or "Wireless Mic RX"
local usePreferred

local function preferredInput()
    if preferredName == "" then return nil end
    for _, device in ipairs(hs.audiodevice.allInputDevices()) do
        local name = device:name()
        if name and name:lower() == preferredName:lower() then
            return name
        end
    end
end

local function selectInput()
    local default = hs.audiodevice.defaultInputDevice()
    local defaultName = default and default:name() or "Default microphone"
    local preferred = preferredInput()
    if not preferred then
        usePreferred = nil
    elseif preferred ~= defaultName then
        if usePreferred == nil then
            local button = "Use " .. preferred
            local choice = hs.dialog.blockAlert("Choose a microphone for dictation",
                "System input: " .. defaultName, button, "Use system input")
            usePreferred = choice == button
        end
        if usePreferred then return preferred, preferred end
    end
    return "default", defaultName
end

local function closeChooser()
    if chooser then
        local current = chooser
        chooser = nil
        current:cancel()
    end
end

local function offerInput(deviceName)
    local choices = {{text = "Keep listening", subText = deviceName}}
    for _, device in ipairs(hs.audiodevice.allInputDevices()) do
        local name = device:name()
        if name and name ~= deviceName then
            table.insert(choices, {text = "Switch to " .. name, input = name})
        end
    end
    if #choices == 1 then
        hs.alert.show("No sound detected. Check your microphone.")
        return
    end
    local current
    current = hs.chooser.new(function(choice)
        if chooser ~= current then return end
        chooser = nil
        if not choice or not choice.input or stopping or not recorder then return end
        switchTo = choice.input
        stopping = true
        recorder:interrupt()
    end)
    chooser = current
    current:placeholderText("No sound from " .. deviceName .. " — choose a microphone")
    current:choices(choices):rows(math.min(#choices, 6)):show()
end

local function showMeter(deviceName)
    local screen = hs.screen.mainScreen():frame()
    local title = "🎙 " .. deviceName .. " · Listening"
    local minWidth = 264
    panel = hs.canvas.new({x=0, y=0, w=minWidth, h=102})
    panel:level("overlay")
    panel:behavior({"canJoinAllSpaces", "fullScreenAuxiliary"})
    panel[1] = {
        type = "rectangle", action = "fill", roundedRectRadii = {xRadius=18, yRadius=18},
        fillColor = {white=0.08, alpha=0.93}, frame = {x=0,y=0,w="100%",h=102}
    }
    panel[2] = {
        type = "text", text = title, textSize = 15, textAlignment = "center",
        textColor = {white=1}, frame = {x=0,y=12,w="100%",h=24}
    }
    local width = math.max(minWidth, math.ceil(panel:minimumTextSize(2, title).w) + 32)
    panel:frame({
        x = screen.x + (screen.w - width) / 2, y = screen.y + screen.h - 150,
        w = width, h = 102
    })
    local meterLeft = (width - ((segments - 1) * 12 + 9)) / 2
    local dim = {white=1, alpha=0.2}
    local active = {red=0.24, green=0.87, blue=0.57}
    for i = 1, segments do
        panel[i+2] = {
            type = "rectangle", action = "fill", fillColor = dim,
            roundedRectRadii = {xRadius=2,yRadius=2},
            frame = {x=meterLeft+(i-1)*12,y=42,w=9,h=14}
        }
    end
    panel[segments+3] = {
        type = "text", text = "Press " .. shortcutLabel() .. " to transcribe",
        textSize = 14, textAlignment = "center", textColor = {white=0.92},
        frame = {x=0,y=68,w="100%",h=24}
    }
    panel:show()
    local offset, lit = 44, 0
    local lastSound = hs.timer.secondsSinceEpoch()
    local prompted = false
    meterTimer = hs.timer.doEvery(0.08, function()
        if stopping then return end
        local level, db
        level, offset, db = readLevel(offset)
        local now = hs.timer.secondsSinceEpoch()
        if db and db >= config.silenceDb then
            lastSound = now
            prompted = false
            closeChooser()
        elseif silenceSeconds > 0 and not prompted and now - lastSound >= silenceSeconds then
            prompted = true
            offerInput(deviceName)
        end
        local count = math.max(math.ceil(level * segments), lit - 2)
        for i = math.min(lit, count)+1, math.max(lit, count) do
            panel[i+2].fillColor = i <= count and active or dim
        end
        lit = count
    end)
end

local function pasteText(text)
    local board = hs.pasteboard
    local previous
    local function targetFocused()
        local focused = hs.window.focusedWindow()
        return focused and targetWindow and focused:id() and focused:id() == targetWindow:id()
    end

    -- A microphone dialog can temporarily take focus from the editor.
    local front = hs.application.frontmostApplication()
    if targetWindow and front and front:bundleID() == "org.hammerspoon.Hammerspoon" then
        targetWindow:focus()
    end
    if config.restoreClipboard then
        if #board.allContentTypes() > 1 then
            if targetFocused() and not hs.eventtap.isSecureInputEnabled() then
                hs.eventtap.keyStrokes(text)
                return
            end
        else
            previous = board.readAllData()
        end
    end
    if not board.setContents(text) then
        hs.alert.show("Could not copy to clipboard")
        return
    end
    local version = board.changeCount()
    restoreTimer = hs.timer.doAfter(0.15, function()
        restoreTimer = nil
        if board.changeCount() ~= version then
            hs.alert.show("Clipboard changed. Paste cancelled.")
            return
        end
        if not targetFocused() or hs.eventtap.isSecureInputEnabled() then
            hs.alert.show("Transcript copied. Press ⌘V to paste.", 3)
            return
        end
        hs.eventtap.keyStroke({"cmd"}, "v", 30000)
        if previous then
            restoreTimer = hs.timer.doAfter(1.2, function()
                restoreTimer = nil
                if board.changeCount() == version then
                    board.writeAllData(previous)
                end
            end)
        end
    end)
end

local function recordingEnded(code, _, err)
    recorder = nil
    closeChooser()
    if meterTimer then meterTimer:stop() end
    if panel then panel:delete() end
    meterTimer, panel = nil, nil
    local requested = stopping
    stopping = false
    if not requested or (code ~= 0 and code ~= 2 and code ~= 130) then
        switchTo = nil
        print("rec", code, err)
        hs.alert.show("Recording interrupted. Check ~/whisper/logs for audio.")
        return
    end
    table.insert(clips, tempWav)
    if switchTo then
        local input = switchTo
        switchTo = nil
        startRecording(input, input)
        return
    end
    local args = {clips[1], "--stdout"}
    for i = 2, #clips do
        table.insert(args, clips[i])
    end
    hs.alert.show("Transcribing locally…", 1)
    transcriber = hs.task.new(dictateScript, function(status, text, message)
        transcriber = nil
        if status ~= 0 then
            print("whisper", status, message)
            hs.alert.show("Transcription failed. Check ~/whisper/logs for audio.")
            return
        end
        for _, clip in ipairs(clips) do os.remove(clip) end
        if text and #text > 0 then
            pasteText(text)
        else
            hs.alert.show("No speech detected")
        end
    end, args)
    if not transcriber or not transcriber:start() then
        transcriber = nil
        hs.alert.show("Could not start transcription")
    end
end

startRecording = function(input, deviceName)
    tempWav = base .. "/logs/" .. hs.host.uuid() .. ".wav"
    recorder = hs.task.new(soxBin, recordingEnded, {
        "-q", "--buffer", "1024", "-t", "coreaudio", input,
        "-r", "16000", "-c", "1", "-b", "16", tempWav
    })
    if recorder and recorder:start() then
        showMeter(deviceName)
    else
        recorder = nil
        hs.alert.show("Could not start recording")
    end
end

hs.hotkey.bind(config.modifiers, config.key, function()
    if stopping then return end
    if transcriber or restoreTimer then
        hs.alert.show("Finishing previous transcription…", 1)
        return
    end
    if recorder then
        closeChooser()
        stopping = true
        recorder:interrupt()
        return
    end
    clips = {}
    targetWindow = hs.window.focusedWindow()
    startRecording(selectInput())
end)
