-------------------- MODULE test_late_reconstruction --------------------
(*
 * Test Case: Late Block Reconstruction in Integration
 * 
 * Scenario: A validator tries to vote before reconstructing the block.
 * Verify that the integration constraint prevents voting.
 *)

EXTENDS TLC, Integers, Sequences, FiniteSets

CONSTANTS Validators, Slots, HashSpace, NULL_VALUE
CONSTANTS DataShredsPerBlock, TotalShredsPerBlock, RelaysPerValidator, MaxBandwidth

INSTANCE AlpenglowFull

--------------------------------------------------------------------------------
(* TEST SETUP *)
--------------------------------------------------------------------------------

TestValidators == {v1, v2, v3}
TestSlots == {0}
TestHashSpace == {h1}

--------------------------------------------------------------------------------
(* TEST SCENARIO *)
--------------------------------------------------------------------------------

TestScenario ==
    /\ Init
    /\ ProposeBlock(v1, 0)
    \* v2 tries to vote WITHOUT reconstructing first
    /\ ~blocksReconstructed[v2][0]
    /\ ~ENABLED CastVote(v2, 0, h1)  \* Should be blocked

--------------------------------------------------------------------------------
(* TEST PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * Property: Cannot vote without reconstruction
 *)
NoVoteWithoutReconstruction ==
    \A v \in Validators, s \in Slots, h \in HashSpace :
        <<v, s, h>> \in votes => blocksReconstructed[v][s]

(*
 * Property: Vote is enabled only after reconstruction
 *)
VoteEnabledAfterReconstruction ==
    \A v \in Validators, s \in Slots, h \in HashSpace :
        (blocksReconstructed[v][s] /\ IsNull(finalized[s])) =>
            ENABLED CastVote(v, s, h)

================================================================================
