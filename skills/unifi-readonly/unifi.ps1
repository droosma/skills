<#
.SYNOPSIS
    Read-only UniFi Network API client. Logs in with a View Only local admin and sends GET requests only.
.DESCRIPTION
    Credentials come from env vars UNIFI_HOST, UNIFI_USER, UNIFI_PASS.
    With no -Path: prints console type, Network version, and a device summary.
    With -Path: prints the JSON response of each path, with secret fields redacted.
    Paths are relative to the Network base URL, for example:
      api/s/default/rest/networkconf
      v2/api/site/default/firewall-policies
.EXAMPLE
    pwsh -NoProfile -File unifi.ps1
    pwsh -NoProfile -File unifi.ps1 -Path "api/s/default/rest/networkconf,api/s/default/rest/wlanconf"
#>
param(
    [string[]]$Path,
    [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
# pwsh -File passes a list as one string ("a,b" or "'a','b'"): split it into paths.
$Path = $Path -split ',' | ForEach-Object { $_.Trim(" '`"") } | Where-Object { $_ }

# Secret-bearing fields: UniFi prefixes most secrets with x_ (x_passphrase, x_shared_secret, ...).
$SecretPattern = '^x_|passw|passphrase|secret|preshared|psk'

function Remove-Secrets($o) {
    if ($o -is [System.Collections.IList]) { foreach ($i in $o) { Remove-Secrets $i }; return }
    if ($o -isnot [pscustomobject]) { return }
    foreach ($p in @($o.PSObject.Properties)) {
        if ($p.Name -match $SecretPattern) { $p.Value = '<redacted>' } else { Remove-Secrets $p.Value }
    }
}

if ($SelfTest) {
    $t = '{"name":"w","x_passphrase":"s1","nested":[{"radius_secret":"s2","ok":1}],"private_preshared_keys":[{"password":"s3"}]}' | ConvertFrom-Json
    Remove-Secrets $t
    $json = $t | ConvertTo-Json -Depth 10 -Compress
    if ($json -match 's1|s2|s3' -or $json -notmatch '"ok":1') { throw "SelfTest failed: $json" }
    'SelfTest OK'; return
}

foreach ($n in 'UNIFI_HOST', 'UNIFI_USER', 'UNIFI_PASS') {
    if (-not [Environment]::GetEnvironmentVariable($n)) { throw "Env var $n is not set. See SKILL.md setup." }
}
$h = $env:UNIFI_HOST
$body = @{ username = $env:UNIFI_USER; password = $env:UNIFI_PASS } | ConvertTo-Json

# UniFi OS console (443, /proxy/network prefix) first, then the self-hosted Network Application (8443).
$targets = @(
    @{ name = 'UniFi OS';    login = "https://$h/api/auth/login";    base = "https://$h/proxy/network" }
    @{ name = 'self-hosted'; login = "https://${h}:8443/api/login";  base = "https://${h}:8443" }
)
$s = $null; $base = $null
foreach ($t in $targets) {
    for ($try = 1; $try -le 3; $try++) {
        try {
            Invoke-RestMethod -Uri $t.login -Method Post -Body $body -ContentType 'application/json' `
                -SkipCertificateCheck -SessionVariable s -TimeoutSec 10 | Out-Null
            $base = $t.base; break
        } catch {
            # UniFi OS rate-limits logins: back off on 429, give up on this target for other errors.
            if ($_.Exception.Response.StatusCode.value__ -eq 429 -and $try -lt 3) { Start-Sleep -Seconds (5 * $try); continue }
            Write-Warning "login failed ($($t.name)): $($_.Exception.Message)"; break
        }
    }
    if ($base) { $kind = $t.name; break }
}
if (-not $base) { throw 'Login failed on all targets. Check UNIFI_HOST, credentials, and network reachability.' }

function Get-Unifi([string]$p) {
    $r = Invoke-RestMethod -Uri "$base/$($p.TrimStart('/'))" -Method Get -WebSession $s -SkipCertificateCheck -TimeoutSec 30
    Remove-Secrets $r
    $r
}

if (-not $Path) {
    $sys = (Get-Unifi 'api/s/default/stat/sysinfo').data[0]
    "console: $kind  host: $($sys.hostname)  network version: $($sys.version)"
    $sites = (Get-Unifi 'api/self/sites').data
    "sites: " + (($sites | ForEach-Object { "$($_.name) ($($_.desc))" }) -join ', ')
    $dev = (Get-Unifi 'api/s/default/stat/device').data
    "devices: $($dev.Count)"
    $dev | Select-Object name, model, type, ip, version, state | Format-Table -AutoSize | Out-String -Width 200
    return
}

foreach ($p in $Path) {
    try {
        $r = Get-Unifi $p
        "### $p"
        $r | ConvertTo-Json -Depth 20
    } catch {
        Write-Warning "GET $p failed: $($_.Exception.Message)"
    }
    Start-Sleep -Milliseconds 300
}
