# 🎙️ KoeType

**Write with your voice.**

[日本語](README.md) · English · [简体中文](README.zh-CN.md)

KoeType turns speech into text at your cursor. On macOS, it uses whisper.cpp to transcribe Japanese, Chinese, and English on your Mac. Once the model is downloaded, you can dictate offline.

**Windows x64** uses Handy Portable and SenseVoice Small. See the [Windows setup guide (in Chinese)](windows/README.md).

## Dictate on macOS

1. Place the cursor in a text field and press **⌃ Control + ⌥ Option + Space**.
2. Check the microphone name at the bottom of the screen. The green meter should move as you speak.
3. Press the same shortcut again to stop recording. KoeType transcribes the audio and pastes the result.

If you switch windows, KoeType leaves the transcript on the clipboard. When you see **Transcript copied**, press ⌘V where you want the text.

## Install on macOS

You'll need Homebrew. Download or clone the repository into a directory separate from the installation folder, such as `~/dev/koetype`. Run these commands from the repository root. Skip the second line if you already have Hammerspoon.

```bash
brew install whisper.cpp sox jq
brew install --cask hammerspoon
./install.sh
```

The installer downloads the large-v3-turbo model (about 1.6 GB). It reuses a local copy if its SHA-256 checksum matches and verifies any new download before replacing the old file. Both standard Homebrew paths, `/opt/homebrew` and `/usr/local`, are supported.

### Connect Hammerspoon

If `~/.hammerspoon/init.lua` is empty or missing, the installer adds the loader automatically. It backs up and migrates an exact copy of the original standalone configuration. If the installer prints the line below for an existing configuration, add it to that file. Replace any earlier dictation code to avoid binding the shortcut twice.

```lua
dofile(os.getenv("HOME") .. "/whisper/bin/whisper.lua")
```

1. Open Hammerspoon or choose **Reload Config** from its menu bar icon.
2. In **System Settings → Privacy & Security**, grant Hammerspoon access to **Accessibility** and **Microphone**.
3. Choose a microphone in **System Settings → Sound → Input** and try dictating in TextEdit. If the meter stays flat, check the input device, mute switch, and microphone battery.

## Personal settings

On first install, the installer copies [config.json](config.json) to `~/whisper/config.json`. Edit that copy and choose **Reload Config**. Updates preserve your settings.

| Setting | Behavior |
| --- | --- |
| `modifiers`, `key` | The default shortcut is Control + Option + Space. |
| `preferredMicrophone` | If `Wireless Mic RX` is connected and differs from the system input, you can choose between them. Use the full device name. Matching ignores letter case. Set to `""` to use the default input. |
| `language`, `prompt` | `auto` detects the language. The default prompt includes Japanese, Chinese, and English terms and requests Simplified Chinese punctuation. Adapt it to your vocabulary and punctuation preferences. |
| `model` | Filename under `~/whisper/models/`. The installer downloads and verifies only the default model. |
| `silenceDb` | Recordings with peaks below −60 dBFS are skipped. Try `-65` for quieter speech. Background noise may also pass the lower threshold. |
| `silencePromptSeconds` | After 10 seconds of silence, KoeType offers to switch microphones if another input is available. Set to `0` to disable the prompt. |
| `saveHistory` | Defaults to `true`. Set to `false` to stop saving new recordings and transcripts. Existing history stays on disk. |
| `restoreClipboard` | Defaults to `true`. The previous contents are restored about 1.2 seconds after automatic paste unless you copy something else. Set to `false` to keep the transcript on the clipboard. |

The microphone choice applies to dictation only. It resets when you reload the configuration or start recording with the preferred device disconnected. During a silence prompt, select **Keep listening** or press Esc to continue. If you switch microphones, the change applies to this recording only. KoeType joins the audible clips in order before transcription.

## Files and updates

**KoeType saves recordings and transcripts locally by default.** Set `saveHistory` to `false` to stop saving new history.

| Path | Contents |
| --- | --- |
| `~/whisper/bin/whisper.lua` | [Hammerspoon configuration](init.lua) for shortcuts, recording, the meter, and pasting |
| `~/whisper/bin/whisper_dictate.sh` | [Transcription script](whisper_dictate.sh) |
| `~/whisper/models/ggml-large-v3-turbo.bin` | Local speech model |
| `~/whisper/logs/clips/` | WAV recordings with successful transcripts |
| `~/whisper/dataset.jsonl` | One audio path and transcript per line |

Temporary recordings live in `~/whisper/logs/`. KoeType removes them after successful processing or a silence skip. Failed transcriptions leave the audio there for recovery.

After updating the repository, run `./install.sh` again and choose **Reload Config**. The installer backs up the previous transcription script if its contents have changed.
