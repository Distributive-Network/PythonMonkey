#! /bin/bash
#
# @file         xhr-abort.bash
#               XMLHttpRequest.abort() before the response arrives ends the request: the program
#               exits without waiting for the response, and the request reports abort, not load.
# @author       Wes Garland, wes@distributive.network
# @date         Dec 2026
#
# timeout: 30

panic()
{
  echo "FAIL: $*" >&2
  exit 2
}

tmpdir="$(mktemp -d)"
trap 'kill ${serverPid} 2>/dev/null; wait ${serverPid} 2>/dev/null; rm -rf "${tmpdir}"' EXIT

# A server that answers each request after 5 seconds
python3 -c '
import http.server, signal, socket, sys, time
signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
# HTTPServer.server_bind() calls socket.getfqdn(), which stalls ~35s on macOS 15 GitHub Actions runners
# (https://github.com/actions/runner-images/issues/14409), past our 30s timeout for peter-jr.
socket.getfqdn = lambda name="": name
class Slow(http.server.BaseHTTPRequestHandler):
  def do_GET(self):
    time.sleep(5)
    try:
      self.send_response(200); self.end_headers(); self.wfile.write(b"late")
    except (BrokenPipeError, ConnectionResetError):
      pass  # the aborted request is gone
  def log_message(self, *args): pass
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Slow)
print(server.server_address[1], flush=True)
server.serve_forever()
' > "${tmpdir}/port" &
serverPid=$!
while [ ! -s "${tmpdir}/port" ]; do sleep 0.1; done
port="$(cat "${tmpdir}/port")"

cat > "${tmpdir}/abort.js" <<EOT
const xhr = new XMLHttpRequest();
xhr.open('GET', 'http://127.0.0.1:${port}/');
xhr.onload = () => console.log('load', xhr.responseText);
xhr.onabort = () => console.log('abort');
xhr.send();
setTimeout(() => xhr.abort(), 500);
EOT

start=$(date +%s)
output="$("${PMJS:-pmjs}" "${tmpdir}/abort.js" 2>&1)" || panic "program failed: ${output}"
elapsed=$(( $(date +%s) - start ))

echo "${output}" | grep -q '^abort$' || panic "no abort event: ${output}"
echo "${output}" | grep -q '^load' && panic "the aborted request loaded: ${output}"
[ ${elapsed} -lt 4 ] || panic "the program waited ${elapsed}s for the aborted request"
echo PASS
