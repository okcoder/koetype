local recBin = "/opt/homebrew/bin/rec"
if not hs.fs.attributes(recBin) then
    recBin = "/usr/local/bin/rec"
end
local base = os.getenv("HOME") .. "/whisper"
local config = assert(hs.json.read(base .. "/config.json"), "请检查 ~/whisper/config.json")
local dictateScript = base .. "/bin/whisper_dictate.sh"
local tempWav, restoreTimer
local recorder, transcriber, panel, meterTimer
local stopping = false
local segments = 18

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
    local db = 20 * math.log(math.max(1, peak) / 32768, 10)
    return math.max(0, math.min(1, (db + 60) / 60)), size
end

local function showMeter()
    local screen = hs.screen.mainScreen():frame()
    panel = hs.canvas.new({
        x = screen.x + (screen.w - 264) / 2, y = screen.y + screen.h - 128,
        w = 264, h = 80
    })
    panel:level("overlay")
    panel:behavior({"canJoinAllSpaces", "fullScreenAuxiliary"})
    panel[1] = {
        type = "rectangle", action = "fill", roundedRectRadii = {xRadius=18, yRadius=18},
        fillColor = {white=0.08, alpha=0.93}, frame = {x=0,y=0,w=264,h=80}
    }
    panel[2] = {
        type = "text", text = "🎙 正在聆听", textSize = 17, textAlignment = "center",
        textColor = {white=1}, frame = {x=0,y=12,w=264,h=28}
    }
    local dim = {white=1, alpha=0.2}
    local active = {red=0.24, green=0.87, blue=0.57}
    for i = 1, segments do
        panel[i+2] = {
            type = "rectangle", action = "fill", fillColor = dim,
            roundedRectRadii = {xRadius=2,yRadius=2},
            frame = {x=26+(i-1)*12,y=48,w=9,h=14}
        }
    end
    panel:show()
    local offset, lit = 44, 0
    meterTimer = hs.timer.doEvery(0.08, function()
        local level
        level, offset = readLevel(offset)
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
    if config.restoreClipboard then
        if #board.allContentTypes() > 1 then
            hs.eventtap.keyStrokes(text)
            return
        end
        previous = board.readAllData()
    end
    if not board.setContents(text) then
        hs.alert.show("写入剪贴板失败")
        return
    end
    local version = board.changeCount()
    hs.eventtap.keyStroke({"cmd"}, "v", 0)
    if previous then
        restoreTimer = hs.timer.doAfter(0.6, function()
            restoreTimer = nil
            if board.changeCount() == version then
                board.writeAllData(previous)
            end
        end)
    end
end

local function recordingEnded(code, _, err)
    recorder = nil
    if meterTimer then meterTimer:stop() end
    if panel then panel:delete() end
    meterTimer, panel = nil, nil
    local requested = stopping
    stopping = false
    if not requested or (code ~= 0 and code ~= 2 and code ~= 130) then
        os.remove(tempWav)
        print("rec", code, err)
        hs.alert.show("录音中断，请检查麦克风")
        return
    end
    hs.alert.show("本地识别中…", 1)
    transcriber = hs.task.new(dictateScript, function(status, text, message)
        transcriber = nil
        if status ~= 0 then
            print("whisper", status, message)
            hs.alert.show("识别失败，录音保留在 " .. tempWav)
            return
        end
        os.remove(tempWav)
        if text and #text > 0 then
            pasteText(text)
        else
            hs.alert.show("未检测到声音或可识别的语音")
        end
    end, {tempWav, "--stdout"})
    if not transcriber or not transcriber:start() then
        transcriber = nil
        hs.alert.show("无法启动识别脚本")
    end
end

hs.hotkey.bind(config.modifiers, config.key, function()
    if stopping then return end
    if transcriber or restoreTimer then
        hs.alert.show("正在识别上一段…", 1)
        return
    end
    if recorder then
        stopping = true
        recorder:interrupt()
        return
    end
    tempWav = base .. "/logs/" .. hs.host.uuid() .. ".wav"
    recorder = hs.task.new(recBin, recordingEnded, {
        "-q", "--buffer", "1024", "-r", "16000", "-c", "1", "-b", "16", tempWav
    })
    if recorder and recorder:start() then
        showMeter()
    else
        recorder = nil
        hs.alert.show("无法启动录音")
    end
end)
