#!/bin/bash
# Serves the web build on http://localhost:8060 (browsers will not run it from a file:// path).
# Other devices on the same Wi-Fi can open http://<this computer's IP>:8060
cd "$(dirname "$0")/../build/web"
echo "Open http://localhost:8060 in a browser. Press Ctrl+C to stop."
python3 -m http.server 8060
