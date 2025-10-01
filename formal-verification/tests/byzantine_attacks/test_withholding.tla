------------------------ MODULE test_withholding ------------------------
(*
 * Test Case: Byzantine Withholding Attack
 * 
 * Scenario: A Byzantine validator proposes a block but withholds shreds
 * from honest validators. Verify that honest validators cannot reconstruct
 * and thus cannot vote (preventing false finalization).
 *)

EXTENDS TLC, Integers, Sequences, FiniteSets

CONSTANTS Validators, Slots, HashSpace, NULL_VALUE
CONSTANTS DataShredsPerBlock, TotalShredsPerBlock, RelaysPerValidator, MaxBandwidth

INSTANCE AlpenglowFull

--------------------------------------------------------------------------------
(* TEST SETUP *)
--------------------------------------------------------------------------------

TestValidators == {v1, v2, v3, vByzantine}
TestSlots == {0}
TestHashSpace == {h1}
TestDataShreds == 3  \* Need 3 shreds to reconstruct
TestTotalShreds == 5

--------------------------------------------------------------------------------
(* TEST SCENARIO *)
--------------------------------------------------------------------------------

TestScenario ==
    /\ Init
    /\ ProposeBlock(vByzantine, 0)
    /\ SelectRelays(vByzantine, {v1, v2})
    \* Byzantine sends only 2 shreds (insufficient)
    /\ BroadcastShred(vByzantine, v1, 0, 1)
    /\ BroadcastShred(vByzantine, v2, 0, 2)
    /\ ReceiveShred(v1, 0, 1)
    /\ ReceiveShred(v2, 0, 2)
    \* v1 and v2 cannot reconstruct (not enough shreds)
    /\ ~CanReconstruct(v1, 0)
    /\ ~CanReconstruct(v2, 0)
    \* Therefore cannot vote
    /\ ~ENABLED CastVote(v1, 0, h1)
    /\ ~ENABLED CastVote(v2, 0, h1)

--------------------------------------------------------------------------------
(* TEST PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * Property: Cannot finalize with insufficient shred distribution
 *)
NoFinalizationWithoutQuorumReconstruction ==
    \A s \in Slots, h \in HashSpace :
        IsNotNull(finalized[s]) =>
            \E Q \in SUBSET Validators :
                /\ IsQuorum(Q)
                /\ \A v \in Q : blocksReconstructed[v][s]

(*
 * Property: Reconstruction requires minimum shreds
 *)
ReconstructionRequiresMinimumShreds ==
    \A v \in Validators, s \in Slots :
        blocksReconstructed[v][s] =>
            Cardinality(shredsReceived[v][s]) >= DataShredsPerBlock

================================================================================
