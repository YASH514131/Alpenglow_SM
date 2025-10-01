use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};

/// Validator identity
pub type ValidatorId = u32;

/// Slot number in the blockchain
pub type Slot = u32;

/// Block hash
pub type Hash = u32;

/// Shred identifier (index within a block)
pub type ShredId = u32;

/// A vote cast by a validator
#[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct Vote {
    pub validator: ValidatorId,
    pub slot: Slot,
    pub hash: Hash,
}

/// A shred (erasure-coded chunk of a block)
#[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct Shred {
    pub slot: Slot,
    pub shred_id: ShredId,
    pub data: Vec<u8>, // Simplified: in reality would contain FEC data
}

/// Shred transmission record
#[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct ShredTransmission {
    pub sender: ValidatorId,
    pub receiver: ValidatorId,
    pub slot: Slot,
    pub shred_id: ShredId,
}

/// Validator state
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ValidatorState {
    pub id: ValidatorId,
    pub highest_vote: Slot,
    pub shreds_received: HashMap<Slot, HashSet<ShredId>>,
    pub blocks_reconstructed: HashSet<Slot>,
    pub selected_relays: HashSet<ValidatorId>,
    pub bandwidth_used: u32,
}

impl ValidatorState {
    pub fn new(id: ValidatorId) -> Self {
        Self {
            id,
            highest_vote: 0,
            shreds_received: HashMap::new(),
            blocks_reconstructed: HashSet::new(),
            selected_relays: HashSet::new(),
            bandwidth_used: 0,
        }
    }

    pub fn has_selected_relays(&self, required: usize) -> bool {
        self.selected_relays.len() == required
    }

    pub fn can_reconstruct(&self, slot: Slot, threshold: u32) -> bool {
        self.shreds_received
            .get(&slot)
            .map_or(false, |shreds| shreds.len() as u32 >= threshold)
    }

    pub fn has_bandwidth(&self, max_bandwidth: u32) -> bool {
        self.bandwidth_used < max_bandwidth
    }
}

/// Configuration parameters for the protocol
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ProtocolConfig {
    pub num_validators: u32,
    pub num_slots: u32,
    pub data_shreds_per_block: u32,
    pub total_shreds_per_block: u32,
    pub relays_per_validator: usize,
    pub max_bandwidth: u32,
    pub quorum_threshold_numerator: u32,
    pub quorum_threshold_denominator: u32,
}

impl Default for ProtocolConfig {
    fn default() -> Self {
        Self {
            num_validators: 3,
            num_slots: 2,
            data_shreds_per_block: 2,
            total_shreds_per_block: 4,
            relays_per_validator: 2,
            max_bandwidth: 10,
            quorum_threshold_numerator: 2,
            quorum_threshold_denominator: 3,
        }
    }
}

impl ProtocolConfig {
    pub fn quorum_size(&self) -> u32 {
        (self.num_validators * self.quorum_threshold_numerator) / self.quorum_threshold_denominator + 1
    }

    pub fn is_quorum(&self, count: usize) -> bool {
        count as u32 >= self.quorum_size()
    }
}
