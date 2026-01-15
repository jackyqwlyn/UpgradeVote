# UpgradeVote

Decentralized voting platform for blockchain upgrade proposals and network changes with BIP-style governance and community consensus validation.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

UpgradeVote is a Clarity smart contract designed for the Stacks blockchain that enables decentralized governance for network upgrades. It implements a BIP (Bitcoin Improvement Proposal) style voting mechanism where authorized proposers can create upgrade proposals, and registered voters can participate in the decision-making process using weighted voting power.

The contract ensures transparent, tamper-proof voting with configurable quorum and approval thresholds to validate community consensus before any network changes are implemented.

## Features

- **BIP-Style Governance**: Create proposals with optional BIP numbers and categorization for organized upgrade management
- **Weighted Voting Power**: Voters are assigned voting power, allowing stake-weighted decision making
- **Three-Way Voting**: Support for FOR, AGAINST, and ABSTAIN votes to capture nuanced community sentiment
- **Quorum Validation**: Minimum 20% participation threshold ensures representative decision making
- **Approval Threshold**: 51% approval required for proposal passage
- **Configurable Voting Periods**: Flexible voting duration between 1 and 30 days (144-4320 blocks)
- **Proposal Lifecycle Management**: Full lifecycle support from creation through execution
- **Authorized Proposer System**: Only authorized addresses can create proposals
- **Contract Pause Mechanism**: Emergency pause capability for contract owner
- **Vote Tracking**: Complete audit trail of all votes with timestamps and voting power

## Technical Specifications

| Parameter | Value | Description |
|-----------|-------|-------------|
| Blockchain | Stacks | Layer 2 Bitcoin blockchain |
| Language | Clarity | Decidable smart contract language |
| Version | 1.0.0 | Contract version |
| Min Voting Period | 144 blocks | Approximately 1 day |
| Max Voting Period | 4320 blocks | Approximately 30 days |
| Quorum Threshold | 20% | Minimum participation required |
| Approval Threshold | 51% | Votes needed to pass |

### Proposal Status Codes

| Code | Status | Description |
|------|--------|-------------|
| 0 | DRAFT | Initial state (unused in current implementation) |
| 1 | ACTIVE | Voting is currently open |
| 2 | PASSED | Proposal met quorum and approval thresholds |
| 3 | REJECTED | Proposal failed to meet requirements |
| 4 | EXECUTED | Passed proposal has been implemented |

### Vote Types

