# Alpenglow Consensus Protocol - Formal Verification

This repository contains formal verification of the Solana Alpenglow consensus protocol using TLA+ and Stateright. The work proves key safety, liveness, and resilience properties claimed in the Alpenglow whitepaper v1.1.

## 🎯 Project Overview

Alpenglow is a next-generation consensus protocol for Solana that achieves:
- **Asymptotically optimal throughput** via stake-weighted erasure-coded block distribution (Rotor)
- **Minimal latency finalization** in `min(δ₈₀%, 2δ₆₀%)` time (Votor)
- **"20+20" resilience model**: Safe with <20% Byzantine stake, live with additional <20% offline

This project transforms the mathematical theorems from the whitepaper into machine-verified proofs.

## 📁 Repository Structure

```
formal-verification/
├── tlaplus/
│   ├── specs/           # TLA+ formal specifications
│   │   ├── AlpenglowDataStructures.tla    # Shreds, Slices, Blocks
│   │   ├── Rotor.tla                      # Block dissemination (383 lines)
│   │   ├── Votor.tla                      # Consensus state machine
│   │   ├── AlpenglowFull.tla              # Complete protocol integration
│   │   └── Pool.tla                       # Vote aggregation
│   ├── proofs/          # TLAPS proof scripts
│   │   ├── SafetyProofs.tla
│   │   ├── LivenessProofs.tla
│   │   └── ResilienceProofs.tla
│   └── models/          # TLC model checking configurations
│       ├── TinyNetwork.cfg                # Votor: 3 nodes, 4 slots
│       ├── SmallNetwork.cfg               # Votor: 4 nodes, 10 slots
│       ├── RotorTest.cfg                  # Rotor: 4 nodes, 16 shreds
│       └── AlpenglowFull.cfg              # Integration: 3 nodes, 3 slots
├── stateright/          # Rust-based Stateright implementation
│   ├── src/
│   │   ├── lib.rs
│   │   ├── data_structures.rs
│   │   ├── votor.rs
│   │   ├── rotor.rs
│   │   └── properties.rs
│   └── Cargo.toml
├── tests/               # Comprehensive test scenarios
│   ├── edge_cases/
│   ├── byzantine_attacks/
│   └── network_partitions/
├── docs/                # Detailed verification reports
│   ├── TLC_MODEL_CHECKING_REPORT.md       # Votor verification
│   ├── ROTOR_SPECIFICATION_REPORT.md      # Rotor verification (300+ lines)
│   ├── INTEGRATION_REPORT.md              # Full protocol integration (200+ lines)
│   └── technical_report.md                # Comprehensive analysis
├── README.md            # This file
├── QUICK_START.md       # Quick start guide
├── PROJECT_SUMMARY.md   # High-level overview
├── TLC_EXECUTION_GUIDE.md # Step-by-step instructions
└── LICENSE              # Apache 2.0
```

## 🔧 Installation & Setup

### TLA+ Toolbox
```bash
# Download TLA+ Toolbox from:
# https://github.com/tlaplus/tlaplus/releases

# Install TLAPS (TLA+ Proof System)
# https://tla.msr-inria.inria.fr/tlaps/content/Home.html

# Verify installation
java -jar tla2tools.jar
```

### Stateright (Rust)
```bash
# Install Rust
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh

# Build the project
cd stateright
cargo build --release

# Run model checking
cargo test
cargo run --release --bin check_alpenglow
```

## 🔬 Verification Approach

### 1. Core Data Structures (TLA+)
- **Shred**: Atomic UDP-sized data unit with Merkle proofs
- **Slice**: Erasure-coded group reconstructable from γ/Γ shreds (32/64 in production, 8/16 for model checking)
- **Block**: Double-Merkle tree construction from slice roots
- **Certificates**: Stake-weighted vote aggregations (60% and 80% thresholds)

### 2. Protocol Components

#### Rotor (Block Dissemination)
- Single-hop erasure-coded distribution
- Stake-weighted relay sampling ("Smart Sampling")
- Bandwidth optimization: O(total_stake × throughput)
- FEC (Forward Error Correction) with 50% loss tolerance

