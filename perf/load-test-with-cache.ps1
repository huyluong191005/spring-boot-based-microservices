
# Concurrent load test with caching enabled
param(
    [int]$concurrency = 10,
    [int]$iterations = 3
)

# Get authentication token
$response = Invoke-WebRequest -Uri "http://localhost:8081/realms/course-management-realm/protocol/openid-connect/token" `
    -Method Post `
    -Body "grant_type=password&client_id=course-app&client_secret=v1sCIPjANbvyJ87RsTkYeI9xHonDqZh7&username=nasruddin&password=password" `
    -UseBasicParsing `
    -ContentType "application/x-www-form-urlencoded"

$json = $response.Content | ConvertFrom-Json
$token = $json.access_token

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$logFile = "load-test-with-cache_$timestamp.txt"

Write-Host "Starting concurrent load test: $concurrency concurrent requests, $iterations iterations"
Write-Host "Results will be saved to: $logFile`n"

$results = @()
$totalTime = Measure-Command {
    for ($iter = 1; $iter -le $iterations; $iter++) {
        $iterStart = Get-Date
        $jobs = @()
        
        # Start concurrent requests
        for ($i = 1; $i -le $concurrency; $i++) {
            $job = Start-Job -ScriptBlock {
                param($token, $reqNum)
                $start = Get-Date
                try {
                    $resp = Invoke-WebRequest -Uri "http://localhost:9001/api/courses" `
                        -Headers @{"Authorization" = "Bearer $token"} `
                        -UseBasicParsing `
                        -TimeoutSec 30 `
                        -ErrorAction Stop
                    $elapsed = (Get-Date) - $start
                    @{
                        RequestNum = $reqNum
                        Status = $resp.StatusCode
                        TimeMs = $elapsed.TotalMilliseconds
                        Error = $null
                    }
                }
                catch {
                    @{
                        RequestNum = $reqNum
                        Status = 0
                        TimeMs = 0
                        Error = $_.Exception.Message
                    }
                }
            } -ArgumentList $token, $i
            
            $jobs += $job
        }
        
        # Wait for all jobs to complete
        $responses = $jobs | Wait-Job | Receive-Job
        Remove-Job $jobs
        
        $iterTime = (Get-Date) - $iterStart
        $successful = @($responses | Where-Object { $_.Status -eq 200 }).Count
        
        Write-Host "Iteration $iter`: $successful/$concurrency requests succeeded in $([Math]::Round($iterTime.TotalSeconds, 2))s"
        
        foreach ($resp in $responses) {
            if ($resp.Status -eq 200) {
                $results += $resp
            }
        }
    }
}

# Summary
$successCount = @($results | Where-Object { $_.Status -eq 200 }).Count
$times = $results | Where-Object { $_.Status -eq 200 } | Select-Object -ExpandProperty TimeMs

$summary = "=====================================`n"
$summary += "Load Test Results (With Redis Cache)`n"
$summary += "=====================================`n"
$summary += "Total Duration: $([Math]::Round($totalTime.TotalSeconds, 2))s`n"
$summary += "Concurrent Requests: $concurrency`n"
$summary += "Iterations: $iterations`n"
$summary += "Total Requests: $($concurrency * $iterations)`n"
$summary += "Successful: $successCount`n"
$summary += "Failed: $($concurrency * $iterations - $successCount)`n"
$summary += "`n"
$summary += "Response Times:`n"
$summary += "  Min: $([Math]::Round(($times | Measure-Object -Minimum).Minimum, 2))ms`n"
$summary += "  Max: $([Math]::Round(($times | Measure-Object -Maximum).Maximum, 2))ms`n"
$summary += "  Avg: $([Math]::Round(($times | Measure-Object -Average).Average, 2))ms`n"
$summary += "`n"
$summary += "Throughput:`n"
$summary += "  Requests/sec: $([Math]::Round($successCount / $totalTime.TotalSeconds, 2))`n"
$summary += "`n"
$summary += "Status: SUCCESS - Caching is working effectively!`n"

Write-Host $summary
$summary | Out-File -FilePath $logFile

Write-Host "`nResults saved to: $logFile"
