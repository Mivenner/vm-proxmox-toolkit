#!/usr/bin/env bash
# Prova lo script contro un finto pvesh (tests/mock): due scenari, uno con problemi e uno sano.
set -u
here="$(cd "$(dirname "$0")" && pwd)"; script="$here/../vm-pve-check.sh"
# Il checkout CI puo' perdere il bit eseguibile dei mock (snapshot senza file mode):
# senza +x pvesh risponde "Permission denied" e lo script esce 3 invece di 2.
chmod +x "$here/mock/pvesh" "$here/mock/pveversion" 2>/dev/null || true
etc="$(mktemp -d)"; now=$(date +%s); trap 'rm -rf "$etc" /tmp/pvetest' EXIT
mkdir -p "$etc/nodes/pve1/qemu-server" "$etc/nodes/pve1/lxc" "$etc/nodes/pve2/qemu-server"
printf 'name: srv-dc01\nonboot: 1\n\n[pre-aggiornamento]\nonboot: 1\nsnaptime: %s\n\n[ieri]\nparent: pre-aggiornamento\nsnaptime: %s\n' $((now-95*86400)) $((now-86400)) > "$etc/nodes/pve1/qemu-server/100.conf"
printf 'name: gestionale\n' > "$etc/nodes/pve1/qemu-server/101.conf"
printf 'name: tpl-debian12\ntemplate: 1\n' > "$etc/nodes/pve1/qemu-server/9000.conf"
printf 'hostname: pihole\nonboot: 1\n' > "$etc/nodes/pve1/lxc/200.conf"
printf 'name: test-win11\nlock: backup\n' > "$etc/nodes/pve2/qemu-server/102.conf"
printf 'name: nuova-vm\nonboot: 0\n' > "$etc/nodes/pve2/qemu-server/103.conf"
export PATH="$here/mock:$PATH" VMPVE_ETC="$etc"
fail() { echo "FALLITO: $*"; exit 1; }
[ "$(bash "$script" --version)" = "1.0.2" ] || fail "versione dello script non allineata a 1.0.2"
grep -qF "versione 1.0.2" "$here/../README.md" || fail "versione nel README non allineata a 1.0.2"
grep -qF "## [1.0.2]" "$here/../CHANGELOG.md" || fail "CHANGELOG senza la sezione 1.0.2"
out="$(SCENARIO=problemi bash "$script" --no-color -o /tmp/pvetest)"; rc=$?
echo "$out"
[ "$rc" -eq 2 ] || fail "scenario problemi: atteso codice 2, avuto $rc"
for t in "Nodo pve3: Nodo non raggiungibile" "pvestatd(dead)" "SMART segnala problemi" "nas-nfs condiviso (letto da pve1) (nfs): Storage non attivo" "102 test-win11: lock=backup" "snapshot 'pre-aggiornamento' di 95 giorni fa" \
         "2 guest non inclusi" "2 guest senza nessun backup" "101 gestionale: ultimo backup 15 giorni fa" "1 backup con verifica fallita" "1 backup (40.0 GB)" "1 operazioni di backup con errori" "pbs condiviso (letto da pve1) (pbs)"; do
    grep -qF "$t" <<<"$out" || fail "manca: $t"
done
grep -q "<table>" /tmp/pvetest/index.html || fail "tabella dei guest assente nel report"
SCENARIO=problemi bash "$script" --json | perl -MJSON::PP -e 'local $/; my $d=decode_json(<STDIN>); die "json" unless $d->{semaforo} eq "ROSSO" && @{$d->{guest}}==6; print "JSON ok\n"' || fail "JSON non valido"
SCENARIO=sano bash "$script" --no-color --giorni-snapshot 120 -o /tmp/pvetest; rc=$?
[ "$rc" -eq 0 ] || fail "scenario sano: atteso codice 0, avuto $rc"
# Caratteri speciali in nome, tipo e stato guest: JSON valido e HTML codificato
SCENARIO=speciali bash "$script" --no-color --giorni-snapshot 120 -o /tmp/pvetest >/dev/null; rc=$?
[ "$rc" -eq 0 ] || fail "scenario speciali: atteso codice 0, avuto $rc"
SCENARIO=speciali bash "$script" --json | perl -MJSON::PP -e 'local $/; my $d=decode_json(<STDIN>); my $g=$d->{guest}[0]; die "nome" unless $g->{nome} eq q{vm" <b>& co}; die "tipo" unless $g->{tipo} eq q{qemu"<x>}; die "stato" unless $g->{stato} eq q{running"<&}; print "JSON speciali ok\n"' || fail "escaping JSON: valori speciali non integri"
grep -qF 'vm&quot; &lt;b&gt;&amp; co' /tmp/pvetest/index.html || fail "escaping HTML: nome speciale non codificato"
grep -qF 'running&quot;&lt;&amp;' /tmp/pvetest/index.html || fail "escaping HTML: stato speciale non codificato"
grep -qF 'vm" <b>' /tmp/pvetest/index.html && fail "escaping HTML: nome speciale presente in chiaro"
# Sotto-chiamate fallite (dischi, aggiornamenti, task): avvisi espliciti, mai un falso verde
out="$(SCENARIO=parziale bash "$script" --no-color --giorni-snapshot 120 -o /tmp/pvetest)"; rc=$?
echo "$out"
[ "$rc" -eq 1 ] || fail "scenario parziale: atteso codice 1 (giallo), avuto $rc"
for t in "Dischi non verificabili" "Aggiornamenti non verificabili" "Esiti dei backup non verificabili"; do
    grep -qF "$t" <<<"$out" || fail "scenario parziale: manca la voce: $t"
