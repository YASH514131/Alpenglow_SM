use crate::*;

#[cfg(test)]
mod data_structures_tests {
    use super::*;

    #[test]
    fn test_protocol_config_default() {
        let config = ProtocolConfig::default();
        assert_eq!(config.num_validators, 3);
        assert_eq!(config.num_slots, 2);
        assert_eq!(config.data_shreds_per_block, 2);
        assert_eq!(config.total_shreds_per_block, 4);
        assert_eq!(config.relays_per_validator, 2);
    }

    #[test]
    fn test_quorum_calculation() {
        let config = ProtocolConfig {
            num_validators: 3,
            quorum_threshold_numerator: 2,
            quorum_threshold_denominator: 3,
            ..Default::default()
        };
        
        // (3 * 2) / 3 + 1 = 2 + 1 = 3
        assert_eq!(config.quorum_size(), 3);
        assert!(config.is_quorum(3));
        assert!(!config.is_quorum(2));
    }

    #[test]
    fn test_validator_state_initialization() {
        let validator = ValidatorState::new(1);
        assert_eq!(validator.id, 1);
        assert_eq!(validator.highest_vote, 0);
        assert!(validator.shreds_received.is_empty());
        assert!(validator.blocks_reconstructed.is_empty());
        assert!(validator.selected_relays.is_empty());
        assert_eq!(validator.bandwidth_used, 0);
    }

    #[test]
    fn test_validator_has_selected_relays() {
        let mut validator = ValidatorState::new(1);
        assert!(!validator.has_selected_relays(2));
        
        validator.selected_relays.insert(2);
        validator.selected_relays.insert(3);
        assert!(validator.has_selected_relays(2));
    }

    #[test]
    fn test_validator_can_reconstruct() {
        let mut validator = ValidatorState::new(1);
        let slot = 0;
        
        assert!(!validator.can_reconstruct(slot, 2));
        
        // Add shreds
        validator.shreds_received.entry(slot).or_insert_with(std::collections::HashSet::new).insert(0);
        assert!(!validator.can_reconstruct(slot, 2));
        
        validator.shreds_received.get_mut(&slot).unwrap().insert(1);
        assert!(validator.can_reconstruct(slot, 2));
    }

    #[test]
    fn test_validator_bandwidth() {
        let mut validator = ValidatorState::new(1);
        assert!(validator.has_bandwidth(10));
        
        validator.bandwidth_used = 9;
        assert!(validator.has_bandwidth(10));
        
        validator.bandwidth_used = 10;
        assert!(!validator.has_bandwidth(10));
    }

    #[test]
    fn test_vote_equality() {
        let vote1 = Vote { validator: 1, slot: 0, hash: 42 };
        let vote2 = Vote { validator: 1, slot: 0, hash: 42 };
        let vote3 = Vote { validator: 1, slot: 0, hash: 43 };
        
        assert_eq!(vote1, vote2);
        assert_ne!(vote1, vote3);
    }

    #[test]
    fn test_shred_transmission_equality() {
        let t1 = ShredTransmission { sender: 1, receiver: 2, slot: 0, shred_id: 0 };
        let t2 = ShredTransmission { sender: 1, receiver: 2, slot: 0, shred_id: 0 };
        let t3 = ShredTransmission { sender: 1, receiver: 3, slot: 0, shred_id: 0 };
        
        assert_eq!(t1, t2);
        assert_ne!(t1, t3);
    }
}

#[cfg(test)]
mod votor_tests {
    use super::*;

    #[test]
    fn test_votor_initialization() {
        let config = ProtocolConfig::default();
        let votor = VotorState::new(&config);
        
        assert_eq!(votor.votes.len(), 0);
        assert_eq!(votor.validator_states.len(), config.num_validators as usize);
        assert_eq!(votor.finalized.len(), config.num_slots as usize);
        assert_eq!(votor.current_slot, 0);
    }

    #[test]
    fn test_cast_vote_success() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        let vote = Vote { validator: 0, slot: 0, hash: 42 };
        let result = votor.cast_vote(vote.clone(), &config);
        
