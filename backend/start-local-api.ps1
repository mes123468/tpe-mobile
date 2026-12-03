$ErrorActionPreference = 'Stop'

$backendPath = $PSScriptRoot
$phpPath = 'C:\php\php.exe'
$mysqlPath = 'C:\mysql\mysql-8.0.46-winx64\bin\mysqld.exe'
$mysqlDefaults = 'C:\mysql\mysql-8.0.46-winx64\my.ini'

if (-not (Test-Path -LiteralPath $phpPath)) {
    throw "PHP executable was not found at $phpPath. Update start-local-api.ps1 to match this PC's PHP installation."
}

if (-not (Test-Path -LiteralPath $mysqlPath) -or -not (Test-Path -LiteralPath $mysqlDefaults)) {
    throw 'The local MySQL installation was not found at C:\mysql\mysql-8.0.46-winx64.'
}

function Test-LocalPort {
    param([int]$Port)

    $client = [System.Net.Sockets.TcpClient]::new()
    try {
        $connection = $client.BeginConnect('127.0.0.1', $Port, $null, $null)
        if (-not $connection.AsyncWaitHandle.WaitOne(1000)) {
            return $false
        }

        $client.EndConnect($connection)
        return $true
    } catch {
        return $false
    } finally {
        $client.Dispose()
    }
}

while ($true) {
    if (-not (Test-LocalPort -Port 3306)) {
        Start-Process -FilePath $mysqlPath -ArgumentList @(
            "--defaults-file=$mysqlDefaults",
            '--bind-address=127.0.0.1',
            '--mysqlx-bind-address=127.0.0.1',
            '--console'
        ) -WindowStyle Hidden

        for ($attempt = 0; $attempt -lt 30 -and -not (Test-LocalPort -Port 3306); $attempt++) {
            Start-Sleep -Seconds 2
        }
    }

    if (-not (Test-LocalPort -Port 3000)) {
        Start-Process -FilePath $phpPath -ArgumentList @(
            'artisan',
            'serve',
            '--host=0.0.0.0',
            '--port=3000'
        ) -WorkingDirectory $backendPath -WindowStyle Hidden

        for ($attempt = 0; $attempt -lt 15 -and -not (Test-LocalPort -Port 3000); $attempt++) {
            Start-Sleep -Seconds 2
        }
    }

    Start-Sleep -Seconds 15
}