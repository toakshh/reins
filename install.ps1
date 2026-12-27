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
    $npm = 'https://registry.npmjs.org/reins-windows-x64/latest'
    $github = 'https://github.com/toakshh/reins/releases/latest/download'
    $dir = if ($env:REINS_INSTALL_DIR) { [IO.Path]::GetFullPath($env:REINS_INSTALL_DIR) } else { Join-Path $env:LOCALAPPDATA 'Programs\Reins' }
    $portable = $env:REINS_PORTABLE -eq '1'

    if (-not [Environment]::Is64BitOperatingSystem -or [Environment]::OSVersion.Version.Build -lt 17763) {
        throw 'Reins needs a 64-bit Windows 10 (version 1809) or newer.'
    }

    function Get-Download([string]$from, [string]$to, [switch]$show) {
        # Goes on where a broken connection stopped. Three failures in a row without any new data are reported.
        $show = $show -and -not [Console]::IsOutputRedirected
        $failed = 0
        while ($true) {
            $have = if (Test-Path -LiteralPath $to) { (Get-Item -LiteralPath $to).Length } else { 0 }
            $done = $have
            $answer = $file = $null
            try {
                $ask = [Net.HttpWebRequest]::Create($from)
                $ask.UserAgent = 'reins-installer'
                $ask.Timeout = 30000
                $ask.ReadWriteTimeout = 30000
                if ($have) { $ask.AddRange([long]$have) }
                $answer = $ask.GetResponse()
                # A server that does not know about ranges starts from the beginning.
                if ([int]$answer.StatusCode -ne 206) { $done = 0 }
                $all = if ($answer.ContentLength -ge 0) { $done + $answer.ContentLength } else { -1 }
                $file = [IO.File]::Open($to, $(if ($done) { 'Append' } else { 'Create' }))
                $body = $answer.GetResponseStream()
                $buffer = New-Object byte[] 262144
                $clock = [Diagnostics.Stopwatch]::StartNew()
                $start = $done
                $next = 0
                while (($n = $body.Read($buffer, 0, $buffer.Length)) -gt 0) {
                    $file.Write($buffer, 0, $n)
                    $done += $n
                    if ($show -and $all -gt 0 -and ($clock.ElapsedMilliseconds -ge $next -or $done -eq $all)) {
                        $next = $clock.ElapsedMilliseconds + 250
                        $speed = ($done - $start) / 1MB / [Math]::Max(0.1, $clock.Elapsed.TotalSeconds)
                        Write-Host -NoNewline ("`r  {0,3:0}%   {1:0.0} of {2:0.0} MB   {3:0.00} MB/s   " -f (100 * $done / $all), ($done / 1MB), ($all / 1MB), $speed)
                    }
                }
                if ($all -ge 0 -and $done -ne $all) { throw 'The connection was interrupted.' }
                if ($show) { Write-Host '' }
                return
            } catch {
                if ($done -gt $have) { $failed = 0 }
                if (++$failed -ge 3) { if ($show) { Write-Host '' }; throw }
                Start-Sleep -Seconds (2 * $failed)
            } finally {
                if ($file) { $file.Dispose() }
                if ($answer) { $answer.Dispose() }
            }
        }
    }

    function Assert-Sha512([string]$path, [string]$want) {
        $stream = [IO.File]::OpenRead($path)
        $sha = [Security.Cryptography.SHA512]::Create()
        try { $sum = 'sha512-' + [Convert]::ToBase64String($sha.ComputeHash($stream)) } finally { $stream.Dispose(); $sha.Dispose() }
        if ($sum -cne $want) { throw 'it is not the file that was expected' }
    }

    $tar = Join-Path $env:SystemRoot 'System32\tar.exe'
    $temp = Join-Path ([IO.Path]::GetTempPath()) ('reins-' + [Guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $temp
    try {
        # The package, checked against the sum that was published with it.
        $zip = Join-Path $temp 'reins.zip'
        if ($env:REINS_PACKAGE) { Copy-Item -LiteralPath $env:REINS_PACKAGE -Destination $zip }
        else {
            Write-Host 'Downloading Reins (about 40 MB)...'
            try {
                # npm sends it from a place near to the person. The package holds the same zip as the release.
                $about = Join-Path $temp 'npm.json'
                Get-Download $npm $about
                $dist = (Get-Content -LiteralPath $about -Raw | ConvertFrom-Json).dist
                $pack = Join-Path $temp 'npm.tgz'
                Get-Download $dist.tarball $pack -show
                Assert-Sha512 $pack $dist.integrity
                & $tar -xzf $pack -C $temp --strip-components=1 package/reins-windows-x64.zip
                if ($LASTEXITCODE) { throw 'it could not be unpacked' }
                Move-Item -LiteralPath (Join-Path $temp 'reins-windows-x64.zip') -Destination $zip
                Remove-Item -LiteralPath $pack
            } catch {
                Write-Host "npm did not work ($($_.Exception.Message)). Trying GitHub, which can be slower..."
                Get-Download "$github/reins-windows-x64.zip" $zip -show
                Get-Download "$github/reins-windows-x64.zip.sha256" "$zip.sha256"
                $want = ((Get-Content -LiteralPath "$zip.sha256" -Raw).Trim() -split '\s+')[0]
                if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $want) { throw 'The download is damaged. Please try again.' }
            }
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
            Assert-Sha512 $tgz $sdk.integrity
            $to = Join-Path $new 'app\node_modules\@anthropic-ai\claude-agent-sdk'
            $null = New-Item -ItemType Directory -Path $to -Force
            & $tar -xzf $tgz -C $to --strip-components=1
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