        assert!(result.is_ok());
        assert!(votor.votes.contains(&vote));
        assert_eq!(votor.validator_states.get(&0).unwrap().highest_vote, 0);
    }

    #[test]
    fn test_cast_vote_duplicate() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        let vote = Vote { validator: 0, slot: 0, hash: 42 };
        votor.cast_vote(vote.clone(), &config).unwrap();
        
        let result = votor.cast_vote(vote, &config);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Vote already cast");
    }

    #[test]
    fn test_cast_vote_monotonicity() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        let vote1 = Vote { validator: 0, slot: 0, hash: 42 };
        votor.cast_vote(vote1, &config).unwrap();
        
        // Try to vote for slot 2 (skipping slot 1)
        let vote2 = Vote { validator: 0, slot: 2, hash: 43 };
        let result = votor.cast_vote(vote2, &config);
        
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Vote violates monotonicity");
    }

    #[test]
    fn test_cast_vote_on_finalized_slot() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        // Finalize slot 0
        votor.finalized.insert(0, Some(42));
        
        // Try to vote on finalized slot
        let vote = Vote { validator: 0, slot: 0, hash: 43 };
        let result = votor.cast_vote(vote, &config);
        
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Slot already finalized");
    }

    #[test]
    fn test_finalize_slot_success() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        let hash = 42;
        
        // Cast votes from all validators
        for validator in 0..config.num_validators {
            let vote = Vote { validator, slot: 0, hash };
            votor.cast_vote(vote, &config).unwrap();
        }
        
        // Finalize
        let result = votor.finalize_slot(0, hash, &config);
        assert!(result.is_ok());
        assert_eq!(votor.finalized.get(&0), Some(&Some(hash)));
    }

    #[test]
    fn test_finalize_slot_insufficient_votes() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        let hash = 42;
        
        // Cast only one vote (insufficient for quorum)
        let vote = Vote { validator: 0, slot: 0, hash };
        votor.cast_vote(vote, &config).unwrap();
        
        let result = votor.finalize_slot(0, hash, &config);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Quorum not achieved");
    }

    #[test]
    fn test_finalize_slot_already_finalized() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        votor.finalized.insert(0, Some(42));
        
        let result = votor.finalize_slot(0, 42, &config);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Slot already finalized");
    }

    #[test]
    fn test_advance_slot_success() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        votor.finalized.insert(0, Some(42));
        
        let result = votor.advance_slot();
        assert!(result.is_ok());
        assert_eq!(votor.current_slot, 1);
    }

    #[test]
    fn test_advance_slot_not_finalized() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        let result = votor.advance_slot();
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Current slot not finalized");
    }

    #[test]
    fn test_has_voted() {
        let config = ProtocolConfig::default();
        let mut votor = VotorState::new(&config);
        
        assert!(!votor.has_voted(0, 0));
        
        let vote = Vote { validator: 0, slot: 0, hash: 42 };
        votor.cast_vote(vote, &config).unwrap();
        
        assert!(votor.has_voted(0, 0));
        assert!(!votor.has_voted(0, 1));
        assert!(!votor.has_voted(1, 0));
    }
}

#[cfg(test)]
mod rotor_tests {
    use super::*;
    use std::collections::HashSet;

    #[test]
    fn test_rotor_initialization() {
        let config = ProtocolConfig::default();
        let rotor = RotorState::new(&config);
        
        assert!(rotor.blocks_proposed.is_empty());
        assert!(rotor.shreds_sent.is_empty());
        assert_eq!(rotor.validator_states.len(), config.num_validators as usize);
    }

