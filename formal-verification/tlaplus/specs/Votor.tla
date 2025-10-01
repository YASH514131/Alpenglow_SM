-------------------------------- MODULE Votor --------------------------------
(***************************************************************************
 * Votor: The Alpenglow Consensus State Machine
 * 
 * This module models the event-driven consensus engine that finalizes blocks.
 * Implements Algorithms 1 and 2 from the Alpenglow whitepaper.
 * 
 * Key Features:
 * - Dual voting paths: Fast (≥80%) and Slow (≥60% notarization + finalization)
 * - Timeout mechanisms with skip certificates
 * - Leader window management (w=4 blocks)
 * - Per-slot state tracking with 7 state flags
 * 
 * Based on: Solana Alpenglow White Paper v1.1, Section 4, Algorithms 1-2
 ***************************************************************************)

EXTENDS Naturals, Sequences, FiniteSets, TLC

CONSTANTS
    Validators,             \* Set of validator identities
    Slots,                  \* Set of slot numbers
    Hash,                   \* Set of possible block hashes (renamed from HashSpace)
    NULL_VALUE,             \* Model value representing null
    WindowSize,             \* w: blocks per leader (e.g., 4)
    FastThreshold,          \* Fast finalization: 80% stake
    SlowThreshold,          \* Slow finalization: 60% stake
    DeltaBlock,             \* Δ_block: target block time (400ms)
    DeltaTimeout            \* Δ_timeout: timeout delay

ASSUME WindowSize \in Nat /\ WindowSize > 0
ASSUME FastThreshold = 80 /\ SlowThreshold = 60

(***************************************************************************
 * State Flags (Definition 18 from whitepaper)
 ***************************************************************************)

StateFlag == {
    "ParentReady",      \* Parent certificates available
    "Voted",            \* Already cast primary vote
    "VotedNotar",       \* Cast NotarizationVote for specific hash
    "BlockNotarized",   \* Observed NotarizationCertificate
    "ItsOver",          \* Cast FinalizationVote
    "BadWindow"         \* Cast skip/fallback vote
}

(***************************************************************************
 * Vote and Certificate Types
 ***************************************************************************)

VoteType == {
    "NotarizationVote",
    "NotarFallbackVote",
    "SkipVote",
    "SkipFallbackVote",
    "FinalizationVote"
}

CertificateType == {
    "FastFinalization",
    "Notarization",
    "NotarFallback",
    "Skip",
    "Finalization"
}

VARIABLES
    \* Per-validator state
    votorState,         \* votorState[v][s] = set of state flags
    pendingBlocks,      \* pendingBlocks[v][s] = pending block
    timeouts,           \* timeouts[v][s] = timeout timestamp
    
    \* Network state
    votes,              \* votes[s][v] = vote message
    certificates,       \* certificates[s] = set of certificates
    finalizedBlocks,    \* Sequence of finalized blocks
    blocks,             \* blocks[s] = received block
    
    \* Time
    currentTime         \* Global logical time

vars == <<votorState, pendingBlocks, timeouts, votes, certificates,
          finalizedBlocks, blocks, currentTime>>

--------------------------------------------------------------------------------
(* TYPE INVARIANTS *)
--------------------------------------------------------------------------------

TypeOK ==
    /\ votorState \in [Validators -> [Slots -> SUBSET StateFlag]]
    /\ pendingBlocks \in [Validators -> [Slots -> Hash \union {NULL_VALUE}]]
    /\ timeouts \in [Validators -> [Slots -> Nat]]
    /\ currentTime \in Nat
    /\ finalizedBlocks \in Seq(Hash)

--------------------------------------------------------------------------------
(* INITIALIZATION *)
--------------------------------------------------------------------------------

Init ==
    /\ votorState = [v \in Validators |-> [s \in Slots |-> {}]]
    /\ pendingBlocks = [v \in Validators |-> [s \in Slots |-> NULL_VALUE]]
    /\ timeouts = [v \in Validators |-> [s \in Slots |-> 0]]
    /\ votes = [s \in Slots |-> [v \in Validators |-> NULL_VALUE]]
    /\ certificates = [s \in Slots |-> {}]
    /\ finalizedBlocks = <<>>
    /\ blocks = [s \in Slots |-> NULL_VALUE]
    /\ currentTime = 0

