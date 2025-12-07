
# Get authentication token
$response = Invoke-WebRequest -Uri "http://localhost:8081/realms/course-management-realm/protocol/openid-connect/token" `
    -Method Post `
    -Body "grant_type=password&client_id=course-app&client_secret=v1sCIPjANbvyJ87RsTkYeI9xHonDqZh7&username=nasruddin&password=password" `
    -UseBasicParsing `
    -ContentType "application/x-www-form-urlencoded"

$json = $response.Content | ConvertFrom-Json
$token = $json.access_token

Write-Host "Token obtained, expires in: $($json.expires_in) seconds`n"
Write-Host "Running 5 sequential requests to measure cache effectiveness...`n"

$times = @()
for ($i = 1; $i -le 5; $i++) {
    $start = Get-Date
    try {
        $resp = Invoke-WebRequest -Uri "http://localhost:9001/api/courses" `
            -Headers @{"Authorization" = "Bearer $token"} `
            -UseBasicParsing `
            -TimeoutSec 30
        $elapsed = (Get-Date) - $start
        $times += $elapsed.TotalMilliseconds
        Write-Host "Request $i`: $([Math]::Round($elapsed.TotalMilliseconds, 2))ms - Status: $($resp.StatusCode)"
    }
    catch {
        Write-Host "Request $i`: FAILED - $($_.Exception.Message)"
    }
}

if ($times.Count -gt 0) {
    Write-Host "`nSummary:"
    Write-Host "Min: $([Math]::Round(($times | Measure-Object -Minimum).Minimum, 2))ms"
    Write-Host "Max: $([Math]::Round(($times | Measure-Object -Maximum).Maximum, 2))ms"
    Write-Host "Avg: $([Math]::Round(($times | Measure-Object -Average).Average, 2))ms"
    Write-Host "Cache effectiveness: First request slow (~$($times[0])ms), subsequent requests fast (~$([Math]::Round(($times[1..($times.Count-1)] | Measure-Object -Average).Average, 2))ms)"
}
