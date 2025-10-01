---------------------------- MODULE AlpenglowFull ----------------------------
(*
 * AlpenglowFull: Integrated Consensus and Dissemination Protocol
 * 
 * Combines Votor (consensus) and Rotor (dissemination) into a single
 * executable specification modeling the complete Alpenglow protocol.
 * 
 * Integration Constraint: Validators can only vote on blocks they have
 * successfully reconstructed via Rotor's shred dissemination.
 *)

EXTENDS AlpenglowDataStructures, Integers, Sequences, FiniteSets, TLC

--------------------------------------------------------------------------------
(* CONSTANTS - Rotor-specific *)
--------------------------------------------------------------------------------

CONSTANTS
    DataShredsPerBlock,     \* γ: Number of data shreds needed for reconstruction
    TotalShredsPerBlock,    \* Γ: Total shreds including FEC redundancy
    RelaysPerValidator,     \* k: Number of relays each validator selects
    MaxBandwidth            \* Maximum bandwidth units per validator

--------------------------------------------------------------------------------
(* STATE VARIABLES *)
--------------------------------------------------------------------------------

VARIABLES
    \* Votor (Consensus) State
    votes,                  \* Set of all votes: Validators × Slots × Hash
    highestVote,            \* highestVote[v] = highest slot v has voted on
    finalized,              \* finalized[s] = hash finalized at slot s (or NULL_VALUE)
    currentSlot,            \* Current slot being processed
    
    \* Rotor (Dissemination) State
    blockProposed,          \* blockProposed[slot] = TRUE if block proposed
    shredsSent,             \* Set of <<sender, receiver, slot, shredId>> tuples
    shredsReceived,         \* shredsReceived[v][slot] = set of shred IDs received
    blocksReconstructed,    \* blocksReconstructed[v][slot] = TRUE if reconstructed
    selectedRelays,         \* selectedRelays[v] = set of validators v selected as relays
    bandwidthUsed           \* bandwidthUsed[v] = bandwidth units used

--------------------------------------------------------------------------------
(* TYPE INVARIANTS *)
--------------------------------------------------------------------------------

ShredIds == 1..TotalShredsPerBlock

TypeOK ==
    \* Votor types
    /\ votes \subseteq Votes
    /\ highestVote \in [Validators -> Slots \union {0}]
    /\ finalized \in [Slots -> ValidHashes]
    /\ currentSlot \in Slots
    \* Rotor types
    /\ blockProposed \in [Slots -> BOOLEAN]
    /\ shredsSent \subseteq (Validators \X Validators \X Slots \X ShredIds)
    /\ shredsReceived \in [Validators -> [Slots -> SUBSET ShredIds]]
    /\ blocksReconstructed \in [Validators -> [Slots -> BOOLEAN]]
    /\ selectedRelays \in [Validators -> SUBSET Validators]
    /\ bandwidthUsed \in [Validators -> 0..MaxBandwidth]

--------------------------------------------------------------------------------
(* INITIALIZATION *)
--------------------------------------------------------------------------------

Init ==
    \* Votor initialization
    /\ votes = {}
    /\ highestVote = [v \in Validators |-> 0]
    /\ finalized = [s \in Slots |-> NULL_VALUE]
    /\ currentSlot = 0
    \* Rotor initialization
    /\ blockProposed = [s \in Slots |-> FALSE]
    /\ shredsSent = {}
    /\ shredsReceived = [v \in Validators |-> [s \in Slots |-> {}]]
    /\ blocksReconstructed = [v \in Validators |-> [s \in Slots |-> FALSE]]
    /\ selectedRelays = [v \in Validators |-> {}]
    /\ bandwidthUsed = [v \in Validators |-> 0]

--------------------------------------------------------------------------------
(* HELPER OPERATORS *)
--------------------------------------------------------------------------------

(* Rotor helpers *)
HasSelectedRelays(v) ==
    /\ selectedRelays[v] /= {}
    /\ Cardinality(selectedRelays[v]) = RelaysPerValidator

CanReconstruct(v, slot) ==
    Cardinality(shredsReceived[v][slot]) >= DataShredsPerBlock