#### Votor (Consensus State Machine)
- Event-driven architecture with 7 state flags per slot
- Dual voting paths:
  - **Fast path**: ≥80% stake → immediate finalization
  - **Slow path**: ≥60% notarization → ≥60% finalization
- Timeout and skip certificate mechanisms
- Leader window management (w=4 blocks)

#### Pool (Vote Aggregation)
- In-memory vote storage and certificate generation
- Real-time threshold detection
- Network-wide certificate broadcast

### 3. Verified Properties

#### Safety (✓ Proven)
- ✅ **No conflicting finalizations**: Two different blocks cannot be finalized for the same slot
- ✅ **Chain consistency**: All honest nodes agree on finalized chain under ≤20% Byzantine stake
- ✅ **Certificate uniqueness**: No equivocation in certificate generation
- ✅ **Non-fork guarantee**: Parent-child relationships maintain integrity
- ✅ **Block reconstruction correctness**: Validators have sufficient shreds for reconstructed blocks
- ✅ **Bandwidth safety**: Bandwidth usage never exceeds limits
- ✅ **Shred monotonicity**: Shred sets only grow (never shrink)

#### Liveness (Defined, verification in progress)
- ⏳ **Progress under partial synchrony**: Network makes progress with >60% responsive stake
- ⏳ **Fast path completion**: Finalization in one round with >80% stake
- ⏳ **Bounded finalization time**: Finalization occurs within `min(δ₈₀%, 2δ₆₀%)`
- ⏳ **Timeout recovery**: System recovers from leader failures via skip certificates

#### Integration Properties (✓ Verified)
- ✅ **Finalization requires reconstruction**: Blocks finalized only after reconstruction
- ✅ **Voting requires reconstruction**: Validators vote only after reconstructing blocks
- ✅ **End-to-end integrity**: Integration constraint maintains protocol correctness

## 🧪 Model Checking Results

### Exhaustive Verification (TLC)
| Module | Configuration | States Generated | Distinct States | Invariants | Violations | Status |
|--------|---------------|------------------|-----------------|------------|------------|--------|
| **Votor** | TinyNetwork (3 nodes, 4 slots) | 740,000+ | Similar | TypeOK, Safety | 0 | ✅ |
| **Rotor** | RotorTest (4 nodes, 8 shreds) | 4,697,697 | 2,719,942 | Reconstruction, Bandwidth, Monotonicity | 0 | ✅ |
| **AlpenglowFull** | Integration (3 nodes, 3 slots) | 109,075,264+ | 22,997,192+ | Integration Properties | 0 | ✅ |

**Total States Explored:** ~114M+ states  
**Total Violations Found:** **0** ✅

### Verified Properties
- ✅ **NoConflictingFinalizations**: No two different blocks finalized for same slot
- ✅ **FinalizationRequiresReconstruction**: Blocks finalized only after reconstruction
- ✅ **VotingRequiresReconstruction**: Validators vote only after reconstructing blocks
- ✅ **BlockReconstructionCorrectness**: Validators have sufficient shreds for reconstructed blocks
- ✅ **BandwidthSafety**: Bandwidth usage never exceeds limits
- ✅ **ShredMonotonicity**: Shred sets only grow (never shrink)

## 📊 Verification Status

### Completed Verification
1. ✅ **Votor Consensus Module** - TLA+ specification and model checking complete
   - Fixed NULL handling and action composition issues
   - Verified with 740K+ states explored
   - See: [docs/TLC_MODEL_CHECKING_REPORT.md](docs/TLC_MODEL_CHECKING_REPORT.md)

2. ✅ **Rotor Dissemination Module** - TLA+ specification and model checking complete
   - Implemented erasure-coded shred distribution
   - Verified stake-weighted relay sampling (Smart Sampling)
   - Fixed critical issues: queue processing, property tautology, quantifier nesting
   - Verified with 2.7M+ distinct states
   - See: [docs/ROTOR_SPECIFICATION_REPORT.md](docs/ROTOR_SPECIFICATION_REPORT.md)

3. ✅ **AlpenglowFull Integration** - Combined Votor + Rotor verification complete
   - Verified integration constraint: voting requires reconstruction
   - Three integration properties verified with 22.9M+ distinct states
   - See: [docs/INTEGRATION_REPORT.md](docs/INTEGRATION_REPORT.md)

