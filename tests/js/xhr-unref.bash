#! /bin/bash
#
# @file         xhr-unref.bash
#               A program whose only pending work is an unref()'d XMLHttpRequest exits without
#               waiting for the response; a ref()'d one is waited for. unref() and ref() work before
#               send() and while the request is in flight, like a Node.js socket's.
# @author       Wes Garland, wes@distributive.network
# @date         Nov 2026
#
# timeout: 30

panic()
{
  echo "FAIL: $*" >&2
  exit 2
}

tmpdir="$(mktemp -d)"
trap 'kill ${serverPid} 2>/dev/null; wait ${serverPid} 2>/dev/null; rm -rf "${tmpdir}"' EXIT

# A server that answers each request after 5 seconds, several at once
python3 -c '
import http.server, signal, socket, sys, time
signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
# HTTPServer.server_bind() calls socket.getfqdn(), which has a bug that stalls ~35s on macOS 15 GitHub Actions runners (https://github.com/actions/runner-images/issues/14409),
# and exceeds our 30s timeout for peter-jr.
socket.getfqdn = lambda name="": name
class Slow(http.server.BaseHTTPRequestHandler):
  def do_GET(self):
    time.sleep(5)
    try:
      self.send_response(200); self.end_headers(); self.wfile.write(b"late")
    except BrokenPipeError:
      pass  # an unref request whose program exited without waiting for the response
  def log_message(self, *args): pass
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Slow)
print(server.server_address[1], flush=True)
server.serve_forever()
' > "${tmpdir}/port" &
serverPid=$!
while [ ! -s "${tmpdir}/port" ]; do sleep 0.1; done
port="$(cat "${tmpdir}/port")"

# Run a program that sends one request with the statement $1; sets output and elapsed (seconds)
runRequest()
{
  cat > "${tmpdir}/request.js" <<EOF
const xhr = new XMLHttpRequest();
xhr.open('GET', 'http://127.0.0.1:${port}/');
xhr.onload = () => console.log('response', xhr.responseText);
$1
EOF
  local start=$(date +%s)
  output="$("${PMJS:-pmjs}" "${tmpdir}/request.js" 2>&1)" || panic "$1: program failed: ${output}"
  elapsed=$(( $(date +%s) - start ))
}

expectNotWaited()
{
  runRequest "$1"
  [ ${elapsed} -lt 4 ] || panic "$1: the request was waited for"
  echo "${output}" | grep -q response && panic "$1: the response arrived: ${output}"
}

expectWaited()
{
  runRequest "$1"
  echo "${output}" | grep -q 'response late' || panic "$1: the request was not waited for: ${output}"
}

expectNotWaited 'xhr.unref().send();'
expectNotWaited 'xhr.send(); xhr.unref();'
expectNotWaited 'xhr.send(); setTimeout(() => xhr.unref(), 1000);'
expectWaited    'xhr.unref().ref().send();'
expectWaited    'xhr.unref().send(); xhr.ref();'
echo PASS
