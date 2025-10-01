use crate::{AlpenglowState, ProtocolConfig};

/// Safety property: No conflicting finalizations
pub fn no_conflicting_finalizations(state: &AlpenglowState) -> bool {
    for (slot, finalized_hash) in &state.votor.finalized {
        if let Some(hash) = finalized_hash {
            // Count votes for all other hashes at this slot
            for other_hash in 0..10 {  // Assume max 10 hashes
                if other_hash != *hash {
                    let vote_count = state.votor.votes
                        .iter()
                        .filter(|v| v.slot == *slot && v.hash == other_hash)
                        .count();
                    
                    if state.config.is_quorum(vote_count) {
                        return false;  // Conflicting finalization possible
                    }
                }
            }
        }
    }
    true
}

/// Safety property: No double voting
pub fn no_double_voting(state: &AlpenglowState) -> bool {
    let mut seen = std::collections::HashMap::new();
    
    for vote in &state.votor.votes {
        let key = (vote.validator, vote.slot);
        if let Some(existing_hash) = seen.get(&key) {
            if *existing_hash != vote.hash {
                return false;  // Double vote detected
            }
        }
        seen.insert(key, vote.hash);
    }
    
    true
}

/// Integration property: Voting requires reconstruction
pub fn voting_requires_reconstruction(state: &AlpenglowState) -> bool {
    for vote in &state.votor.votes {
        if let Some(validator_state) = state.rotor.validator_states.get(&vote.validator) {
            if !validator_state.blocks_reconstructed.contains(&vote.slot) {
                return false;  // Voted without reconstruction
            }
        }
    }
    true
}

/// Safety property: Bandwidth respected
pub fn bandwidth_respected(state: &AlpenglowState) -> bool {
    for (_, validator_state) in &state.rotor.validator_states {
        if validator_state.bandwidth_used > state.config.max_bandwidth {
            return false;
        }
    }
    true
}

/// Safety property: Reconstruction implies proposal
pub fn reconstruction_implies_proposal(state: &AlpenglowState) -> bool {
    for (_, validator_state) in &state.rotor.validator_states {
        for slot in &validator_state.blocks_reconstructed {
            if !state.rotor.blocks_proposed.contains(slot) {
                return false;
            }
        }
    }
    true
}

/// Integration property: Finalization requires reconstruction by quorum
pub fn finalization_requires_reconstruction(state: &AlpenglowState) -> bool {
    for (slot, finalized_hash) in &state.votor.finalized {
        if finalized_hash.is_some() {
            let reconstructed_count = state.rotor.validator_states
                .values()
                .filter(|vs| vs.blocks_reconstructed.contains(slot))
                .count();
            
            if !state.config.is_quorum(reconstructed_count) {
                return false;
            }
        }
    }
    true
}

/// Check all properties
pub fn check_all_properties(state: &AlpenglowState) -> Vec<String> {
    let mut violations = Vec::new();

    if !no_conflicting_finalizations(state) {
        violations.push("NoConflictingFinalizations violated".to_string());
    }

    if !no_double_voting(state) {
        violations.push("NoDoubleVoting violated".to_string());
    }

    if !voting_requires_reconstruction(state) {
        violations.push("VotingRequiresReconstruction violated".to_string());
    }

    if !bandwidth_respected(state) {
        violations.push("BandwidthRespected violated".to_string());
    }

    if !reconstruction_implies_proposal(state) {
        violations.push("ReconstructionImpliesProposal violated".to_string());
    }

    if !finalization_requires_reconstruction(state) {
        violations.push("FinalizationRequiresReconstruction violated".to_string());
    }

    violations
}
