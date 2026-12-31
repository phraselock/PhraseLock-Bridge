PLPServer — Client Certificate Setup
======================================

install.sh set up this server's own CA (used for client certificates only),
a Let's Encrypt server certificate (auto-renewing), nginx, mosquitto and
plp-admin (its own installer ran at the end) — and, as part of that, issued the one bootstrap client
certificate needed to access this server's API (phraselock.conf, mTLS on
port 443).

============================================================
!! ACTION REQUIRED: request the licence token !!
============================================================
plp-admin needs a licence token (JWT) from PhraseLock. Without it no PC,
Mac or phone gets a certificate. It is free, you request it yourself:

  1. Open the link the installer has shown at the end. It is also in
     credentials.txt next to this file and signs you in as administrator.
     The page shows everything that is still to be done.
  2. Open the page Licence.
  3. Enter organisation, email and the domain __DNAME__, then
     "Request token". PhraseLock checks that the domain belongs to this
     server, so it must be reachable from the internet on port 443.
  4. Copy the three lines shown (pl.core.jwt, pl.core.jwt.ec.pub.x and .y),
     replace or add them under Configuration > Application, and save.
  5. Restart plp-admin with the button on the page Setup.

The token is free. In addition, using your own server requires a Personal or
Business licence for PhraseLockPort, see https://phraselock.com/faq

If this server already has a token, nothing has to be done.

The client certificate bundle:

    __CLIENT_P12_PATH__

This needs to be imported on any PC/Mac that should be able to call this
server's /api/ (e.g. an admin's or technician's machine). Password: see
credentials.txt next to this file.

Note: this bootstrap certificate is only used once, during initial
setup/pairing — the client app uses it to authenticate itself the first
time, and the server then issues a fresh, dynamic client certificate for
all ongoing use. It stopping being used afterward is expected, not a
sign anything broke.

!! IMPORTANT: client apps look up this specific certificate in the OS
credential store — they don't just use "any" certificate that happens to
be present. Import it to the wrong store/location (see below) and the
app's search will simply find nothing, with no obvious error pointing
back to the import step.

Download it in the admin UI: https://__DNAME__/admin/setup

Or fetch it via SCP — from the PC/Mac/Windows machine that needs it (Windows
10/11 ships scp.exe out of the box; in PowerShell use "curl.exe"/"scp.exe"
explicitly, since plain "curl"/"scp" may be aliased to something else):

    scp __SSH_USER__@__DNAME__:__CLIENT_P12_PATH__ .

(Adjust the username if you don't connect as __SSH_USER__.)

Importing on Windows:
  - Double-click the .p12 file, or import via certmgr.msc.
  - Store location: "Local Machine" — not "Current User". The PhraseLock
    client on Windows runs as a service with admin rights (it has to be
    available at the lock screen, before any user is logged in), so it
    reads the machine-wide store, not a per-user one. This does need admin
    rights during import (elevated certmgr.msc/import wizard).

Importing on Mac:
  - Double-click the .p12 file, or use Keychain Access > File > Import.
  - Choose the "login" keychain — not "System". The login keychain is
    tied to your user account, matching how apps/browsers look up client
    certificates; the System keychain is shared machine-wide and needs
    admin rights.

Root keys:
  The CAs for the API and for MQTT each consist of a root and an
  intermediate. The intermediate signs the certificates and stays on this
  server. The key of the root is only needed to renew the intermediate
  (after about 10 years) and should not stay here:

    /opt/phraselock/pki-scripts/clients-api/CA/root.__DNAME__.key
    /opt/phraselock/pki-scripts/clients-mqtt/CA/root.mqtt_8883.key

  Copy both files to a safe place, for example a USB stick, then delete them
  here. They are protected by the password entered during the installation,
  which is not stored on this server. The files root.*.pem stay.

  Renewing, as root, with the path to the copied file:

    cd /opt/phraselock/pki-scripts/clients-api
    ./make_intermediate.sh <root key file>
    systemctl reload nginx

    cd /opt/phraselock/pki-scripts/clients-mqtt
    ./make_intermediate.sh 8883 <root key file>
    systemctl restart plp-admin
    systemctl restart mosquitto

  PCs and phones need no new certificate for this.
  (Servers installed with v0.3.0 or earlier have one CA without a root;
  these files and scripts do not exist there.)

Update:
  Run the one-liner of the installation again. What exists is kept, your
  answers are offered again.

Uninstall:

    bash /opt/phraselock/uninstall-PLPServer.sh

  Asks before anything is removed, and separately about plp-admin with its
  data, the Let's Encrypt certificate, the packages and the CAs.

MQTT broker login:
  Username: __MQTT_USER__
  Password: see credentials.txt next to this file.

Everything else this install produced (client CA, MQTT CA, Let's Encrypt
server certificate, nginx, mosquitto, plp-admin) is already wired up
automatically, including certificate auto-renewal — no further
manual steps needed beyond this certificate import and the licence token.
