------------------------ MODULE test_split_brain ------------------------
(*
 * Test Case: Network Split-Brain Scenario
 * 
 * Scenario: Network partitions into two groups. Each partition tries
 * to finalize different hashes. Verify that without quorum in either
 * partition, neither can finalize (preventing conflicting finalizations).
 *)

EXTENDS TLC, Integers, Sequences, FiniteSets

CONSTANTS Validators, Slots, HashSpace, NULL_VALUE

INSTANCE Votor

--------------------------------------------------------------------------------
(* TEST SETUP *)
--------------------------------------------------------------------------------

\* 6 validators split 3-3 (neither has 2/3 quorum)
TestValidators == {vA1, vA2, vA3, vB1, vB2, vB3}
TestSlots == {0}
TestHashSpace == {hPartitionA, hPartitionB}

\* Partition A: {vA1, vA2, vA3}
\* Partition B: {vB1, vB2, vB3}
\* Quorum requires 5 out of 6 validators

--------------------------------------------------------------------------------
(* TEST SCENARIO *)
--------------------------------------------------------------------------------

TestScenario ==
    /\ Init
    \* Partition A votes for hPartitionA
    /\ CastVote(vA1, 0, hPartitionA)
    /\ CastVote(vA2, 0, hPartitionA)
    /\ CastVote(vA3, 0, hPartitionA)
    \* Partition B votes for hPartitionB
    /\ CastVote(vB1, 0, hPartitionB)
    /\ CastVote(vB2, 0, hPartitionB)
    /\ CastVote(vB3, 0, hPartitionB)
    \* Neither has quorum
    /\ ~HasQuorum(votes, 0, hPartitionA)
    /\ ~HasQuorum(votes, 0, hPartitionB)
    \* Neither can finalize
    /\ IsNull(finalized[0])

--------------------------------------------------------------------------------
(* TEST PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * Property: Split votes prevent finalization
 *)
SplitVotesPreventFinalization ==
    LET votesA == Cardinality(VotersFor(votes, 0, hPartitionA))
        votesB == Cardinality(VotersFor(votes, 0, hPartitionB))
    IN (votesA < QuorumThreshold /\ votesB < QuorumThreshold) =>
        IsNull(finalized[0])

(*
 * Property: No conflicting finalizations possible
 *)
NoConflictingFinalizations ==
    \A s \in Slots, h1, h2 \in HashSpace :
        (h1 /= h2 /\ IsNotNull(finalized[s])) =>
            finalized[s] /= h1 \/ ~HasQuorum(votes, s, h2)

(*
 * Property: Safety maintained during partition
 *)
SafetyDuringPartition ==
    \A s \in Slots :
        IsNotNull(finalized[s]) =>
            \A h \in HashSpace :
                (h /= finalized[s]) => ~HasQuorum(votes, s, h)

================================================================================
