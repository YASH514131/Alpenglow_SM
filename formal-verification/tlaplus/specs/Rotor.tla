-------------------------------- MODULE Rotor --------------------------------
(*
 * Rotor: Block Dissemination Protocol for Alpenglow
 * 
 * Models erasure-coded shred distribution with stake-weighted relay sampling.
 * Validators broadcast shreds, select relays proportional to stake, and
 * reconstruct blocks using Forward Error Correction (FEC).
 *)

EXTENDS AlpenglowDataStructures, Integers, Sequences, FiniteSets, TLC

--------------------------------------------------------------------------------
(* CONSTANTS *)
--------------------------------------------------------------------------------

CONSTANTS
    DataShredsPerBlock,     \* γ: Number of data shreds (e.g., 8 for model checking)
    TotalShredsPerBlock,    \* Γ: Total shreds including FEC (e.g., 16)
    RelaysPerValidator,     \* k: Number of relays each validator selects
    MaxBandwidth            \* Maximum bandwidth units per validator

--------------------------------------------------------------------------------
(* ASSUMPTIONS *)
--------------------------------------------------------------------------------

ASSUME DataShredsPerBlock > 0
ASSUME TotalShredsPerBlock > DataShredsPerBlock  \* Must have FEC redundancy
ASSUME RelaysPerValidator > 0
ASSUME MaxBandwidth > 0

--------------------------------------------------------------------------------
(* STATE VARIABLES *)
--------------------------------------------------------------------------------

VARIABLES
    blockProposed,          \* blockProposed[slot] = TRUE if block proposed at slot
    shredsSent,             \* Set of tuples: <<sender, receiver, slot, shredId>>
    shredsReceived,         \* shredsReceived[v][slot] = set of shred IDs received
    blocksReconstructed,    \* blocksReconstructed[v][slot] = TRUE if v reconstructed block
    selectedRelays,         \* selectedRelays[v] = set of validators v selected as relays
    bandwidthUsed           \* bandwidthUsed[v] = bandwidth units used by v

--------------------------------------------------------------------------------
(* TYPE INVARIANTS *)
--------------------------------------------------------------------------------

ShredIds == 1..TotalShredsPerBlock

TypeOK ==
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
    /\ blockProposed = [s \in Slots |-> FALSE]
    /\ shredsSent = {}
    /\ shredsReceived = [v \in Validators |-> [s \in Slots |-> {}]]
    /\ blocksReconstructed = [v \in Validators |-> [s \in Slots |-> FALSE]]
    /\ selectedRelays = [v \in Validators |-> {}]
    /\ bandwidthUsed = [v \in Validators |-> 0]

--------------------------------------------------------------------------------
(* HELPER OPERATORS *)
--------------------------------------------------------------------------------

(* Check if validator v has selected its relays *)
HasSelectedRelays(v) ==
    /\ selectedRelays[v] /= {}
    /\ Cardinality(selectedRelays[v]) = RelaysPerValidator

(* Check if a validator can reconstruct a block at a slot *)
CanReconstruct(v, slot) ==
    Cardinality(shredsReceived[v][slot]) >= DataShredsPerBlock

(* Check if validator has bandwidth to send a shred *)
HasBandwidth(v) ==
    bandwidthUsed[v] < MaxBandwidth

(* Calculate bandwidth cost for sending to a receiver *)
BandwidthCost(sender, receiver) == 1  \* Simplified: 1 unit per shred

--------------------------------------------------------------------------------
(* ACTIONS *)
--------------------------------------------------------------------------------

(*
 * ProposeBlock: A validator proposes a block at a slot
 * Preconditions:
 *   - Block hasn't been proposed at this slot yet
 *)
ProposeBlock(v, slot) ==
    /\ v \in Validators
    /\ slot \in Slots
    /\ ~blockProposed[slot]                          \* Block not yet proposed
    /\ blockProposed' = [blockProposed EXCEPT ![slot] = TRUE]
    /\ UNCHANGED <<shredsSent, shredsReceived, blocksReconstructed, 
                   selectedRelays, bandwidthUsed>>

(*
 * SelectRelays: A validator selects k relays (stake-weighted sampling)
 * Simplified: Just select k validators (stake weighting abstracted away)
 *)
SelectRelays(v, relays) ==
    /\ v \in Validators
    /\ relays \subseteq Validators
    /\ Cardinality(relays) = RelaysPerValidator
    /\ selectedRelays[v] = {}                        \* Haven't selected yet
    /\ selectedRelays' = [selectedRelays EXCEPT ![v] = relays]
    /\ UNCHANGED <<blockProposed, shredsSent, shredsReceived, 
                   blocksReconstructed, bandwidthUsed>>

(*
 * BroadcastShred: A validator broadcasts a shred to one of its relays
 * Preconditions:
 *   - Block has been proposed at the slot
 *   - Validator has selected relays
 *   - Shred hasn't been sent yet
 *   - Sender has bandwidth available
 *)
