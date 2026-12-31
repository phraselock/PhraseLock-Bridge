# Files on the server

What the installers leave behind, and how they work. Installation, update and removal: [README](../README.md).

## What ends up on the target system

Not the installer package's own layout — these are the files and
symlinks that matter, left behind by each `install.sh` on the machine it was run
on. Where an entry has a `→`, that file is not real content of its own —
it's a pointer, reusing the one real file it points to, so the same
certificate/key never has to exist twice.

**PLPServer** — the customer device (e.g. Raspberry Pi):

```
/opt/phraselock/
├── README.txt
├── credentials.txt
├── uninstall-PLPServer.sh           (removes everything, see "Uninstall" in the README)
├── uninstall-plp-admin.sh           (removes only plp-admin)
├── restart-mosquitto.sh             (run by plp-mosquitto-restart.path when plp-admin asks for it)
├── pki-scripts/
│   ├── clients-api/                 (client certs only — see "Certificate flow" in the README)
│   │   ├── pki.conf.txt, common.sh, make_ca.sh, make_intermediate.sh, make_server.sh, make_client.sh
│   │   ├── CA/
│   │   │   ├── root.<dname>.key     (password-protected; copy it away, then delete it here)
│   │   │   ├── root.<dname>.pem
│   │   │   ├── ca.intermediate.<dname>.key
│   │   │   ├── ca.intermediate.<dname>.pem   (intermediate + root)
│   │   │   └── ca.intermediate.<dname>.srl
│   │   └── <dname>/
│   │       ├── <dname>.p12         (bootstrap client cert for PC/Mac import; readable for plp-admin, download on its page Setup)
│   │       ├── <dname>.pem
│   │       └── <dname>.key
│   └── clients-mqtt/
│       ├── pki.conf.txt, common.sh, make_ca.sh, make_intermediate.sh, make_client.sh
│       ├── CA/                      (same structure, names …mqtt_8883…)
│       └── mqtt_8883/               (certificate of plp-admin for the broker)
│           └── mqtt_8883.crt, mqtt_8883.key, mqtt_8883.pkcs8.key
└── admin/                           (plp-admin, installed by its own installer — see the plp-admin repo)
    ├── plp-admin-X.Y.Z.jar
    ├── plp-admin.jar → plp-admin-X.Y.Z.jar
    ├── application.properties, mqtt.properties, keepass.properties
    ├── admin-setup.txt              (summary with the admin token; root and plp-admin only, page Setup shows it without the token)
    ├── plp-admin.service
    ├── phraselock.db                (all data of plp-admin)
    ├── keepass-phraselock.kdbx      (demo database, only if chosen)
    ├── certs/
    │   ├── mqtt_8883.crt → /opt/phraselock/pki-scripts/clients-mqtt/mqtt_8883/mqtt_8883.crt
    │   ├── mqtt_8883.key → /opt/phraselock/pki-scripts/clients-mqtt/mqtt_8883/mqtt_8883.key
    │   ├── mqtt_8883.pkcs8.key → /opt/phraselock/pki-scripts/clients-mqtt/mqtt_8883/mqtt_8883.pkcs8.key
    │   └── mqtt.crl.pem             (revocation list, written by plp-admin)
    └── certs/CA/service/
        ├── ca.intermediate.<dname>.pem → /opt/phraselock/pki-scripts/clients-api/CA/ca.intermediate.<dname>.pem
        ├── ca.intermediate.mqtt_8883.key → /opt/phraselock/pki-scripts/clients-mqtt/CA/ca.intermediate.mqtt_8883.key
        └── ca.intermediate.mqtt_8883.pem → /opt/phraselock/pki-scripts/clients-mqtt/CA/ca.intermediate.mqtt_8883.pem

/etc/letsencrypt/                    (managed by certbot — the actual server certificate)
├── live/<dname>/{fullchain,privkey,cert,chain}.pem
├── renewal/<dname>.conf
└── renewal-hooks/deploy/
    ├── 01-reload-nginx.sh           (reload only — nginx reads the live/ symlinks directly)
    └── 02-reload-mosquitto.sh       (copies fullchain/privkey — mosquitto can't read live/ in place)

/opt/certbot/                        (certbot's own venv — pip install, not apt/snap)
/var/www/certbot/                    (ACME HTTP-01 challenge webroot)
/etc/systemd/system/certbot-renew.{service,timer}

/etc/nginx/
├── certs/
│   ├── server.crt → /etc/letsencrypt/live/<dname>/fullchain.pem
│   ├── server.key → /etc/letsencrypt/live/<dname>/privkey.pem
│   └── ca.client.pem → /opt/phraselock/pki-scripts/clients-api/CA/ca.intermediate.<dname>.pem
├── sites-available/
│   ├── phraselock_80.conf           (ACME HTTP-01 challenge vhost)
│   ├── phraselock.conf              (mTLS API reverse proxy)
│   └── silent-drop.conf             (catch-all: drops unmatched traffic)
├── sites-enabled/
│   ├── phraselock_80.conf → /etc/nginx/sites-available/phraselock_80.conf
│   ├── phraselock.conf → /etc/nginx/sites-available/phraselock.conf
│   └── silent-drop.conf → /etc/nginx/sites-available/silent-drop.conf
├── conf.d/phraselock-hash-bucket.conf   (allows long domain names)
└── phraselock.d/                    (drop-in location blocks — written by the plp-admin installer)
    ├── plp-admin.conf               (/admin/)
    └── plp-webauthn.conf            (/webauthn/, only with the FIDO2 login)

/etc/mosquitto/
├── mosquitto_8883.conf
├── mosquitto.conf → mosquitto_8883.conf
├── conf_8883.d/ssl.conf             (its crlfile: /opt/phraselock/admin/certs/mqtt.crl.pem, written by plp-admin)
├── certs/
│   ├── fullchain.pem, privkey.pem   (own copy — mosquitto can't read /etc/letsencrypt in place)
│   ├── server.crt → fullchain.pem
│   └── server.key → privkey.pem
├── client-ca.8883.d/
│   ├── add-client-ca.sh
│   └── <hash>.0 → /opt/phraselock/pki-scripts/clients-mqtt/CA/ca.intermediate.mqtt_8883.pem
└── .passwd_8883

/etc/systemd/system/plp-admin.service → /opt/phraselock/admin/plp-admin.service
/etc/systemd/system/plp-mosquitto-restart.{path,service}   (written by the plp-admin installer)

/var/log/plp-admin.log
/var/log/mosquitto/mosquitto_8883.log
```

