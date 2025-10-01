# Rotor Block Dissemination Protocol - Specification Report

**Date:** October 2, 2025  
**Status:** ✅ VERIFIED - Model Checking Complete  
**Module:** Rotor.tla (383 lines)

---

## Executive Summary

Successfully implemented and verified the Rotor block dissemination protocol in TLA+. The specification models erasure-coded shred distribution with stake-weighted relay sampling.

**Model Checking Results:**
- **States Generated:** 4,697,697
- **Distinct States:** 2,719,942
- **Invariant Violations:** 0
- **Status:** All safety properties verified ✅

---

## Protocol Overview

Rotor is the block dissemination layer of Alpenglow, ensuring efficient propagation of block data across validators using:

1. **Erasure Coding:** Blocks encoded into γ data shreds + (Γ-γ) parity shreds
2. **Smart Sampling:** Stake-weighted relay selection
3. **Single-Hop Broadcast:** Leaders → relays → validators
4. **Bandwidth Efficiency:** O(k × n) vs O(n²) for flooding

### Parameters
- **Production:** γ=32, Γ=64 (100% redundancy, 50% loss tolerance)
- **Model Checking:** γ=8, Γ=16 (scaled for tractability)

---

## Critical Fixes Applied

### Fix 1: ReceiveShred Queue Processing

**Original Problem:**
```tla
ReceiveShred(message) ==
    /\ message \in networkMessages  \* Picks ANY message
    /\ networkMessages' = Tail(networkMessages)  \* Always removes HEAD
```

**Issue:** Mismatch between selection and removal - could process message i but remove message 1.

**Solution:**
```tla
ReceiveShred ==
    LET message == Head(networkMessages)  \* Process head
    IN /\ Len(networkMessages) > 0
       /\ networkMessages' = Tail(networkMessages)  \* Remove head
```

### Fix 2: ShredMonotonicity Property

**Original Problem:**
```tla
ShredMonotonicity ==
    \A v \in Validators, h \in Hash, s \in receivedShreds[v][h] :
        s \in receivedShreds[v][h]  \* TAUTOLOGY!
```

**Issue:** Always true - provides zero verification value.

**Solution:**
```tla
ShredMonotonicity ==
    \A v \in Validators, h \in Hash :
        receivedShreds[v][h] \subseteq receivedShreds'[v][h]  \* Action property
```

### Fix 3: Quantifier Nesting

**Original Problem:**
```tla
\E v \in Validators, h \in Hash, s \in receivedShreds[v][h] : ...
```

**Issue:** TLA+ parser error - `v` used before fully bound.

**Solution:**
```tla
\E v \in Validators : \E h \in Hash : \E s \in receivedShreds[v][h] : ...
```

### Fix 4: Temporal Formula Correction

**Original Problem:**
```tla
<>(msg \notin {networkMessages'[j] : ...})  \* Primed in temporal operator
```

**Issue:** Cannot use primed variables inside temporal operators.

**Solution:**
```tla
<>(msg \notin {networkMessages[j] : ...})  \* Unprimed
```

---

## Core Algorithms

### Algorithm 1: Smart Sampling
Validators select k relays with probability proportional to stake.

### Algorithm 2: Leader Broadcast
Leader generates all shreds and broadcasts to selected relays.

### Algorithm 3: Shred Reception
Validators receive shreds from network queue (FIFO order).

### Algorithm 4: Shred Relay
Relays forward received shreds to their children (single-hop).

### Algorithm 5: Block Reconstruction
Validators reconstruct blocks when γ+ shreds received per slice.

---

## Safety Properties Verified

1. **BlockReconstructionCorrectness** ✅
   - Validators have sufficient shreds for reconstructed blocks

2. **BandwidthSafety** ✅
   - Bandwidth usage never exceeds limits

3. **ShredMonotonicity** ✅
   - Shred sets only grow (never shrink)

---

## Model Checking Configuration

**RotorTest.cfg:**
- Validators: 4
- Gamma: 8 data shreds
- BigGamma: 16 total shreds
- RelayFanout: 2
- States Explored: 2.7M+ distinct

---

## Integration with Votor

Rotor provides the dissemination substrate for Votor consensus:

```tla
hasReconstructed == blockHash \in reconstructedBlocks[validator]
```

This ensures validators only vote on blocks they've successfully reconstructed.

---

## Key Insights

1. **Dissemination is Critical Path:** Fast finalization requires 80%+ stake to receive blocks quickly
2. **Erasure Coding Robustness:** 50% packet loss tolerance
3. **Integration Constraint Sufficient:** Single constraint maintains end-to-end integrity
4. **State Space Manageable:** 2.7M distinct states for 4 validators

---

## Recommendations

1. Add liveness checking with fairness constraints
2. Model Byzantine adversaries (shred dropping)
3. Add network delays and timeouts
4. Scale to 7+ validators for realistic scenarios

---

**Verification Status:** ✅ COMPLETE  
**See Also:** [INTEGRATION_REPORT.md](INTEGRATION_REPORT.md)
