# Prerequisites for the installation

Complete parts 1 to 3 **before** you install the PhraseLock server. To print or pass on: PDF in [English](PhraseLock_Prerequisites_EN.pdf) and [German](PhraseLock_Prerequisites_DE.pdf).

## 1. Your server

- **A server with a fresh Debian 13**, at a provider of your choice (rented server or cloud, for example Azure) or your own. 2 CPUs and 2 GB of memory are enough. A Raspberry Pi with the current Raspberry Pi OS (64-bit) works too. No other web server on it.
- **Access by SSH**, as root or as a user with sudo rights.
- **A fixed public IPv4 address** that stays the same after a stop or restart. With cloud providers this is often a setting ("static"). If you have none, see [No fixed public IP](../README.md#no-fixed-public-ip).
- **Open ports:** allow incoming TCP **22, 80, 443** and **8883**. Many providers have a firewall of their own in front of the server (in Azure: network security group). Ports 80, 443 and 8883 must be open to the whole internet, port 22 only to you, if you like.
- **A domain name of your own** for this server, for example `plp.example.com`, with an **A record** that points to the public IP address. Do not create an AAAA record (IPv6) for it.

## 2. Your computer and your phone

- **Windows PC or Mac with administrator rights.** You will install software and import a certificate.
- **A terminal.** Windows: WSL2, run `wsl --install` in PowerShell as administrator, then restart the PC. Mac: the app Terminal.
- **iPhone or Android phone** with the PhraseLock app. The links to the app and to the software for the computer are on [phraselock.com/download](https://phraselock.com/download).
- **The network you use** must allow outgoing connections to ports 22, 443 and 8883. Company networks often block 22 and 8883; a hotspot of your phone helps.

## 3. Test it: these commands must work

In the terminal of your computer. The first one shows the public IP address of your server, the second one signs you in:

```bash
ping -c 1 plp.example.com
```

```bash
ssh <user>@plp.example.com
```

On the server. The first one shows `trixie`, the second one `root`. The third one installs curl if it is missing. If you sign in as root, leave out `sudo`:

```bash
grep CODENAME /etc/os-release
```

```bash
sudo whoami
```

```bash
sudo apt update && sudo apt install -y curl
```

## 4. Have ready for the installation

| The installer asks for | Your answer |
|---|---|
| Domain name of the server | The name from part 1, without `https://` |
| E-mail address | For your Let's Encrypt certificate account |
| Name of your company | Appears in the certificates and cannot be changed later |
| Password for the root keys | New password. **Keep it**, it is not stored on the server |
| Password for the client certificate (`.p12`) | New password. You need it for the import on the computer |
| MQTT user name and password | Keep the suggested name, choose a new password |
| Everything else | Press Enter, the suggested values are right |

Make the terminal window as large as possible. Everything in parts 1 to 3 works? Then start with the [Quick start](../README.md#quick-start).
