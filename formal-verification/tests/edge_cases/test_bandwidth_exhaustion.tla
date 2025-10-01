-------------------- MODULE test_bandwidth_exhaustion --------------------
(*
 * Test Case: Bandwidth Exhaustion in Rotor
 * 
 * Scenario: A validator tries to broadcast more shreds than their
 * bandwidth allows. Verify bandwidth limits are respected.
 *)

EXTENDS TLC, Integers, Sequences, FiniteSets

CONSTANTS Validators, Slots, HashSpace, NULL_VALUE
CONSTANTS DataShredsPerBlock, TotalShredsPerBlock, RelaysPerValidator, MaxBandwidth

INSTANCE Rotor

--------------------------------------------------------------------------------
(* TEST SETUP *)
--------------------------------------------------------------------------------

TestValidators == {v1, v2, v3}
TestSlots == {0}
TestHashSpace == {h1}
TestDataShreds == 2
TestTotalShreds == 4
TestRelays == 2
TestMaxBandwidth == 3  \* Deliberately low to test exhaustion

--------------------------------------------------------------------------------
(* TEST SCENARIO *)
--------------------------------------------------------------------------------

TestScenario ==
    /\ Init
    /\ ProposeBlock(v1, 0)
    /\ SelectRelays(v1, {v2, v3})
    \* Try to broadcast 4 shreds with only bandwidth for 3
    /\ BroadcastShred(v1, v2, 0, 1)
    /\ BroadcastShred(v1, v2, 0, 2)
    /\ BroadcastShred(v1, v3, 0, 3)
    \* This should fail due to bandwidth exhaustion
    /\ ~ENABLED BroadcastShred(v1, v3, 0, 4)

--------------------------------------------------------------------------------
(* TEST PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * Property: Bandwidth never exceeds limit
 *)
BandwidthNeverExceeded ==
    \A v \in Validators : bandwidthUsed[v] <= MaxBandwidth

(*
 * Property: Cannot broadcast when bandwidth exhausted
 *)
BlockedWhenExhausted ==
    \A v \in Validators :
        (bandwidthUsed[v] = MaxBandwidth) =>
            ~(\E receiver \in Validators, s \in Slots, shredId \in ShredIds :
                ENABLED BroadcastShred(v, receiver, s, shredId))

================================================================================
