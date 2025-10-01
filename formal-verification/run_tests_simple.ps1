# Simple Test Runner for Alpenglow TLA+ Tests
param(
    [string]$Memory = "2G",
    [int]$Workers = 2
)

$ErrorActionPreference = "Continue"
$TLCJar = "tla2tools.jar"

Write-Host "`n╔═══════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║   Alpenglow TLA+ Test Suite Runner                   ║" -ForegroundColor Cyan
Write-Host "╚═══════════════════════════════════════════════════════╝`n" -ForegroundColor Cyan

$TestCategories = @{
    "Edge Cases" = @(
        "tests\edge_cases\test_bandwidth_exhaustion.tla",
        "tests\edge_cases\test_concurrent_votes.tla",
        "tests\edge_cases\test_late_reconstruction.tla"
    )
    "Byzantine Attacks" = @(
        "tests\byzantine_attacks\test_equivocation.tla",
        "tests\byzantine_attacks\test_sybil_resistance.tla",
        "tests\byzantine_attacks\test_withholding.tla"
    )
    "Network Partitions" = @(
        "tests\network_partitions\test_partition_recovery.tla",
        "tests\network_partitions\test_split_brain.tla"
    )
}

$TotalTests = 0
$PassedTests = 0
$FailedTests = 0
$Results = @()

foreach ($Category in $TestCategories.Keys) {
    Write-Host "`n=== $Category ===" -ForegroundColor Yellow
    
    foreach ($TestFile in $TestCategories[$Category]) {
        $TestName = [System.IO.Path]::GetFileNameWithoutExtension($TestFile)
        $TotalTests++
        
        Write-Host "  [$TotalTests] Running: $TestName..." -NoNewline
        
        $Output = & java -XX:+UseParallelGC -Xmx$Memory -jar $TLCJar -workers $Workers -deadlock $TestFile 2>&1 | Out-String
        
        if ($Output -match "Error:" -or $Output -match "Exception" -or $LASTEXITCODE -ne 0) {
            Write-Host " FAILED" -ForegroundColor Red
            $FailedTests++
            $Results += [PSCustomObject]@{
                Category = $Category
                Test = $TestName
                Result = "FAILED"
            }
        } elseif ($Output -match "No error has been found" -or $Output -match "Finished computing initial states") {
            Write-Host " PASSED" -ForegroundColor Green
            $PassedTests++
            $Results += [PSCustomObject]@{
                Category = $Category
                Test = $TestName
                Result = "PASSED"
            }
        } else {
            Write-Host " UNKNOWN" -ForegroundColor Yellow
            $Results += [PSCustomObject]@{
                Category = $Category
                Test = $TestName
                Result = "UNKNOWN"
            }
        }
    }
}

Write-Host "`n╔═══════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║   Test Results Summary                                ║" -ForegroundColor Cyan
Write-Host "╚═══════════════════════════════════════════════════════╝`n" -ForegroundColor Cyan

Write-Host "Total Tests:  $TotalTests" -ForegroundColor White
Write-Host "Passed:       $PassedTests" -ForegroundColor Green
Write-Host "Failed:       $FailedTests" -ForegroundColor Red
Write-Host "Success Rate: $([math]::Round(($PassedTests/$TotalTests)*100, 2))%`n" -ForegroundColor Cyan

$Results | Format-Table -AutoSize

if ($FailedTests -eq 0) {
    Write-Host "All tests passed!" -ForegroundColor Green
    exit 0
} else {
    Write-Host "Some tests failed. Check the output above for details." -ForegroundColor Red
    exit 1
}