Note what's *not* here: an `/etc/nginx/certs/<dname>.crt`-style self-signed server certificate. `pki-scripts/clients-api/` still ships `make_server.sh` (for a fully self-signed, no-public-DNS fallback), but `install.sh` no longer calls it; nginx's and mosquitto's `server.crt`/`server.key` come exclusively from Let's Encrypt now.

**PLPProxyServer** — the central proxy (only needed without a fixed IP):

```
/opt/phraselock/pki-scripts-proxy/server/
├── pki.conf.txt, common.sh, make_ca.sh, make_server.sh, make_client_frp.sh
├── CA/
│   ├── ca.<dname>.key
│   ├── ca.<dname>.pem
│   ├── ca.<dname>.pkcs8.key
│   └── ca.<dname>.srl
├── server/
│   ├── <dname>.crt
│   ├── <dname>.key
│   └── <dname>.key.world-readable   (copy, because frps runs as "nobody")
└── <client-name>.FRP/
    ├── <client-name>.crt            (issued for the one PLPProxyClient)
    └── <client-name>.key

/etc/frp/
├── frps.toml
├── frps.service
├── README.txt
├── credentials.txt                  (auth.token)
└── certs/
    ├── server.crt → /opt/phraselock/pki-scripts-proxy/server/server/<dname>.crt
    ├── server.key → /opt/phraselock/pki-scripts-proxy/server/server/<dname>.key.world-readable
    └── ca.crt → /opt/phraselock/pki-scripts-proxy/server/CA/ca.<dname>.pem

/etc/nginx/nginx.conf                # stream{} forward only — replaces the stock file
/etc/systemd/system/frps.service → /etc/frp/frps.service
/opt/phraselock/uninstall-PLPProxyServer.sh
/usr/local/bin/frps
/var/log/frps.log
```

**PLPProxyClient** — the customer device, alongside `PLPServer` (only
needed without a fixed IP):