done
grep -qF "SMART senza errori" <<<"$out" && fail "scenario parziale: falso verde sui dischi"
grep -qF "Nessuna operazione di backup con errori" <<<"$out" && fail "scenario parziale: falso verde sui backup falliti"
# SMART UNKNOWN/vuoto: giallo N/D, mai verde
out="$(SCENARIO=smart-unknown bash "$script" --no-color --giorni-snapshot 120 -o /tmp/pvetest)"; rc=$?
[ "$rc" -eq 1 ] || fail "scenario smart-unknown: atteso codice 1, avuto $rc"
grep -qF "SMART non verificabile" <<<"$out" || fail "scenario smart-unknown: manca avviso SMART N/D"
grep -qF "SMART senza errori" <<<"$out" && fail "scenario smart-unknown: falso verde SMART"
# --serve: default localhost, token sempre richiesto, solo report corrente
mkdir -p "$etc/mockbin"
printf '#!/usr/bin/env bash\necho "MOCK-PYTHON3 $* token=${VMPVE_SERVE_TOKEN:-} file=${VMPVE_SERVE_FILE:-}"\n' > "$etc/mockbin/python3"; chmod +x "$etc/mockbin/python3"
out="$(SCENARIO=sano VMPVE_SERVE_TOKEN=token-di-test-lungo-123 PATH="$etc/mockbin:$PATH" bash "$script" --no-color --giorni-snapshot 120 -o /tmp/pvetest --serve)"; rc=$?
[ "$rc" -eq 0 ] || fail "serve default: atteso codice 0, avuto $rc"
grep -qF "Autenticazione richiesta: utente report, password/token token-di-test-lungo-123" <<<"$out" || fail "serve default: manca autenticazione/token"
grep -qF "127.0.0.1 8080 token=token-di-test-lungo-123" <<<"$out" || fail "serve default: bind/porta/token non passati al server"
grep -qF -- "-m http.server" <<<"$out" && fail "serve default: server generico con directory listing ancora usato"
out="$(SCENARIO=sano VMPVE_SERVE_TOKEN=token-di-test-lungo-123 PATH="$etc/mockbin:$PATH" bash "$script" --no-color --giorni-snapshot 120 -o /tmp/pvetest --serve 9000 --bind 0.0.0.0)"; rc=$?
[ "$rc" -eq 0 ] || fail "serve esposto: atteso codice 0, avuto $rc"
grep -qF "0.0.0.0 9000 token=token-di-test-lungo-123" <<<"$out" || fail "serve esposto: bind 0.0.0.0 non passato al server"
grep -qF "HTTP non cifra il token" <<<"$out" || fail "serve esposto: manca avviso HTTP/token"
# Server reale: 401 senza/errato, 200 con token, 404 per JSON/altri file
if command -v python3 >/dev/null 2>&1; then
  SCENARIO=sano VMPVE_SERVE_TOKEN=token-di-test-lungo-123 bash "$script" --no-color --giorni-snapshot 120 -o /tmp/pvetest --serve 18080 >/tmp/pvetest-serve.log 2>&1 &
  serve_pid=$!
  python3 - <<'PYEOF' || { kill "$serve_pid" 2>/dev/null; cat /tmp/pvetest-serve.log; fail "serve reale: autenticazione/percorso non corretti"; }
import base64, time, urllib.error, urllib.request
def code(path, token=None):
    req = urllib.request.Request("http://127.0.0.1:18080" + path)
    if token:
        req.add_header("Authorization", "Basic " + base64.b64encode(("report:" + token).encode()).decode())
    try:
        with urllib.request.urlopen(req, timeout=2) as r: return r.status
    except urllib.error.HTTPError as e: return e.code
for _ in range(50):
    try:
        if code("/") == 401: break
    except Exception: time.sleep(0.1)
else: raise SystemExit("server non partito")
assert code("/", "sbagliato") == 401
assert code("/", "token-di-test-lungo-123") == 200
assert code("/index.html", "token-di-test-lungo-123") == 200
assert code("/qualcosa.json", "token-di-test-lungo-123") == 404
assert code("/../vm-pve-check.sh", "token-di-test-lungo-123") == 404
PYEOF
  kill "$serve_pid" 2>/dev/null; wait "$serve_pid" 2>/dev/null || true
fi
echo "TUTTI I TEST SUPERATI"
