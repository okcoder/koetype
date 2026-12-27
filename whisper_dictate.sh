#!/bin/bash
set -euo pipefail
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

base="$HOME/whisper"
config="$base/config.json"
wav=${1:?请指定录音文件}
[[ -s "$wav" ]] || exit 1
threshold=$(jq -er '.silenceDb | numbers' "$config")
stats=$(LC_ALL=C sox "$wav" -n stats 2>&1)
peak=$(printf '%s\n' "$stats" | awk '/^Pk lev dB/ { print $4 }')
[[ -n "$peak" ]] || exit 1
if awk -v peak="$peak" -v limit="$threshold" 'BEGIN {exit !(peak == "-inf" || peak+0 < limit+0)}'; then
    echo "未检测到声音" >&2
    exit 0
fi

model=$(jq -er '.model' "$config")
language=$(jq -er '.language' "$config")
prompt=$(jq -er '.prompt' "$config")
history=$(jq -r '.saveHistory' "$config")
raw=$(whisper-cli -m "$base/models/$model" -f "$wav" -l "$language" -nt --prompt "$prompt")
text=$(printf '%s\n' "$raw" | awk '{
    sub(/^[[:space:]]+/, "")
    sub(/[[:space:]]+$/, "")
    if (length) {
        printf "%s%s", separator, $0
        separator = " "
    }
}')
[[ -n "$text" ]] || exit 0

if [[ "$history" == true ]]; then
    clips="$base/logs/clips"
    audio="$clips/$(date +%Y%m%d_%H%M%S)_$(uuidgen).wav"
    cp "$wav" "$audio"
    jq -nc --arg audio "$audio" --arg text "$text" '{audio: $audio, text: $text}' >> "$base/dataset.jsonl"
fi

if [[ ${2:-} == --stdout ]]; then
    printf '%s' "$text"
else
    printf '%s' "$text" | LC_ALL=en_US.UTF-8 pbcopy
    osascript -e 'tell application "System Events" to keystroke "v" using command down'
    if [[ "$history" == true ]]; then rm -f "$wav"; fi
fi
