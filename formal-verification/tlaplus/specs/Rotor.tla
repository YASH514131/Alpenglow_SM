-------------------------------- MODULE Rotor --------------------------------
(***************************************************************************
 * The Alpenglow Rotor Block Dissemination Protocol
 * 
 * This module models the block propagation mechanism that complements the
 Next ==
    \/ \E v \in Validators : SelectRelays(v)
    \/ \E leader \in Validators, h \in Hash :
           LET block == [slot |-> 1, blockHash |-> h, parentHash |-> NULL_VALUE,
                         slices |-> <<>>, leader |-> leader]
           IN LeaderBroadcastBlock(leader, block)
    \/ \E msg \in {networkMessages[i] : i \in 1..Len(networkMessages)} :
           ReceiveShred(msg)
    \/ \E v \in Validators, h \in Hash, 
          s \in receivedShreds[v][h] :
           RelayShred(v, s, h)
    \/ \E v \in Validators, h \in Hash :
           ReconstructBlock(v, h)
    \/ TimeAdvance
    \/ ResetBandwidthnsus engine. Rotor provides:
 * - Erasure-coded shred distribution (γ=32 data, Γ=64 total shreds)
 * - Stake-weighted relay sampling (Smart Sampling)
 * - Single-hop broadcast with FEC reconstruction
 * - Bandwidth-efficient propagation
 * 
 * Based on: Solana Alpenglow White Paper v1.1, Section 3 (Rotor)
 ***************************************************************************)

EXTENDS Naturals, Sequences, FiniteSets, TLC, AlpenglowDataStructures

CONSTANTS
    NumValidators,          \* Total number of validators in the network
    RelayFanout,            \* k: Number of relays per validator (e.g., 8)
    MaxBandwidth            \* Maximum bandwidth units per validator
    \* Gamma, BigGamma, MaxSliceIndex, MaxShredIndex, NULL inherited from AlpenglowDataStructures

ASSUME NumValidators \in Nat /\ NumValidators > 0
ASSUME Gamma \in Nat /\ Gamma > 0
ASSUME BigGamma \in Nat /\ BigGamma >= 2 * Gamma  \* Need enough parity for 50% loss
ASSUME MaxSliceIndex \in Nat /\ MaxSliceIndex >= 0
ASSUME MaxShredIndex \in Nat /\ MaxShredIndex >= BigGamma - 1  \* Shred indices are 0-based
ASSUME RelayFanout \in Nat /\ RelayFanout > 0

(***************************************************************************
 * Erasure Coding Parameters
 ***************************************************************************)

\* Parity shreds for error correction
ParityShreds == BigGamma - Gamma

\* Minimum shreds needed to reconstruct block
ReconstructionThreshold == Gamma

(***************************************************************************
 * Data Structures
 ***************************************************************************)

\* Shred: Smallest unit of block data
\* A block is divided into slices, each slice into shreds
ShredId == [
    blockHash: Hash,
    sliceIndex: 0..MaxSliceIndex,
    shredIndex: 0..MaxShredIndex,
    isData: BOOLEAN  \* TRUE for data shreds, FALSE for parity
]

\* Network message types for shred dissemination
MessageType == {
    "ShredBroadcast",     \* Leader broadcasts shred to relays
    "ShredRelay",         \* Relay forwards shred to children
    "ShredRequest",       \* Validator requests missing shred
    "BlockComplete"       \* Signal that block is fully received
}

Message == [
    type: MessageType,
    sender: Validators,
    recipient: Validators,
    shred: ShredId \union {NULL_VALUE},
    blockHash: Hash \union {NULL_VALUE},
    timestamp: Nat
]

(***************************************************************************
 * State Variables
 ***************************************************************************)

VARIABLES
    \* === Shred Storage ===
    receivedShreds,       \* receivedShreds[validator][blockHash] = set of ShredIds
    reconstructedBlocks,  \* reconstructedBlocks[validator] = set of block hashes
    
    \* === Network Topology ===
    relayGraph,          \* relayGraph[validator] = set of relay validators
    stakeDistribution,   \* stakeDistribution[validator] = stake amount
    
    \* === Message Queue ===
    networkMessages,     \* Sequence of pending messages in the network
    
    \* === Bandwidth Tracking ===
    bandwidthUsed,       \* bandwidthUsed[validator] = bandwidth units consumed
    
    \* === Time ===
    currentTime          \* Logical clock for message delivery

