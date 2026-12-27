# Installs Reins for the person who runs it. No administrator rights are needed.
#
#   irm https://raw.githubusercontent.com/toakshh/reins/main/install.ps1 | iex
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

    $temp = Join-Path ([IO.Path]::GetTempPath()) ('reins-' + [Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $temp
    try {
        # The package, checked against the sum that was published with it.
        $zip = Join-Path $temp 'reins.zip'
        if ($env:REINS_PACKAGE) { Copy-Item -LiteralPath $env:REINS_PACKAGE -Destination $zip }
        else {
            Write-Host 'Downloading Reins (about 40 MB)...'
            Get-Download "$download/reins-windows-x64.zip" $zip
            Get-Download "$download/reins-windows-x64.zip.sha256" "$zip.sha256"
            $want = ((Get-Content -LiteralPath "$zip.sha256" -Raw).Trim() -split '\s+')[0]
            if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $want) { throw 'The download is damaged. Please try again.' }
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
            & (Join-Path $env:SystemRoot 'System32\tar.exe') -xzf $tgz -C $to --strip-components=1
            if ($LASTEXITCODE) { throw 'it could not be unpacked' }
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
