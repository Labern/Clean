#!/bin/bash
# Rubicon GPS: install the daily 08:00 brief (launchd) and the `rubicon` command.
# Re-run after every change to rubicon.py: launchd runs a copy outside ~/Desktop, which it cannot read.
set -e
cd "$(dirname "$0")"
RUN="$HOME/.claude/scripts/rubicon"
STATE="$HOME/Library/Application Support/Rubicon"
PLIST="$HOME/Library/LaunchAgents/uk.paradoxica.rubicon.plist"
mkdir -p "$RUN" "$STATE" "$HOME/.local/bin"
cp rubicon.py "$RUN/rubicon.py"

# optional on-demand API path (rubicon / rubicon --dry); the daily job needs only stdlib
[ -d .venv.nosync ] || python3 -m venv .venv.nosync
ln -sfn .venv.nosync .venv
.venv/bin/pip install -q -U anthropic 2>/dev/null || true
cat > "$HOME/.local/bin/rubicon" <<SH
#!/bin/bash
exec "$PWD/.venv/bin/python" "$PWD/rubicon.py" "\$@"
SH
chmod +x "$HOME/.local/bin/rubicon"

cat > "$PLIST" <<XML
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>uk.paradoxica.rubicon</string>
  <key>ProgramArguments</key><array><string>/usr/bin/python3</string><string>$RUN/rubicon.py</string><string>daily</string></array>
  <key>StartCalendarInterval</key><dict><key>Hour</key><integer>8</integer><key>Minute</key><integer>0</integer></dict>
  <key>EnvironmentVariables</key><dict>
    <key>PATH</key><string>$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
    <key>HOME</key><string>$HOME</string>
  </dict>
  <key>WorkingDirectory</key><string>$STATE</string>
  <key>StandardOutPath</key><string>$STATE/launchd.out</string>
  <key>StandardErrorPath</key><string>$STATE/launchd.err</string>
</dict></plist>
XML
launchctl bootout "gui/$(id -u)/uk.paradoxica.rubicon" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "› Rubicon GPS: daily at 08:00 → labern@paradoxica.co.uk (launchd uk.paradoxica.rubicon)"
