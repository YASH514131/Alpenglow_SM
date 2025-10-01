----------------------------- MODULE AlpenglowDataStructures -----------------------------
(*
 * Common data structures and type definitions for the Alpenglow protocol.
 * This module provides reusable structures for both Votor (consensus) and Rotor (dissemination).
 *)

EXTENDS Integers, Sequences, FiniteSets, TLC

--------------------------------------------------------------------------------
(* CONSTANTS *)
--------------------------------------------------------------------------------

CONSTANTS
    Validators,      \* Set of validator identities
    Slots,           \* Set of slot numbers (e.g., {0, 1, 2, 3})
    Hash,            \* Set of possible block hashes (renamed from HashSpace)
    NULL_VALUE,      \* Model value representing null/none
    
    \* Erasure coding parameters (for Rotor)
    Gamma,           \* γ: Number of data shreds per slice (e.g., 32 in production)
    BigGamma,        \* Γ: Total shreds per slice including parity (e.g., 64 in production)
    MaxSliceIndex,   \* Maximum slice index in a block
    MaxShredIndex    \* Maximum shred index in a slice

--------------------------------------------------------------------------------
(* BASIC TYPE DEFINITIONS *)
--------------------------------------------------------------------------------

(* A Vote is a tuple of validator, slot, and hash *)
Votes == Validators \X Slots \X Hash

(* A validator's stake (simplified to integer values) *)
(* ASSUME Validators \subseteq Nat  -- Removed: model values don't need to be Nat *)

(* Valid block hashes include NULL_VALUE for "no block" *)
ValidHashes == Hash \union {NULL_VALUE}

--------------------------------------------------------------------------------
(* UTILITY OPERATORS *)
--------------------------------------------------------------------------------

(* Check if a value is null *)
IsNull(v) == v = NULL_VALUE

(* Check if a value is not null *)
IsNotNull(v) == v /= NULL_VALUE

(* Maximum of two values *)
Max(a, b) == IF a > b THEN a ELSE b

(* Minimum of two values *)
Min(a, b) == IF a < b THEN a ELSE b

(* Count the number of elements in a set satisfying a predicate *)
CountIf(S, Pred(_)) == Cardinality({x \in S : Pred(x)})

(* Sum over a set with a function *)
SumOver(S, f(_)) == 
    LET AddToSum[s \in SUBSET S] ==
        IF s = {} THEN 0
        ELSE LET x == CHOOSE y \in s : TRUE
             IN f(x) + AddToSum[s \ {x}]
    IN AddToSum[S]

--------------------------------------------------------------------------------
(* QUORUM DEFINITIONS *)
--------------------------------------------------------------------------------

(* Simplified stake model: each validator has stake = 1 *)
Stake(v) == 1

(* Total stake in the system *)
TotalStake == Cardinality(Validators)

(* Quorum threshold: 2/3 of total stake (simplified) *)
QuorumThreshold == (2 * TotalStake) \div 3 + 1

(* Check if a set of validators forms a quorum *)
IsQuorum(V) == 
    /\ V \subseteq Validators
    /\ Cardinality(V) >= QuorumThreshold

--------------------------------------------------------------------------------
(* VOTE AGGREGATION *)
--------------------------------------------------------------------------------

(* Get all validators who voted for (slot, hash) *)
VotersFor(votes, slot, hash) ==
    {v \in Validators : <<v, slot, hash>> \in votes}

(* Check if (slot, hash) has a quorum of votes *)
HasQuorum(votes, slot, hash) ==
    IsQuorum(VotersFor(votes, slot, hash))

(* Get the hash with the most votes for a given slot (if any) *)
LeadingHash(votes, slot) ==
    LET voteCounts == {Cardinality(VotersFor(votes, slot, h2)) : h2 \in Hash}
        maxCount == CHOOSE max \in voteCounts : \A count \in voteCounts : count <= max
    IN CHOOSE h \in Hash : Cardinality(VotersFor(votes, slot, h)) = maxCount

================================================================================
