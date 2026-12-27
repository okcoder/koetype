# Windows 本地语音输入

Windows x64 使用 [Handy 0.10.3](https://github.com/cjpais/Handy/releases/tag/v0.10.3) 便携版和 [SenseVoice Small Q8_0](https://huggingface.co/handy-computer/SenseVoiceSmall-gguf)。适合用默认麦克风进行本地短句听写。模型约 253 MB。Windows 设置由 Handy 管理，仓库中的 `config.json` 供 macOS 使用。

## 第一次使用

1. 在允许执行用户程序的电脑上双击 [dictate.cmd](dictate.cmd)。脚本使用 Windows 自带的 curl 和 certutil 下载并校验安装包与模型，按普通用户权限安装到 `%LOCALAPPDATA%\HandyPortable`。需要 WebView2 运行时。若系统要求管理员权限或组织策略阻止运行，请停止安装并联系管理员。
2. 在 Handy 中选择 **SenseVoice Small（Q8_0）**，语言选 **Auto**，关闭翻译和 AI 后处理。使用普通听写快捷键，可在 Handy 设置中查看或更改。首次使用时允许麦克风访问。
3. 断网后打开记事本，用快捷键试说「今天の打ち合わせ结束后，把仕様書发给我」。确认文字能在离线时输入，检查日语词有没有被改写。自动识别支持中文、日语，句内切换的效果取决于发音和上下文。
4. 以后双击同一个脚本启动。安装完整时脚本复用本地文件。需要禁止所有网络连接时，请在断网环境下使用，Handy 自身可能检查更新。

## 离线准备与排错

可在另一台电脑预先下载下列两个文件，保留原名和 `dictate.cmd` 放在同一目录后复制到目标电脑。目标电脑需已有 WebView2。脚本优先使用本地文件。

- [Handy_0.10.3_x64-setup.exe](https://github.com/cjpais/Handy/releases/download/v0.10.3/Handy_0.10.3_x64-setup.exe)
- [SenseVoiceSmall-Q8_0.gguf](https://huggingface.co/handy-computer/SenseVoiceSmall-gguf/resolve/4a08b8e900b38a977e32eb08d5d0697d6e72ba04/SenseVoiceSmall-Q8_0.gguf)

校验失败时，移走报错指向的文件，重新下载再试。模型位于便携目录的 `Data\models`。便携目录还可能包含设置和听写历史，分享项目时请仅分享仓库文件。
