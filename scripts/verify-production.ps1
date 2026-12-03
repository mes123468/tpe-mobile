[CmdletBinding()]
param(
    [string]$BaseUrl = 'https://wcu-durame-tpe-api.onrender.com/api/v1',
    [Parameter(Mandatory = $true)]
    [string]$StudentName,
    [Parameter(Mandatory = $true)]
    [string]$StudentEmail,
    [securestring]$StudentPassword
)

$ErrorActionPreference = 'Stop'

function Invoke-ProductionApi {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('GET', 'POST')]
        [string]$Method,
        [Parameter(Mandatory = $true)]
        [string]$Uri,
        [hashtable]$Body,
        [string]$Token
    )

    $invokeArguments = @{
        Uri             = $Uri
        Method          = $Method
        ContentType     = 'application/json'
        TimeoutSec      = 30
        UseBasicParsing = $true
    }
    if ($null -ne $Body) {
        $invokeArguments.Body = ConvertTo-Json -InputObject $Body -Depth 10 -Compress
    }
    if (-not [string]::IsNullOrWhiteSpace($Token)) {
        $invokeArguments.Headers = @{ Authorization = "Bearer $Token" }
    }

    $statusCode = 0
    $content = ''
    try {
        $response = Invoke-WebRequest @invokeArguments
        $statusCode = [int]$response.StatusCode
        $content = [string]$response.Content
    } catch {
        $errorResponse = $_.Exception.Response
        if ($null -eq $errorResponse) {
            throw "Request to $Uri failed: $($_.Exception.Message)"
        }

        $statusCode = [int]$errorResponse.StatusCode
        if (-not [string]::IsNullOrWhiteSpace($_.ErrorDetails.Message)) {
            $content = $_.ErrorDetails.Message
        } elseif ($errorResponse -is [System.Net.Http.HttpResponseMessage]) {
            $content = $errorResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        } else {
            $stream = $errorResponse.GetResponseStream()
            if ($null -ne $stream) {
                $reader = [System.IO.StreamReader]::new($stream)
                try {
                    $content = $reader.ReadToEnd()
                } finally {
                    $reader.Dispose()
                }
            }
        }
    }

    $json = $null
    if (-not [string]::IsNullOrWhiteSpace($content)) {
        try {
            $json = ConvertFrom-Json -InputObject $content
        } catch {
            $json = $null
        }
    }

    return [pscustomobject]@{
        StatusCode = $statusCode
        Content    = $content
        Json       = $json
    }
}

function Assert-ProductionStatus {
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Response,
        [Parameter(Mandatory = $true)]
        [int]$ExpectedStatus,
        [Parameter(Mandatory = $true)]
        [string]$Step
    )

    if ($Response.StatusCode -ne $ExpectedStatus) {
        throw "$Step expected HTTP $ExpectedStatus but received HTTP $($Response.StatusCode)."
    }
}

$BaseUrl = $BaseUrl.Trim().TrimEnd('/')
$baseUri = $null
if (-not [Uri]::TryCreate($BaseUrl, [UriKind]::Absolute, [ref]$baseUri) -or $baseUri.Scheme -ne 'https') {
    throw 'BaseUrl must be an absolute HTTPS URL ending in /api/v1.'
}
$apiPath = $baseUri.AbsolutePath.TrimEnd('/')
if (-not $apiPath.EndsWith('/api/v1', [System.StringComparison]::OrdinalIgnoreCase) -or
    $apiPath.EndsWith('/api/v1/api/v1', [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'BaseUrl must contain /api/v1 exactly once.'
}

if ($null -eq $StudentPassword) {
    $StudentPassword = Read-Host 'Enter the temporary student password (input is hidden)' -AsSecureString
}
if ($StudentPassword.Length -eq 0) {
    throw 'StudentPassword cannot be empty.'
}

$passwordPointer = [IntPtr]::Zero
$plainPassword = $null
try {
    $passwordPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($StudentPassword)
    $plainPassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($passwordPointer)
} finally {
    if ($passwordPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($passwordPointer)
    }
}

if ($plainPassword.Length -lt 10 -or $plainPassword -notmatch '[A-Za-z]' -or $plainPassword -notmatch '\d') {
    $plainPassword = $null
    throw 'Use a test password with at least 10 characters, including letters and numbers.'
}

try {
    $health = Invoke-ProductionApi -Method GET -Uri "$BaseUrl/health"
    Assert-ProductionStatus -Response $health -ExpectedStatus 200 -Step 'Health check'
    if ($null -eq $health.Json -or $health.Json.status -ne 'ok' -or $health.Json.database -ne 'ok') {
        throw 'Health check did not report status=ok and database=ok.'
    }
    Write-Host 'PASS: health endpoint and database are healthy (HTTP 200).'

    $registration = Invoke-ProductionApi -Method POST -Uri "$BaseUrl/auth/register" -Body @{
        name                  = $StudentName
        email                 = $StudentEmail
        password              = $plainPassword
        password_confirmation = $plainPassword
    }
    Assert-ProductionStatus -Response $registration -ExpectedStatus 201 -Step 'Student registration'
    if ([string]::IsNullOrWhiteSpace([string]$registration.Json.data.token)) {
        throw 'Student registration did not return an authentication token.'
    }
    Write-Host 'PASS: student registration succeeded (HTTP 201).'

    $login = Invoke-ProductionApi -Method POST -Uri "$BaseUrl/auth/login" -Body @{
        email    = $StudentEmail
        password = $plainPassword
    }
    Assert-ProductionStatus -Response $login -ExpectedStatus 200 -Step 'Student login'
    $token = [string]$login.Json.data.token
    if ([string]::IsNullOrWhiteSpace($token)) {
        throw 'Student login did not return an authentication token.'
    }
    Write-Host 'PASS: student login succeeded (HTTP 200).'

    $me = Invoke-ProductionApi -Method GET -Uri "$BaseUrl/auth/me" -Token $token
    Assert-ProductionStatus -Response $me -ExpectedStatus 200 -Step 'Authenticated profile'
    if (-not [string]::Equals([string]$me.Json.data.user.email, $StudentEmail, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw 'The authenticated profile did not match the test student.'
    }
    Write-Host 'PASS: bearer token authenticated GET /auth/me.'

    $logout = Invoke-ProductionApi -Method POST -Uri "$BaseUrl/auth/logout" -Token $token
    Assert-ProductionStatus -Response $logout -ExpectedStatus 200 -Step 'Logout'
    $afterLogout = Invoke-ProductionApi -Method GET -Uri "$BaseUrl/auth/me" -Token $token
    Assert-ProductionStatus -Response $afterLogout -ExpectedStatus 401 -Step 'Revoked token check'
    Write-Host 'PASS: logout invalidated the token (subsequent /auth/me returned HTTP 401).'
    Write-Host "Verification complete. The test account '$StudentEmail' remains in the database."
} finally {
    $plainPassword = $null
    $token = $null
    $StudentPassword = $null
}