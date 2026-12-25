#!/bin/bash
# Integration test: install and run the built package the way FygoOS does,
# then check the socket, the localhost port, External access and the desktop
# entry. Used by the release workflow; also runs in WSL.
#   tests/integration.sh [package.fpk]
set -u
APP=radarr PREFIX=/app/radarr PORT=17878 SHARE=Radarr OK="200|302" # 302: Radarr login redirect
PKG="${1:-dist/radarr.fpk}"
PORT2=17879 BUSY=17880 # another port to switch to, a port taken by another program
W="$(mktemp -d)"
fails=0 other=""

check() { # name, expected (regex), actual
  if [[ "$3" =~ ^($2)$ ]]; then echo "ok   $1 ($3)"; else echo "FAIL $1: got '$3', want '$2'"; fails=$((fails + 1)); fi
}
code() { curl -s -m 5 -o /dev/null -w '%{http_code}' "$@"; }
sock() { code --unix-socket "$W/app/app.sock" "$@"; }
dump() { echo "--- error file"; cat "$W/err" 2>/dev/null; echo "--- logs"; tail -n 30 "$W"/var/*.log "$W"/var/*.out 2>/dev/null; }
other_stop() { [ -z "$other" ] || { kill "$other"; wait "$other"; other=""; } 2>/dev/null; }
cleanup() { bash "$W/pkg/cmd/main" stop >/dev/null 2>&1; other_stop; rm -rf "$W"; }
trap cleanup EXIT

mkdir -p "$W/pkg" "$W/app" "$W/var"
tar -xzf "$PKG" -C "$W/pkg" && tar -xzf "$W/pkg/app.tgz" -C "$W/app" || { echo "FAIL cannot extract $PKG"; exit 1; }
export TRIM_APPDEST="$W/app" TRIM_PKGVAR="$W/var" TRIM_TEMP_LOGFILE="$W/err" TRIM_APPNAME="$APP"
if [ -n "$SHARE" ]; then
  mkdir -p "$W/share/$SHARE"
  export TRIM_DATA_SHARE_PATHS="$W/share/$SHARE"
fi
lan="$(hostname -I | awk '{print $1}')"
cmd() { bash "$W/pkg/cmd/$1" "${@:2}" >/dev/null 2>&1; echo $?; }
saved() { tr '\n' ' ' < "$W/var/settings"; }
# The desktop entry is the one of the package: FygoOS never reads a later change.
entry() { cmp -s "$W/entry.package" "$W/app/ui/config" && echo same || echo changed; }
wait_code() { # url: its HTTP code once it answers, 000 after 15 s
  local c
  for _ in {1..15}; do c="$(code "$1")"; [ "$c" = 000 ] || break; sleep 1; done
  echo "$c"
}
# Another program that listens on a port: a copy of the gateway, which is not
# our gateway for the scripts (they compare the path of the binary).
other_start() { # port
  cp "$(. "$W/pkg/cmd/common"; gateway_bin)" "$W/other"
  printf 'port_access=false\nport=%s\n' "$1" > "$W/other.settings"
  "$W/other" -socket "$W/other.sock" -prefix /other -target 127.0.0.1:9 -settings "$W/other.settings" >/dev/null 2>&1 &
  other=$!
  check "another program listens on $1" 502 "$(wait_code "http://127.0.0.1:$1/other/")"
}

cp "$W/app/ui/config" "$W/entry.package"
check "no CRLF in cmd/*" 0 "$(grep -l $'\r' "$W"/pkg/cmd/* | wc -l)"
check "cmd/main is executable" yes "$([ -x "$W/pkg/cmd/main" ] && echo yes || echo no)"

check install_callback 0 "$(wizard_port=$PORT wizard_port_access=false cmd install_callback)"

# --- Slow start and dead process: Radarr's binary is replaced by a fake one.
bin="$(. "$W/pkg/cmd/common"; radarr_bin)"
mv "$bin" "$W/Radarr.real"
# Alive but never listening: a copy of bash that takes the place of the script,
# so that /proc/<pid>/exe is the path of Radarr's binary. Not a copy of sleep: a
# multi-call coreutils picks the tool from the file name. It keeps its arguments,
# so that /proc/<pid>/cmdline shows the data folder.
cat > "$W/Radarr.slow" <<'SH'
#!/bin/bash
cp "$BASH" "$0.new" && mv -f "$0.new" "$0" && exec "$0" -c 'for _ in {1..300}; do sleep 1; done' "$0" "$@"
SH
chmod 755 "$W/Radarr.slow"
cp -p "$W/Radarr.slow" "$bin"
check "slow start" 0 "$(RADARR_START_WAIT=3 cmd main start)"
rpid="$(cat "$W/var/radarr.pid")" gpid="$(cat "$W/var/gateway.pid")"
check "slow start: status" 0 "$(cmd main status)"
check "slow start: the gateway answers" 502 "$(sock "http://x$PREFIX/")"
mv -f "$W/Radarr.real" "$bin"
check "binary replaced while running" "$bin \\(deleted\\)" "$(readlink "/proc/$rpid/exe")"
check "binary replaced: status" 0 "$(cmd main status)"
check "slow start: stop" 0 "$(cmd main stop)"
check "slow start: both processes stopped" no "$(kill -0 "$rpid" 2>/dev/null || kill -0 "$gpid" 2>/dev/null && echo yes || echo no)"
check "slow start: status after stop" 3 "$(cmd main status)"

# Both binaries replaced while running: start must switch to the new ones.
gw="$(. "$W/pkg/cmd/common"; gateway_bin)"
mv "$bin" "$W/Radarr.real" && cp -p "$W/Radarr.slow" "$bin"
check "replaced: start the old one" 0 "$(RADARR_START_WAIT=3 cmd main start)"
rpid="$(cat "$W/var/radarr.pid")" gpid="$(cat "$W/var/gateway.pid")"
mv -f "$W/Radarr.real" "$bin"
cp -p "$gw" "$W/gateway.new" && mv -f "$W/gateway.new" "$gw"
check "replaced: start" 0 "$(cmd main start)"
check "replaced: old processes stopped" no "$(kill -0 "$rpid" 2>/dev/null || kill -0 "$gpid" 2>/dev/null && echo yes || echo no)"
rpid="$(cat "$W/var/radarr.pid")" gpid="$(cat "$W/var/gateway.pid")"
check "replaced: new Radarr runs" "$bin" "$(readlink "/proc/$rpid/exe")"
check "replaced: new gateway runs" "$gw" "$(readlink "/proc/$gpid/exe")"
check "healthy: start again" 0 "$(cmd main start)"
check "healthy: not restarted" "$rpid $gpid" "$(cat "$W/var/radarr.pid") $(cat "$W/var/gateway.pid")"
check "replaced: stop" 0 "$(cmd main stop)"

mv "$bin" "$W/Radarr.real"
printf '#!/bin/bash\nexit 1\n' > "$bin"; chmod 755 "$bin"
check "dead process: start fails" 1 "$(RADARR_START_WAIT=3 cmd main start)"
check "dead process: error message" 1 "$(grep -F "$W/share/$SHARE/logs/radarr.txt" "$W/err" | grep -cF "$W/var/radarr.out")"
check "dead process: no gateway" no "$([ -e "$W/var/gateway.pid" ] && echo yes || echo no)"
check "dead process: status" 3 "$(cmd main status)"

# --- Shared folder missing: no start on an empty or old database, unless Radarr's
# data has always been in the app's own folder. $V is a TRIM_PKGVAR for these checks.
V="$W/var2" MISSING="$W/none/$SHARE" S="$W/share2/$SHARE"
MSG='The Radarr shared folder is missing or cannot be opened. Check that its disk or volume is back and that the folder is still named "Radarr", then start Radarr again. If the folder is gone for good, uninstall Radarr with "Delete it" and install it again.'
on() { TRIM_PKGVAR="$V" TRIM_DATA_SHARE_PATHS="$1" RADARR_START_WAIT=2 cmd main "$2"; } # share path, action
seed() { cp -p "$W/Radarr.slow" "$bin.new" && mv -f "$bin.new" "$bin"; } # the fake turns into bash when it runs
fresh() { # stop, then an empty shared folder and an app folder with the settings only
  on "$S" stop >/dev/null
  rm -rf "$V" "$W/share2" "$W/err" && mkdir -p "$V" "$S" && cp "$W/var/settings" "$V/"
  seed
}
ran_on() { printf '[Info] AppFolderInfo: Data directory is being overridden to [%s] \n' "$@" >> "$V/radarr.out"; }
running() { # programs running from the test folder
  local e n=0
  for e in /proc/[0-9]*/exe; do [[ "$(readlink "$e" 2>/dev/null)" == "$W"/app/* ]] && n=$((n + 1)); done
  echo "$n"
}
data_arg() { tr '\0' '\n' 2>/dev/null < "/proc/$(cat "$V/radarr.pid" 2>/dev/null)/cmdline" | sed -n 's/^-data=//p'; }
marker() { [ -e "$V/data-in-share" ] && echo yes || echo no; }
files() { find "$V" ! -name '*.pid' ! -name gateway.log -printf '%P ' | tr ' ' '\n' | sort | tr '\n' ' '; }
refused_start() { # name
  local before; before="$(files)"
  check "$1: start refused" 1 "$(on "$MISSING" start)"
  check "$1: message" same "$([ "$(cat "$W/err" 2>/dev/null)" = "$MSG" ] && echo same || cat "$W/err")"
  check "$1: nothing runs" 0 "$(running)"
  check "$1: status" 3 "$(on "$MISSING" status)"
  check "$1: nothing created" same "$([ "$(files)" = "$before" ] && echo same || files)"
}
runs_on() { # name, share path, data folder, marker (yes or no)
  check "$1: start" 0 "$(on "$2" start)"
  check "$1: data folder" "$3" "$(data_arg)"
  check "$1: marker" "$4" "$(marker)"
}
pg() { printf '<Config>\n  %s\n</Config>\n' "$1" > "$2/config.xml"; } # setting, folder

fresh; refused_start "no share, no data"
fresh; pg "<LaunchBrowser>False</LaunchBrowser>" "$V"; refused_start "no share, config.xml only"
fresh; touch "$V/radarr.db" "$V/data-in-share"; refused_start "no share, old database, marker"
fresh; touch "$V/radarr.db"; ln -s "$W/nowhere" "$V/data-in-share"; refused_start "no share, old database, broken link as marker"
fresh; touch "$V/radarr.db"; ran_on "$V" "$S"; refused_start "no share, old database, last run on the share"
fresh; touch "$V/radarr.db"; ran_on "$S"; printf '\0\377\n' >> "$V/radarr.out"
for _ in {1..20000}; do echo "[Info] MigrationController: another line of a long log"; done >> "$V/radarr.out"
refused_start "no share, old database, long binary log"
for x in "<PostgresHost></PostgresHost>" "<PostgresHost> </PostgresHost>" "<PostgresHost />" "<PostgresHost>db" \
  "<PostgresPort>5432</PostgresPort>" "<!-- <PostgresHost>db</PostgresHost> -->" $'<!--\n<PostgresHost>db</PostgresHost>\n-->'; do
  fresh; pg "$x" "$V"; refused_start "no share, ${x//$'\n'/ }"
done

fresh; touch "$V/radarr.db"; runs_on "no share, own database" "$MISSING" "$V" no
check "no share, own database: status" 0 "$(on "$MISSING" status)"
fresh; touch "$V/radarr.db"; ran_on "$S" "$V"; runs_on "no share, own database, last run there" "$MISSING" "$V" no
for x in PostgresHost PostgresMainDbConnectionString; do
  fresh; pg "<!-- a --><$x>Host=db</$x><!-- b -->" "$V"; runs_on "no share, $x" "$MISSING" "$V" no
done

fresh; runs_on "share" "$S" "$S" yes
# Radarr runs: a start leaves it alone, even without its shared folder.
pids="$(cat "$V/radarr.pid" "$V/gateway.pid")"
check "share lost while running: start" 0 "$(on "$MISSING" start)"
check "share lost while running: not restarted" same "$([ "$(cat "$V/radarr.pid" "$V/gateway.pid")" = "$pids" ] && echo same || echo changed)"
check "share lost while running: both run" 2 "$(running)"
# Radarr died, its gateway still runs.
kill -KILL "$(cat "$V/radarr.pid")"
for _ in {1..50}; do [ "$(running)" = 1 ] && break; sleep 0.1; done
check "gateway left alone: it runs" 1 "$(running)"
refused_start "no share, gateway left alone"
touch "$S/radarr.db"; seed
runs_on "share back" "$S" "$S" yes

fresh; touch "$V/data-in-share"; runs_on "installed again, old marker" "$S" "$S" yes
fresh; ln -s "$W/nowhere" "$V/data-in-share"; runs_on "marker not writable" "$S" "$S" no
fresh; runs_on "share path with a final slash" "$S/" "$S" yes
# A new shared folder does not hide the data of an install that never used one.
fresh; touch "$V/radarr.db"; runs_on "own database, new empty share" "$S" "$V" no
fresh; touch "$V/radarr.db"; ran_on "$V"; runs_on "own database, new empty share, final slash" "$S/" "$V" no
fresh; pg "<PostgresHost>db</PostgresHost>" "$V"; runs_on "own PostgreSQL, new empty share" "$S" "$V" no
# An install of the shared folder stays there, whatever an old start left.
fresh; touch "$V/radarr.db" "$S/radarr.db"; runs_on "old database, share with a database" "$S" "$S" yes
fresh; touch "$V/radarr.db"; pg "<PostgresHost>db</PostgresHost>" "$S"; runs_on "old database, share with PostgreSQL" "$S" "$S" yes
fresh; touch "$V/radarr.db"; ran_on "$S"; runs_on "old database, share emptied by the user" "$S" "$S" yes
fresh; touch "$V/radarr.db" "$V/data-in-share"; runs_on "old database, marker, empty share" "$S" "$S" yes
fresh; rm -rf "$V" "$W/share2"
# --- End of shared folder missing.

mv -f "$W/Radarr.real" "$bin"
rm -f "$W/err"
# --- End of slow start and dead process.

r="$(cmd main start)"; check start 0 "$r"; [ "$r" = 0 ] || dump
check status 0 "$(cmd main status)"
sleep 2
check "Radarr names its data folder in its output" yes "$(. "$W/pkg/cmd/common"; rm -f "$SHARE_MARKER"; used_share && echo yes || echo no)"
check "socket answers" "$OK" "$(sock "http://x$PREFIX/")"
check "localhost port answers" "$OK" "$(code "http://127.0.0.1:$PORT$PREFIX/")"
check "LAN blocked" 000 "$(code "http://$lan:$PORT$PREFIX/")"
check "CSP header" 1 "$(curl -s -m 5 -o /dev/null -D - -H 'Accept: text/html' --unix-socket "$W/app/app.sock" "http://x$PREFIX/" | grep -ci '^content-security-policy:')"
check "desktop entry is a window" 1 "$(grep -c '"type": "iframe"' "$W/app/ui/config")"

# wizard_open_mode: a value that FygoOS may still hold from 7.1.2-5 or older.
check "External access on" 0 "$(wizard_port=$PORT wizard_port_access=true wizard_open_mode=tab cmd config_callback)"
sleep 6
check "LAN open" "$OK" "$(code "http://$lan:$PORT$PREFIX/")"
check "old tab choice: not saved" "port_access=true port=$PORT " "$(saved)"
check "old tab choice: the package's entry is kept" same "$(entry)"

check "External access off" 0 "$(wizard_port=$PORT wizard_port_access=false cmd config_callback)"
sleep 6
check "LAN closed again" 000 "$(code "http://$lan:$PORT$PREFIX/")"

check "port missing from the form" 0 "$(cmd config_callback)"
check "saved port kept" "$PORT" "$(sed -n 's/^port=//p' "$W/var/settings")"
check "port 80 refused" 1 "$(wizard_port=80 cmd config_callback)"
echo keep > "$W/target"
mv "$W/var/settings" "$W/settings.bak" && ln -s "$W/target" "$W/var/settings"
check "symlinked settings refused" 1 "$(wizard_port=$PORT cmd config_callback)"
check "symlink target untouched" keep "$(cat "$W/target")"
rm -f "$W/var/settings" && mv "$W/settings.bak" "$W/var/settings"

# --- Refused ports: the reason is given, nothing is saved.
other_start "$BUSY"
before="$(saved)"
refused() { # port, error message
  check "port '$1' refused" 1 "$(wizard_port="$1" wizard_port_access=true cmd config_callback)"
  check "port '$1': reason" "$2" "$(cat "$W/err")"
  check "port '$1': settings kept" "$before" "$(saved)"
  rm -f "$W/err"
}
refused "$BUSY" "Port $BUSY is already used on the NAS\\..*"
refused 47878 "Port 47878 is used internally by Radarr\\..*"
for p in 1023 65536 80a; do refused "$p" "The port must be a number between 1024 and 65535\\."; done
other_stop

# --- Another port: the gateway follows without a restart.
gpid="$(cat "$W/var/gateway.pid")"
check "port change" 0 "$(wizard_port=$PORT2 wizard_port_access=false cmd config_callback)"
check "port change: the new port answers" "$OK" "$(wait_code "http://127.0.0.1:$PORT2$PREFIX/")"
check "port change: the old port is closed" 000 "$(code "http://127.0.0.1:$PORT$PREFIX/")"
check "port change: LAN still blocked" 000 "$(code "http://$lan:$PORT2$PREFIX/")"
check "port change: same gateway" "$gpid" "$(cat "$W/var/gateway.pid")"

check stop 0 "$(cmd main stop)"
check "status after stop" 3 "$(cmd main status)"
check "socket removed" no "$([ -e "$W/app/app.sock" ] && echo yes || echo no)"

# --- Radarr's internal port taken by another program, PID files left from before
# a restart of the NAS that now belong to another program.
other_start 47878
check "internal port taken: start fails" 1 "$(cmd main start)"
check "internal port taken: reason" "Port 47878 is taken by another app.*" "$(cat "$W/err")"
check "internal port taken: nothing started" no "$([ -e "$W/var/radarr.pid" ] || [ -e "$W/var/gateway.pid" ] && echo yes || echo no)"
rm -f "$W/err"
echo "$other" | tee "$W/var/radarr.pid" > "$W/var/gateway.pid"
check "PID of another program: status" 3 "$(cmd main status)"
check "PID of another program: stop" 0 "$(cmd main stop)"
check "PID of another program: left alone" yes "$(kill -0 "$other" 2>/dev/null && echo yes || echo no)"
other_stop

# --- Upgrade from 7.1.2-5 or older, with "New browser tab" saved.
printf 'port_access=true\nport=%s\nopen_mode=tab\n' "$PORT2" > "$W/var/settings"
before="$(saved)"
check "upgrade, old tab choice" 0 "$(cmd upgrade_callback)"
check "upgrade: settings kept" "$before" "$(saved)"
check "upgrade: the package's entry is kept" same "$(entry)"
# FygoOS may also save its form values again during an upgrade: with the same port
# and External access, the file is not rewritten.
unchanged() { cmp -s "$W/settings.old" "$W/var/settings" && echo same || echo changed; }
for mode in tab window; do
  printf 'port_access=true\nport=%s\nopen_mode=%s\n' "$PORT2" "$mode" | tee "$W/settings.old" > "$W/var/settings"
  for script in config_callback install_callback; do
    check "same values, old $mode choice: $script" 0 "$(wizard_port=$PORT2 wizard_port_access=true wizard_open_mode=$mode cmd $script)"
    check "same values, old $mode choice: $script leaves the file" same "$(unchanged)"
  done
  check "same values, old $mode choice: port missing from the form" 0 "$(wizard_port_access=true cmd config_callback)"
  check "same values, old $mode choice: file left without the port too" same "$(unchanged)"
  check "invalid port, old $mode choice: refused" 1 "$(wizard_port=80 wizard_port_access=true cmd config_callback)"
  check "invalid port, old $mode choice: file left" same "$(unchanged)"
done
rm -f "$W/err"
check "new port, old choice" 0 "$(wizard_port=$PORT wizard_port_access=true cmd config_callback)"
check "new port: old choice dropped, External access kept" "port_access=true port=$PORT " "$(saved)"
cp "$W/settings.old" "$W/var/settings"
check "new External access, old choice" 0 "$(wizard_port_access=false cmd config_callback)"
check "new External access: old choice dropped, port kept" "port_access=false port=$PORT2 " "$(saved)"
mv "$W/var/settings" "$W/target" && ln -s "$W/target" "$W/var/settings"
check "same values, symlinked settings refused" 1 "$(wizard_port=$PORT2 wizard_port_access=false cmd config_callback)"
rm -f "$W/var/settings" "$W/err"
check "no settings file: install_callback" 0 "$(wizard_port=$PORT2 wizard_port_access=false cmd install_callback)"
check "no settings file: written" "port_access=false port=$PORT2 " "$(saved)"
check "saves after an upgrade: the package's entry is kept" same "$(entry)"
rm -f "$W/var/settings"
check "upgrade, no settings" 0 "$(cmd upgrade_callback)"
check "upgrade, no settings: the package's entry is kept" same "$(entry)"

# ---- Uninstall: keep or delete the data --------------------------------------
# uninstall_callback only deletes in /vol* and /var/apps. Here $U stands for /
# (RADARR_UNINSTALL_TEST_ROOT), so nothing outside $U can be deleted.
U="$W/uninstall"
UVAR="$U/vol1/@appdata/radarr" USHARE="$U/vol1/@appshare/Radarr"
uninstall_setup() { # fresh data folders, the links to them, a movie folder
  case "$U" in /tmp/?*/uninstall) rm -rf "$U" ;; *) echo "FAIL not in /tmp: '$U'"; exit 1 ;; esac
  mkdir -p "$UVAR" "$USHARE/Backups" "$U/vol1/Movies" "$U/home/Radarr" "$U/home/radarr" \
    "$U/var/apps/radarr/shares" "$U/links" "$U/movies-link" "$U/bin"
  touch "$UVAR/settings" "$USHARE/radarr.db" "$USHARE/.hidden" "$USHARE/Backups/b.zip" \
    "$U/vol1/Movies/film.mkv" "$U/home/Radarr/film.mkv" "$U/home/radarr/file"
  ln -s "$U/vol1/Movies" "$USHARE/movies"
  ln -s "$UVAR" "$U/var/apps/radarr/var"
  ln -s "$USHARE" "$U/var/apps/radarr/shares/Radarr"
  ln -s "$U/vol1/Movies" "$U/movies-link/Radarr"
  printf '#!/bin/sh\nexit 1\n' > "$U/bin/rm" && chmod 755 "$U/bin/rm"
}
uninstall() { # wizard value, TRIM_PKGVAR, share path, [VAR=value...]: exit code and number of messages
  local r
  env wizard_delete_data="$1" TRIM_PKGVAR="$2" TRIM_DATA_SHARE_PATHS="$3" TRIM_TEMP_LOGFILE="$U/err" \
    RADARR_UNINSTALL_TEST_ROOT="$U" "${@:4}" bash "$W/pkg/cmd/uninstall_callback" >/dev/null 2>&1
  r=$?
  echo "$r $(cat "$U/err" 2>/dev/null | wc -l)"
}
traces() { ls -A "$UVAR" | grep -cE '^(data-in-share|radarr\.out)$'; } # what makes a start without share refused
no_share() { grep -c '^Radarr shared folder not found' "$U/err"; }
left() { find "$1" -mindepth 1 | wc -l; } # 1 entry in $UVAR, 5 in $USHARE
movies() { find "$U/vol1/Movies" "$U/home" -type f | wc -l; } # always 3

