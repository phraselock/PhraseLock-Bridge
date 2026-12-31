# PhraseLock-Bridge

Installers for your own PhraseLock server. It connects the PhraseLock app on your smartphone with PhraseLockPort on your computer, and it is required if you want to use KeePass as the source of your credentials. The installers ask a few questions, no configuration files have to be edited.

All documentation, with search: [docs.phraselock.com](https://docs.phraselock.com)

## What you need

- A server with **Debian 13** or the current **Raspberry Pi OS** (64-bit), as root or with sudo, and no other web server on it. 
_Other Debian-based distributions (such as Ubuntu LTS) may also work, but have not yet been tested._
- A **domain name** with an A record that points to the server, no AAAA record (IPv6)
- TCP ports **80, 443 and 8883** reachable from the internet
- Outgoing HTTPS: the server asks `phraselock.net` whether the pairing data of a device is valid
- A computer and a smartphone, software: [phraselock.com/download](https://phraselock.com/download)

No fixed public IP? See [below](#no-fixed-public-ip) first.

Checklist with test commands and the questions of the installer: [Prerequisites](docs/prerequisites.md).

## Quick start

**1. Install the server**

```bash
curl -sSL https://raw.githubusercontent.com/phraselock/PhraseLock-Bridge/main/install.sh | bash -s PLPServer
```

At the end the installer shows a link. Open it in your browser: the page **Setup** shows what is still to be done.

**2. Request the licence token** on the page **Licence**. Without it no device gets a certificate. Copy the three lines shown to **Configuration → Application**, save, and restart plp-admin on the page **Setup**.

The token identifies your server and is free of charge; the page **Licence** shows how many PCs it covers and until when it is valid. In addition, using your own server requires a Personal or Business licence for PhraseLockPort, see the [FAQ](https://phraselock.com/faq).

**3. Import the client certificate.** Download the `.p12` file on the page **Setup** and import it on the computer:

- Windows: store location **Local Machine**, not "Current User"
- Mac: keychain **login**, not "System"

In any other place PhraseLockPort does not find it, and there is no clear error message.

**4. Connect the computer.** Install PhraseLockPort. In its setup enter the data of your own server: your domain, port `8883`, and the MQTT user name and password from `/opt/phraselock/credentials.txt`.

**5. Pair the smartphone.** Scan the QR code in PhraseLockPort with the app. The app has a step-by-step help with pictures.

**6. Put the root keys in a safe place**, then delete them on the server, see `/opt/phraselock/README.txt`.

## No fixed public IP

You also need a small server with a public IP. The domain points to **that** server. The public server needs incoming TCP ports **80, 443, 8883 and 7000** (tunnel). Your own device needs no open ports, but it must be able to reach port 7000 of the public server.

Keep this order, the certificate for your domain is requested through the tunnel:

1. **PLPProxyServer** on the public server:

   ```bash
   curl -sSL https://raw.githubusercontent.com/phraselock/PhraseLock-Bridge/main/install.sh | bash -s PLPProxyServer
   ```

2. **PLPProxyClient** on your own device. Download its package from the [latest release](https://github.com/phraselock/PhraseLock-Bridge/releases/latest) and unpack it. Copy the three files named at the end of step 1 into `PLPProxyClient/certs-in/`, then:

   ```bash
   cd PLPProxyClient && sudo bash install.sh
   ```

   It asks for the address of the public server and the `auth.token`, which is in `/etc/frp/credentials.txt` there.

3. **PLPServer** on your own device, see [Quick start](#quick-start).

Both proxy installers need `wget`. If it is missing, install it first: `sudo apt install -y wget`.

## Update

Run the command of the installation again. Certificates, passwords and data are kept, your answers are offered again.

PLPProxyClient: download the new package and put the three certificate files into `certs-in/` again, as for the installation.

Servers installed with v0.4.0 or earlier need this update before they can request a licence token: PhraseLock checks the domain at `/api/mqtt/v1/validate/domain`, and these servers answer there with 403. Instead of the update you can copy the `location` for this address from [phraselock.conf](PLPServer/etc/nginx/sites-available/phraselock.conf).

## Uninstall

```bash
bash /opt/phraselock/uninstall-PLPServer.sh
```

It asks whether to remove PLPServer. After that:

| What | Is it removed? |
|---|---|
| Configuration of nginx and mosquitto | always |
| plp-admin with **all its data** (users, passkeys, issued SmartCard certificates) | asked |
| Let's Encrypt certificate and certbot | asked; keep it if you install again with the same domain |
| Packages nginx and mosquitto | asked |
| The CAs in `/opt/phraselock/pki-scripts` | asked; without them **every** certificate issued so far is worthless |
| `README.txt` and `credentials.txt` in `/opt/phraselock` | as soon as plp-admin and the CAs are removed |
| Java, the system user `phraselock`, the log `/var/log/plp-admin.log` | no |

The proxy components have their own scripts, they also ask first:

```bash
bash /opt/phraselock/uninstall-PLPProxyServer.sh
```

```bash
bash /opt/phraselock/uninstall-PLPProxyClient.sh
```

If the file is not there (installed with v1.0.2 or earlier), download it first. For the proxy components replace `PLPServer` in both commands:

```bash
curl -fsSL https://raw.githubusercontent.com/phraselock/PhraseLock-Bridge/main/PLPServer/uninstall.sh -o uninstall-PLPServer.sh
```

```bash
bash uninstall-PLPServer.sh
```

## Architecture

The server runs on hardware you control. Smartphone and computer encrypt their messages end-to-end, the server passes them on.

```mermaid
flowchart TD
    PC["PC / Mac"] -->|":443 certificate, mTLS<br/>:8883 messages, mTLS"| PS["PLPServer<br/>(your server)"]
    Phone["Smartphone<br/>(iOS / Android)"] -->|":443 certificate, TLS<br/>:8883 messages, mTLS"| PS
    PS -.->|"licence token, check of the pairing"| PL["phraselock.net"]

    style PS fill:#dbeafe,stroke:#2563eb,stroke-width:2px
```

`phraselock.net` is asked in two cases: when you request the licence token (organisation, email, domain), and when a device requests a certificate (device ID and pairing code). Credentials are never sent there.

Without a fixed public IP, a small public server forwards the connections through a tunnel. It does not decrypt them:

```mermaid
flowchart TD
    PC["PC / Mac"] -->|":443, :8883"| VPS["PLPProxyServer<br/>(public IP)"]
    Phone["Smartphone<br/>(iOS / Android)"] -->|":443, :8883"| VPS
    VPS -->|"tunnel, opened by PLPProxyClient"| PPC

    subgraph YD["your own device"]
        PPC["PLPProxyClient"] --> PS["PLPServer"]
    end

    style VPS fill:#fef3c7,stroke:#d97706,stroke-width:2px
    style YD fill:#dbeafe,stroke:#2563eb,stroke-width:2px
```

A DynDNS name with port forwarding on your router works without the proxy.

## Components

| Component | Runs on | Consists of |
|---|---|---|
| **PLPServer** | your server | nginx (443, and 80 for Let's Encrypt), Mosquitto (8883), [plp-admin](https://github.com/phraselock/PhraseLock-Admin) (device API and admin UI, behind nginx), certbot |
| **PLPProxyServer** | a server with a public IP | frps (tunnel, port 7000), nginx (forwards 80, 443 and 8883) |
| **PLPProxyClient** | next to PLPServer | frpc (opens the tunnel) |

- plp-admin has its own installer, PLPServer runs it as the last step.
- A proxy serves exactly one PLPServer. This is intended.
- **Moving the proxy to new hardware:** its CA can be taken along, so the existing client certificate stays valid. The steps are in `/etc/frp/README.txt`.

## Protecting the admin UI

After the installation `/admin/` is reachable from the internet and needs only the login, so that the setup works in every browser. When the client certificate is imported, let nginx refuse browsers without it: see [Login to the admin UI](https://github.com/phraselock/PhraseLock-Admin#login-to-the-admin-ui).

## Certificate flow between installers

The certificate of the server comes from Let's Encrypt, because clients (notably iOS 26 and later) reject self-signed server certificates. For everything else the installers create three separate CAs, a certificate of one is worth nothing for another:

| CA | Directory | Signs |
|---|---|---|
| API client CA | `PLPServer/pki-scripts/clients-api` | the bootstrap `.p12` |
| MQTT client CA | `PLPServer/pki-scripts/clients-mqtt` | client certs for mosquitto's `:8883` mTLS: plp-admin's own, and those it issues dynamically to phones and PCs |
| Proxy CA | `PLPProxyServer/pki-scripts/server` | frp client certs, **and** the frps↔frpc tunnel's own server cert (an internal, infra-only TLS session between your own machines — never seen by an end-user device, so no public CA is needed here) |

Who signs and checks what, how long it is valid, how to renew and revoke: [certificates.md](https://github.com/phraselock/PhraseLock-Admin/blob/main/docs/certificates.md).

## More

- [Files on the server, installation of plp-admin](docs/server-files.md)
- [Scripts of the CAs](PLPServer/pki-scripts): short, they only call `openssl`