rotorVars == <<receivedShreds, reconstructedBlocks, relayGraph, stakeDistribution,
                networkMessages, bandwidthUsed, currentTime>>

(***************************************************************************
 * Helper Functions
 ***************************************************************************)

\* Calculate total stake in the network (Rotor-specific with stake distribution)
RotorTotalStake == IF DOMAIN stakeDistribution = {} 
              THEN 0 
              ELSE LET RECURSIVE SumStake(_)
                       SumStake(vals) == 
                           IF vals = {} 
                           THEN 0 
                           ELSE LET v == CHOOSE v \in vals : TRUE
                                IN stakeDistribution[v] + SumStake(vals \ {v})
                   IN SumStake(DOMAIN stakeDistribution)

\* Check if validator has enough bandwidth available
HasBandwidth(validator, required) ==
    bandwidthUsed[validator] + required <= MaxBandwidth

\* Get all data shreds for a block/slice
DataShredsForSlice(blockHash, sliceIndex) ==
    {[blockHash |-> blockHash, 
      sliceIndex |-> sliceIndex, 
      shredIndex |-> i,
      isData |-> TRUE] : i \in 0..(Gamma-1)}

\* Get all parity shreds for a block/slice
ParityShredsForSlice(blockHash, sliceIndex) ==
    {[blockHash |-> blockHash, 
      sliceIndex |-> sliceIndex, 
      shredIndex |-> i,
      isData |-> FALSE] : i \in Gamma..(BigGamma-1)}

\* All shreds for a slice
AllShredsForSlice(blockHash, sliceIndex) ==
    DataShredsForSlice(blockHash, sliceIndex) \union 
    ParityShredsForSlice(blockHash, sliceIndex)

\* Check if validator has enough shreds to reconstruct a slice
RotorCanReconstructSlice(validator, blockHash, sliceIndex) ==
    LET shreds == receivedShreds[validator][blockHash]
        sliceShreds == {s \in shreds : s.sliceIndex = sliceIndex}
    IN Cardinality(sliceShreds) >= ReconstructionThreshold

\* Check if validator has reconstructed all slices of a block
RotorCanReconstructBlock(validator, blockHash) ==
    \A sliceIndex \in 0..MaxSliceIndex :
        RotorCanReconstructSlice(validator, blockHash, sliceIndex)

(***************************************************************************
 * Initial State
 ***************************************************************************)

TypeOK ==
    /\ receivedShreds \in [Validators -> [Hash -> SUBSET ShredId]]
    /\ reconstructedBlocks \in [Validators -> SUBSET Hash]
    /\ relayGraph \in [Validators -> SUBSET Validators]
    /\ stakeDistribution \in [Validators -> Nat]
    /\ networkMessages \in Seq(Message)
    /\ bandwidthUsed \in [Validators -> Nat]
    /\ currentTime \in Nat

Init ==
    /\ receivedShreds = [v \in Validators |-> [h \in Hash |-> {}]]
    /\ reconstructedBlocks = [v \in Validators |-> {}]
    /\ relayGraph = [v \in Validators |-> {}]
    /\ stakeDistribution = [v \in Validators |-> 100]  \* Equal stake initially
    /\ networkMessages = <<>>
    /\ bandwidthUsed = [v \in Validators |-> 0]
    /\ currentTime = 0

(***************************************************************************
 * Algorithm 3: Smart Sampling (Stake-Weighted Relay Selection)
 * 
 * Each validator selects k relay validators with probability proportional
 * to their stake. This ensures high-stake validators receive blocks faster.
 ***************************************************************************)

\* Select relay set for a validator using stake-weighted sampling
\* In real implementation, this uses weighted random sampling
\* Here we model it non-deterministically with stake preference
SelectRelays(validator) ==
    LET availableRelays == Validators \ {validator}
        totalStake == RotorTotalStake
        \* Select up to RelayFanout validators, preferring higher stake
        \* Non-deterministic selection satisfying stake weight constraint
    IN \E relays \in SUBSET availableRelays :
        /\ Cardinality(relays) <= RelayFanout
        /\ Cardinality(relays) >= 1  \* At least one relay
        \* In practice, selection probability ∝ stake[v]
        /\ relayGraph' = [relayGraph EXCEPT ![validator] = relays]
        /\ UNCHANGED <<receivedShreds, reconstructedBlocks, stakeDistribution,
                       networkMessages, bandwidthUsed, currentTime>>

