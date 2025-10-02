use crate::data_structures::*;
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};

/// Votor consensus state
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct VotorState {
    pub votes: HashSet<Vote>,
    pub validator_states: HashMap<ValidatorId, ValidatorState>,
    pub finalized: HashMap<Slot, Option<Hash>>,
    pub current_slot: Slot,
}

impl VotorState {
    pub fn new(config: &ProtocolConfig) -> Self {
        let mut validator_states = HashMap::new();
        for id in 0..config.num_validators {
            validator_states.insert(id, ValidatorState::new(id));
        }

        let mut finalized = HashMap::new();
        for slot in 0..config.num_slots {
            finalized.insert(slot, None);
        }

        Self {
            votes: HashSet::new(),
            validator_states,
            finalized,
            current_slot: 0,
        }
    }

    /// Cast a vote
    pub fn cast_vote(&mut self, vote: Vote, _config: &ProtocolConfig) -> Result<(), String> {
        let validator = self.validator_states
            .get(&vote.validator)
            .ok_or("Validator not found")?;

        // Check preconditions
        if self.votes.contains(&vote) {
            return Err("Vote already cast".to_string());
        }

        // Check for double voting (voting for same slot with different hash)
        if self.has_voted(vote.validator, vote.slot) {
            return Err("Double voting not allowed".to_string());
        }

        if vote.slot > validator.highest_vote + 1 {
            return Err("Vote violates monotonicity".to_string());
        }

        if self.finalized.get(&vote.slot).and_then(|h| *h).is_some() {
            return Err("Slot already finalized".to_string());
        }

        // Cast the vote
        self.votes.insert(vote.clone());
        
        if let Some(validator_state) = self.validator_states.get_mut(&vote.validator) {
            validator_state.highest_vote = validator_state.highest_vote.max(vote.slot);
        }

        Ok(())
    }

    /// Attempt to finalize a slot
    pub fn finalize_slot(&mut self, slot: Slot, hash: Hash, config: &ProtocolConfig) -> Result<(), String> {
        // Check if already finalized
        if self.finalized.get(&slot).and_then(|h| *h).is_some() {
            return Err("Slot already finalized".to_string());
        }

        // Count votes for this hash
        let vote_count = self.votes
            .iter()
            .filter(|v| v.slot == slot && v.hash == hash)
            .count();

        // Check if quorum achieved
        if !config.is_quorum(vote_count) {
            return Err("Quorum not achieved".to_string());
        }

        // Finalize
        self.finalized.insert(slot, Some(hash));
        Ok(())
    }

    /// Advance to next slot
    pub fn advance_slot(&mut self) -> Result<(), String> {
        if self.finalized.get(&self.current_slot).and_then(|h| *h).is_none() {
            return Err("Current slot not finalized".to_string());
        }

        self.current_slot += 1;
        Ok(())
    }

    /// Check if a validator has voted at a slot
    pub fn has_voted(&self, validator: ValidatorId, slot: Slot) -> bool {
        self.votes.iter().any(|v| v.validator == validator && v.slot == slot)
    }
}
