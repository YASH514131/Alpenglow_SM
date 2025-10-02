------------------------ MODULE test_equivocation ------------------------
(*
 * Test Case: Byzantine Equivocation Attack
 * 
 * Scenario: A Byzantine validator tries to vote for two different
 * hashes at the same slot (equivocation). Verify that the protocol
 * prevents double voting.
 *)

EXTENDS TLC, Integers, Sequences, FiniteSets

CONSTANTS Validators, Slots, HashSpace, NULL_VALUE

V == INSTANCE "../../tlaplus/specs/Votor"

--------------------------------------------------------------------------------
(* TEST SETUP *)
--------------------------------------------------------------------------------

TestValidators == {v1, v2, v3, vByzantine}
TestSlots == {0}
TestHashSpace == {h1, h2}

--------------------------------------------------------------------------------
(* TEST SCENARIO *)
--------------------------------------------------------------------------------

TestScenario ==
    /\ Init
    \* Byzantine validator votes for h1
    /\ CastVote(vByzantine, 0, h1)
    \* Byzantine validator tries to vote for h2 (should fail)
    /\ ~ENABLED CastVote(vByzantine, 0, h2)

--------------------------------------------------------------------------------
(* TEST PROPERTIES *)
--------------------------------------------------------------------------------

(*
 * Property: No validator can vote twice at same slot
 *)
NoDoubleVoting ==
    \A v \in Validators, s \in Slots, h1, h2 \in HashSpace :
        (h1 /= h2 /\ <<v, s, h1>> \in votes) => <<v, s, h2>> \notin votes

(*
 * Property: After voting, second vote is not enabled
 *)
SecondVoteDisabled ==
    \A v \in Validators, s \in Slots, h1, h2 \in HashSpace :
        (h1 /= h2 /\ <<v, s, h1>> \in votes) =>
            ~ENABLED CastVote(v, s, h2)

(*
 * Property: Votes are immutable once cast
 *)
VotesImmutable ==
    \A v \in Validators, s \in Slots, h \in HashSpace :
        <<v, s, h>> \in votes => []( <<v, s, h>> \in votes' )

================================================================================
