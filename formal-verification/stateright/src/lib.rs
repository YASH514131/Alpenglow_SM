pub mod data_structures;
pub mod votor;
pub mod rotor;
pub mod properties;

#[cfg(test)]
mod tests;

pub use data_structures::*;
pub use votor::VotorState;
pub use rotor::RotorState;
pub use properties::*;

// use stateright::Model; // Unused

/// Combined Alpenglow protocol state
#[derive(Clone, Debug, PartialEq)]
pub struct AlpenglowState {
    pub config: ProtocolConfig,
    pub votor: VotorState,
    pub rotor: RotorState,
}

impl AlpenglowState {
    pub fn new(config: ProtocolConfig) -> Self {
        Self {
            votor: VotorState::new(&config),
            rotor: RotorState::new(&config),
            config,
        }
    }
}

/// Main Alpenglow protocol model for Stateright verification
pub struct AlpenglowModel {
    pub config: ProtocolConfig,
}

impl AlpenglowModel {
    pub fn new(config: ProtocolConfig) -> Self {
        Self { config }
    }
}
