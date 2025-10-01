use crate::data_structures::*;
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};

/// Rotor dissemination state
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct RotorState {
    pub blocks_proposed: HashSet<Slot>,
    pub shreds_sent: HashSet<ShredTransmission>,
    pub validator_states: HashMap<ValidatorId, ValidatorState>,
}

impl RotorState {
    pub fn new(config: &ProtocolConfig) -> Self {
        let mut validator_states = HashMap::new();
        for id in 0..config.num_validators {
            validator_states.insert(id, ValidatorState::new(id));
        }

        Self {
            blocks_proposed: HashSet::new(),
            shreds_sent: HashSet::new(),
            validator_states,
        }
    }

    /// Propose a block
    pub fn propose_block(&mut self, slot: Slot) -> Result<(), String> {
        if self.blocks_proposed.contains(&slot) {
            return Err("Block already proposed".to_string());
        }

        self.blocks_proposed.insert(slot);
        Ok(())
    }

    /// Select relays
    pub fn select_relays(
        &mut self,
        validator: ValidatorId,
        relays: HashSet<ValidatorId>,
        config: &ProtocolConfig,
    ) -> Result<(), String> {
        if relays.len() != config.relays_per_validator {
            return Err("Invalid relay count".to_string());
        }

        let validator_state = self.validator_states
            .get_mut(&validator)
            .ok_or("Validator not found")?;

        if !validator_state.selected_relays.is_empty() {
            return Err("Relays already selected".to_string());
        }

        validator_state.selected_relays = relays;
        Ok(())
    }

    /// Broadcast a shred
    pub fn broadcast_shred(
        &mut self,
        transmission: ShredTransmission,
        config: &ProtocolConfig,
    ) -> Result<(), String> {
        // Check preconditions
        if !self.blocks_proposed.contains(&transmission.slot) {
            return Err("Block not proposed".to_string());
        }

        let sender_state = self.validator_states
            .get(&transmission.sender)
            .ok_or("Sender not found")?;

        if !sender_state.has_selected_relays(config.relays_per_validator) {
            return Err("Sender hasn't selected relays".to_string());
        }

        if !sender_state.selected_relays.contains(&transmission.receiver) {
            return Err("Receiver not in relay set".to_string());
        }

        if self.shreds_sent.contains(&transmission) {
            return Err("Shred already sent".to_string());
        }

        if !sender_state.has_bandwidth(config.max_bandwidth) {
            return Err("Bandwidth exhausted".to_string());
        }

        // Send shred
        self.shreds_sent.insert(transmission.clone());
        
        if let Some(sender_state) = self.validator_states.get_mut(&transmission.sender) {
            sender_state.bandwidth_used += 1;
        }

        Ok(())
    }

    /// Receive a shred
    pub fn receive_shred(
        &mut self,
        receiver: ValidatorId,
        slot: Slot,
        shred_id: ShredId,
    ) -> Result<(), String> {
        // Check if shred was sent
        let shred_sent = self.shreds_sent.iter().any(|t| {
            t.receiver == receiver && t.slot == slot && t.shred_id == shred_id
        });

        if !shred_sent {
            return Err("Shred not sent to receiver".to_string());
        }

        let receiver_state = self.validator_states
            .get_mut(&receiver)
            .ok_or("Receiver not found")?;

        // Add shred to received set
        receiver_state
            .shreds_received
            .entry(slot)
            .or_insert_with(HashSet::new)
            .insert(shred_id);

        Ok(())
    }

    /// Reconstruct a block
    pub fn reconstruct_block(
        &mut self,
        validator: ValidatorId,
        slot: Slot,
        config: &ProtocolConfig,
    ) -> Result<(), String> {
        let validator_state = self.validator_states
            .get_mut(&validator)
            .ok_or("Validator not found")?;

        if !validator_state.can_reconstruct(slot, config.data_shreds_per_block) {
            return Err("Insufficient shreds for reconstruction".to_string());
        }

        if validator_state.blocks_reconstructed.contains(&slot) {
            return Err("Block already reconstructed".to_string());
        }

        validator_state.blocks_reconstructed.insert(slot);
        Ok(())
    }
}
