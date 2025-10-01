---- MODULE Votor_TTrace_1759349580 ----
EXTENDS Sequences, TLCExt, Votor_TEConstants, Toolbox, Naturals, TLC, Votor

_expression ==
    LET Votor_TEExpression == INSTANCE Votor_TEExpression
    IN Votor_TEExpression!expression
----

_trace ==
    LET Votor_TETrace == INSTANCE Votor_TETrace
    IN Votor_TETrace!trace
----

_inv ==
    ~(
        TLCGet("level") = Len(_TETrace)
        /\
        currentTime = (0)
        /\
        votorState = ((v1 :> (0 :> {} @@ 1 :> {"Voted", "BadWindow"} @@ 2 :> {"Voted", "BadWindow"} @@ 3 :> {"Voted", "BadWindow"}) @@ v2 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}) @@ v3 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {})))
        /\
        certificates = ((0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}))
        /\
        pendingBlocks = ((v1 :> (0 :> h1 @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v2 :> (0 :> NULL_VALUE @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v3 :> (0 :> NULL_VALUE @@ 1 :> h1 @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE)))
        /\
        blocks = ((0 :> h1 @@ 1 :> h1 @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE))
        /\
        timeouts = ((v1 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v2 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v3 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0)))
        /\
        votes = ((0 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 1 :> (v1 :> [hash |-> NULL_VALUE, type |-> "SkipVote"] @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 2 :> (v1 :> [hash |-> NULL_VALUE, type |-> "SkipVote"] @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 3 :> (v1 :> [hash |-> NULL_VALUE, type |-> "SkipVote"] @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE)))
        /\
        finalizedBlocks = (<<>>)
    )
----

_init ==
    /\ timeouts = _TETrace[1].timeouts
    /\ pendingBlocks = _TETrace[1].pendingBlocks
    /\ currentTime = _TETrace[1].currentTime
    /\ blocks = _TETrace[1].blocks
    /\ finalizedBlocks = _TETrace[1].finalizedBlocks
    /\ votorState = _TETrace[1].votorState
    /\ votes = _TETrace[1].votes
    /\ certificates = _TETrace[1].certificates
----

_next ==
    /\ \E i,j \in DOMAIN _TETrace:
        /\ \/ /\ j = i + 1
              /\ i = TLCGet("level")
        /\ timeouts  = _TETrace[i].timeouts
        /\ timeouts' = _TETrace[j].timeouts
        /\ pendingBlocks  = _TETrace[i].pendingBlocks
        /\ pendingBlocks' = _TETrace[j].pendingBlocks
        /\ currentTime  = _TETrace[i].currentTime
        /\ currentTime' = _TETrace[j].currentTime
        /\ blocks  = _TETrace[i].blocks
        /\ blocks' = _TETrace[j].blocks
        /\ finalizedBlocks  = _TETrace[i].finalizedBlocks
        /\ finalizedBlocks' = _TETrace[j].finalizedBlocks
        /\ votorState  = _TETrace[i].votorState
        /\ votorState' = _TETrace[j].votorState
        /\ votes  = _TETrace[i].votes
        /\ votes' = _TETrace[j].votes
        /\ certificates  = _TETrace[i].certificates
        /\ certificates' = _TETrace[j].certificates

\* Uncomment the ASSUME below to write the states of the error trace
\* to the given file in Json format. Note that you can pass any tuple
\* to `JsonSerialize`. For example, a sub-sequence of _TETrace.
    \* ASSUME
    \*     LET J == INSTANCE Json
    \*         IN J!JsonSerialize("Votor_TTrace_1759349580.json", _TETrace)

=============================================================================

 Note that you can extract this module `Votor_TEExpression`
  to a dedicated file to reuse `expression` (the module in the 
  dedicated `Votor_TEExpression.tla` file takes precedence 
  over the module `Votor_TEExpression` below).

---- MODULE Votor_TEExpression ----
EXTENDS Sequences, TLCExt, Votor_TEConstants, Toolbox, Naturals, TLC, Votor

expression == 
    [
        \* To hide variables of the `Votor` spec from the error trace,
        \* remove the variables below.  The trace will be written in the order
        \* of the fields of this record.
        timeouts |-> timeouts
        ,pendingBlocks |-> pendingBlocks
        ,currentTime |-> currentTime
        ,blocks |-> blocks
        ,finalizedBlocks |-> finalizedBlocks
        ,votorState |-> votorState
        ,votes |-> votes
        ,certificates |-> certificates
        
        \* Put additional constant-, state-, and action-level expressions here:
        \* ,_stateNumber |-> _TEPosition
        \* ,_timeoutsUnchanged |-> timeouts = timeouts'
        
        \* Format the `timeouts` variable as Json value.
        \* ,_timeoutsJson |->
        \*     LET J == INSTANCE Json
        \*     IN J!ToJson(timeouts)
        
        \* Lastly, you may build expressions over arbitrary sets of states by
        \* leveraging the _TETrace operator.  For example, this is how to
        \* count the number of times a spec variable changed up to the current
        \* state in the trace.
        \* ,_timeoutsModCount |->
        \*     LET F[s \in DOMAIN _TETrace] ==
        \*         IF s = 1 THEN 0
        \*         ELSE IF _TETrace[s].timeouts # _TETrace[s-1].timeouts
        \*             THEN 1 + F[s-1] ELSE F[s-1]
        \*     IN F[_TEPosition - 1]
    ]

=============================================================================



Parsing and semantic processing can take forever if the trace below is long.
 In this case, it is advised to uncomment the module below to deserialize the
 trace from a generated binary file.

\*
\*---- MODULE Votor_TETrace ----
\*EXTENDS IOUtils, Votor_TEConstants, TLC, Votor
\*
\*trace == IODeserialize("Votor_TTrace_1759349580.bin", TRUE)
\*
\*=============================================================================
\*

---- MODULE Votor_TETrace ----
EXTENDS Votor_TEConstants, TLC, Votor

trace == 
    <<
    ([currentTime |-> 0,votorState |-> (v1 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}) @@ v2 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}) @@ v3 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {})),certificates |-> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}),pendingBlocks |-> (v1 :> (0 :> NULL_VALUE @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v2 :> (0 :> NULL_VALUE @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v3 :> (0 :> NULL_VALUE @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE)),blocks |-> (0 :> NULL_VALUE @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE),timeouts |-> (v1 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v2 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v3 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0)),votes |-> (0 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 1 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 2 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 3 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE)),finalizedBlocks |-> <<>>]),
    ([currentTime |-> 0,votorState |-> (v1 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}) @@ v2 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}) @@ v3 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {})),certificates |-> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}),pendingBlocks |-> (v1 :> (0 :> h1 @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v2 :> (0 :> NULL_VALUE @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v3 :> (0 :> NULL_VALUE @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE)),blocks |-> (0 :> h1 @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE),timeouts |-> (v1 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v2 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v3 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0)),votes |-> (0 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 1 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 2 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 3 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE)),finalizedBlocks |-> <<>>]),
    ([currentTime |-> 0,votorState |-> (v1 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}) @@ v2 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}) @@ v3 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {})),certificates |-> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}),pendingBlocks |-> (v1 :> (0 :> h1 @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v2 :> (0 :> NULL_VALUE @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v3 :> (0 :> NULL_VALUE @@ 1 :> h1 @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE)),blocks |-> (0 :> h1 @@ 1 :> h1 @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE),timeouts |-> (v1 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v2 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v3 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0)),votes |-> (0 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 1 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 2 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 3 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE)),finalizedBlocks |-> <<>>]),
    ([currentTime |-> 0,votorState |-> (v1 :> (0 :> {} @@ 1 :> {"Voted", "BadWindow"} @@ 2 :> {"Voted", "BadWindow"} @@ 3 :> {"Voted", "BadWindow"}) @@ v2 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}) @@ v3 :> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {})),certificates |-> (0 :> {} @@ 1 :> {} @@ 2 :> {} @@ 3 :> {}),pendingBlocks |-> (v1 :> (0 :> h1 @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v2 :> (0 :> NULL_VALUE @@ 1 :> NULL_VALUE @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE) @@ v3 :> (0 :> NULL_VALUE @@ 1 :> h1 @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE)),blocks |-> (0 :> h1 @@ 1 :> h1 @@ 2 :> NULL_VALUE @@ 3 :> NULL_VALUE),timeouts |-> (v1 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v2 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0) @@ v3 :> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0)),votes |-> (0 :> (v1 :> NULL_VALUE @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 1 :> (v1 :> [hash |-> NULL_VALUE, type |-> "SkipVote"] @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 2 :> (v1 :> [hash |-> NULL_VALUE, type |-> "SkipVote"] @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE) @@ 3 :> (v1 :> [hash |-> NULL_VALUE, type |-> "SkipVote"] @@ v2 :> NULL_VALUE @@ v3 :> NULL_VALUE)),finalizedBlocks |-> <<>>])
    >>
----


=============================================================================

---- MODULE Votor_TEConstants ----
EXTENDS Votor

CONSTANTS v1, v2, v3, h1, h2

=============================================================================

---- CONFIG Votor_TTrace_1759349580 ----
CONSTANTS
    NULL_VALUE = NULL_VALUE
    Validators = { v1 , v2 , v3 }
    Slots = { 0 , 1 , 2 , 3 }
    Hash = { h1 , h2 }
    Gamma = 2
    BigGamma = 4
    MaxSliceIndex = 0
    MaxShredIndex = 3
    WindowSize = 4
    FastThreshold = 80
    SlowThreshold = 60
    DeltaBlock = 400
    DeltaTimeout = 800
    v1 = v1
    h1 = h1
    v3 = v3
    v2 = v2
    h2 = h2
    NULL_VALUE = NULL_VALUE

INVARIANT
    _inv

CHECK_DEADLOCK
    \* CHECK_DEADLOCK off because of PROPERTY or INVARIANT above.
    FALSE

INIT
    _init

NEXT
    _next

CONSTANT
    _TETrace <- _trace

ALIAS
    _expression
=============================================================================
\* Generated on Thu Oct 02 01:43:01 IST 2025