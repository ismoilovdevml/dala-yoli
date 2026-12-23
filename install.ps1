# Installs or updates Dala Yo'li on Windows 10/11, for the current user, without administrator rights:
#   irm https://raw.githubusercontent.com/ismoilovdevml/dala-yoli/main/install.ps1 | iex
# Remove it under Settings > Apps, or with "uninstall.ps1" in the folder of the game. Saved games stay.
# DALA_BASE (where the files are) and DALA_DIR (where the game goes) can be set in the environment for tests.
# The game updates itself with this script (scripts/update.gd): DALA_FROM is a folder with the files already downloaded, DALA_WAIT the
# process to wait for; the game is opened again at the end, the old one if something went wrong.
& {
    $ErrorActionPreference = 'Stop'
    $base = if ($env:DALA_BASE) { $env:DALA_BASE } else { 'https://github.com/ismoilovdevml/dala-yoli/releases/latest/download' }
    $dir = if ($env:DALA_DIR) { $env:DALA_DIR } else { Join-Path $env:LOCALAPPDATA 'Programs\DalaYoli' }
    $file = 'dala-yoli-windows.zip'
    $exeName = 'DalaYoli.exe'
    $exe = Join-Path $dir $exeName
    $regKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\DalaYoli'

    # Goes on where a broken download stopped, and gives up after 8 tries in a row that brought nothing.
    # Not curl --retry: some versions then answer "ok" when the connection broke in the middle.
    function Get-Download($url, $out, $show) {
        $tries = 0; $had = 0
        while ($true) {
            & curl.exe -fL -C - --connect-timeout 20 --speed-limit 1000 --speed-time 30 $show -o $out $url | Out-Host
            if ($LASTEXITCODE -eq 0) { return $true }
            $now = if (Test-Path -LiteralPath $out) { (Get-Item -LiteralPath $out).Length } else { 0 }
            if ($now -gt $had) { $tries = 0; $had = $now } else { $tries++ }
            if ($tries -ge 8) { return $false }
            Write-Host 'The connection broke, going on...'; Start-Sleep -Seconds 3
        }
    }

    if (-not [Environment]::Is64BitOperatingSystem) { throw 'Dala Yoli needs 64-bit Windows.' }
    try {
    if ($env:DALA_WAIT) { Wait-Process -Id ([int]$env:DALA_WAIT) -Timeout 60 -ErrorAction SilentlyContinue }
    if (Get-Process -Name 'DalaYoli' -ErrorAction SilentlyContinue) { throw 'The game is running. Close it and run this command again.' }
    if ((Test-Path $dir) -and (Get-ChildItem $dir -Force) -and -not (Test-Path $exe)) { throw "$dir holds other files; nothing was changed." }

    $parent = Split-Path $dir -Parent
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
    $tmp = Join-Path $parent ('.dala-yoli-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $zip = Join-Path $tmp $file
        $sums = Join-Path $tmp 'SHA256SUMS'
        if (-not $env:DALA_FROM) { Write-Host 'Downloading Dala Yoli (about 900 MB)...' }
        # curl.exe is part of Windows 10 and 11: much faster than Invoke-WebRequest and it shows the progress
        if ($env:DALA_FROM) {
            Move-Item -LiteralPath (Join-Path $env:DALA_FROM $file) -Destination $zip
            Move-Item -LiteralPath (Join-Path $env:DALA_FROM 'SHA256SUMS') -Destination $sums
        } elseif (Get-Command curl.exe -ErrorAction SilentlyContinue) {
            if (-not (Get-Download "$base/$file" $zip '--progress-bar')) { throw 'The download did not work. Check the connection and try again.' }
            if (-not (Get-Download "$base/SHA256SUMS" $sums '-sS')) { throw 'The checksums could not be downloaded.' }
        } else {
            $ProgressPreference = 'SilentlyContinue'
            Invoke-WebRequest -UseBasicParsing -Uri "$base/$file" -OutFile $zip
            Invoke-WebRequest -UseBasicParsing -Uri "$base/SHA256SUMS" -OutFile $sums
        }
        $line = Get-Content $sums | Where-Object { ($_ -split '\s+')[1] -eq $file } | Select-Object -First 1
        $want = if ($line) { ($line -split '\s+')[0] } else { '' }
        $have = (Get-FileHash -Algorithm SHA256 -Path $zip).Hash
        if (-not $want -or $want -ne $have) { throw 'The file arrived damaged. Run the command again.' }

        Write-Host 'Installing...'
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $new = Join-Path $tmp 'new'
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $new)
        if (-not (Test-Path (Join-Path $new $exeName))) { throw 'The archive does not hold the game.' }

        $links = @((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Dala Yoli.lnk'), (Join-Path ([Environment]::GetFolderPath('Programs')) 'Dala Yoli.lnk'))
        $quoted = ($links + $dir) | ForEach-Object { "'" + $_.Replace("'", "''") + "'" }
        $remove = @(
            "if (Get-Process -Name 'DalaYoli' -ErrorAction SilentlyContinue) { Write-Host 'Close the game first.'; Start-Sleep 3; exit 1 }",
            "Set-Location `$env:TEMP",
            "Remove-Item -Force -ErrorAction SilentlyContinue -LiteralPath $($quoted[0]), $($quoted[1])",
            "Remove-Item -Recurse -Force -ErrorAction SilentlyContinue -LiteralPath '$regKey'",
            "Remove-Item -Recurse -Force -LiteralPath $($quoted[2])"
        )
        Set-Content -Path (Join-Path $new 'uninstall.ps1') -Value $remove -Encoding UTF8

        $old = Join-Path $tmp 'old'
        if (Test-Path $dir) { Move-Item -LiteralPath $dir -Destination $old }
        try { Move-Item -LiteralPath $new -Destination $dir }
        catch { if (Test-Path $old) { Move-Item -LiteralPath $old -Destination $dir }; throw }

        $shell = New-Object -ComObject WScript.Shell
        foreach ($l in $links) {
            $s = $shell.CreateShortcut($l); $s.TargetPath = $exe; $s.WorkingDirectory = $dir; $s.IconLocation = (Join-Path $dir 'DalaYoli.ico'); $s.Save()
        }
        New-Item -Path $regKey -Force | Out-Null
        Set-ItemProperty -Path $regKey -Name DisplayName -Value 'Dala Yoli'
        Set-ItemProperty -Path $regKey -Name DisplayIcon -Value (Join-Path $dir 'DalaYoli.ico')
        Set-ItemProperty -Path $regKey -Name InstallLocation -Value $dir
        Set-ItemProperty -Path $regKey -Name UninstallString -Value ('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $dir 'uninstall.ps1') + '"')
        Set-ItemProperty -Path $regKey -Name NoModify -Value 1 -Type DWord
        Set-ItemProperty -Path $regKey -Name NoRepair -Value 1 -Type DWord
        Write-Host "Done: $dir"
        Write-Host 'Start it with the Dala Yoli icon on the desktop or in the Start menu.'
    } finally {
        Remove-Item -Recurse -Force -LiteralPath $tmp -ErrorAction SilentlyContinue
    }
    } finally {
        if ($env:DALA_WAIT -and (Test-Path $exe)) { Start-Process -FilePath $exe -WorkingDirectory $dir }
    }
}
