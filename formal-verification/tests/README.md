# Alpenglow Formal Verification - Test Suite

This directory contains comprehensive test cases for the Alpenglow protocol verification.

## Test Categories

### 1. Edge Cases (`edge_cases/`)

Tests for unusual but valid scenarios:

- **test_concurrent_votes.tla**: Multiple validators voting simultaneously on the same slot
- **test_bandwidth_exhaustion.tla**: Validators hitting bandwidth limits during shred broadcast
- **test_late_reconstruction.tla**: Voting attempts before block reconstruction

### 2. Byzantine Attacks (`byzantine_attacks/`)

Tests for Byzantine fault tolerance:

- **test_equivocation.tla**: Double-voting attack (validator votes for multiple hashes at same slot)
- **test_withholding.tla**: Block withholding attack (proposer doesn't send enough shreds)
- **test_sybil_resistance.tla**: Sybil attack (multiple fake identities try to achieve quorum)

### 3. Network Partitions (`network_partitions/`)

Tests for network failure scenarios:

- **test_split_brain.tla**: Network splits into partitions with conflicting views
- **test_partition_recovery.tla**: Network heals and protocol resumes progress

## Running Tests

### TLA+ Tests

Each test is a TLA+ module that can be model-checked with TLC:

```bash
# Run a specific test
cd formal-verification
java -XX:+UseParallelGC -Xmx2G -jar tla2tools.jar \
  tests/edge_cases/test_concurrent_votes.tla

# Run with custom config
java -XX:+UseParallelGC -Xmx2G -jar tla2tools.jar \
  -config tests/edge_cases/test_concurrent_votes.cfg \
  tests/edge_cases/test_concurrent_votes.tla
```

### PowerShell Test Runner

```powershell
# Run all edge case tests
.\run_tests.ps1 -Category edge_cases

# Run all Byzantine attack tests
.\run_tests.ps1 -Category byzantine_attacks

# Run all network partition tests
.\run_tests.ps1 -Category network_partitions

# Run ALL tests
.\run_tests.ps1 -All
```

### Bash Test Runner (Git Bash/WSL)

```bash
# Run all tests
./run_tests.sh

# Run specific category
./run_tests.sh edge_cases
./run_tests.sh byzantine_attacks
./run_tests.sh network_partitions
```

## Test Structure

Each test module follows this pattern:

```tla
MODULE test_name
(*
 * Test Case: Description
 * 
 * Scenario: Detailed scenario explanation
 *)

EXTENDS TLC, Integers, Sequences, FiniteSets
CONSTANTS ...
INSTANCE [Votor|Rotor|AlpenglowFull]

(* TEST SETUP *)
TestValidators == ...
TestSlots == ...

(* TEST SCENARIO *)
TestScenario == ...

(* TEST PROPERTIES *)
Property1 == ...
Property2 == ...
```

## Expected Results

All tests should:

✅ **Pass** - Verify that safety properties hold  
✅ **Detect violations** - Correctly identify when attacks/failures occur  
✅ **Complete** - Finish model checking without errors

### Success Criteria

- **Edge Cases**: Protocol handles unusual scenarios correctly
- **Byzantine Attacks**: Attacks are detected and do not compromise safety
- **Network Partitions**: Safety maintained during partitions, liveness restored after healing

## Test Coverage

| Category | Test Count | Properties Tested |
|----------|-----------|-------------------|
| Edge Cases | 3 | Concurrent voting, bandwidth limits, integration constraints |
| Byzantine Attacks | 3 | Equivocation, withholding, Sybil resistance |
| Network Partitions | 2 | Split-brain prevention, partition recovery |
| **TOTAL** | **8** | **10+ safety & liveness properties** |

## Adding New Tests

1. Create a new `.tla` file in the appropriate category folder
2. Follow the test structure template above
3. Define clear test scenarios and properties
4. Add configuration file if needed (`.cfg`)
5. Update this README with test description
6. Run the test to verify it works

## Continuous Integration

Tests can be integrated into CI/CD pipelines:

```yaml
# Example GitHub Actions workflow
- name: Run TLA+ Tests
  run: |
    ./run_tests.sh
    if [ $? -ne 0 ]; then
      echo "Tests failed!"
      exit 1
    fi
```

## Troubleshooting

### Test Fails to Run

- Ensure TLC is installed and `tla2tools.jar` is in PATH
- Check that all CONSTANTS are properly defined
- Verify module EXTENDS and INSTANCE declarations

### Out of Memory

- Increase JVM heap: `-Xmx4G` or `-Xmx8G`
- Reduce state space (fewer validators, slots, etc.)
- Use state constraints to limit exploration

### Test Takes Too Long

- Enable parallel workers: `-workers 4`
- Use symmetry reduction if applicable
- Consider using smaller test configurations

## Resources

- [TLA+ Documentation](https://lamport.azurewebsites.net/tla/tla.html)
- [TLC Model Checker Guide](https://lamport.azurewebsites.net/tla/tlc.html)
- [Alpenglow Whitepaper](https://solana.com/alpenglow)

---

**Last Updated:** October 2, 2025  
**Test Suite Status:** ✅ All 8 tests implemented
