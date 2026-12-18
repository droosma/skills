---
name: unifi-readonly
description: >
  Read the UniFi network setup (devices, clients, networks/VLANs, Wi-Fi, firewall
  policies and zones, port profiles, routes, port forwards, site settings) through
  the local UniFi Network API with a View Only admin account. Sends GET requests
  only and redacts secret fields (Wi-Fi passphrases, RADIUS/VPN secrets, PPSKs).
  Use when the user asks about their UniFi network, home network, VLANs, Wi-Fi,
  firewall, switch ports, connected clients, or says "unifi". Also covers the
  one-time setup of the View Only account and credentials.
---

# UniFi read-only access

Read the UniFi configuration with `unifi.ps1`.
The script is next to this SKILL.md. Resolve its path relative to the skill directory.

## Rules

- Send GET requests only. Do not send POST, PUT, or DELETE.
- Do not change the UniFi configuration. Tell the user what to change in the UniFi UI instead.
- Do not print or log `UNIFI_PASS`. Read it only through the script.
- Keep the redaction. Do not add raw secret values to reports or files.
- Treat client names, MAC addresses, and IP addresses as private data. Do not send them to external services.

## Setup (once per machine)

Do these steps only if the env vars are missing. The user must do them.

1. In the UniFi UI, open Settings → Admins & Users → Create New.
2. Select "Restrict to local access only".
3. Set Network permission to "View Only". Set all other apps to "None".
4. In a separate PowerShell window (not through the agent), set user env vars:

   ```powershell
   [Environment]::SetEnvironmentVariable('UNIFI_HOST','<console-ip>','User')
   [Environment]::SetEnvironmentVariable('UNIFI_USER','<username>','User')
   $p = Read-Host 'UniFi password' -MaskInput
   [Environment]::SetEnvironmentVariable('UNIFI_PASS',$p,'User')
   ```

5. Restart the agent session so it inherits the env vars.

The View Only role makes the console reject writes on the server side.

## Procedure

1. Run the probe. It checks login and prints console type, version, sites, and devices:

   ```powershell
   pwsh -NoProfile -File <skill-dir>/unifi.ps1
   ```

2. Read the endpoints you need. Give paths as one comma-separated string:

   ```powershell
   pwsh -NoProfile -File <skill-dir>/unifi.ps1 -Path "api/s/default/rest/networkconf,api/s/default/rest/wlanconf"
   ```

   Give all paths in one run. Each run logs in once. Many runs in a short time trigger the login rate limit.
   Output is JSON per path, after a `### <path>` header. Responses can be large (about 1 MB for all paths).
   Save large output to a file. Then filter it. Do not dump it into the context.

3. If login fails, check: env vars set, session restarted, machine on the LAN or VPN, account not locked.
   The script retries on HTTP 429 (login rate limit).

## Endpoints

Paths are relative to the Network base URL. The script adds `/proxy/network` on UniFi OS consoles.
Replace `default` with the site name from the probe when there is more than one site.
Verified on a UDM Pro with Network 11.1.61.

| Path | Content |
|---|---|
| `api/self/sites` | Sites |
| `api/s/default/stat/sysinfo` | Version, hostname |
| `api/s/default/stat/device` | Devices, port tables, uplinks, firmware |
| `api/s/default/stat/sta` | Active clients |
| `api/s/default/rest/user` | Known clients, fixed IPs, names |
| `api/s/default/rest/networkconf` | Networks, VLANs, DHCP, WAN, VPN |
| `api/s/default/rest/wlanconf` | Wi-Fi networks |
| `api/s/default/rest/portconf` | Switch port profiles |
| `api/s/default/rest/routing` | Static routes |
| `api/s/default/rest/portforward` | Port forwards |
| `api/s/default/rest/firewallgroup` | Firewall address and port groups |
| `api/s/default/get/setting` | Site settings (one object per `key`) |
| `v2/api/site/default/firewall-policies` | Zone-based firewall policies |
| `v2/api/site/default/firewall/zone` | Firewall zones |

## Self-test

Run `pwsh -NoProfile -File <skill-dir>/unifi.ps1 -SelfTest` after you change the redaction pattern.
