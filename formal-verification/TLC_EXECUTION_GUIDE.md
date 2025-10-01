# TLC Execution Guide

## Running TLC Model Checker

### Basic Command Structure

```bash
java [JVM_OPTIONS] -jar tla2tools.jar [TLC_OPTIONS] -config CONFIG_FILE SPEC_FILE
```

### Recommended JVM Options

```bash
-Xmx2G              # 2GB heap (minimum)
-Xmx4G              # 4GB heap (recommended)
-Xmx8G              # 8GB heap (for large models)
-XX:+UseParallelGC  # Parallel garbage collection
```

### Essential TLC Options

```bash
-workers N          # Number of worker threads (default: # cores)
-deadlock           # Check for deadlocks
-config FILE        # Configuration file path
-depth N            # Maximum search depth
-coverage 1         # Coverage statistics (every minute)
```

## Step-by-Step Execution

### 1. Votor Module

**Configuration:** TinyNetwork.cfg (3 validators, 4 slots)

```bash
cd d:\Yash\Solana\Alpenglow\formal-verification\tlaplus

java -Xmx2G -XX:+UseParallelGC -jar tla2tools.jar \
  -workers 2 \
  -deadlock \
  -config models/TinyNetwork.cfg \
  specs/Votor.tla
```

**Expected Output:**
```
Computing initial states...
Progress(5) at ...: 740,000+ states generated
Model checking completed. No error has been found.
```

**Runtime:** ~5-10 minutes

### 2. Rotor Module

**Configuration:** RotorTest.cfg (4 validators, 16 shreds)

```bash
java -Xmx2G -XX:+UseParallelGC -jar tla2tools.jar \
  -workers 2 \
  -deadlock \
  -config models/RotorTest.cfg \
  specs/Rotor.tla
```

**Expected Output:**
```
Progress(6) at ...: 4,697,697 states generated
Progress(6) at ...: 2,719,942 distinct states found
Model checking completed. No error has been found.
```

**Runtime:** ~10-15 minutes

### 3. AlpenglowFull Module

**Configuration:** AlpenglowFull.cfg (3 validators, 3 slots)

```bash
java -Xmx4G -XX:+UseParallelGC -jar tla2tools.jar \
  -workers 2 \
  -deadlock \
  -config models/AlpenglowFull.cfg \
  specs/AlpenglowFull.tla
```

**Expected Output:**
```
Progress(14) at ...: 109,075,264+ states generated
Progress(14) at ...: 22,997,192+ distinct states found
Model checking completed. No error has been found.
```

**Runtime:** ~30-60 minutes (may run longer)

## Understanding TLC Output

### Progress Reports

```
Progress(X) at TIME: Y states generated (Z s/min), A distinct states found (B ds/min), C states left on queue.
```

- **X:** Search depth level
- **Y:** Total states generated
- **Z:** States per minute rate
- **A:** Unique states discovered
- **B:** Distinct states per minute rate
- **C:** States waiting to be explored

### Completion Messages

**Success:**
```
Model checking completed. No error has been found.
Finished in XXs at (DATE TIME)
```

**Invariant Violation:**
```
Error: Invariant INVARIANT_NAME is violated.
The behavior up to this point is:
State 1: ...
State 2: ...
```

**Deadlock:**
```
Error: Deadlock reached.
```

## Troubleshooting

### Out of Memory

**Symptom:**
```
java.lang.OutOfMemoryError: Java heap space
```

**Solutions:**
1. Increase heap: `-Xmx4G` or `-Xmx8G`
2. Add state constraints to config
3. Reduce model parameters

### Parse Errors

**Symptom:**
```
***Parse Error***
line X, col Y: ...
```

**Solutions:**
1. Check TLA+ syntax
2. Verify indentation (critical in TLA+)
3. Check operator precedence
4. Verify quantifier scope

### Semantic Errors

**Symptom:**
```
Semantic errors:
line X, col Y: Unknown operator ...
```

**Solutions:**
1. Check constant definitions
2. Verify variable scope
3. Check module imports (EXTENDS)

### Slow Execution

**Symptoms:**
- Very low states/min rate
- Queue size growing unbounded

**Solutions:**
1. Add STATE_CONSTRAINT to config
2. Increase workers: `-workers 4`
3. Use symmetry reduction
4. Reduce model parameters

## Configuration Files

### Basic Structure

```
\* Configuration Comment
SPECIFICATION Spec

CONSTANTS
    Constant1 = value1
    Constant2 = value2

\* Set definitions
SetName = {element1, element2}

INVARIANTS
    Invariant1
    Invariant2

\* Optional: State constraints
CONSTRAINT StateConstraint
```

### Example: TinyNetwork.cfg

```
SPECIFICATION Spec

CONSTANTS
    MaxSlot = 4
    NumValidators = 3
    NULL = NULL_VALUE

Validators = {v1, v2, v3}
HashSpace = {h1, h2}

INVARIANTS
    NoConflictingFinalizations
```

## Performance Tips

1. **Start Small:** Test with minimal parameters first
2. **Use Workers:** Match to CPU cores
3. **Monitor Memory:** Use `-Xmx` appropriately
4. **Add Constraints:** Limit state space exploration
5. **Check Coverage:** Use `-coverage 1` for progress

## Common Patterns

### Running in Background (Windows PowerShell)

```powershell
Start-Job -ScriptBlock {
    cd "d:\Yash\Solana\Alpenglow\formal-verification\tlaplus"
    java -Xmx4G -XX:+UseParallelGC -jar tla2tools.jar `
      -workers 2 -deadlock `
      -config models/AlpenglowFull.cfg `
      specs/AlpenglowFull.tla
}
```

### Capturing Output

```bash
java ... specs/Rotor.tla 2>&1 | Tee-Object -FilePath "rotor_results.txt"
```

### Limiting Runtime

```bash
# Unix/Mac
timeout 3600 java ... specs/Votor.tla

# Windows (PowerShell)
Start-Job -ScriptBlock { java ... } | Wait-Job -Timeout 3600
```

## Next Steps

After successful execution:

1. Review detailed reports in `docs/`
2. Examine specifications for understanding
3. Modify configurations to test different scenarios
4. Explore state space with different constraints

## References

- TLA+ Website: https://lamport.azurewebsites.net/tla/tla.html
- TLC Documentation: https://github.com/tlaplus/tlaplus
- Hyperbook: https://lamport.azurewebsites.net/tla/hyperbook.html
