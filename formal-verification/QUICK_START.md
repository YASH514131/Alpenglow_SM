# Quick Start Guide - Alpenglow Formal Verification

## Prerequisites

- Java 8+ (for TLC model checker)
- 4GB+ RAM recommended
- Git

## Installation

### 1. Clone Repository
```bash
git clone <repository-url>
cd formal-verification
```

### 2. Download TLA+ Tools
```bash
cd tlaplus
# Download tla2tools.jar from https://github.com/tlaplus/tlaplus/releases
# Place in tlaplus/ directory
```

## Running Verification

### Votor Consensus Module
```bash
cd tlaplus
java -Xmx2G -XX:+UseParallelGC -jar tla2tools.jar -workers 2 -deadlock \
  -config models/TinyNetwork.cfg specs/Votor.tla
```

**Expected:** 740K+ states, 0 violations

### Rotor Dissemination Module
```bash
java -Xmx2G -XX:+UseParallelGC -jar tla2tools.jar -workers 2 -deadlock \
  -config models/RotorTest.cfg specs/Rotor.tla
```

**Expected:** 2.7M+ distinct states, 0 violations

### Full Protocol Integration
```bash
java -Xmx2G -XX:+UseParallelGC -jar tla2tools.jar -workers 2 -deadlock \
  -config models/AlpenglowFull.cfg specs/AlpenglowFull.tla
```

**Expected:** 22.9M+ distinct states, 0 violations

## Understanding Results

### Successful Run
```
TLC2 Version 2.20...
Computing initial states...
Progress(X) at ...: Y states generated
Model checking completed. No error has been found.
```

### Common Issues

**Out of Memory:**
```bash
# Increase heap size
java -Xmx4G ...  # or -Xmx8G
```

**Parsing Errors:**
```bash
# Check TLA+ syntax in specifications
# Common issues: indentation, operator precedence, quantifier scope
```

## Next Steps

1. Read detailed reports in `docs/` folder
2. Explore specifications in `tlaplus/specs/`
3. Modify configurations in `tlaplus/models/`
4. Review verification results in reports

## Documentation

- [TLC Model Checking Report](docs/TLC_MODEL_CHECKING_REPORT.md)
- [Rotor Specification Report](docs/ROTOR_SPECIFICATION_REPORT.md)
- [Integration Report](docs/INTEGRATION_REPORT.md)
- [Main README](README.md)

## Support

Open an issue in the repository for questions or problems.
