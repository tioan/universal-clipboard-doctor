#!/bin/zsh
# Test suite for ucd. Every macOS command ucd calls is replaced by a stub on
# PATH, so the suite runs anywhere zsh does and changes nothing on the host.
#
#   zsh tests/run.zsh

emulate -R zsh
setopt no_unset pipe_fail

here=${0:A:h}
ucd=${here:h}/ucd
work=$(mktemp -d "${TMPDIR:-/tmp}/ucd-test.XXXXXX")
trap 'rm -rf -- "$work"' EXIT

stubs=$work/bin
state=$work/state
mkdir -p "$stubs" "$state/pids"

stub() {
  print -r -- "#!/bin/zsh" >"$stubs/$1"
  print -r -- "S=$state" >>"$stubs/$1"
  cat >>"$stubs/$1"
  chmod +x "$stubs/$1"
}

# Processes are files: $S/pids/<name> holds the pid.
stub pgrep <<'EOF'
name=${@[-1]}
if [[ -s $S/slow-$name ]]; then
  n=$(<$S/slow-$name)
  if (( n > 0 )); then print $(( n - 1 )) >$S/slow-$name; print 102; exit 0; fi
fi
[[ -s $S/pids/$name ]] || exit 1
cat $S/pids/$name
EOF
stub killall <<'EOF'
print -r -- "killall $*" >>$S/calls
name=${@[-1]}
[[ -e $S/pids/$name ]] || exit 1
rm -f $S/pids/$name
# launchd brings the agent back unless the test says it stays down
# (stay-down) or comes back only after a kickstart (on-demand).
[[ -e $S/stay-down-$name || -e $S/on-demand-$name ]] || print $(( RANDOM + 1000 )) >$S/pids/$name
EOF
stub launchctl <<'EOF'
print -r -- "launchctl $*" >>$S/calls
label=${@[-1]##*/}
case $label in
  com.apple.pboard) name=pboard ;;
  com.apple.coreservices.useractivityd) name=useractivityd ;;
  com.apple.sharingd) name=sharingd ;;
esac
[[ -e $S/stay-down-$name ]] || print 4242 >$S/pids/$name
EOF
stub sleep <<'EOF'
exit 0
EOF
stub defaults <<'EOF'
key=${@[-1]}
[[ -e $S/pref-$key ]] || exit 1
cat $S/pref-$key
EOF
stub system_profiler <<'EOF'
print "Bluetooth:"
print "      Bluetooth Controller:"
print "          State: On"
EOF
stub networksetup <<'EOF'
case $1 in
  -listallhardwareports)
    print "Hardware Port: Ethernet"; print "Device: en1"; print
    print "Hardware Port: Wi-Fi"; print "Device: en7" ;;
  -getairportpower) print "Wi-Fi Power ($2): On" ;;
esac
EOF
stub hostname <<'EOF'
print -r -- "${STUB_HOST:-alpha}"
EOF
stub pbcopy <<'EOF'
cat >$S/clipboard
EOF
stub pbpaste <<'EOF'
[[ -e $S/clipboard ]] && cat $S/clipboard
EOF
stub fake-log <<'EOF'
print -r -- "log $*" >>$S/calls
[[ -e $S/log ]] && cat $S/log
EOF
for c in sw_vers sysctl profiles plutil systemextensionsctl; do
  stub $c <<'EOF'
print stub
EOF
done

export PATH=$stubs:/usr/bin:/bin
export UCD_LOG=$stubs/fake-log
export USER=tester HOME=$work/home
unset XDG_STATE_HOME
mkdir -p "$HOME"
zmodload zsh/datetime