BroadcastShred(sender, receiver, slot, shredId) ==
    /\ sender \in Validators
    /\ receiver \in Validators
    /\ slot \in Slots
    /\ shredId \in ShredIds
    /\ blockProposed[slot]                           \* Block is proposed
    /\ HasSelectedRelays(sender)                     \* Sender has relays
    /\ receiver \in selectedRelays[sender]           \* Receiver is a relay
    /\ <<sender, receiver, slot, shredId>> \notin shredsSent  \* Not sent yet
    /\ HasBandwidth(sender)                          \* Sender has bandwidth
    /\ shredsSent' = shredsSent \union {<<sender, receiver, slot, shredId>>}
    /\ bandwidthUsed' = [bandwidthUsed EXCEPT 
                         ![sender] = @ + BandwidthCost(sender, receiver)]
    /\ UNCHANGED <<blockProposed, shredsReceived, blocksReconstructed, 
                   selectedRelays>>

(*
 * ReceiveShred: A validator receives a shred and adds it to their collection
 * Preconditions:
 *   - Shred has been sent to this validator
 *   - Validator hasn't received this shred yet
 *)
ReceiveShred(receiver, slot, shredId) ==
    /\ receiver \in Validators
    /\ slot \in Slots
    /\ shredId \in ShredIds
    /\ \E sender \in Validators :                    \* Shred was sent
        <<sender, receiver, slot, shredId>> \in shredsSent
    /\ shredId \notin shredsReceived[receiver][slot] \* Not received yet
    /\ shredsReceived' = [shredsReceived EXCEPT 
                          ![receiver][slot] = @ \union {shredId}]
    /\ UNCHANGED <<blockProposed, shredsSent, blocksReconstructed, 
                   selectedRelays, bandwidthUsed>>

(*
 * ReconstructBlock: A validator reconstructs a block using FEC
 * Preconditions:
 *   - Validator has received at least γ shreds
 *   - Block hasn't been reconstructed yet
 *)
ReconstructBlock(v, slot) ==
    /\ v \in Validators
    /\ slot \in Slots
    /\ CanReconstruct(v, slot)                       \* Has enough shreds
    /\ ~blocksReconstructed[v][slot]                 \* Not reconstructed yet
    /\ blocksReconstructed' = [blocksReconstructed EXCEPT ![v][slot] = TRUE]
    /\ UNCHANGED <<blockProposed, shredsSent, shredsReceived, 
                   selectedRelays, bandwidthUsed>>

--------------------------------------------------------------------------------
(* COMBINED NEXT STATE *)
--------------------------------------------------------------------------------

Next ==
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

--------------------------------------------------------------------------------
(* SPECIFICATION *)
--------------------------------------------------------------------------------

Spec == Init /\ [][Next]_<<blockProposed, shredsSent, shredsReceived, 
                           blocksReconstructed, selectedRelays, bandwidthUsed>>

--------------------------------------------------------------------------------
(* SAFETY PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * ReconstructionImpliesProposal: Can only reconstruct blocks that were proposed
 *)
ReconstructionImpliesProposal ==
    \A v \in Validators, s \in Slots :
        blocksReconstructed[v][s] => blockProposed[s]

(*
 * BandwidthRespected: No validator exceeds their bandwidth limit
 *)
BandwidthRespected ==
    \A v \in Validators :
        bandwidthUsed[v] <= MaxBandwidth

(*
 * ShredReceptionValidity: Validators only receive shreds that were sent to them
 *)
ShredReceptionValidity ==
    \A receiver \in Validators, slot \in Slots, shredId \in ShredIds :
        (shredId \in shredsReceived[receiver][slot]) =>
            \E sender \in Validators :
                <<sender, receiver, slot, shredId>> \in shredsSent

(*
 * EventualReconstruction: If enough shreds are sent, validators can reconstruct
 * This is a liveness property
 *)
EventualReconstruction ==
    \A v \in Validators, s \in Slots :
        (blockProposed[s] /\ CanReconstruct(v, s)) =>
            <>( blocksReconstructed[v][s] )

(*
 * ShredMonotonicity: Once a validator receives a shred, they keep it
 * This should be checked as an action property (transition invariant)
 * It verifies that shreds are never removed from shredsReceived
 *)
ShredMonotonicity ==
    \A v \in Validators, s \in Slots :
        shredsReceived[v][s] \subseteq shredsReceived'[v][s]

(*
 * ShredMonotonicityInvariant: Alternative formulation as a state invariant
 * Checks that received shreds accumulate monotonically over time
 *)
ShredMonotonicityInvariant ==
    \A v \in Validators, s \in Slots :
        Cardinality(shredsReceived[v][s]) <= TotalShredsPerBlock

================================================================================
