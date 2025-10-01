-------------------------------- MODULE Votor --------------------------------
(*
 * Votor: Consensus Protocol for Alpenglow
 * 
 * Models the voting and finalization logic of Alpenglow's consensus layer.
 * Validators vote on blocks, achieve quorums, and finalize the blockchain.
 *)

EXTENDS AlpenglowDataStructures, Integers, Sequences, FiniteSets, TLC

--------------------------------------------------------------------------------
(* STATE VARIABLES *)
--------------------------------------------------------------------------------

VARIABLES
    votes,              \* Set of all votes cast: Validators × Slots × HashSpace
    highestVote,        \* highestVote[v] = highest slot v has voted on
    finalized,          \* finalized[s] = hash finalized at slot s (or NULL_VALUE)
    currentSlot         \* Current slot being processed

--------------------------------------------------------------------------------
(* TYPE INVARIANTS *)
--------------------------------------------------------------------------------

TypeOK ==
    /\ votes \subseteq Votes
    /\ highestVote \in [Validators -> Slots \union {0}]
    /\ finalized \in [Slots -> ValidHashes]
    /\ currentSlot \in Slots

--------------------------------------------------------------------------------
(* INITIALIZATION *)
--------------------------------------------------------------------------------

Init ==
    /\ votes = {}
    /\ highestVote = [v \in Validators |-> 0]
    /\ finalized = [s \in Slots |-> NULL_VALUE]
    /\ currentSlot = 0

--------------------------------------------------------------------------------
(* ACTIONS *)
--------------------------------------------------------------------------------

(*
 * CastVote: A validator votes for a hash at a slot
 * Preconditions:
 *   - Validator hasn't voted at this slot yet
 *   - Slot is not higher than validator's highest vote + 1
 *   - The slot hasn't been finalized yet
 *)
CastVote(v, s, h) ==
    /\ s \in Slots
    /\ h \in HashSpace
    /\ v \in Validators
    /\ <<v, s, h>> \notin votes                    \* Not already voted
    /\ s <= highestVote[v] + 1                      \* Monotonic voting
    /\ IsNull(finalized[s])                         \* Slot not finalized
    /\ votes' = votes \union {<<v, s, h>>}
    /\ highestVote' = [highestVote EXCEPT ![v] = Max(@, s)]
    /\ UNCHANGED <<finalized, currentSlot>>

(*
 * FinalizeSlot: Finalize a hash at a slot when it has a quorum
 * Preconditions:
 *   - The hash has a quorum of votes at this slot
 *   - The slot hasn't been finalized yet
 *)
FinalizeSlot(s, h) ==
    /\ s \in Slots
    /\ h \in HashSpace
    /\ HasQuorum(votes, s, h)                       \* Quorum achieved
    /\ IsNull(finalized[s])                         \* Not already finalized
    /\ finalized' = [finalized EXCEPT ![s] = h]
    /\ UNCHANGED <<votes, highestVote, currentSlot>>

(*
 * AdvanceSlot: Move to the next slot
 * Preconditions:
 *   - Current slot has been finalized
 *   - We haven't reached the last slot
 *)
AdvanceSlot ==
    /\ currentSlot \in Slots
    /\ currentSlot < Max(Slots)                     \* Not at last slot
    /\ IsNotNull(finalized[currentSlot])            \* Current slot finalized
    /\ currentSlot' = currentSlot + 1
    /\ UNCHANGED <<votes, highestVote, finalized>>

--------------------------------------------------------------------------------
(* COMBINED NEXT STATE *)
--------------------------------------------------------------------------------

Next ==
    \/ \E v \in Validators, s \in Slots, h \in HashSpace : CastVote(v, s, h)
    \/ \E s \in Slots, h \in HashSpace : FinalizeSlot(s, h)
    \/ AdvanceSlot

--------------------------------------------------------------------------------
(* SPECIFICATION *)
--------------------------------------------------------------------------------

Spec == Init /\ [][Next]_<<votes, highestVote, finalized, currentSlot>>

--------------------------------------------------------------------------------
(* SAFETY PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * NoConflictingFinalizations: Two different hashes cannot be finalized at the same slot
 *)
NoConflictingFinalizations ==
    \A s \in Slots :
        IsNotNull(finalized[s]) =>
            ~\E h \in HashSpace :
                /\ h /= finalized[s]
                /\ HasQuorum(votes, s, h)

(*
 * FinalizationIsMonotonic: Once a slot is finalized, it stays finalized with the same hash
 *)
FinalizationIsMonotonic ==
    \A s \in Slots :
        IsNotNull(finalized[s]) =>
            []( finalized[s] = finalized'[s] )

(*
 * VoteMonotonicity: Validators can only vote on increasing slots
 *)
VoteMonotonicity ==
    \A v \in Validators :
        [](highestVote'[v] >= highestVote[v])

(*
 * EventualFinalization: Every slot eventually gets finalized (liveness)
 * Note: This is a liveness property and may require fairness assumptions
 *)
EventualFinalization ==
    \A s \in Slots :
        <>( IsNotNull(finalized[s]) )

--------------------------------------------------------------------------------
(* INVARIANTS FOR MODEL CHECKING *)
--------------------------------------------------------------------------------

(*
 * SlotsAreFinalized: Check that slots get finalized in order
 *)
SlotsAreFinalized ==
    \A s1, s2 \in Slots :
        (s1 < s2 /\ IsNotNull(finalized[s2])) =>
            IsNotNull(finalized[s1])

(*
 * QuorumImpliesFinalization: If a hash has a quorum, it should be finalized or finalizable
 *)
QuorumImpliesFinalization ==
    \A s \in Slots, h \in HashSpace :
        (HasQuorum(votes, s, h) /\ IsNull(finalized[s])) =>
            ENABLED FinalizeSlot(s, h)

(*
 * NoDoubleVoting: A validator cannot vote for two different hashes at the same slot
 *)
NoDoubleVoting ==
    \A v \in Validators, s \in Slots, h1, h2 \in HashSpace :
        (h1 /= h2 /\ <<v, s, h1>> \in votes) =>
            <<v, s, h2>> \notin votes

================================================================================