(***************************************************************************
 * Algorithm 4: Block Dissemination via Erasure-Coded Shreds
 * 
 * Leaders divide blocks into slices, each slice into γ data shreds
 * and (Γ-γ) parity shreds using Reed-Solomon codes.
 ***************************************************************************)

\* Helper to convert set to sequence (for message queue)
RECURSIVE SetToSeq(_)
SetToSeq(S) == 
    IF S = {} 
    THEN <<>>
    ELSE LET x == CHOOSE x \in S : TRUE
         IN <<x>> \o SetToSeq(S \ {x})

\* Leader creates and broadcasts shreds for a new block
LeaderBroadcastBlock(leader, block) ==
    LET blockHash == block.blockHash
        \* Generate all shreds for all slices
        allShreds == UNION {AllShredsForSlice(blockHash, si) : 
                            si \in 0..MaxSliceIndex}
        \* Create broadcast messages to all relays
        relays == relayGraph[leader]
        messages == {[type |-> "ShredBroadcast",
                      sender |-> leader,
                      recipient |-> relay,
                      shred |-> shred,
                      blockHash |-> blockHash,
                      timestamp |-> currentTime] : 
                     relay \in relays, shred \in allShreds}
        bandwidthCost == Cardinality(allShreds) * Cardinality(relays)
    IN
        /\ HasBandwidth(leader, bandwidthCost)
        /\ receivedShreds' = [receivedShreds EXCEPT 
               ![leader][blockHash] = allShreds]
        /\ networkMessages' = networkMessages \o SetToSeq(messages)
        /\ bandwidthUsed' = [bandwidthUsed EXCEPT 
               ![leader] = @ + bandwidthCost]
        /\ UNCHANGED <<reconstructedBlocks, relayGraph, stakeDistribution, currentTime>>

\* Validator receives a shred from the network
\* CORRECTED: No parameter, processes head of queue directly
ReceiveShred ==
    LET message   == Head(networkMessages)
        recipient == message.recipient
        shred     == message.shred
        blockHash == message.blockHash
    IN
        /\ Len(networkMessages) > 0
        /\ message.type \in {"ShredBroadcast", "ShredRelay"}
        /\ receivedShreds' = [receivedShreds EXCEPT 
               ![recipient][blockHash] = @ \union {shred}]
        /\ networkMessages' = Tail(networkMessages)
        /\ UNCHANGED <<reconstructedBlocks, relayGraph, stakeDistribution, 
                       bandwidthUsed, currentTime>>

\* Validator relays received shred to their children
\* (Single-hop: only leader's relays forward, no recursive relay)
RelayShred(validator, shred, blockHash) ==
    LET children == relayGraph[validator]
        messages == {[type |-> "ShredRelay",
                      sender |-> validator,
                      recipient |-> child,
                      shred |-> shred,
                      blockHash |-> blockHash,
                      timestamp |-> currentTime] : 
                     child \in children}
        bandwidthCost == Cardinality(children)
    IN
        /\ shred \in receivedShreds[validator][blockHash]
        /\ HasBandwidth(validator, bandwidthCost)
        /\ networkMessages' = networkMessages \o SetToSeq(messages)
        /\ bandwidthUsed' = [bandwidthUsed EXCEPT 
               ![validator] = @ + bandwidthCost]
        /\ UNCHANGED <<receivedShreds, reconstructedBlocks, relayGraph, 
                       stakeDistribution, currentTime>>

\* Validator reconstructs block when enough shreds received
ReconstructBlock(validator, blockHash) ==
    /\ RotorCanReconstructBlock(validator, blockHash)
    /\ blockHash \notin reconstructedBlocks[validator]
    /\ reconstructedBlocks' = [reconstructedBlocks EXCEPT 
           ![validator] = @ \union {blockHash}]
    /\ UNCHANGED <<receivedShreds, relayGraph, stakeDistribution,
                   networkMessages, bandwidthUsed, currentTime>>

