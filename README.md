# huss 🎤

Plays the **"huss huss huss"** sound while Claude is thinking, in the Claude desktop app's **Chat** and **Code** tabs. A small floating 🎤 sits over Claude (and only Claude) so you can mute it in one click.

> **macOS only** for now. Windows isn't supported yet.

## Install

```bash
git clone https://github.com/NirupamaSingh/huss-claude.git
cd huss-claude
./install.sh
./get-sound.sh      # optional: grabs the real huss huss clip (needs yt-dlp + ffmpeg)
```

Without `get-sound.sh` you get a robot voice saying "huss huss huss". You can also drop any clip at `~/.claude/huss/huss.mp3`.

**Allow HussButton** when macOS asks for Accessibility permission. That's how it notices Chat replies. If you missed the prompt, go to System Settings → Privacy & Security → Accessibility and turn on HussButton.

Requirements: Apple's command line tools (`xcode-select --install`), and `jq` (built into macOS 15+, or `brew install jq`).

## Using it

| | |
| --- | --- |
| **Click** the 🎤 | mute / unmute (shows 🔇 when muted) |
| **Drag** it | move it; the spot is remembered |
| **Right-click** it | menu: mute, play now, Chat permission, quit |
| Glowing orange border | the sound is playing |

The sound plays **twice** per reply. To change that, put a number in `~/.claude/huss/times`:

```bash
echo 3 > ~/.claude/huss/times
```

From the terminal: `~/.claude/huss/huss.sh mute`, `unmute`, `status`, `start`, `stop`.

## How it works

- **Code tab:** Claude Code [hooks](https://docs.claude.com/en/docs/claude-code/hooks) in `~/.claude/settings.json` start the sound when you send a prompt and stop it when Claude finishes or asks you something. Open a new Claude Code session after installing.
- **Chat tab:** Chat has no hooks, so the floating button checks the Claude window once a second for the "stop" button that's shown while a reply is being written. When it appears, the sound plays.

### Chat tab not triggering?

The names of that stop button can change between Claude app versions. With Claude writing a reply, run:

```bash
~/.claude/huss/HussButton.app/Contents/MacOS/HussButton --dump
```

Find the stop button's name in the list and add it, lowercase, as a line in `~/.claude/huss/chat-labels`.

## Uninstall

```bash
./uninstall.sh
```

This removes the button, the login item, the hooks (other hooks are left alone) and `~/.claude/huss`. A backup of your settings from install time is at `~/.claude/settings.json.huss-backup`.

## About the sound

This repo ships no audio. `get-sound.sh` downloads the clip from YouTube onto your own machine for personal use; the clip belongs to its creator.

## License

MIT
