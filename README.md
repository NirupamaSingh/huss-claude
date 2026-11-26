# huss 🎤

Plays the **"huss huss huss"** sound while Claude is thinking, in the Claude desktop app's **Chat** and **Code** tabs. A small floating 🎤 sits over Claude (and only Claude) so you can mute it in one click.

> Works on **macOS**. **Windows support is in beta**: written carefully but not yet tested on a real Windows PC. Please open an issue if something breaks.

## Install on Mac

```bash
git clone https://github.com/NirupamaSingh/huss-claude.git
cd huss-claude
./install.sh
./get-sound.sh      # optional: grabs the real huss huss clip (needs yt-dlp + ffmpeg)
```

Without `get-sound.sh` you get a robot voice saying "huss huss huss". You can also drop any clip at `~/.claude/huss/huss.mp3`.

**Allow HussButton** when macOS asks for Accessibility permission. That's how it notices Chat replies. If you missed the prompt, go to System Settings → Privacy & Security → Accessibility and turn on HussButton.

Requirements: Apple's command line tools (`xcode-select --install`), and `jq` (built into macOS 15+, or `brew install jq`).

## Install on Windows (beta)

In PowerShell:

```powershell
git clone https://github.com/NirupamaSingh/huss-claude.git
cd huss-claude
powershell -ExecutionPolicy Bypass -File windows\install.ps1
powershell -ExecutionPolicy Bypass -File windows\get-sound.ps1   # optional, needs: winget install yt-dlp.yt-dlp Gyan.FFmpeg
```

No extra permission is needed for the Chat tab on Windows. Without the clip you get the Windows voice saying "huss huss huss". Everything lives in `%USERPROFILE%\.claude\huss`.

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

From the terminal: `~/.claude/huss/huss.sh mute` (Mac) or `powershell -File %USERPROFILE%\.claude\huss\huss.ps1 mute` (Windows). Also `unmute`, `status`, `start`, `stop`.

## How it works

- **Code tab:** Claude Code [hooks](https://docs.claude.com/en/docs/claude-code/hooks) in `~/.claude/settings.json` start the sound when you send a prompt and stop it when Claude finishes or asks you something. Open a new Claude Code session after installing.
- **Chat tab:** Chat has no hooks, so the floating button checks the Claude window once a second for the "stop" button that's shown while a reply is being written. When it appears, the sound plays. On Mac it reads the window through Accessibility; on Windows, through UI Automation.

### Chat tab not triggering?

The names of that stop button can change between Claude app versions. With Claude writing a reply, run:

```bash
~/.claude/huss/HussButton.app/Contents/MacOS/HussButton --dump
```

On Windows:

```powershell
powershell -File $env:USERPROFILE\.claude\huss\HussButton.ps1 -Dump
```

Find the stop button's name in the list and add it, lowercase, as a line in `chat-labels` in the huss folder.

## Uninstall

Mac:

```bash
./uninstall.sh
```

Windows:

```powershell
powershell -ExecutionPolicy Bypass -File windows\uninstall.ps1
```

This removes the button, the login item, the hooks (other hooks are left alone) and `~/.claude/huss`. A backup of your settings from install time is at `~/.claude/settings.json.huss-backup`.

## About the sound

This repo ships no audio. `get-sound.sh` downloads the clip from YouTube onto your own machine for personal use; the clip belongs to its creator.

## License

MIT
