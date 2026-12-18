#!/bin/bash
# Rubicon GPS: install the `rubicon` command (venv in a .nosync folder, iCloud skips it).
set -e
cd "$(dirname "$0")"
[ -d .venv.nosync ] || python3 -m venv .venv.nosync
ln -sfn .venv.nosync .venv
.venv/bin/pip install -q -U anthropic
mkdir -p ~/.local/bin
cat > ~/.local/bin/rubicon <<SH
#!/bin/bash
exec "$PWD/.venv/bin/python" "$PWD/rubicon.py" "\$@"
SH
chmod +x ~/.local/bin/rubicon
echo "› rubicon installed (~/.local/bin/rubicon)"