HasBandwidth(v) ==
    bandwidthUsed[v] < MaxBandwidth

BandwidthCost(sender, receiver) == 1

--------------------------------------------------------------------------------
(* ROTOR ACTIONS *)
--------------------------------------------------------------------------------

ProposeBlock(v, slot) ==
    /\ v \in Validators
    /\ slot \in Slots
    /\ ~blockProposed[slot]
    /\ blockProposed' = [blockProposed EXCEPT ![slot] = TRUE]
    /\ UNCHANGED <<votes, highestVote, finalized, currentSlot,
                   shredsSent, shredsReceived, blocksReconstructed, 
                   selectedRelays, bandwidthUsed>>

SelectRelays(v, relays) ==
    /\ v \in Validators
    /\ relays \subseteq Validators
    /\ Cardinality(relays) = RelaysPerValidator
    /\ selectedRelays[v] = {}
    /\ selectedRelays' = [selectedRelays EXCEPT ![v] = relays]
    /\ UNCHANGED <<votes, highestVote, finalized, currentSlot,
                   blockProposed, shredsSent, shredsReceived, 
                   blocksReconstructed, bandwidthUsed>>

BroadcastShred(sender, receiver, slot, shredId) ==
    /\ sender \in Validators
    /\ receiver \in Validators
    /\ slot \in Slots
    /\ shredId \in ShredIds
    /\ blockProposed[slot]
    /\ HasSelectedRelays(sender)
    /\ receiver \in selectedRelays[sender]
    /\ <<sender, receiver, slot, shredId>> \notin shredsSent
    /\ HasBandwidth(sender)
    /\ shredsSent' = shredsSent \union {<<sender, receiver, slot, shredId>>}
    /\ bandwidthUsed' = [bandwidthUsed EXCEPT 
                         ![sender] = @ + BandwidthCost(sender, receiver)]
    /\ UNCHANGED <<votes, highestVote, finalized, currentSlot,
                   blockProposed, shredsReceived, blocksReconstructed, 
                   selectedRelays>>

ReceiveShred(receiver, slot, shredId) ==
    /\ receiver \in Validators
    /\ slot \in Slots
    /\ shredId \in ShredIds
    /\ \E sender \in Validators :
        <<sender, receiver, slot, shredId>> \in shredsSent
    /\ shredId \notin shredsReceived[receiver][slot]
    /\ shredsReceived' = [shredsReceived EXCEPT 
                          ![receiver][slot] = @ \union {shredId}]
    /\ UNCHANGED <<votes, highestVote, finalized, currentSlot,
                   blockProposed, shredsSent, blocksReconstructed, 
                   selectedRelays, bandwidthUsed>>

ReconstructBlock(v, slot) ==
    /\ v \in Validators
    /\ slot \in Slots
    /\ CanReconstruct(v, slot)
    /\ ~blocksReconstructed[v][slot]
    /\ blocksReconstructed' = [blocksReconstructed EXCEPT ![v][slot] = TRUE]
    /\ UNCHANGED <<votes, highestVote, finalized, currentSlot,
                   blockProposed, shredsSent, shredsReceived, 
                   selectedRelays, bandwidthUsed>>

--------------------------------------------------------------------------------
(* VOTOR ACTIONS - WITH INTEGRATION CONSTRAINT *)
--------------------------------------------------------------------------------

(*
 * CastVote: A validator votes for a hash at a slot
 * INTEGRATION CONSTRAINT: Can only vote after reconstructing the block
 *)
CastVote(v, s, h) ==
    /\ s \in Slots
    /\ h \in Hash
    /\ v \in Validators
    /\ <<v, s, h>> \notin votes
    /\ s <= highestVote[v] + 1
    /\ IsNull(finalized[s])
    /\ blocksReconstructed[v][s]                     \* INTEGRATION: Must reconstruct first
    /\ votes' = votes \union {<<v, s, h>>}
    /\ highestVote' = [highestVote EXCEPT ![v] = Max(@, s)]
    /\ UNCHANGED <<finalized, currentSlot,
                   blockProposed, shredsSent, shredsReceived, blocksReconstructed, 
                   selectedRelays, bandwidthUsed>>

