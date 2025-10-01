------------------------ MODULE test_concurrent_votes ------------------------
(*
 * Test Case: Concurrent Voting on Same Slot
 * 
 * Scenario: Multiple validators vote simultaneously on the same slot
 * with different hashes. Verify that only one hash gets finalized.
 *)

EXTENDS TLC, Integers, Sequences, FiniteSets

CONSTANTS Validators, Slots, HashSpace, NULL_VALUE

INSTANCE Votor

--------------------------------------------------------------------------------
(* TEST SETUP *)
--------------------------------------------------------------------------------

TestValidators == {v1, v2, v3, v4}
TestSlots == {0, 1}
TestHashSpace == {h1, h2}

--------------------------------------------------------------------------------
(* TEST SCENARIO *)
--------------------------------------------------------------------------------

TestScenario ==
    /\ Init
    \* Validators v1, v2 vote for h1 at slot 0
    /\ CastVote(v1, 0, h1)
    /\ CastVote(v2, 0, h1)
    \* Validators v3, v4 vote for h2 at slot 0
    /\ CastVote(v3, 0, h2)
    /\ CastVote(v4, 0, h2)
    \* Try to finalize both (should fail for one)
    /\ ENABLED FinalizeSlot(0, h1) \/ ENABLED FinalizeSlot(0, h2)
    
--------------------------------------------------------------------------------
(* TEST PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * Property: Only one hash can be finalized at slot 0
 *)
OnlyOneFinalization ==
    ~(IsNotNull(finalized[0]) /\ 
      \E h \in HashSpace : h /= finalized[0] /\ HasQuorum(votes, 0, h))

(*
 * Property: If both hashes have equal votes, neither should finalize
 *)
TieBreaking ==
    (Cardinality(VotersFor(votes, 0, h1)) = Cardinality(VotersFor(votes, 0, h2))) =>
        IsNull(finalized[0])

================================================================================