for keep in false "" yes; do
  uninstall_setup
  check "uninstall, keep ('$keep')" "0 0" "$(uninstall "$keep" "$UVAR" "$USHARE")"
  check "data kept" "1 5 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
done
uninstall_setup
check "uninstall, delete" "0 0" "$(uninstall true "$UVAR" "$USHARE")"
check "data deleted, movies elsewhere kept" "0 0 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
uninstall_setup
check "uninstall, delete through symlinks" "0 0" "$(uninstall true "$U/var/apps/radarr/var" "$U/var/apps/radarr/shares/Radarr")"
check "data deleted, movies elsewhere kept" "0 0 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
uninstall_setup
check "uninstall, share links to a movie folder" "0 1" "$(uninstall true "$UVAR" "$U/movies-link/Radarr")"
check "movie folder kept" "0 5 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
uninstall_setup
check "uninstall, paths outside /vol* and /var/apps" "0 2" "$(uninstall true "$U/home/radarr" "$U/home/Radarr")"
check "nothing deleted" "1 5 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
uninstall_setup
check "uninstall, empty TRIM_PKGVAR, no share" "0 2" "$(uninstall true "" "$U/none")"
check "missing share reported" 1 "$(no_share)"
check "nothing deleted" "1 5 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
uninstall_setup
check "uninstall, wrong TRIM_PKGVAR, no share" "0 2" "$(uninstall true "$U/vol1" "$U/none")"
check "missing share reported" 1 "$(no_share)"
check "nothing deleted" "1 5 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
uninstall_setup
check "uninstall, valid TRIM_PKGVAR, no share" "0 1" "$(uninstall true "$UVAR" "")"
check "missing share reported" 1 "$(no_share)"
check "only TRIM_PKGVAR emptied" "0 5 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
uninstall_setup
touch "$UVAR/data-in-share" "$UVAR/radarr.out"
check "uninstall, keep: marker kept" "0 0 2" "$(uninstall false "$UVAR" "$USHARE") $(traces)"
check "uninstall, delete, no share: marker deleted" "0 1 0" "$(uninstall true "$UVAR" "") $(traces)"
uninstall_setup
touch "$UVAR/radarr.db" && rm -f "$USHARE/radarr.db"
check "uninstall, data in TRIM_PKGVAR, share without database" "0 0" "$(uninstall true "$UVAR" "$USHARE")"
check "both emptied, movies elsewhere kept" "0 0 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
uninstall_setup
check "uninstall, share path with a final slash" "0 0" "$(uninstall true "$UVAR" "$USHARE/")"
check "data deleted, movies elsewhere kept" "0 0 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
uninstall_setup
mkdir -p "$U/vol1/my apps" "$U/vol1/my shares"
mv "$UVAR" "$U/vol1/my apps/radarr" && mv "$USHARE" "$U/vol1/my shares/Radarr"
check "uninstall, paths with spaces" "0 0" "$(uninstall true "$U/vol1/my apps/radarr" "$U/vol1/my shares/Radarr")"
check "data deleted, movies elsewhere kept" "0 0 3" "$(left "$U/vol1/my apps/radarr") $(left "$U/vol1/my shares/Radarr") $(movies)"
uninstall_setup
mkdir -p "$U/vol2/Radarr" && touch "$U/vol2/Radarr/file"
check "uninstall, several share paths" "0 0" "$(uninstall true "$UVAR" "$U/vol1/Movies/:$USHARE/:$U/vol2/Radarr")"
check "only the first /Radarr emptied" "0 0 1 3" "$(left "$UVAR") $(left "$USHARE") $(left "$U/vol2/Radarr") $(movies)"
for root in "" / "$U/../uninstall" "$U/links"; do
  uninstall_setup
  check "uninstall, test root '${root#"$W"}' deletes nothing here" "0 2" \
    "$(uninstall true "$UVAR" "$USHARE" RADARR_UNINSTALL_TEST_ROOT="$root")"
  check "nothing deleted" "1 5 3" "$(left "$UVAR") $(left "$USHARE") $(movies)"
done
uninstall_setup
check "uninstall, failed deletion is reported" "0 2" "$(uninstall true "$UVAR" "$USHARE" PATH="$U/bin:$PATH")"
# ---- End of uninstall --------------------------------------------------------

if [ "$fails" -eq 0 ]; then echo "All checks passed."; else echo "$fails check(s) failed."; exit 1; fi
