# 🎙️ KoeType

**用声音书写。**

[日本語](README.md) · [English](README.en.md) · 简体中文

KoeType 在本机将语音转成文字。macOS 版使用 whisper.cpp，适合在邮件、聊天和编辑器里输入中文、日语和英语。下载好模型后即可离线听写。

**Windows x64** 使用 Handy 便携版和 SenseVoice Small。请参阅 [Windows 安装指南](windows/README.md)。

## macOS 快速上手

用 **Control + Option + 空格** 开始录音，再按一次结束。录音时，屏幕下方的绿色电平条随输入音量变化。结束后，Whisper 在本机转录音频，将结果复制到剪贴板并粘贴到当前光标处。

## macOS 安装

在装有 Homebrew 的 Mac 上下载或克隆本项目，进入项目目录后执行以下命令。已有 Hammerspoon 时可跳过第二行。

```bash
brew install whisper.cpp sox jq
brew install --cask hammerspoon
./install.sh
```

安装脚本会下载约 1.6 GB 的 large-v3-turbo 模型，按 SHA-256 校验并复用已有模型，下载文件通过校验后才会替换旧文件。支持 Homebrew 的常用路径 `/opt/homebrew` 和 `/usr/local`。

- 首次安装会在空的 `~/.hammerspoon/init.lua` 中加入加载语句。安装程序会自动备份并迁移与最初独立版完全相同的配置。其他已有配置请按终端提示手动加入下面这一行，替换旧的听写代码，避免重复绑定快捷键。

  ```lua
  dofile(os.getenv("HOME") .. "/whisper/bin/whisper.lua")
  ```

- 启动 Hammerspoon，或在菜单栏点击 **Reload Config**。在「系统设置 → 隐私与安全性」中允许 Hammerspoon 使用辅助功能和麦克风。
- 在「系统设置 → 声音 → 输入」选择麦克风。打开文本编辑，按快捷键说一句话，观察电平条，再按一次检查粘贴结果。电平一直为空时，先检查输入设备、静音状态和麦克风电量。

如果看到 **Transcript copied**，请在目标输入框按 ⌘V。切换窗口后，KoeType 会把文字留在剪贴板供手动粘贴。

## 文件与更新

**默认保存录音和转录文本。** 如需关闭，请将 `~/whisper/config.json` 中的 `saveHistory` 设为 `false`。

| 文件 | 用途 |
| --- | --- |
| [init.lua](init.lua) | 快捷键、SoX 录音和电平显示，安装到 `~/whisper/bin/whisper.lua` |
| [whisper_dictate.sh](whisper_dictate.sh) | 自动检测语言、转录、归档和粘贴，安装到 `~/whisper/bin/whisper_dictate.sh` |
| `~/whisper/models/ggml-large-v3-turbo.bin` | 本地模型 |
| `~/whisper/logs/clips/` | 每次有转录结果时保存的 WAV 录音 |
| `~/whisper/dataset.jsonl` | 每行记录音频路径和识别文本 |

## 个人设置

首次安装会将项目中的 [config.json](config.json) 复制到 `~/whisper/config.json`。修改后者并点击 **Reload Config**。更新时会保留个人设置。建议将项目克隆到单独目录，例如 `~/dev/koetype`，将个人配置与仓库分开。

| 配置项 | 用法 |
| --- | --- |
| `modifiers`、`key` | 默认使用 Control + Option + 空格 |
| `preferredMicrophone` | 默认优先询问是否使用 `Wireless Mic RX`。按系统输入设备全名匹配，忽略英文字母大小写。设为 `""` 可始终使用系统默认输入。选择仅用于听写，重载配置或录音时检测到设备已断开后重置。 |
| `model` | `~/whisper/models/` 下的模型文件名。安装脚本只下载并校验默认模型 |
| `language`、`prompt` | 默认自动检测语言，提示词包含中日英示例，并要求使用简体中文标点。可按自己的用词习惯修改 |
| `silenceDb` | 峰值低于 -60 dBFS 时跳过识别。轻声说话被过滤时可调至 -65。环境噪声也可能超过阈值 |
| `silencePromptSeconds` | 连续静音 10 秒后提示切换输入设备，设为 0 关闭。选择 Keep listening 或按 Esc 可继续录音，声音恢复后才会再次提醒。切换仅对当次录音生效，结束后按顺序合并有声片段。 |
| `saveHistory` | 默认 `true`，持续保存录音和转录记录。设为 `false` 可停止新增记录，已有文件保留 |
| `restoreClipboard` | 默认 `true`，快捷键粘贴约 1.2 秒后恢复剪贴板。期间复制的新内容优先保留。设为 `false` 可在剪贴板保留识别结果 |

录音文件暂存在 `~/whisper/logs/`。正常处理及静音跳过后会清理临时文件，识别失败时保留录音以便重试。剪贴板包含多个项目时，开启恢复功能会直接模拟文字输入。

更新项目后重新运行 `./install.sh` 并点击 **Reload Config**。安装程序会在转录脚本有变化时备份旧版。分享项目请使用 Git 跟踪的文件，避免直接打包包含本地操作日志的目录。
