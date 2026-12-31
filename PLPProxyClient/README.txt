PLPProxyClient — Setup Instructions
====================================

This installer connects this device to a PLPProxyServer via an frp tunnel.
Install PLPProxyServer first. Before running install.sh here, three files
from the proxy server must be placed into the certs-in/ folder next to
install.sh. This step is NOT automated — it requires access to the proxy
server and a transport method you trust.

Run install.sh from the unpacked package. The one-line installation with
curl does not work for PLPProxyClient, because certs-in/ is still empty then.

Your own device needs no open ports, but it must be able to reach port 7000
of the public server.

The installer needs wget. If it is missing: sudo apt install -y wget

Step 1 — Copy exactly these three files onto THIS device, into certs-in/.
  The PLPProxyServer installation has already created them:

    <name>.FRP/<name>.crt             ->  certs-in/<name>.crt
    <name>.FRP/<name>.key             ->  certs-in/<name>.key
    CA/ca.<proxy-server-address>.pem  ->  certs-in/ca.<proxy-server-address>.pem

  They are on the proxy server under /opt/phraselock/pki-scripts-proxy/server/.
  <name> is the client name entered during that installation.

Step 2 — Choose a transport method you trust for this copy (e.g. scp over
  SSH, a USB stick, an already-secure channel). This is not automated on
  purpose: whoever controls this transport step controls the resulting
  trust relationship.

  Easiest: run the ready-made scp commands shown at the end of the
  PLPProxyServer installation (also in its README.txt) — they already have
  the right paths filled in. Works the same on Mac, Linux and Windows:
  Windows 10/11 ships scp.exe out of the box (in PowerShell, use "scp.exe"
  explicitly — plain "scp" may be aliased to something else).

    - ca.<...>.pem is a public certificate — no secret, but it must not be
      swapped for a different one in transit, or this device would end up
      trusting the wrong proxy server.
    - <name>.key is a PRIVATE KEY — this one genuinely is a secret and
      must not be exposed to anyone else during transport.

Step 3 — Once all three files are in certs-in/, run:

    sudo bash install.sh

  As root leave out "sudo". It will ask for the proxy server's address and its
  auth.token (on the proxy server in /etc/frp/credentials.txt), then set up and
  start frpc.

Update: unpack the new package, put the same three files into its certs-in/
  and run install.sh again.

A new certificate, for example for a replacement device — on the proxy server,
as root:

    cd /opt/phraselock/pki-scripts-proxy/server
    ./make_client_frp.sh <a-new-name>

  Then continue with step 1 and the new name.