```
/etc/frp/
├── frpc.toml
├── frpc.service
├── README.txt
└── certs/
    ├── client.crt                   # from PLPProxyServer's <client-name>.crt
    ├── client.key                   # from PLPProxyServer's <client-name>.key
    └── ca.crt                       # from PLPProxyServer's ca.<dname>.pem

/etc/systemd/system/frpc.service → /etc/frp/frpc.service
/opt/phraselock/uninstall-PLPProxyClient.sh
/usr/local/bin/frpc
/var/log/frpc.log
```

## How plp-admin gets installed

plp-admin has its own installer. PLPServer runs it as the last step, so a customer sees one installation, not two:

```mermaid
flowchart TD
    B["bootstrap install.sh (repo root)"] -->|downloads latest release tarball| P["PLPServer/install.sh"]
    P --> I["1. CA, Let's Encrypt, nginx, mosquitto,<br/>MQTT login"]
    I -->|"2. asks GitHub for the latest<br/>plp-admin release, fetches its<br/>install.sh from that release tag"| A["plp-admin install.sh"]
    P -.->|"passes the MQTT URL, user and<br/>password as dialog defaults"| A
    A --> R["3. Java 21, user 'phraselock', JAR from the release,<br/>CA key links, config files, nginx /admin/ block,<br/>systemd unit 'plp-admin'"]
```

1. PLPServer sets up everything the service sits on: CAs, certificates, nginx, mosquitto, and the MQTT login.
2. At the end it looks up the latest [PhraseLock-Admin release](https://github.com/phraselock/PhraseLock-Admin/releases/latest),
   downloads `install.sh` from that **release tag** (not from `main`, so a later commit cannot change what a
   given PhraseLock-Bridge release installs) and runs it. The MQTT URL, user and password just created are passed
   as defaults (`PLP_ADMIN_MQTT_URL`, `PLP_ADMIN_MQTT_USER`, `PLP_ADMIN_MQTT_PASS`).
3. The plp-admin installer asks its own questions (port, KeePass, MQTT, ...; the MQTT dialogs
   come pre-filled), installs Java 21 and the service user, downloads the JAR from the same release, links the CA
   keys from `pki-scripts` into `certs/CA/service`, writes the configuration, adds the `/admin/` block to nginx and
   starts the `plp-admin` service. An older `plp-custom`/`plp-backend` service is stopped and disabled after asking;
   nothing is deleted.
4. plp-admin writes the revocation list with the blocked devices when it starts. PLPServer then adds it to Mosquitto (`crlfile`) and
   restarts it: not earlier, because Mosquitto does not start without the file.
5. nginx then forwards `/api/…` (`phraselock.conf`) and `/admin/` (`plp-admin.conf`) to plp-admin on port 7070.

After the installation everything continues in the browser: the installer ends with a link that signs in with the admin token, also kept in
`/opt/phraselock/credentials.txt`. The page `https://<your domain>/admin/setup` shows what is still to be done and
offers the client certificate (`.p12`) for download. Only the root keys have to be copied and deleted on the server.
`/admin/` needs no client certificate at first, only the login. The check is in `/etc/nginx/phraselock.d/plp-admin.conf`, commented out; activate
it after the certificate is imported, see the README of plp-admin.

plp-admin can also be installed or updated on its own with the one-liner in the
[PhraseLock-Admin README](https://github.com/phraselock/PhraseLock-Admin#quick-start). The code for step 2
is the "plp-admin" block near the end of `PLPServer/install.sh`.

## Common conventions across all three installers

- **Idempotent**: re-running `install.sh` reuses what already exists (CA,
  certificates, passwords) instead of regenerating it, and only asks again
  for values that are genuinely missing.
- **PKI persisted outside `/tmp`**: the installer package is extracted into
  a staging directory, but generated keys/certificates are copied to a
  permanent location (`/opt/phraselock/...`) on first run, since `/tmp` can
  be cleared on reboot.
- **`README.txt` + `credentials.txt`**: every installer leaves a
  `README.txt` (safe to read/share — explains what was set up and what
  manual step, if any, remains) and, where secrets are involved, a
  separate `credentials.txt` (root-only, `chmod 600`) next to it. Both are
  regenerated at the end of a successful run with the actual resolved
  values, not placeholders.
- **Cancel/Esc-safe prompts**: every `whiptail` input is guarded so
  cancelling an interactive prompt aborts with a clear message instead of
  silently exiting.
