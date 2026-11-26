#!/bin/bash
# huss — plays the huss huss sound while Claude is thinking.
# Usage: huss.sh start | poke | stop | mute | unmute | status
#   start  restart the sound (used by Claude Code hooks)
#   poke   start only if nothing is playing (used by the floating button for Chat)
DIR="$HOME/.claude/huss"
PIDFILE="$DIR/loop.pid"
TIMES="${HUSS_TIMES:-$(cat "$DIR/times" 2>/dev/null || echo 2)}"

playing() { [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; }

stop() {
  if [ -f "$PIDFILE" ]; then
    pid=$(cat "$PIDFILE")
    pkill -P "$pid" 2>/dev/null
    kill "$pid" 2>/dev/null
    rm -f "$PIDFILE"
  fi
}

loop() {
  clip=""
  for f in "$DIR"/huss.{mp3,m4a,wav,aiff}; do [ -f "$f" ] && clip="$f" && break; done
  for _ in $(seq "$TIMES"); do
    if [ -n "$clip" ]; then afplay "$clip"; else say -r 200 "huss huss huss"; sleep 0.3; fi
  done
  rm -f "$PIDFILE"
}

begin() {
  [ -f "$DIR/off" ] && exit 0
  stop
  loop >/dev/null 2>&1 &
  echo $! > "$PIDFILE"
  disown
}

case "$1" in
  start) begin ;;
  poke) playing || begin ;;
  stop) stop ;;
  mute) touch "$DIR/off"; stop ;;
  unmute) rm -f "$DIR/off" ;;
  status) [ -f "$DIR/off" ] && echo muted || echo on ;;
  *) echo "usage: huss.sh start|poke|stop|mute|unmute|status" >&2; exit 1 ;;
esac
exit 0