pass=0 fail=0
out= rc=0
run() { out=$("$ucd" "$@" 2>&1); rc=$?; }
ok() {
  local name=$1; shift
  if "$@"; then
    (( pass++ )); print -r -- "ok    $name"
  else
    (( fail++ )); print -r -- "FAIL  $name"; print -r -- "$out" | sed 's/^/      /'
  fi
}
has() { [[ $out == *"$1"* ]]; }
hasnt() { [[ $out != *"$1"* ]]; }
reset_state() {
  rm -rf "$state"/*(N); mkdir -p "$state/pids"
  print 101 >"$state/pids/pboard"
  print 102 >"$state/pids/useractivityd"
  print 103 >"$state/pids/sharingd"
}

# --- usage -------------------------------------------------------------------
run --help;            ok "help exits 0"            [ $rc -eq 0 ]
ok "help lists the commands" has "ucd test --check"
run --version;         ok "version"                 has "ucd 0."
run frobnicate;        ok "unknown command exits 2" [ $rc -eq 2 ]
run status --last x;   ok "bad duration exits 2"    [ $rc -eq 2 ]
run restart --force;   ok "restart takes no option" [ $rc -eq 2 ]

# --- restart -------------------------------------------------------------------
reset_state
run
ok "restart exits 0"                  [ $rc -eq 0 ]
ok "restart kills only own processes" grep -q "killall -u tester pboard" "$state/calls"
ok "restart reports new pids"         has "pid 101 -> "
ok "no kickstart when all came back"  [ -z "$(grep launchctl "$state/calls")" ]

reset_state; touch "$state/on-demand-pboard"
run
ok "on-demand agent is kickstarted"   grep -q "launchctl kickstart gui/$UID/com.apple.pboard" "$state/calls"
ok "kickstarted agent counts as ok"   [ $rc -eq 0 ]

reset_state; touch "$state/stay-down-sharingd"
run
ok "missing agent exits 1"            [ $rc -eq 1 ]
ok "missing agent is named"           has "FAIL  sharingd is not running"

reset_state
stub killall <<'EOF'
exit 1
EOF
run
ok "agent that survives exits 1"      [ $rc -eq 1 ]
ok "agent that survives is named"     has "sharingd did not exit"
stub killall <<'EOF'
print -r -- "killall $*" >>$S/calls
name=${@[-1]}
rm -f $S/pids/$name
print $(( RANDOM + 1000 )) >$S/pids/$name
EOF

# An agent that takes a while to exit after SIGTERM: pgrep keeps showing
# the old pid for a few polls before the new one appears.
reset_state
print 3 >"$state/slow-useractivityd"
run
ok "slow exit is waited for"          [ $rc -eq 0 ]
ok "slow agent gets a new pid"        has "useractivityd running (pid 102 -> "

# --- status ------------------------------------------------------------------
reset_state
cat >"$state/log" <<'EOF'
2026-12-15 11:32:53.590 Df useractivityd[1:2] [com.apple.useractivity:pasteboard-server] [PBOARD] Paste V2 Requested from remote EA80/<private>
2026-12-15 11:33:09.281 Df useractivityd[1:2] [com.apple.useractivity:pasteboard-server] [PBOARD CONTROLLER] Sending client xpc remote available update: YES
2026-12-15 11:51:22.869 Df useractivityd[1:2] [com.apple.useractivity:pasteboard-server] [DATA REQUESTER] Requesting payload from: <private>, with timeout: 20, version: 2
2026-12-15 11:51:22.913 Df useractivityd[1:2] [com.apple.useractivity:pasteboard-server] [PBOARD CONTROLLER] Hide progress in 0.000000 sec with fail: NO
2026-12-15 11:52:00.000 Df useractivityd[1:2] [com.apple.useractivity:pasteboard-server] [PBOARD CONTROLLER] Sending client xpc remote available update: NO
EOF
run status
ok "status exits 0 when healthy"      [ $rc -eq 0 ]
ok "unset Handoff counts as on"       has "advertising  on (unset)"
ok "Wi-Fi device is detected"         has "On (en7)"
ok "Bluetooth state"                  has "Bluetooth    On"
ok "outgoing transfer counted"        has "other Mac pasted ours   1"
ok "incoming transfer counted"        has "we pasted the other's   1"
ok "paste results counted"            has "ok 1, failed 0"
ok "latest remote offer wins"         has "none offered now"
ok "log called with full window"      grep -q -- "--last 10m" "$state/calls"
ok "status prints no log line"        hasnt "<private>"

run status --last 2h
ok "status --last is passed on"       grep -q -- "--last 2h" "$state/calls"

print 0 >"$state/pref-ActivityReceivingAllowed"
print "x with fail: YES" >>"$state/log"
rm "$state/pids/pboard"
run status
ok "Handoff off exits 1"              [ $rc -eq 1 ]
ok "Handoff off is shown"             has "receiving    off"
ok "failed transfer counted"          has "failed 1"
ok "stopped agent is shown"           has "FAIL  pboard not running"

# --- test --------------------------------------------------------------------
reset_state
STUB_HOST=alpha run test
ok "test exits 0"                     [ $rc -eq 0 ]
ok "marker is on the clipboard"       grep -qE '^UC-TEST-alpha-[0-9]{6}$' "$state/clipboard"

STUB_HOST=alpha run test --check
ok "own marker exits 1"               [ $rc -eq 1 ]
ok "own marker is recognised"         has "this Mac's own marker"

print -rn -- "UC-TEST-work-mac-01-$(strftime %H%M%S $EPOCHSECONDS)" >"$state/clipboard"
STUB_HOST=alpha run test --check
ok "remote marker exits 0"            [ $rc -eq 0 ]
ok "host with hyphens is parsed"      has "Marker from work-mac-01 arrived"
ok "fresh marker has no expiry note"  hasnt "expires"

print -rn -- "UC-TEST-beta-$(strftime %H%M%S $(( EPOCHSECONDS - 600 )))" >"$state/clipboard"
STUB_HOST=alpha run test --check
ok "old marker gets the expiry note"  has "expires after about 2 minutes"

print -rn -- "secret-token-1234" >"$state/clipboard"
run test --check
ok "foreign content exits 1"          [ $rc -eq 1 ]
ok "foreign content is not printed"   hasnt "secret-token-1234"

print -rn -- $'UC-TEST-beta-120000\nsecret-token-1234' >"$state/clipboard"
run test --check
ok "marker plus more is not a marker" [ $rc -eq 1 ]
ok "multi-line content not printed"   hasnt "secret"

run test --bogus
ok "unknown test option exits 2"      [ $rc -eq 2 ]

# --- diag --------------------------------------------------------------------
reset_state
run diag
ok "diag exits 0"                     [ $rc -eq 0 ]
d=$HOME/.local/state/universal-clipboard-doctor
ok "diag uses the XDG default"        has "$d/uc-diag-"
ok "diag directory is private"        [ "$(stat -f %Lp "$d" 2>/dev/null || stat -c %a "$d")" = 700 ]
f=$(print -r -- $d/uc-diag-*.txt(N[1]))
ok "diag report is private"           [ "$(stat -f %Lp "$f" 2>/dev/null || stat -c %a "$f")" = 600 ]
ok "diag report has sections"         grep -q "== useractivityd pasteboard" "$f"

XDG_STATE_HOME=$work/xdg run diag
ok "diag honours XDG_STATE_HOME"      has "$work/xdg/universal-clipboard-doctor/uc-diag-"
XDG_STATE_HOME=relative/path run diag
ok "relative XDG_STATE_HOME = unset"  has "$d/uc-diag-"
XDG_STATE_HOME= run diag
ok "empty XDG_STATE_HOME = unset"     has "$d/uc-diag-"

print
print "$pass passed, $fail failed"
(( fail == 0 ))