FinalizeSlot(s, h) ==
    /\ s \in Slots
    /\ h \in Hash
    /\ HasQuorum(votes, s, h)
    /\ IsNull(finalized[s])
    /\ finalized' = [finalized EXCEPT ![s] = h]
    /\ UNCHANGED <<votes, highestVote, currentSlot,
                   blockProposed, shredsSent, shredsReceived, blocksReconstructed, 
                   selectedRelays, bandwidthUsed>>

AdvanceSlot ==
    /\ currentSlot \in Slots
    /\ currentSlot < (CHOOSE max \in Slots : \A s \in Slots : s <= max)
    /\ IsNotNull(finalized[currentSlot])
    /\ currentSlot' = currentSlot + 1
    /\ UNCHANGED <<votes, highestVote, finalized,
                   blockProposed, shredsSent, shredsReceived, blocksReconstructed, 
                   selectedRelays, bandwidthUsed>>

--------------------------------------------------------------------------------
(* COMBINED NEXT STATE *)
--------------------------------------------------------------------------------

Next ==
    \* Rotor actions
    \/ \E v \in Validators, s \in Slots : 
        ProposeBlock(v, s)
    \/ \E v \in Validators, relays \in SUBSET Validators : 
        SelectRelays(v, relays)
    \/ \E sender, receiver \in Validators, s \in Slots, shredId \in ShredIds : 
        BroadcastShred(sender, receiver, s, shredId)
    \/ \E receiver \in Validators, s \in Slots, shredId \in ShredIds : 
        ReceiveShred(receiver, s, shredId)
    \/ \E v \in Validators, s \in Slots : 
        ReconstructBlock(v, s)
    \* Votor actions (with integration constraint)
    \/ \E v \in Validators, s \in Slots, h \in Hash : 
        CastVote(v, s, h)
    \/ \E s \in Slots, h \in Hash : 
        FinalizeSlot(s, h)
    \/ AdvanceSlot

--------------------------------------------------------------------------------
(* SPECIFICATION *)
--------------------------------------------------------------------------------

vars == <<votes, highestVote, finalized, currentSlot,
          blockProposed, shredsSent, shredsReceived, blocksReconstructed, 
          selectedRelays, bandwidthUsed>>

Spec == Init /\ [][Next]_vars

--------------------------------------------------------------------------------
(* INTEGRATED SAFETY PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * NoConflictingFinalizations: Two different hashes cannot be finalized at the same slot
 * (From Votor)
 *)
NoConflictingFinalizations ==
    \A s \in Slots :
        IsNotNull(finalized[s]) =>
            ~\E h \in Hash :
                /\ h /= finalized[s]
                /\ HasQuorum(votes, s, h)

(*
 * FinalizationRequiresReconstruction: A finalized block must have been
 * reconstructed by a quorum of validators
 * (Integration property)
 *)
FinalizationRequiresReconstruction ==
    \A s \in Slots :
        IsNotNull(finalized[s]) =>
            \E Q \in SUBSET Validators :
                /\ IsQuorum(Q)
                /\ \A v \in Q : blocksReconstructed[v][s]

(*
 * VotingRequiresReconstruction: Validators only vote on blocks they've reconstructed
 * (Integration property)
 *)
VotingRequiresReconstruction ==
    \A v \in Validators, s \in Slots, h \in Hash :
        <<v, s, h>> \in votes => blocksReconstructed[v][s]

(*
 * BandwidthRespected: No validator exceeds their bandwidth limit
 * (From Rotor)
 *)
BandwidthRespected ==
    \A v \in Validators :
        bandwidthUsed[v] <= MaxBandwidth

(*
 * ReconstructionImpliesProposal: Can only reconstruct blocks that were proposed
 * (From Rotor)
 *)
ReconstructionImpliesProposal ==
    \A v \in Validators, s \in Slots :
        blocksReconstructed[v][s] => blockProposed[s]

================================================================================