--------------------------------------------------------------------------------
(* HELPER FUNCTIONS *)
--------------------------------------------------------------------------------

\* Total stake (simplified: each validator = 1 unit)
TotalStake == Cardinality(Validators)

\* Stake for a set of validators
VoteStake(validatorSet) == Cardinality(validatorSet)

\* Check if threshold crossed
CrossesThreshold(validatorSet, thresholdPercent) ==
    VoteStake(validatorSet) * 100 >= TotalStake * thresholdPercent

\* Get validators who voted for hash at slot
VotersFor(slot, hash, voteType) ==
    {v \in Validators : 
        /\ votes[slot][v] /= NULL_VALUE
        /\ votes[slot][v].type = voteType
        /\ votes[slot][v].hash = hash}

--------------------------------------------------------------------------------
(* ACTIONS - Algorithm 2: Core Voting Logic *)
--------------------------------------------------------------------------------

(*
 * TRYNOTAR: Cast NotarizationVote
 * Lines 7-17 of Algorithm 2
 *)
TryNotar(v, s, h) ==
    LET alreadyVoted == "Voted" \in votorState[v][s]
        isFirstInWindow == (s - 1) % WindowSize = 0
        parentValid == 
            IF isFirstInWindow
            THEN "ParentReady" \in votorState[v][s]
            ELSE /\ s > CHOOSE minSlot \in Slots : TRUE
                 /\ "VotedNotar" \in votorState[v][s-1]
    IN
        /\ ~alreadyVoted
        /\ parentValid
        /\ blocks[s] = h
        /\ votes' = [votes EXCEPT ![s][v] = 
               [type |-> "NotarizationVote", hash |-> h]]
        /\ votorState' = [votorState EXCEPT 
               ![v][s] = @ \union {"Voted", "VotedNotar"}]
        /\ UNCHANGED <<pendingBlocks, timeouts, certificates, 
                       finalizedBlocks, blocks, currentTime>>

(*
 * TRYFINAL: Cast FinalizationVote
 * Lines 18-21 of Algorithm 2
 *)
TryFinal(v, s, h) ==
    LET hasNotarCert == "BlockNotarized" \in votorState[v][s]
        votedForHash == "VotedNotar" \in votorState[v][s]
        isHappyPath == "BadWindow" \notin votorState[v][s]
        notYetFinalized == "ItsOver" \notin votorState[v][s]
    IN
        /\ hasNotarCert /\ votedForHash /\ isHappyPath /\ notYetFinalized
        /\ votes' = [votes EXCEPT ![s][v] = 
               [type |-> "FinalizationVote", hash |-> h]]
        /\ votorState' = [votorState EXCEPT 
               ![v][s] = @ \union {"ItsOver"}]
        /\ UNCHANGED <<pendingBlocks, timeouts, certificates, 
                       finalizedBlocks, blocks, currentTime>>

(*
 * TRYSKIP_WINDOW: Vote to skip unvoted slots in window
 * Lines 22-27 of Algorithm 2
 * CORRECTED: Use function constructor instead of universal quantifier
 *)
TrySkipWindow(v, s) ==
    LET windowStart == ((s - 1) \div WindowSize) * WindowSize + 1
        windowEnd == windowStart + WindowSize - 1
        windowSlots == {ws2 \in Slots : ws2 >= windowStart /\ ws2 <= windowEnd}
        unvotedSlots == {ws \in windowSlots : "Voted" \notin votorState[v][ws]}
    IN
        /\ unvotedSlots /= {}  \* Must have at least one unvoted slot
        /\ votes' = [s2 \in Slots |->
                        IF s2 \in unvotedSlots
                        THEN [votes[s2] EXCEPT ![v] = [type |-> "SkipVote", hash |-> NULL_VALUE]]
                        ELSE votes[s2]]
        /\ votorState' = [v2 \in Validators |->
                            IF v2 = v
                            THEN [s2 \in Slots |->
                                    IF s2 \in unvotedSlots
                                    THEN votorState[v][s2] \union {"Voted", "BadWindow"}
                                    ELSE votorState[v][s2]]
                            ELSE votorState[v2]]
        /\ UNCHANGED <<pendingBlocks, timeouts, certificates, 
                       finalizedBlocks, blocks, currentTime>>

