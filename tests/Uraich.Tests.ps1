# Pester 5 tests for the uraich roster parser (Get-UraichTarget).
# Cross-platform: nothing here touches SSH, winget or Windows Update.
# ASCII only, like the script itself.

BeforeAll {
    . "$PSScriptRoot/../Code/PowerShell/Uraich/Update-Lab.ps1"

    $Roster = Join-Path $TestDrive 'uraich.hosts.csv'
    @(
        'Name,Ip,User,Nix,Skip'
        'hv,192.0.2.10,root,0,'
        'soc,192.0.2.11,admin,0,'
        'dns,192.0.2.12,admin,1,'
        'auto,192.0.2.13,root,1,'
        'dc,192.0.2.20,Administrator,0,Windows: not covered'
    ) | Set-Content -LiteralPath $Roster
}

Describe 'Get-UraichTarget' {

    It 'reads every host in the roster' {
        @(Get-UraichTarget -Path $Roster).Count | Should -Be 5
    }

    It 'filters with -Only' {
        $r = @(Get-UraichTarget -Path $Roster -Only 'hv', 'dns')
        $r.Name | Should -Be @('hv', 'dns')
    }

    It 'runs uraich directly for root logins' {
        (Get-UraichTarget -Path $Roster -Only 'hv').Command | Should -BeExactly '/usr/local/sbin/uraich'
    }

    It 'goes through sudo -n for other users' {
        (Get-UraichTarget -Path $Roster -Only 'soc').Command | Should -BeExactly 'sudo -n /usr/local/sbin/uraich'
    }

    It 'uses the NixOS system profile path for Nix hosts' {
        (Get-UraichTarget -Path $Roster -Only 'dns').Command  | Should -BeExactly 'sudo -n /run/current-system/sw/bin/uraich'
        (Get-UraichTarget -Path $Roster -Only 'auto').Command | Should -BeExactly '/run/current-system/sw/bin/uraich'
    }

    It 'builds the ssh target as user@address' {
        (Get-UraichTarget -Path $Roster -Only 'soc').Target | Should -BeExactly 'admin@192.0.2.11'
    }

    It 'keeps the skip reason' {
        (Get-UraichTarget -Path $Roster -Only 'dc').Skip | Should -BeExactly 'Windows: not covered'
    }

    It 'throws a clear error when the roster is missing' {
        { Get-UraichTarget -Path (Join-Path $TestDrive 'missing.csv') } | Should -Throw '*Roster not found*'
    }
}