    #[test]
    fn test_propose_block_success() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        let result = rotor.propose_block(0);
        assert!(result.is_ok());
        assert!(rotor.blocks_proposed.contains(&0));
    }

    #[test]
    fn test_propose_block_duplicate() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        rotor.propose_block(0).unwrap();
        let result = rotor.propose_block(0);
        
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Block already proposed");
    }

    #[test]
    fn test_select_relays_success() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        
        let result = rotor.select_relays(0, relays.clone(), &config);
        assert!(result.is_ok());
        assert_eq!(rotor.validator_states.get(&0).unwrap().selected_relays, relays);
    }

    #[test]
    fn test_select_relays_invalid_count() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        let mut relays = HashSet::new();
        relays.insert(1);
        
        let result = rotor.select_relays(0, relays, &config);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Invalid relay count");
    }

    #[test]
    fn test_select_relays_already_selected() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        
        rotor.select_relays(0, relays.clone(), &config).unwrap();
        let result = rotor.select_relays(0, relays, &config);
        
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Relays already selected");
    }

    #[test]
    fn test_broadcast_shred_success() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        // Setup
        rotor.propose_block(0).unwrap();
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        rotor.select_relays(0, relays, &config).unwrap();
        
        let transmission = ShredTransmission {
            sender: 0,
            receiver: 1,
            slot: 0,
            shred_id: 0,
        };
        
        let result = rotor.broadcast_shred(transmission.clone(), &config);
        assert!(result.is_ok());
        assert!(rotor.shreds_sent.contains(&transmission));
        assert_eq!(rotor.validator_states.get(&0).unwrap().bandwidth_used, 1);
    }

    #[test]
    fn test_broadcast_shred_block_not_proposed() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        let transmission = ShredTransmission {
            sender: 0,
            receiver: 1,
            slot: 0,
            shred_id: 0,
        };
        
        let result = rotor.broadcast_shred(transmission, &config);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Block not proposed");
    }

    #[test]
    fn test_broadcast_shred_no_relays_selected() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        rotor.propose_block(0).unwrap();
        
        let transmission = ShredTransmission {
            sender: 0,
            receiver: 1,
            slot: 0,
            shred_id: 0,
        };
        
        let result = rotor.broadcast_shred(transmission, &config);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Sender hasn't selected relays");
    }

    #[test]
    fn test_broadcast_shred_receiver_not_in_relay_set() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        rotor.propose_block(0).unwrap();
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        rotor.select_relays(0, relays, &config).unwrap();
        
        // Try to send to validator 3 (not in relay set - but 3 doesn't exist, use 0 instead)
        let transmission = ShredTransmission {
            sender: 0,
            receiver: 0,  // sender cannot send to itself
            slot: 0,
            shred_id: 0,
        };
        
        let result = rotor.broadcast_shred(transmission, &config);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Receiver not in relay set");
    }

    #[test]
    fn test_broadcast_shred_duplicate() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        rotor.propose_block(0).unwrap();
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        rotor.select_relays(0, relays, &config).unwrap();
        
        let transmission = ShredTransmission {
            sender: 0,
            receiver: 1,
            slot: 0,
            shred_id: 0,
        };
        
        rotor.broadcast_shred(transmission.clone(), &config).unwrap();
        let result = rotor.broadcast_shred(transmission, &config);
        
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Shred already sent");
    }

    #[test]
    fn test_broadcast_shred_bandwidth_exhausted() {
        let config = ProtocolConfig {
            max_bandwidth: 1,
            ..Default::default()
        };
        let mut rotor = RotorState::new(&config);
        
        rotor.propose_block(0).unwrap();
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        rotor.select_relays(0, relays, &config).unwrap();
        
        let transmission1 = ShredTransmission {
            sender: 0,
            receiver: 1,
            slot: 0,
            shred_id: 0,
        };
        rotor.broadcast_shred(transmission1, &config).unwrap();
        
        let transmission2 = ShredTransmission {
            sender: 0,
            receiver: 1,
            slot: 0,
            shred_id: 1,
        };
        let result = rotor.broadcast_shred(transmission2, &config);
        
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Bandwidth exhausted");
    }

    #[test]
    fn test_receive_shred_success() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        rotor.propose_block(0).unwrap();
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        rotor.select_relays(0, relays, &config).unwrap();
        
        let transmission = ShredTransmission {
            sender: 0,
            receiver: 1,
            slot: 0,
            shred_id: 0,
        };
        rotor.broadcast_shred(transmission.clone(), &config).unwrap();
        
        let result = rotor.receive_shred(1, 0, 0);
        assert!(result.is_ok());
        
        let receiver_state = rotor.validator_states.get(&1).unwrap();
        assert!(receiver_state.shreds_received.get(&0).unwrap().contains(&0));
    }

    #[test]
    fn test_receive_shred_not_sent() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        let result = rotor.receive_shred(1, 0, 0);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Shred not sent to receiver");
    }

    #[test]
    fn test_reconstruct_block_success() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        rotor.propose_block(0).unwrap();
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        rotor.select_relays(0, relays, &config).unwrap();
        
        // Send enough shreds
        for shred_id in 0..config.data_shreds_per_block {
            let transmission = ShredTransmission {
                sender: 0,
                receiver: 1,
                slot: 0,
                shred_id,
            };
            rotor.broadcast_shred(transmission, &config).unwrap();
            rotor.receive_shred(1, 0, shred_id).unwrap();
        }
        
        let result = rotor.reconstruct_block(1, 0, &config);
        assert!(result.is_ok());
        assert!(rotor.validator_states.get(&1).unwrap().blocks_reconstructed.contains(&0));
    }

    #[test]
    fn test_reconstruct_block_insufficient_shreds() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        rotor.propose_block(0).unwrap();
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        rotor.select_relays(0, relays, &config).unwrap();
        
        // Send only one shred (insufficient)
        let transmission = ShredTransmission {
            sender: 0,
            receiver: 1,
            slot: 0,
            shred_id: 0,
        };
        rotor.broadcast_shred(transmission, &config).unwrap();
        rotor.receive_shred(1, 0, 0).unwrap();
        
        let result = rotor.reconstruct_block(1, 0, &config);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Insufficient shreds for reconstruction");
    }

    #[test]
    fn test_reconstruct_block_already_reconstructed() {
        let config = ProtocolConfig::default();
        let mut rotor = RotorState::new(&config);
        
        rotor.propose_block(0).unwrap();
        let mut relays = HashSet::new();
        relays.insert(1);
        relays.insert(2);
        rotor.select_relays(0, relays, &config).unwrap();
        
        // Send shreds and reconstruct
        for shred_id in 0..config.data_shreds_per_block {
            let transmission = ShredTransmission {
                sender: 0,
                receiver: 1,
                slot: 0,
                shred_id,
            };
            rotor.broadcast_shred(transmission, &config).unwrap();
            rotor.receive_shred(1, 0, shred_id).unwrap();
        }
        rotor.reconstruct_block(1, 0, &config).unwrap();
        
        // Try to reconstruct again
        let result = rotor.reconstruct_block(1, 0, &config);
        assert!(result.is_err());
        assert_eq!(result.unwrap_err(), "Block already reconstructed");
    }
}

