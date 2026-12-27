# Installs Reins for the person who runs it. No administrator rights are needed.
#
#   irm https://cdn.jsdelivr.net/gh/toakshh/reins@main/install.ps1 | iex
#
# Optional, set before running it:
#   $env:REINS_INSTALL_DIR   another folder than %LOCALAPPDATA%\Programs\Reins
#   $env:REINS_PACKAGE       a reins-windows-x64.zip that is already on this computer
#   $env:REINS_PORTABLE      1 leaves the PATH, the Start menu and the list of installed apps alone

& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $download = 'https://github.com/toakshh/reins/releases/latest/download'
    $npm = 'https://registry.npmjs.org/reins-windows-x64'
    $dir = if ($env:REINS_INSTALL_DIR) { [IO.Path]::GetFullPath($env:REINS_INSTALL_DIR) } else { Join-Path $env:LOCALAPPDATA 'Programs\Reins' }
    $portable = $env:REINS_PORTABLE -eq '1'

    if (-not [Environment]::Is64BitOperatingSystem -or [Environment]::OSVersion.Version.Build -lt 17763) {
        throw 'Reins needs a 64-bit Windows 10 (version 1809) or newer.'
    }

    function Get-Download([string]$from, [string]$to) {
        # A connection can fail for a moment. The third failure is reported as it is.
        for ($try = 1; ; $try++) {
            try { return Invoke-WebRequest -UseBasicParsing -Uri $from -OutFile $to }
            catch { if ($try -eq 3) { throw }; Start-Sleep -Seconds (2 * $try) }
        }
    }

    # Not with Get-FileHash: Windows PowerShell does not find it when it was started from PowerShell 7.
    function Get-Sum([string]$file, [string]$kind) {
        $stream = [IO.File]::OpenRead($file)
        $sha = [Security.Cryptography.HashAlgorithm]::Create($kind)
        try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '') } finally { $stream.Dispose(); $sha.Dispose() }
    }

    # For the big file: shows how far it is, and goes on where it stopped, because a line can be slow or break off.
    function Get-Package([string]$from, [string]$folder, [string]$name) {
        $to = Join-Path $folder $name
        $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
        if (-not (Test-Path -LiteralPath $curl)) { return Get-Download $from $to }
        $show = if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsErrorRedirected) { '--progress-bar' } else { '-sS' }
        # From inside the folder, because older versions of curl do not understand every letter a folder can have.
        Push-Location -LiteralPath $folder
        try {
            for ($still = 0; ; ) {
                $had = if (Test-Path -LiteralPath $to) { (Get-Item -LiteralPath $to).Length } else { 0 }
                & $curl -fL $show --connect-timeout 20 --speed-limit 1 --speed-time 60 -C - -o $name $from
                if ($LASTEXITCODE -eq 0) { return }
                # The server cannot go on from here.
                if ($LASTEXITCODE -in 22, 33, 36) { Remove-Item -LiteralPath $to -Force -ErrorAction SilentlyContinue }
                $has = if (Test-Path -LiteralPath $to) { (Get-Item -LiteralPath $to).Length } else { 0 }
                $still = if ($has -gt $had) { 0 } else { $still + 1 }
                if ($still -eq 4) { break }
                Write-Host 'The connection broke off. Going on...'
                Start-Sleep -Seconds (1 + $still)
            }
        } finally { Pop-Location }
        if ($has) { throw 'The download broke off. Run the same command again, and it goes on where it stopped.' }
        # Some networks need the settings of Windows, which curl does not use.
        Get-Download $from $to
    }

    # From inside the folder as well, for the same reason.
    function Expand-Tgz([string]$tgz, [string]$to, [string[]]$only) {
        Move-Item -LiteralPath $tgz -Destination (Join-Path $to 'this.tgz')
        Push-Location -LiteralPath $to
        try {
            & (Join-Path $env:SystemRoot 'System32\tar.exe') -xzf this.tgz --strip-components=1 @only
            if ($LASTEXITCODE) { throw 'it could not be unpacked' }
        } finally { Pop-Location; Remove-Item -LiteralPath (Join-Path $to 'this.tgz') -Force }
    }

    # npm sends it from a place near to the person, which is much quicker on many lines. Its package holds the same file.
    # Says whether that worked. It does not when npm lacks this very version, or when the file is not the one that was released.
    function Get-FromNpm([string]$folder, [string]$name, [string]$want) {
        $pack = $name -replace '^download-', 'download-npm-'
        try {
            Get-Download "$download/version.txt" (Join-Path $temp 'wanted.txt')
            $wanted = (Get-Content -LiteralPath (Join-Path $temp 'wanted.txt') -Raw).Trim()
            $from = (Invoke-RestMethod -UseBasicParsing -Uri "$npm/$wanted" -TimeoutSec 20).dist.tarball
            if (-not $from) { return $false }
            Get-Package $from $folder $pack | Out-Null
            Expand-Tgz (Join-Path $folder $pack) $temp 'package/reins-windows-x64.zip'
            $here = Join-Path $temp 'reins-windows-x64.zip'
            if ((Get-Sum $here SHA256) -ne $want) { return $false }
            Move-Item -LiteralPath $here -Destination (Join-Path $folder $name) -Force
            return $true
        } catch {
            if ("$_" -like 'The download broke off*') { throw }
            Remove-Item -LiteralPath (Join-Path $folder $pack) -Force -ErrorAction SilentlyContinue
            return $false
        }
    }

    $temp = Join-Path ([IO.Path]::GetTempPath()) ('reins-' + [Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $temp
    try {
        # The package, checked against the sum that was published with it.
        $zip = Join-Path $temp 'reins.zip'
        if ($env:REINS_PACKAGE) { Copy-Item -LiteralPath $env:REINS_PACKAGE -Destination $zip }
        else {
            Get-Download "$download/reins-windows-x64.zip.sha256" "$zip.sha256"
            $want = ((Get-Content -LiteralPath "$zip.sha256" -Raw).Trim() -split '\s+')[0]
            if ($want -notmatch '^[0-9a-f]{64}$') { throw 'The download is damaged. Please try again.' }
            # What has arrived is kept under the sum of the whole, so that it is only ever continued with the same file.
            $null = New-Item -ItemType Directory -Path $dir -Force
            $name = "download-$($want.Substring(0, 16)).part"
            $part = Join-Path $dir $name
            Get-ChildItem -LiteralPath $dir -Filter 'download-*.part' -File | Where-Object { $_.Name -notin $name, ($name -replace '^download-', 'download-npm-') } | Remove-Item -Force -ErrorAction SilentlyContinue
            $here = Get-ChildItem -LiteralPath $dir -Filter 'download-*.part' -File | Sort-Object Length | Select-Object -Last 1
            if ($here) { Write-Host "Going on with the download of Reins, $([int]($here.Length / 1MB)) of about 40 MB are here..." }
            else { Write-Host 'Downloading Reins (about 40 MB)...' }
            if (-not (Test-Path -LiteralPath $part) -or (Get-Sum $part SHA256) -ne $want) {
                if (-not (Get-FromNpm $dir $name $want)) { Get-Package "$download/reins-windows-x64.zip" $dir $name }
            }
            if ((Get-Sum $part SHA256) -ne $want) { Remove-Item -LiteralPath $part -Force; throw 'The download is damaged. Please try again.' }
            Move-Item -LiteralPath $part -Destination $zip
        }
        Write-Host 'Unpacking...'
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $new = Join-Path $temp 'new'
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $new)
        $version = (Get-Content -LiteralPath (Join-Path $new 'version.txt') -Raw).Trim()
        if ($version -notmatch '^\d+\.\d+\.\d+$') { throw 'This is not a Reins package.' }

        # Anthropic's Agent SDK comes straight from its maker, under the maker's terms. Only work with an API key needs it.
        try {
            $sdk = (Get-Content -LiteralPath (Join-Path $new 'app\package.json') -Raw | ConvertFrom-Json).claudeAgentSdk
            $tgz = Join-Path $temp 'sdk.tgz'
            Get-Download $sdk.url $tgz
            $stream = [IO.File]::OpenRead($tgz)
            $sha = [Security.Cryptography.SHA512]::Create()
            try { $sum = 'sha512-' + [Convert]::ToBase64String($sha.ComputeHash($stream)) } finally { $stream.Dispose(); $sha.Dispose() }
            if ($sum -cne $sdk.integrity) { throw 'it is not the file that was expected' }
            $to = Join-Path $new 'app\node_modules\@anthropic-ai\claude-agent-sdk'
            $null = New-Item -ItemType Directory -Path $to -Force
            Expand-Tgz $tgz $to
        } catch { Write-Warning "The Claude Agent SDK could not be added ($($_.Exception.Message)). Everything except work with an Anthropic API key runs without it." }

        # Every version gets a folder of its own, so one that is still running is never touched.
        $name = $version + '-' + (Get-Date -Format 'yyyyMMddHHmmss')
        $versions = Join-Path $dir 'versions'
        $place = Join-Path $versions $name
        $null = New-Item -ItemType Directory -Path $place -Force
        foreach ($part in 'app', 'runtime') { Copy-Item -LiteralPath (Join-Path $new $part) -Destination $place -Recurse }

        # A program that is running can be renamed, but not replaced.
        Get-ChildItem -LiteralPath $dir -Filter '*.old-*' -File | Remove-Item -Force -ErrorAction SilentlyContinue
        foreach ($file in 'reins.exe', 'reins-app.exe', 'uninstall.ps1') {
            $at = Join-Path $dir $file
            if (Test-Path -LiteralPath $at) { Rename-Item -LiteralPath $at -NewName "$file.old-$([Guid]::NewGuid().ToString('N').Substring(0, 8))" }
            Copy-Item -LiteralPath (Join-Path $new $file) -Destination $at
        }
        $before = Join-Path $dir 'current.txt'
        $last = if (Test-Path -LiteralPath $before) { (Get-Content -LiteralPath $before -Raw).Trim() } else { '' }
        [IO.File]::WriteAllText($before, $name)

        # Older versions go, except the last one. A folder that is in use cannot be renamed, and then it stays for now.
        foreach ($old in Get-ChildItem -LiteralPath $versions -Directory | Where-Object { $_.Name -ne $name -and $_.Name -ne $last }) {
            try {
                $gone = if ($old.Name -like '*.gone') { $old.FullName } else { Rename-Item -LiteralPath $old.FullName -NewName "$($old.Name).gone" -PassThru -ErrorAction Stop | ForEach-Object FullName }
                Remove-Item -LiteralPath $gone -Recurse -Force -ErrorAction Stop
            } catch { }
        }

        if (-not $portable) {
            # Only our folder is added. Everything else on the PATH stays exactly as it was written.
            $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
            $path = [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
            if (($path -split ';') -notcontains $dir) {
                $kind = if ($path) { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
                $key.SetValue('Path', (@($path.TrimEnd(';'), $dir) | Where-Object { $_ }) -join ';', $kind)
                # Tells open programs that the PATH has changed.
                [Environment]::SetEnvironmentVariable('REINS_PATH_CHANGED', $null, 'User')
            }
            $key.Dispose()

            $shell = New-Object -ComObject WScript.Shell
            $link = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) 'Reins.lnk'))
            $link.TargetPath = Join-Path $dir 'reins-app.exe'
            $link.WorkingDirectory = $dir
            $link.Description = 'One place to talk to all your AI agents'
            $link.Save()

            $app = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Reins'
            $null = New-Item -Path $app -Force
            $about = @{
                DisplayName = 'Reins'; DisplayVersion = $version; Publisher = 'toakshh'; InstallLocation = $dir; DisplayIcon = (Join-Path $dir 'reins-app.exe'); URLInfoAbout = 'https://github.com/toakshh/reins'
                UninstallString = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $dir 'uninstall.ps1')`" -Stay"
                QuietUninstallString = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $dir 'uninstall.ps1')`""
            }
            foreach ($k in $about.Keys) { Set-ItemProperty -Path $app -Name $k -Value $about[$k] }
            Set-ItemProperty -Path $app -Name EstimatedSize -Type DWord -Value ([int]((Get-ChildItem -LiteralPath $place -Recurse -File | Measure-Object Length -Sum).Sum / 1KB))
            foreach ($k in 'NoModify', 'NoRepair') { Set-ItemProperty -Path $app -Name $k -Type DWord -Value 1 }
        }
        if (($env:Path -split ';') -notcontains $dir) { $env:Path = "$env:Path;$dir" }

        # The first start prepares the program for all later ones.
        & (Join-Path $dir 'reins.exe') version | Out-Null
        if ($LASTEXITCODE) { throw "Reins was installed in $dir, but does not start." }

        Write-Host ''
        Write-Host "Reins $version is installed." -ForegroundColor Green
        Write-Host '  reins                 talk to it in this terminal'
        Write-Host '  reins gui             open the window (also in the Start menu)'
        Write-Host '  reins connect phone   control it from your phone'
        Write-Host '  reins connect claude  give work to your Claude app'
    } finally {
        Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
