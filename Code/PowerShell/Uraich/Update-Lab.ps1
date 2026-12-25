<#
=====================================================================
 Update-Lab  (alias: uraich)   Gaelic "uraich": refresh, renew
 Author  : Daniel J. Benoit (github.com/PantheonOfTech)
 License : MIT - see LICENSE in the repo root

 Patches the lab from one Windows workstation:
   1. Local pass first: winget (all apps) + Windows Update through
      PSWindowsUpdate (drivers excluded, never reboots).
   2. Then Code/Bash/uraich.sh on every Linux host in the roster, over
      SSH, in parallel, fully non-interactive, one log per host.

 Usage   : . .\Update-Lab.ps1          (or dot-source it from the profile)
           uraich                      local pass + every non-skipped host
           uraich -Only hv01,dns01     just these hosts (no local pass)
           uraich -SkipLocal           Linux hosts only
           uraich -WhatIf              show what would run, change nothing
           uraich -Deploy              one-time: install uraich.sh + sudoers
                                       rule on each host (asks for sudo)
 Roster  : uraich.hosts.csv next to this file (gitignored).
           Start from uraich.hosts.example.csv.
 Needs   : an SSH key trusted on each host; PSWindowsUpdate for the
           Windows Update step (Install-Module PSWindowsUpdate -Scope CurrentUser)

 Changelog
   v1.1.0  Local pass (winget + PSWindowsUpdate) before the Linux fan-out; -SkipLocal
   v1.0.0  Initial
 Keep this file pure ASCII: Windows PowerShell 5.1 misreads UTF-8 without BOM.
=====================================================================
#>
# Colored status lines are the UI here.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '')]
param()

function Get-UraichTarget {
    <#
    .SYNOPSIS
        Reads the uraich roster and returns each host with the remote command to run.
    .DESCRIPTION
        Roster columns: Name, Ip, User, Nix, Skip.
          Nix  = 1  -> uraich comes from the NixOS system profile, not /usr/local/sbin
          Skip = text -> host is listed with that reason and never touched
        Root logins run uraich directly; anyone else goes through sudo -n, which only
        works with the NOPASSWD rule that -Deploy installs.
    .PARAMETER Path
        Roster CSV.
    .PARAMETER Only
        Limit to these host names.
    .EXAMPLE
        Get-UraichTarget -Path .\uraich.hosts.csv -Only hv01
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Path,
        [string[]]$Only
    )
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Roster not found: $Path (copy uraich.hosts.example.csv to uraich.hosts.csv and edit it)"
    }
    Import-Csv -LiteralPath $Path | Where-Object { -not $Only -or $_.Name -in $Only } | ForEach-Object {
        $bin = if ($_.Nix -eq '1') { '/run/current-system/sw/bin/uraich' } else { '/usr/local/sbin/uraich' }
        [pscustomobject]@{
            Name    = $_.Name
            Target  = '{0}@{1}' -f $_.User, $_.Ip
            User    = $_.User
            Nix     = ($_.Nix -eq '1')
            Skip    = $_.Skip
            Command = if ($_.User -eq 'root') { $bin } else { "sudo -n $bin" }
        }
    }
}

