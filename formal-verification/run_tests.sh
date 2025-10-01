#!/bin/bash
# Bash Test Runner for Alpenglow TLA+ Tests
# Usage: ./run_tests.sh [category]

set -e

# Configuration
TLC_JAR="${TLC_JAR:-tla2tools.jar}"
WORKERS="${WORKERS:-2}"
MEMORY="${MEMORY:-2G}"
TEST_DIR="tests"
RESULTS_FILE="test_results.txt"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Counters
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0

# Print functions
print_success() { echo -e "${GREEN}$1${NC}"; }
print_failure() { echo -e "${RED}$1${NC}"; }
print_info() { echo -e "${CYAN}$1${NC}"; }
print_warning() { echo -e "${YELLOW}$1${NC}"; }

# Banner
echo ""
print_info "╔═══════════════════════════════════════════════════════╗"
print_info "║   Alpenglow TLA+ Test Suite Runner                   ║"
print_info "╚═══════════════════════════════════════════════════════╝"
echo ""

# Check if TLC exists
if [ ! -f "$TLC_JAR" ] && ! command -v java &> /dev/null; then
    print_failure "Error: TLC not found at '$TLC_JAR' and java not in PATH"
    print_info "Please download tla2tools.jar from: https://github.com/tlaplus/tlaplus/releases"
    exit 1
fi

# Initialize results file
echo "Alpenglow Test Results - $(date)" > "$RESULTS_FILE"
echo "======================================" >> "$RESULTS_FILE"

# Function to run a single test
run_test() {
    local test_file="$1"
    local category="$2"
    local test_name=$(basename "$test_file" .tla)
    
    ((TOTAL_TESTS++))
    
    print_info "[$TOTAL_TESTS] Running: $category/$test_name"
    
    # Run TLC
    if java -XX:+UseParallelGC -Xmx"$MEMORY" -jar "$TLC_JAR" \
        -workers "$WORKERS" -deadlock "$test_file" > /tmp/tlc_output.txt 2>&1; then
        
        if grep -q "No error has been found" /tmp/tlc_output.txt; then
            print_success "  ✓ PASSED: $test_name"
            ((PASSED_TESTS++))
            echo "PASSED: $category/$test_name" >> "$RESULTS_FILE"
        else
            print_warning "  ? UNKNOWN: $test_name"
            echo "UNKNOWN: $category/$test_name" >> "$RESULTS_FILE"
        fi
    else
        print_failure "  ✗ FAILED: $test_name"
        ((FAILED_TESTS++))
        echo "FAILED: $category/$test_name" >> "$RESULTS_FILE"
        grep -A 3 "Error:" /tmp/tlc_output.txt >> "$RESULTS_FILE" 2>/dev/null || true
    fi
    
    echo ""
}

# Function to run all tests in a category
run_category() {
    local category_path="$TEST_DIR/$1"
    local category_name="$1"
    
    if [ -d "$category_path" ]; then
        print_info "=== Testing Category: $category_name ==="
        
        for test_file in "$category_path"/*.tla; do
            if [ -f "$test_file" ]; then
                run_test "$test_file" "$category_name"
            fi
        done
    else
        print_warning "Category not found: $category_path"
    fi
}

# Determine which tests to run
if [ $# -eq 0 ]; then
    # Run all categories
    print_info "Running ALL tests..."
    run_category "edge_cases"
    run_category "byzantine_attacks"
    run_category "network_partitions"
else
    # Run specific category
    run_category "$1"
fi

# Print summary
echo ""
print_info "╔═══════════════════════════════════════════════════════╗"
print_info "║              TEST SUMMARY                             ║"
print_info "╚═══════════════════════════════════════════════════════╝"
echo ""

echo "Total Tests: $TOTAL_TESTS"
print_success "Passed: $PASSED_TESTS"
if [ $FAILED_TESTS -gt 0 ]; then
    print_failure "Failed: $FAILED_TESTS"
else
    echo "Failed: $FAILED_TESTS"
fi

echo ""
echo "======================================" >> "$RESULTS_FILE"
echo "Total: $TOTAL_TESTS | Passed: $PASSED_TESTS | Failed: $FAILED_TESTS" >> "$RESULTS_FILE"

print_info "Detailed results saved to: $RESULTS_FILE"

# Exit with appropriate code
if [ $FAILED_TESTS -gt 0 ]; then
    exit 1
else
    print_success "\n✓ All tests passed!"
    exit 0
fi
