-------------------- MODULE test_partition_recovery --------------------
(*
 * Test Case: Network Partition Recovery
 * 
 * Scenario: Network partitions, then heals. Verify that after healing,
 * the protocol can make progress and reach finalization with proper quorum.
 *)

EXTENDS TLC, Integers, Sequences, FiniteSets

CONSTANTS Validators, Slots, HashSpace, NULL_VALUE

INSTANCE Votor

--------------------------------------------------------------------------------
(* TEST SETUP *)
--------------------------------------------------------------------------------

TestValidators == {v1, v2, v3, v4, v5}
TestSlots == {0, 1}
TestHashSpace == {h1}

--------------------------------------------------------------------------------
(* TEST SCENARIO *)
--------------------------------------------------------------------------------

TestScenario ==
    /\ Init
    \* PHASE 1: Partition (3-2 split, no quorum)
    /\ CastVote(v1, 0, h1)
    /\ CastVote(v2, 0, h1)
    /\ CastVote(v3, 0, h1)
    /\ Cardinality(VotersFor(votes, 0, h1)) = 3
    /\ ~HasQuorum(votes, 0, h1)  \* 3 < 4 (need 4/5 for quorum)
    /\ IsNull(finalized[0])
    \* PHASE 2: Network heals, remaining validators join
    /\ CastVote(v4, 0, h1)
    /\ Cardinality(VotersFor(votes, 0, h1)) = 4
    /\ HasQuorum(votes, 0, h1)  \* Now have quorum
    \* PHASE 3: Finalization succeeds
    /\ ENABLED FinalizeSlot(0, h1)
    /\ FinalizeSlot(0, h1)
    /\ IsNotNull(finalized[0])

--------------------------------------------------------------------------------
(* TEST PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * Property: Progress after healing
 *)
ProgressAfterHealing ==
    (Cardinality(VotersFor(votes, 0, h1)) >= QuorumThreshold) =>
        <>( IsNotNull(finalized[0]) )

(*
 * Property: No votes lost during partition
 *)
VotesPersistAcrossPartition ==
    \A v \in Validators, s \in Slots, h \in HashSpace :
        <<v, s, h>> \in votes => []( <<v, s, h>> \in votes' )

(*
 * Property: Finalization possible after quorum reached
 *)
FinalizationAfterQuorum ==
    \A s \in Slots, h \in HashSpace :
        (HasQuorum(votes, s, h) /\ IsNull(finalized[s])) =>
            ENABLED FinalizeSlot(s, h)

================================================================================