#[cfg(test)]
mod integration_tests {
    use super::*;

    #[test]
    fn test_alpenglow_state_initialization() {
        let config = ProtocolConfig::default();
        let state = AlpenglowState::new(config.clone());
        
        assert_eq!(state.config, config);
        assert_eq!(state.votor.validator_states.len(), config.num_validators as usize);
        assert_eq!(state.rotor.validator_states.len(), config.num_validators as usize);
    }

    #[test]
    fn test_full_protocol_flow() {
        let config = ProtocolConfig::default();
        let mut state = AlpenglowState::new(config.clone());
        
        // 1. Propose block
        state.rotor.propose_block(0).unwrap();
        
        // 2. Select relays for leader
        let mut relays = std::collections::HashSet::new();
        relays.insert(1);
        relays.insert(2);
        state.rotor.select_relays(0, relays, &config).unwrap();
        
        // 3. Broadcast shreds to all validators
        for validator in 1..config.num_validators {
            for shred_id in 0..config.data_shreds_per_block {
                let transmission = ShredTransmission {
                    sender: 0,
                    receiver: validator,
                    slot: 0,
                    shred_id,
                };
                state.rotor.broadcast_shred(transmission, &config).unwrap();
                state.rotor.receive_shred(validator, 0, shred_id).unwrap();
            }
        }
        
        // 4. Reconstruct blocks
        for validator in 1..config.num_validators {
            state.rotor.reconstruct_block(validator, 0, &config).unwrap();
        }
        
        // 5. Cast votes (only after reconstruction)
        for validator in 0..config.num_validators {
            let vote = Vote { validator, slot: 0, hash: 42 };
            state.votor.cast_vote(vote, &config).unwrap();
        }
        
        // 6. Finalize block
        let result = state.votor.finalize_slot(0, 42, &config);
        assert!(result.is_ok());
        assert_eq!(state.votor.finalized.get(&0), Some(&Some(42)));
    }
}

#[cfg(test)]
mod property_tests {
    use super::*;

    #[test]
    fn test_no_conflicting_finalizations() {
        let config = ProtocolConfig::default();
        let mut state = AlpenglowState::new(config.clone());
        
        // Setup and finalize a block
        for validator in 0..config.num_validators {
            let vote = Vote { validator, slot: 0, hash: 42 };
            state.votor.cast_vote(vote, &config).unwrap();
        }
        state.votor.finalize_slot(0, 42, &config).unwrap();
        
        assert!(no_conflicting_finalizations(&state));
        
        // Verify we cannot finalize a different hash for the same slot
        let result = state.votor.finalize_slot(0, 43, &config);
        assert!(result.is_err());
    }

