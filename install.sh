#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

if [[ ! -x /Applications/Hammerspoon.app/Contents/MacOS/Hammerspoon &&
      ! -x "$HOME/Applications/Hammerspoon.app/Contents/MacOS/Hammerspoon" ]] &&
      ! /usr/bin/osascript -e 'id of application "Hammerspoon"' >/dev/null 2>&1; then
    echo "请先执行 brew install --cask hammerspoon" >&2
    exit 1
fi

for tool in rec sox whisper-cli jq; do
    if ! command -v "$tool" >/dev/null; then
        echo "缺少 $tool，请先执行 brew install whisper.cpp sox jq" >&2
        exit 1
    fi
done

base="$HOME/whisper"
config="$HOME/.hammerspoon/init.lua"
model="$base/models/ggml-large-v3-turbo.bin"
mkdir -p "$base/bin" "$base/models" "$base/logs/clips" "$HOME/.hammerspoon"
expected=1fc70f774d38eb169993ac391eea357ef47c88757ef72ee5943879b7e8e2bc69
valid_model() {
    [[ -s "$1" ]] && [[ "$(shasum -a 256 < "$1" | cut -d ' ' -f 1)" == "$expected" ]]
}
if ! valid_model "$model"; then
    partial=$(mktemp "$model.part.XXXXXX")
    trap 'rm -f "$partial"' EXIT
    curl -fL --retry 3 -o "$partial" \
        https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin
    if ! valid_model "$partial"; then
        echo "模型 SHA-256 校验失败，请检查下载文件或模型版本" >&2
        exit 1
    fi
    mv "$partial" "$model"
fi

if [[ ! -e "$base/config.json" ]]; then
    install -m 600 config.json "$base/config.json"
fi
jq -e 'type == "object" and (.modifiers | type == "array") and
    ([.key, .language, .model, .prompt] | all(type == "string")) and
    (.silenceDb | type == "number") and (.saveHistory | type == "boolean") and
    (.restoreClipboard | type == "boolean")' "$base/config.json" >/dev/null || {
    echo "请检查 $base/config.json" >&2
    exit 1
}

script="$base/bin/whisper_dictate.sh"
if [[ -f "$script" ]] && ! cmp -s whisper_dictate.sh "$script"; then
    cp -p "$script" "$script.$(date +%Y%m%d_%H%M%S).bak"
fi
install -m 755 whisper_dictate.sh "$script"
install -m 644 init.lua "$base/bin/whisper.lua"

loader='dofile(os.getenv("HOME") .. "/whisper/bin/whisper.lua")'
if [[ ! -s "$config" ]]; then
    echo "$loader" > "$config"
elif [[ "$(shasum -a 256 < "$config" | cut -d ' ' -f 1)" == 12a0db55f0ef1fcc806e91def43238f8fb009abc98fa9d9600c3f657fe270e9b ]]; then
    # Only migrate the original standalone dictation configuration.
    cp -p "$config" "$config.$(date +%Y%m%d_%H%M%S).bak"
    echo "$loader" > "$config"
    echo "已备份并迁移旧版独立听写配置。"
elif ! grep -Fqx "$loader" "$config"; then
    echo "检测到已有 Hammerspoon 配置。请将下面一行加入 ${config}，替换旧版听写配置（如有）"
    echo "$loader"
fi
echo "请启动 Hammerspoon 或点击 Reload Config。"