function Update-Lab {
    <#
    .SYNOPSIS
        Patches this workstation, then every Linux host in the roster, in parallel.
    .PARAMETER Only
        Limit the run to these roster names. Skips the local pass.
    .PARAMETER Deploy
        One-time setup per host: copies uraich.sh to /usr/local/sbin/uraich and, for
        non-root logins, adds a sudoers rule that allows only that file. Interactive.
    .PARAMETER SkipLocal
        Leave out the winget + Windows Update pass on this machine.
    .PARAMETER HostsFile
        Roster CSV. Default: uraich.hosts.csv next to this script.
    .PARAMETER Key
        SSH private key used for every host.
    .PARAMETER Script
        Path to uraich.sh (used by -Deploy).
    .PARAMETER LogRoot
        Each run writes its logs to a timestamped folder under here.
    .EXAMPLE
        uraich -WhatIf
    .EXAMPLE
        uraich -Only hv01,dns01
    .EXAMPLE
        uraich -Deploy -Only soc01
    .NOTES
        The run itself never prompts: ssh uses BatchMode, so a host that wants a
        password or a new host key fails fast instead of hanging. Run elevated for
        the Windows Update step. Alias: uraich
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [string[]]$Only,
        [switch]$Deploy,
        [switch]$SkipLocal,
        [string]$HostsFile = (Join-Path $PSScriptRoot 'uraich.hosts.csv'),
        [string]$Key       = (Join-Path $HOME '.ssh\id_ed25519'),
        [string]$Script    = (Join-Path $PSScriptRoot '..\..\Bash\uraich.sh'),
        [string]$LogRoot   = (Join-Path $HOME 'Logs\uraich')
    )

    $targets = @(Get-UraichTarget -Path $HostsFile -Only $Only)
    $ssh = @('-i', $Key, '-o', 'ConnectTimeout=8', '-o', 'StrictHostKeyChecking=accept-new')

    # ---- one-time deploy (sequential, interactive for sudo) -----------
    if ($Deploy) {
        $txt = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $Script)) -replace "`r`n", "`n"
        $tmp = Join-Path $env:TEMP 'uraich.tmp'
        [IO.File]::WriteAllText($tmp, $txt, (New-Object Text.UTF8Encoding $false))   # LF, no BOM

        foreach ($t in $targets) {
            if ($t.Skip) { Write-Host ('SKIP   {0,-12} {1}' -f $t.Name, $t.Skip) -ForegroundColor DarkYellow; continue }
            if ($t.Nix)  { Write-Host ('SKIP   {0,-12} NixOS: install uraich from the host config' -f $t.Name) -ForegroundColor DarkYellow; continue }
            if (-not $PSCmdlet.ShouldProcess($t.Target, 'Install /usr/local/sbin/uraich')) { continue }

            Write-Host "DEPLOY $($t.Name)" -ForegroundColor Cyan
            & scp @ssh $tmp "$($t.Target):uraich.tmp"
            if ($LASTEXITCODE) { Write-Warning "$($t.Name): scp failed"; continue }

            if ($t.User -eq 'root') {
                $remote = 'install -o root -g root -m 0755 ~/uraich.tmp /usr/local/sbin/uraich && rm -f ~/uraich.tmp'
            } else {
                # visudo -c checks the rule before it goes live; a broken sudoers file can lock out sudo.
                $rule   = "$($t.User) ALL=(root) NOPASSWD: /usr/local/sbin/uraich"
                $remote = 'sudo install -o root -g root -m 0755 ~/uraich.tmp /usr/local/sbin/uraich && rm -f ~/uraich.tmp' +
                          " && echo '$rule' > ~/uraich.sudoers && sudo visudo -cf ~/uraich.sudoers" +
                          ' && sudo install -o root -g root -m 0440 ~/uraich.sudoers /etc/sudoers.d/uraich && rm -f ~/uraich.sudoers'
            }
            & ssh -t @ssh $t.Target $remote
        }
        Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
        return
    }

    # ---- update run ---------------------------------------------------
    $logDir = Join-Path $LogRoot (Get-Date -Format 'yyyy-MM-dd_HHmm')
    if (-not $WhatIfPreference) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
    Write-Host "uraich start $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan

    # ---- local pass (sequential, before the fan-out) ------------------
    $localRow = $null
    if (-not $SkipLocal -and -not $Only -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'winget upgrade --all + Windows Update')) {
        $log = Join-Path $logDir "$env:COMPUTERNAME.log"
        $t0  = Get-Date
        $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        $status = 'OK'

        Write-Host 'LOCAL  winget upgrade --all' -ForegroundColor Cyan
        & winget upgrade --all --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 |
            ForEach-Object { "$_" } | Tee-Object -FilePath $log
        if ($LASTEXITCODE) { $status = "WINGET($LASTEXITCODE)" }

        if (-not $isAdmin) {
            Write-Warning 'Not elevated: Windows Update skipped (run uraich from an admin shell)'
            $status += ' WU-SKIPPED'
        } elseif (-not (Get-Module -ListAvailable PSWindowsUpdate)) {
            Write-Warning 'PSWindowsUpdate missing: Install-Module PSWindowsUpdate -Scope CurrentUser'
            $status += ' WU-NOMODULE'
        } else {
            Write-Host 'LOCAL  Windows Update (drivers excluded)' -ForegroundColor Cyan
            Import-Module PSWindowsUpdate
            Install-WindowsUpdate -MicrosoftUpdate -AcceptAll -IgnoreReboot -NotCategory 'Drivers' -Verbose 4>&1 2>&1 |
                Out-String -Stream | Tee-Object -FilePath $log -Append
        }

        $reboot = $false
        if (Get-Command Get-WURebootStatus -ErrorAction SilentlyContinue) {
            $reboot = [bool](Get-WURebootStatus -Silent)
        }
        $localRow = [pscustomobject]@{
            Host = $env:COMPUTERNAME; Status = $status; Reboot = $reboot
            Min  = [math]::Round(((Get-Date) - $t0).TotalMinutes, 1); Log = $log
        }
    }

    # ---- Linux fan-out (parallel jobs, BatchMode = never prompts) -----
    $jobs = foreach ($t in $targets) {
        if ($t.Skip) { Write-Host ('SKIP   {0,-12} {1}' -f $t.Name, $t.Skip) -ForegroundColor DarkYellow; continue }
        if (-not $PSCmdlet.ShouldProcess($t.Target, $t.Command)) { continue }

        $batch = $ssh + @('-o', 'BatchMode=yes')
        Start-Job -Name $t.Name -ScriptBlock {
            $t       = $using:t
            $sshArgs = $using:batch
            $log     = Join-Path $using:logDir "$($t.Name).log"
            $t0  = Get-Date
            & ssh @sshArgs $t.Target $t.Command 2>&1 | ForEach-Object { "$_" } | Out-File -FilePath $log -Encoding utf8
            $rc = $LASTEXITCODE
            [pscustomobject]@{
                Host   = $t.Name
                Status = switch ($rc) { 0 { 'OK' } 255 { 'UNREACHABLE' } default { "FAIL($rc)" } }
                Reboot = [bool](Select-String -Path $log -Pattern 'REBOOT-REQUIRED' -Quiet)
                Min    = [math]::Round(((Get-Date) - $t0).TotalMinutes, 1)
                Log    = $log
            }
        }
    }

    $rows = @()
    if ($localRow) { $rows += $localRow }
    if ($jobs) {
        $rows += $jobs | Wait-Job | Receive-Job
        $jobs | Remove-Job
    }
    $rows | Select-Object Host, Status, Reboot, Min, Log | Format-Table -AutoSize
    Write-Host "uraich end   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  ->  $logDir" -ForegroundColor Cyan
}

Set-Alias -Name uraich -Value Update-Lab