    #[test]
    fn test_no_double_voting() {
        let config = ProtocolConfig::default();
        let mut state = AlpenglowState::new(config.clone());
        
        let vote1 = Vote { validator: 0, slot: 0, hash: 42 };
        state.votor.cast_vote(vote1, &config).unwrap();
        
        assert!(no_double_voting(&state));
        
        // Try to cast another vote with different hash
        let vote2 = Vote { validator: 0, slot: 0, hash: 43 };
        let result = state.votor.cast_vote(vote2, &config);
        
        // Should still be prevented
        assert!(result.is_err());
        assert!(no_double_voting(&state));
    }

    #[test]
    fn test_voting_requires_reconstruction() {
        let config = ProtocolConfig::default();
        let mut state = AlpenglowState::new(config.clone());
        
        // Setup dissemination
        state.rotor.propose_block(0).unwrap();
        let mut relays = std::collections::HashSet::new();
        relays.insert(1);
        relays.insert(2);
        state.rotor.select_relays(0, relays, &config).unwrap();
        
        // Broadcast and receive shreds
        for shred_id in 0..config.data_shreds_per_block {
            let transmission = ShredTransmission {
                sender: 0,
                receiver: 1,
                slot: 0,
                shred_id,
            };
            state.rotor.broadcast_shred(transmission, &config).unwrap();
            state.rotor.receive_shred(1, 0, shred_id).unwrap();
        }
        
        // Reconstruct
        state.rotor.reconstruct_block(1, 0, &config).unwrap();
        
        // Vote after reconstruction
        let vote = Vote { validator: 1, slot: 0, hash: 42 };
        state.votor.cast_vote(vote, &config).unwrap();
        
        assert!(voting_requires_reconstruction(&state));
    }

    #[test]
    fn test_bandwidth_respected() {
        let config = ProtocolConfig::default();
        let state = AlpenglowState::new(config);
        
        assert!(bandwidth_respected(&state));
    }

    #[test]
    fn test_reconstruction_implies_proposal() {
        let config = ProtocolConfig::default();
        let mut state = AlpenglowState::new(config.clone());
        
        // Propose and reconstruct
        state.rotor.propose_block(0).unwrap();
        let mut relays = std::collections::HashSet::new();
        relays.insert(1);
        relays.insert(2);
        state.rotor.select_relays(0, relays, &config).unwrap();
        
        for shred_id in 0..config.data_shreds_per_block {
            let transmission = ShredTransmission {
                sender: 0,
                receiver: 1,
                slot: 0,
                shred_id,
            };
            state.rotor.broadcast_shred(transmission, &config).unwrap();
            state.rotor.receive_shred(1, 0, shred_id).unwrap();
        }
        state.rotor.reconstruct_block(1, 0, &config).unwrap();
        
        assert!(reconstruction_implies_proposal(&state));
    }

    #[test]
    fn test_finalization_requires_reconstruction() {
        let config = ProtocolConfig::default();
        let mut state = AlpenglowState::new(config.clone());
        
        // Propose block
        state.rotor.propose_block(0).unwrap();
        
        // Setup relays for all validators
        for validator in 0..config.num_validators {
            let mut relays = std::collections::HashSet::new();
            for relay in 0..config.num_validators {
                if relay != validator && relays.len() < config.relays_per_validator {
                    relays.insert(relay);
                }
            }
            state.rotor.select_relays(validator, relays, &config).unwrap();
        }
        
        // All validators reconstruct
        for validator in 0..config.num_validators {
            // Simulate receiving shreds
            for shred_id in 0..config.data_shreds_per_block {
                state.rotor.validator_states
                    .get_mut(&validator)
                    .unwrap()
                    .shreds_received
                    .entry(0)
                    .or_insert_with(std::collections::HashSet::new)
                    .insert(shred_id);
            }
            state.rotor.reconstruct_block(validator, 0, &config).unwrap();
        }
        
        // All validators vote
        for validator in 0..config.num_validators {
            let vote = Vote { validator, slot: 0, hash: 42 };
            state.votor.cast_vote(vote, &config).unwrap();
        }
        
        // Finalize
        state.votor.finalize_slot(0, 42, &config).unwrap();
        
        assert!(finalization_requires_reconstruction(&state));
    }

    #[test]
    fn test_check_all_properties_no_violations() {
        let config = ProtocolConfig::default();
        let state = AlpenglowState::new(config);
        
        let violations = check_all_properties(&state);
        assert!(violations.is_empty(), "Expected no violations, got: {:?}", violations);
    }
}
