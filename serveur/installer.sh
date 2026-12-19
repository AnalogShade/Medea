#!/usr/bin/env bash
# Installation ou mise à jour de l'instance privée Medea.
set -euo pipefail
cd "$(dirname "$0")"
sha256sum -c SHA256SUMS
if ! id -u medea >/dev/null 2>&1; then
  useradd --system --user-group --home-dir /var/lib/medea --shell /usr/sbin/nologin medea
fi
test "$(getent passwd medea | cut -d: -f7)" = /usr/sbin/nologin
install -d -m 750 -o root -g medea /etc/medea
install -d -m 755 -o root -g root /opt/medea
if [[ ! -e /etc/medea/server.key && ! -e /etc/medea/server.crt ]]; then
  (umask 077
   openssl req -new -newkey rsa:2048 -x509 -sha256 -noenc -days 365 -subj '/CN=jeu.louisconumerique.ca' \
     -addext 'subjectAltName=DNS:jeu.louisconumerique.ca' -keyout /etc/medea/server.key -out /etc/medea/server.crt 2>/dev/null)
fi
chown root:medea /etc/medea/server.{key,crt}
chmod 640 /etc/medea/server.{key,crt}
openssl x509 -in /etc/medea/server.crt -noout -enddate -checkend 86400
install -m 755 medea.x86_64 /opt/medea/medea.x86_64.next
install -m 644 medea.pck /opt/medea/medea.pck.next
if ldd /opt/medea/medea.x86_64.next | grep 'not found'; then exit 1; fi
install -m 644 medea.service /etc/systemd/system/medea.service
install -m 644 journald@medea.conf /etc/systemd/journald@medea.conf
printf '%s\n' '[debug]' 'file_logging/enable_file_logging=false' 'file_logging/enable_file_logging.pc=false' > /opt/medea/override.cfg
if test -e /opt/medea/medea.pck; then
  cp -p /opt/medea/medea.pck /opt/medea/medea.pck.bak
  cp -p /opt/medea/medea.x86_64 /opt/medea/medea.x86_64.bak
fi
mv /opt/medea/medea.x86_64.next /opt/medea/medea.x86_64
mv /opt/medea/medea.pck.next /opt/medea/medea.pck
systemctl daemon-reload
systemd-analyze verify /etc/systemd/system/medea.service
systemctl enable medea
systemctl restart medea
sleep 2
systemctl is-active medea
ss -lunp 'sport = :27620'
journalctl --namespace=medea -u medea.service -n 8 --no-pager