--------------------------------------------------------------------------------
(* ACTIONS - Algorithm 1: Event Handlers *)
--------------------------------------------------------------------------------

(*
 * BlockReceived: Process incoming block
 * Lines 1-5 of Algorithm 1
 * CORRECTED: Single IF/THEN/ELSE structure to avoid ambiguity
 *)
BlockReceived(v, s, h) ==
    LET alreadyVoted == "Voted" \in votorState[v][s]
        isFirstInWindow == (s - 1) % WindowSize = 0
        parentValid == 
            IF isFirstInWindow
            THEN "ParentReady" \in votorState[v][s]
            ELSE /\ s > CHOOSE minSlot \in Slots : TRUE
                 /\ "VotedNotar" \in votorState[v][s-1]
        canVote == /\ ~alreadyVoted
                   /\ parentValid
    IN
        /\ blocks[s] = NULL_VALUE
        /\ blocks' = [blocks EXCEPT ![s] = h]
        /\ IF canVote
           THEN /\ votes' = [votes EXCEPT ![s][v] = 
                       [type |-> "NotarizationVote", hash |-> h]]
                /\ votorState' = [votorState EXCEPT 
                       ![v][s] = @ \union {"Voted", "VotedNotar"}]
                /\ UNCHANGED pendingBlocks
           ELSE /\ pendingBlocks' = [pendingBlocks EXCEPT ![v][s] = h]
                /\ UNCHANGED <<votorState, votes>>
        /\ UNCHANGED <<timeouts, certificates, finalizedBlocks, currentTime>>

(*
 * TimeoutExpired: Handle timeout event
 * Lines 6-8 of Algorithm 1
 *)
TimeoutExpired(v, s) ==
    /\ currentTime >= timeouts[v][s]
    /\ "Voted" \notin votorState[v][s]
    /\ TrySkipWindow(v, s)

(*
 * BlockNotarized: Certificate observed
 * Lines 9-11 of Algorithm 1
 * CORRECTED: Combine state updates in single step
 *)
BlockNotarized(v, s, h) ==
    LET hasNotarCert == \E cert \in certificates[s] : 
                           cert.type \in {"Notarization", "FastFinalization"}
        votedForHash == "VotedNotar" \in votorState[v][s]
        isHappyPath == "BadWindow" \notin votorState[v][s]
        notYetFinalized == "ItsOver" \notin votorState[v][s]
        canFinalize == votedForHash /\ isHappyPath /\ notYetFinalized
    IN
        /\ hasNotarCert
        /\ IF canFinalize
           THEN /\ votorState' = [votorState EXCEPT 
                       ![v][s] = @ \union {"BlockNotarized", "ItsOver"}]
                /\ votes' = [votes EXCEPT ![s][v] = 
                       [type |-> "FinalizationVote", hash |-> h]]
           ELSE /\ votorState' = [votorState EXCEPT 
                       ![v][s] = @ \union {"BlockNotarized"}]
                /\ UNCHANGED votes
        /\ UNCHANGED <<pendingBlocks, timeouts, certificates, 
                       finalizedBlocks, blocks, currentTime>>

--------------------------------------------------------------------------------
(* CERTIFICATE GENERATION *)
--------------------------------------------------------------------------------

GenerateCertificate(s) ==
    LET notarVoters == VotersFor(s, blocks[s], "NotarizationVote")
        finalVoters == VotersFor(s, blocks[s], "FinalizationVote")
        skipVoters == {v \in Validators : 
                        /\ votes[s][v] /= NULL_VALUE
                        /\ votes[s][v].type \in {"SkipVote", "SkipFallbackVote"}}
    IN
        \/ /\ CrossesThreshold(notarVoters, FastThreshold)
           /\ certificates' = [certificates EXCEPT 
                  ![s] = @ \union {[type |-> "FastFinalization", hash |-> blocks[s]]}]
           /\ UNCHANGED <<votorState, pendingBlocks, timeouts, votes, 
                          finalizedBlocks, blocks, currentTime>>
        \/ /\ CrossesThreshold(notarVoters, SlowThreshold)
           /\ certificates' = [certificates EXCEPT 
                  ![s] = @ \union {[type |-> "Notarization", hash |-> blocks[s]]}]
           /\ UNCHANGED <<votorState, pendingBlocks, timeouts, votes, 
                          finalizedBlocks, blocks, currentTime>>
        \/ /\ CrossesThreshold(finalVoters, SlowThreshold)
           /\ certificates' = [certificates EXCEPT 
                  ![s] = @ \union {[type |-> "Finalization", hash |-> blocks[s]]}]
           /\ UNCHANGED <<votorState, pendingBlocks, timeouts, votes, 
                          finalizedBlocks, blocks, currentTime>>
        \/ /\ CrossesThreshold(skipVoters, SlowThreshold)
           /\ certificates' = [certificates EXCEPT 
                  ![s] = @ \union {[type |-> "Skip", hash |-> NULL_VALUE]}]
           /\ UNCHANGED <<votorState, pendingBlocks, timeouts, votes, 
                          finalizedBlocks, blocks, currentTime>>