| Code | Type | Description |
|------|------|-------------|
| 1 | FOR | Support the proposal |
| 2 | AGAINST | Oppose the proposal |
| 3 | ABSTAIN | Acknowledge but take no position |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-PROPOSAL-NOT-FOUND | Specified proposal does not exist |
| u102 | ERR-PROPOSAL-ALREADY-EXISTS | Proposal ID already in use |
| u103 | ERR-VOTING-NOT-ACTIVE | Voting period has not started |
| u104 | ERR-VOTING-ENDED | Voting period has concluded |
| u105 | ERR-ALREADY-VOTED | Voter has already cast a vote |
| u106 | ERR-INVALID-VOTE | Vote type is not valid |
| u107 | ERR-PROPOSAL-NOT-FINALIZED | Proposal is not in finalized state |
| u108 | ERR-VOTING-STILL-ACTIVE | Cannot finalize while voting is active |
| u109 | ERR-INVALID-TITLE | Proposal title is empty |
| u110 | ERR-INVALID-DESCRIPTION | Proposal description is empty |
| u111 | ERR-INVALID-DURATION | Voting duration outside allowed range |
| u112 | ERR-ZERO-VOTING-POWER | Voter has no voting power assigned |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://github.com/stacks-network/stacks.js) - For deployment and interaction
- Node.js v16 or higher (for testing)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/UpgradeVote.git
cd UpgradeVote
```

2. Install Clarinet if not already installed:

```bash
brew install clarinet
# or
cargo install clarinet
```

3. Verify the installation:

```bash
cd UpgradeVote_contract
clarinet check
```

4. Run tests:

```bash
clarinet test
```

## Usage Examples

### Registering a Voter

Only the contract owner can register voters with their voting power:

```clarity
;; Register a voter with 1000 voting power units
(contract-call? .UpgradeVote register-voter 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1000)
```

### Authorizing a Proposer

Grant proposal creation rights to an address:

```clarity
;; Authorize an address to create proposals
(contract-call? .UpgradeVote authorize-proposer 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
```

### Creating a Proposal

Create a new upgrade proposal with a 7-day voting period:

```clarity
;; Create a proposal for a network upgrade
(contract-call? .UpgradeVote create-proposal
    "Enable Stacking Rewards Increase"                           ;; title
    u"Proposal to increase stacking rewards by 5% to incentivize long-term holders" ;; description
    (some u340)                                                  ;; BIP number (optional)
    "economic"                                                   ;; category
    u1008                                                        ;; voting duration (~7 days)
)
```

### Casting a Vote

Registered voters can cast their vote during the active voting period:

```clarity
;; Vote FOR proposal #1
(contract-call? .UpgradeVote cast-vote u1 u1)

;; Vote AGAINST proposal #1
(contract-call? .UpgradeVote cast-vote u1 u2)

;; Vote ABSTAIN on proposal #1
(contract-call? .UpgradeVote cast-vote u1 u3)
```

### Finalizing a Proposal

After the voting period ends, anyone can finalize the proposal:

```clarity
;; Finalize proposal #1 to determine outcome
(contract-call? .UpgradeVote finalize-proposal u1)
```

### Marking as Executed

The contract owner marks a passed proposal as executed:

```clarity
;; Mark proposal #1 as executed after implementation
(contract-call? .UpgradeVote mark-executed u1)
```

### Querying Proposal Status

```clarity
;; Get full proposal details
(contract-call? .UpgradeVote get-proposal u1)

;; Check if voting is active
(contract-call? .UpgradeVote is-voting-active u1)

;; Get current vote percentages
(contract-call? .UpgradeVote get-vote-percentages u1)

;; Check quorum status
(contract-call? .UpgradeVote check-quorum-status u1)
```

## Contract Functions

### Administrative Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-voter` | `voter: principal, voting-power: uint` | Register a voter with specified voting power (owner only) |
| `authorize-proposer` | `proposer: principal` | Grant proposal creation rights (owner only) |
| `revoke-proposer` | `proposer: principal` | Revoke proposal creation rights (owner only) |
| `set-contract-paused` | `paused: bool` | Pause or unpause the contract (owner only) |

### Proposal Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-proposal` | `title, description, bip-number, category, voting-duration` | Create a new upgrade proposal |
| `cast-vote` | `proposal-id: uint, vote-type: uint` | Cast a vote on an active proposal |
| `finalize-proposal` | `proposal-id: uint` | Finalize voting and determine outcome |
| `mark-executed` | `proposal-id: uint` | Mark a passed proposal as executed (owner only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-proposal` | `proposal-id: uint` | Full proposal details or none |
| `get-voter-info` | `voter: principal` | Voter registration info or none |
| `get-vote-record` | `proposal-id: uint, voter: principal` | Vote details or none |
| `get-proposal-count` | - | Total number of proposals |
| `get-total-registered-voters` | - | Total registered voter count |
| `get-total-voting-power` | - | Sum of all voting power |
| `is-voting-active` | `proposal-id: uint` | Boolean voting status |
| `has-voted` | `proposal-id: uint, voter: principal` | Boolean vote status |
| `is-proposer-authorized` | `proposer: principal` | Boolean authorization status |
| `is-paused` | - | Boolean contract pause status |
| `get-governance-params` | - | Governance configuration values |
| `get-vote-percentages` | `proposal-id: uint` | Percentage breakdown of votes |
| `check-quorum-status` | `proposal-id: uint` | Boolean quorum achievement status |

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml for testnet:

```toml
[network]
name = "testnet"
deployment_fee_rate = 10
```

2. Generate deployment plan:

```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:

```bash
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Ensure comprehensive testing on testnet is complete

2. Configure deployment for mainnet:

```toml
[network]
name = "mainnet"
deployment_fee_rate = 10
```

3. Generate mainnet deployment plan:

```bash
clarinet deployments generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:

```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment Setup

1. Register initial voters with appropriate voting power
2. Authorize trusted proposers for BIP-style governance
3. Test with a non-binding proposal before critical votes

## Security Notes

### Access Control

- **Contract Owner**: The deploying address becomes the permanent contract owner with administrative privileges
- **Authorized Proposers**: Only explicitly authorized addresses can create proposals
- **Registered Voters**: Only registered voters with non-zero voting power can participate

### Voting Integrity

- Each address can only vote once per proposal
- Votes are weighted by pre-assigned voting power
- Voting power cannot be changed mid-vote
- Vote records are immutable once cast

### Quorum and Approval

- Quorum requires 20% of total voting power participation
- Approval requires 51% of participating votes (not total voting power)
- Both conditions must be met for a proposal to pass

### Emergency Controls

- Contract owner can pause all operations
- Pausing prevents new proposals and votes
- Existing votes and finalization are preserved

### Best Practices

1. **Voter Registration**: Carefully assign voting power based on stake or governance model
2. **Proposer Authorization**: Limit proposer rights to trusted community members
3. **Voting Periods**: Use appropriate durations to allow sufficient participation
4. **Finalization**: Finalize proposals promptly after voting ends
5. **Execution Tracking**: Always mark executed proposals to maintain accurate records

### Known Limitations

- Voting power is assigned by contract owner (centralized registration)
- No delegation mechanism for voting power
- Proposals cannot be cancelled once created
- No time-lock between passage and execution marking

### Audit Recommendations

Before mainnet deployment:
- Conduct thorough unit and integration testing
- Perform security audit by qualified Clarity auditors
- Test all edge cases with voting thresholds
- Verify quorum calculations with various participation levels

## License

This project is open source. See the repository for license details.

---

Built for the Stacks blockchain using Clarity smart contracts.