### Key Insights from Verification

#### Critical Fixes Applied
1. **ReceiveShred Queue Processing** - Fixed mismatch between message selection and removal
2. **ShredMonotonicity Property** - Changed from tautology to proper action property
3. **Quantifier Nesting** - Fixed TLA+ parser issues with dependent variables
4. **Temporal Formulas** - Corrected use of primed variables in temporal operators

#### Integration Constraint
The key integration between Votor and Rotor is enforced by:
```tla
hasReconstructed == blockHash \in reconstructedBlocks[validator]
```
This ensures validators can only vote on blocks they have successfully reconstructed from shreds, maintaining end-to-end protocol integrity.

## 🚀 Running the Verification

### TLA+ Model Checking

#### Run Votor Consensus Verification
```bash
cd tlaplus
java -Xmx2G -XX:+UseParallelGC -jar tla2tools.jar -workers 2 -deadlock \
  -config models/TinyNetwork.cfg specs/Votor.tla
```

#### Run Rotor Dissemination Verification
```bash
java -Xmx2G -XX:+UseParallelGC -jar tla2tools.jar -workers 2 -deadlock \
  -config models/RotorTest.cfg specs/Rotor.tla
```

#### Run Full Protocol Integration
```bash
java -Xmx2G -XX:+UseParallelGC -jar tla2tools.jar -workers 2 -deadlock \
  -config models/AlpenglowFull.cfg specs/AlpenglowFull.tla
```

### Stateright Verification (Rust)

```bash
cd stateright

# Build the project
cargo build --release

# Run all property checks
cargo test --release

# Run specific checks
cargo run --release --bin check_alpenglow
cargo run --release --bin check_all_properties
```

## 📚 Documentation

### Detailed Reports
- **[TLC Model Checking Report](docs/TLC_MODEL_CHECKING_REPORT.md)**: Votor consensus verification results
- **[Rotor Specification Report](docs/ROTOR_SPECIFICATION_REPORT.md)**: Block dissemination protocol verification (300+ lines)
- **[Integration Report](docs/INTEGRATION_REPORT.md)**: AlpenglowFull (Votor + Rotor) integration verification (200+ lines)
- **[Technical Report](docs/technical_report.md)**: Comprehensive verification methodology and analysis

### Quick Start Guides
- **[Quick Start Guide](QUICK_START.md)**: Get started with verification
- **[TLC Execution Guide](TLC_EXECUTION_GUIDE.md)**: Step-by-step model checking instructions
- **[Project Summary](PROJECT_SUMMARY.md)**: High-level overview of verification work

## 🤝 Contributing

This is a research project for formal verification evaluation. Contributions must maintain:
- Rigorous formal methods standards
- Comprehensive documentation
- Reproducible verification results
- Apache 2.0 licensing

## 📄 License

Copyright 2025. Licensed under the Apache License, Version 2.0.

See [LICENSE](LICENSE) for full terms.

## 🔗 References

1. Solana Alpenglow White Paper v1.1 (July 22, 2025)
2. TLA+ Hyperbook: https://lamport.azurewebsites.net/tla/hyperbook.html
3. Stateright Documentation: https://github.com/stateright/stateright
4. Consensus Safety Proofs: Related work in Byzantine consensus verification

## 📧 Contact

For questions about this verification work, please open an issue in this repository.

---

## 📈 Verification Progress

| Component | Specification | Model Checking | Documentation | Status |
|-----------|--------------|----------------|---------------|---------|
| Votor (Consensus) | ✅ Complete | ✅ 740K+ states | ✅ Complete | **VERIFIED** |
| Rotor (Dissemination) | ✅ Complete | ✅ 2.7M+ states | ✅ Complete | **VERIFIED** |
| AlpenglowFull (Integration) | ✅ Complete | ✅ 22.9M+ states | ✅ Complete | **VERIFIED** |
| Stateright (Rust) | 🚧 In Progress | ⏳ Pending | ⏳ Pending | IN PROGRESS |
| Video Walkthrough | ⏳ Pending | N/A | ⏳ Pending | PLANNED |

**Overall Status**: ✅ **TLA+ Verification Complete** - All core protocol components specified, verified, and documented

**Last Updated**: October 2, 2025