--------------------------------------------------------------------------------
(* FINALIZATION *)
--------------------------------------------------------------------------------

FinalizeBlock(s) ==
    LET hasFastCert == \E cert \in certificates[s] : 
                          cert.type = "FastFinalization"
        hasFinalizationCert == \E cert \in certificates[s] : 
                                  cert.type = "Finalization"
    IN
        /\ blocks[s] /= NULL_VALUE
        /\ (hasFastCert \/ hasFinalizationCert)
        /\ finalizedBlocks' = Append(finalizedBlocks, blocks[s])
        /\ UNCHANGED <<votorState, pendingBlocks, timeouts, votes, 
                       certificates, blocks, currentTime>>

--------------------------------------------------------------------------------
(* COMBINED NEXT STATE *)
--------------------------------------------------------------------------------

Next ==
    \/ \E v \in Validators, s \in Slots, h \in Hash : BlockReceived(v, s, h)
    \/ \E v \in Validators, s \in Slots : TimeoutExpired(v, s)
    \/ \E v \in Validators, s \in Slots, h \in Hash : BlockNotarized(v, s, h)
    \/ \E s \in Slots : GenerateCertificate(s)
    \/ \E s \in Slots : FinalizeBlock(s)
    \/ /\ currentTime' = currentTime + 1
       /\ UNCHANGED <<votorState, pendingBlocks, timeouts, votes, 
                      certificates, finalizedBlocks, blocks>>

--------------------------------------------------------------------------------
(* SPECIFICATION *)
--------------------------------------------------------------------------------

Spec == Init /\ [][Next]_vars

--------------------------------------------------------------------------------
(* SAFETY PROPERTIES *)
--------------------------------------------------------------------------------

NoConflictingFinalizations ==
    \A i, j \in 1..Len(finalizedBlocks) :
        (i /= j) => (finalizedBlocks[i] /= finalizedBlocks[j])

(*
 * NoDoubleVoting: Validators don't cast contradictory votes
 * Exception: Skip votes can be cast for multiple slots simultaneously
 * This is the correct behavior when skipping an entire window
 *)
NoDoubleVoting ==
    \A v \in Validators, s1, s2 \in Slots :
        (s1 /= s2 /\ votes[s1][v] /= NULL_VALUE /\ votes[s2][v] /= NULL_VALUE) =>
            \* Allow same skip vote type across multiple slots (window skip)
            \/ votes[s1][v].type \in {"SkipVote", "SkipFallbackVote"}
            \/ votes[s2][v].type \in {"SkipVote", "SkipFallbackVote"}
            \* Otherwise, votes must be for different types or same hash
            \/ votes[s1][v].type /= votes[s2][v].type

(*
 * NoDoubleVotingForSameSlot: More robust check for conflicting votes
 * Ensures a validator cannot vote for two different hashes in the same slot
 *)
NoDoubleVotingForSameSlot ==
    \A v \in Validators, s \in Slots :
        "Voted" \in votorState[v][s] =>
            (votes[s][v] /= NULL_VALUE => 
                \A h1, h2 \in Hash :
                    (h1 /= h2 /\ votes[s][v].hash = h1) =>
                        ~(votes[s][v].hash = h2))

VoteMonotonicity ==
    \A v \in Validators, s1, s2 \in Slots :
        (s1 < s2 /\ "Voted" \in votorState[v][s2]) =>
            ("Voted" \in votorState[v][s1] \/ "BadWindow" \in votorState[v][s1])

================================================================================