(***************************************************************************
 * Network Dynamics
 ***************************************************************************)

\* Time advances (for message delivery simulation)
TimeAdvance ==
    /\ currentTime' = currentTime + 1
    /\ UNCHANGED <<receivedShreds, reconstructedBlocks, relayGraph, 
                   stakeDistribution, networkMessages, bandwidthUsed>>

\* Periodic bandwidth reset (models time windows)
ResetBandwidth ==
    /\ bandwidthUsed' = [v \in Validators |-> 0]
    /\ UNCHANGED <<receivedShreds, reconstructedBlocks, relayGraph, 
                   stakeDistribution, networkMessages, currentTime>>

(***************************************************************************
 * State Transitions
 ***************************************************************************)

Next ==
    \/ \E v \in Validators : SelectRelays(v)
    \/ \E leader \in Validators, h \in Hash :
           LET block == [slot |-> 1, blockHash |-> h, parentHash |-> NULL_VALUE,
                         slices |-> <<>>, leader |-> leader]
           IN LeaderBroadcastBlock(leader, block)
    \/ ReceiveShred  \* CORRECTED: Simple call, processes head of queue
    \/ \E v \in Validators, h \in Hash :
           \E s \in receivedShreds[v][h] :
               RelayShred(v, s, h)
    \/ \E v \in Validators, h \in Hash :
           ReconstructBlock(v, h)
    \/ TimeAdvance
    \/ ResetBandwidth

Spec == Init /\ [][Next]_rotorVars

(***************************************************************************
 * Safety Properties
 ***************************************************************************)

\* Property: If a block is reconstructed, validator has enough shreds
BlockReconstructionCorrectness ==
    \A v \in Validators : \A h \in reconstructedBlocks[v] :
        RotorCanReconstructBlock(v, h)

\* Property: Bandwidth usage never exceeds maximum
BandwidthSafety ==
    \A v \in Validators : bandwidthUsed[v] <= MaxBandwidth

\* Property: Shred propagation is monotonic (shreds never disappear)
ShredMonotonicity ==
    \A v \in Validators, h \in Hash :
        receivedShreds[v][h] \subseteq receivedShreds'[v][h]

(***************************************************************************
 * Liveness Properties
 ***************************************************************************)

\* Property: If leader broadcasts block, eventually all validators reconstruct it
\* (assuming sufficient network connectivity and bandwidth)
EventualBlockPropagation ==
    \A leader \in Validators, h \in Hash :
        (\E v \in Validators : h \in reconstructedBlocks[v]) =>
            <>(\A v \in Validators : h \in reconstructedBlocks[v])

\* Property: Network messages are eventually delivered
MessageDelivery ==
    \A i \in 1..Len(networkMessages) :
        LET msg == networkMessages[i]
        IN <>(msg \notin {networkMessages[j] : j \in 1..Len(networkMessages)})

(***************************************************************************
 * Performance Metrics
 ***************************************************************************)

\* Average bandwidth usage across all validators
AverageBandwidthUsage ==
    LET RECURSIVE SumBandwidth(_)
        SumBandwidth(vals) == IF vals = {} THEN 0 
                     ELSE LET val == CHOOSE val \in vals : TRUE
                          IN bandwidthUsed[val] + SumBandwidth(vals \ {val})
    IN SumBandwidth(Validators) \div Cardinality(Validators)

\* Number of validators that have reconstructed a specific block
BlockPropagationCount(blockHash) ==
    Cardinality({v \in Validators : blockHash \in reconstructedBlocks[v]})

\* Total shreds in the network
TotalShredsInNetwork ==
    LET RECURSIVE CountShreds(_)
        CountShreds(vals) == 
            IF vals = {} THEN 0
            ELSE LET val == CHOOSE val \in vals : TRUE
                 IN (LET RECURSIVE CountHashShreds(_)
                         CountHashShreds(hashes) ==
                             IF hashes = {} THEN 0
                             ELSE LET hashVal == CHOOSE hashVal \in hashes : TRUE
                                  IN Cardinality(receivedShreds[val][hashVal]) + 
                                     CountHashShreds(hashes \ {hashVal})
                     IN CountHashShreds(Hash)) + CountShreds(vals \ {val})
    IN CountShreds(Validators)

=============================================================================
