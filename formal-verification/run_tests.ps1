# PowerShell Test Runner for Alpenglow TLA+ Tests
# Usage: .\run_tests.ps1 [-Category <category>] [-All]

param(
    [Parameter(Mandatory=$false)]
    [ValidateSet("edge_cases", "byzantine_attacks", "network_partitions")]
    [string]$Category,
    
    [Parameter(Mandatory=$false)]
    [switch]$All,
    
    [Parameter(Mandatory=$false)]
    [string]$TLCJar = "tla2tools.jar",
    
    [Parameter(Mandatory=$false)]
    [int]$Workers = 2,
    
    [Parameter(Mandatory=$false)]
    [string]$Memory = "2G"
)

$ErrorActionPreference = "Continue"
$TestDir = "tests"
$SpecsDir = "tlaplus\specs"
$ResultsFile = "test_results.log"

# Colors for output
function Write-Success { param($Message) Write-Host $Message -ForegroundColor Green }
function Write-Failure { param($Message) Write-Host $Message -ForegroundColor Red }
function Write-Info { param($Message) Write-Host $Message -ForegroundColor Cyan }
function Write-Warning { param($Message) Write-Host $Message -ForegroundColor Yellow }

# Banner
Write-Host ""
Write-Host "╔═══════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║   Alpenglow TLA+ Test Suite Runner                   ║" -ForegroundColor Cyan
Write-Host "╚═══════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

# Initialize results
$TestResults = @()
$PassedTests = 0
$FailedTests = 0
$TotalTests = 0

# Check if TLC exists
if (-not (Test-Path $TLCJar) -and -not (Get-Command java -ErrorAction SilentlyContinue)) {
    Write-Failure "Error: TLC not found at '$TLCJar' and java not in PATH"
    Write-Info "Please download tla2tools.jar from: https://github.com/tlaplus/tlaplus/releases"
    exit 1
}

# Function to run a single test
function Run-Test {
    param(
        [string]$TestFile,
        [string]$CategoryName
    )
    
    $TestName = [System.IO.Path]::GetFileNameWithoutExtension($TestFile)
    $TotalTests++
    
    Write-Info "[$TotalTests] Running: $CategoryName/$TestName"
    
    # Construct TLC command
    $TLCCommand = "java -XX:+UseParallelGC -Xmx$Memory -jar $TLCJar -workers $Workers -deadlock '$TestFile'"
    
    # Run TLC
    $Output = Invoke-Expression $TLCCommand 2>&1
    
    # Check results
    if ($Output -match "Error:" -or $Output -match "Exception") {
        Write-Failure "  ✗ FAILED: $TestName"
        $FailedTests++
        $TestResults += [PSCustomObject]@{
            Category = $CategoryName
            Test = $TestName
            Result = "FAILED"
            Details = ($Output | Select-String -Pattern "Error|Exception" | Select-Object -First 3)
        }
    } elseif ($Output -match "No error has been found") {
        Write-Success "  ✓ PASSED: $TestName"
        $PassedTests++
        $TestResults += [PSCustomObject]@{
            Category = $CategoryName
            Test = $TestName
            Result = "PASSED"
            Details = "No violations found"
        }
    } else {
        Write-Warning "  ? UNKNOWN: $TestName (check output)"
        $TestResults += [PSCustomObject]@{
            Category = $CategoryName
            Test = $TestName
            Result = "UNKNOWN"
            Details = "Check output manually"
        }
    }
    
    Write-Host ""
}

# Function to run all tests in a category
function Run-Category {
    param([string]$CategoryPath, [string]$CategoryName)
    
    if (Test-Path $CategoryPath) {
        Write-Info "=== Testing Category: $CategoryName ==="
        $TestFiles = Get-ChildItem -Path $CategoryPath -Filter "*.tla" -File
        
        foreach ($TestFile in $TestFiles) {
            Run-Test -TestFile $TestFile.FullName -CategoryName $CategoryName
        }
    } else {
        Write-Warning "Category not found: $CategoryPath"
    }
}

# Determine which tests to run
if ($All) {
    Write-Info "Running ALL tests..."
    Run-Category -CategoryPath "$TestDir\edge_cases" -CategoryName "Edge Cases"
    Run-Category -CategoryPath "$TestDir\byzantine_attacks" -CategoryName "Byzantine Attacks"
    Run-Category -CategoryPath "$TestDir\network_partitions" -CategoryName "Network Partitions"
} elseif ($Category) {
    Run-Category -CategoryPath "$TestDir\$Category" -CategoryName $Category
} else {
    Write-Warning "No category specified. Use -Category <name> or -All"
    Write-Info "Available categories:"
    Write-Info "  - edge_cases"
    Write-Info "  - byzantine_attacks"
    Write-Info "  - network_partitions"
    Write-Info ""
    Write-Info "Example: .\run_tests.ps1 -All"
    exit 0
}

# Print summary
Write-Host ""
Write-Host "╔═══════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║              TEST SUMMARY                             ║" -ForegroundColor Cyan
Write-Host "╚═══════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

Write-Host "Total Tests: $TotalTests" -ForegroundColor White
Write-Success "Passed: $PassedTests"
if ($FailedTests -gt 0) {
    Write-Failure "Failed: $FailedTests"
} else {
    Write-Host "Failed: $FailedTests" -ForegroundColor White
}

# Export results to log file
$TestResults | Export-Csv -Path $ResultsFile -NoTypeInformation
Write-Info "Detailed results saved to: $ResultsFile"

# Exit with appropriate code
if ($FailedTests -gt 0) {
    exit 1
} else {
    Write-Success "`n✓ All tests passed!"
    exit 0
}
