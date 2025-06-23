# 🏘️ Tokenized HOA Voting System

A decentralized Homeowner Association (HOA) voting and budget management system built on the Stacks blockchain using Clarity smart contracts.

## 🌟 Features

- **🏠 Homeowner Registration**: Register as a homeowner with property value-based token allocation
- **🗳️ Proposal Creation**: Create proposals for HOA decisions and budget requests
- **⚖️ Weighted Voting**: Vote on proposals with voting power based on token holdings
- **💰 Budget Management**: Manage shared HOA budget and allocate funds to approved proposals
- **🔄 Token Transfers**: Transfer voting tokens between homeowners
- **📊 Transparent Tracking**: View all proposals, votes, and budget allocations

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity and Stacks blockchain

### Installation

1. Clone this repository
2. Navigate to the project directory
3. Deploy the contract using Clarinet

```bash
clarinet deploy
```

## 📖 Usage

### 🏠 Register as Homeowner

Register with your property value to receive voting tokens:

```clarity
(contract-call? .tokenized-hoa-voting-system register-homeowner u500000)
```

### 📝 Create Proposal

Create a new proposal for HOA voting:

```clarity
(contract-call? .tokenized-hoa-voting-system create-proposal 
  "Pool Renovation" 
  "Renovate community pool with new tiles and equipment" 
  u50000 
  u144)
```

### 🗳️ Vote on Proposal

Cast your vote (true for yes, false for no):

```clarity
(contract-call? .tokenized-hoa-voting-system vote u1 true)
```

### ✅ Execute Proposal

Execute a proposal after voting period ends:

```clarity
(contract-call? .tokenized-hoa-voting-system execute-proposal u1)
```

### 💰 Add Budget (Owner Only)

Add funds to the HOA budget:

```clarity
(contract-call? .tokenized-hoa-voting-system add-to-budget u100000)
```

### 💸 Spend Allocation

Spend allocated budget for approved proposals:

```clarity
(contract-call? .tokenized-hoa-voting-system spend-allocation u1 u25000)
```

## 🔍 Read-Only Functions

- `get-homeowner-info`: Get homeowner details
- `get-proposal`: Get proposal information
- `get-vote`: Check how someone voted
- `get-budget-allocation`: View budget allocation details
- `get-total-budget`: Check total available budget
- `get-proposal-count`: Get total number of proposals
- `get-token-balance`: Check token balance
- `get-total-token-supply`: View total token supply

## 🏗️ Contract Architecture

### Token System
- Homeowners receive tokens based on property value (value ÷ 1000)
- Tokens represent voting power in the system
- Tokens can be transferred between homeowners

### Voting Mechanism
- Proposals require a simple majority to pass
- Quorum requirement: 50% of total token supply must participate
- Voting power is weighted by token holdings

### Budget Management
- Contract owner can add funds to the shared budget
- Approved proposals with budget requests receive automatic allocation
- Proposal creators can spend their allocated funds

## 🛡️ Security Features

- Only registered homeowners can vote
- One vote per homeowner per proposal
- Proposals cannot be executed during active voting
- Budget spending is limited to allocated amounts
- Token transfers require sufficient balance

## 📊 Error Codes

- `u100`: Not authorized
- `u101`: Already voted
- `u102`: Proposal not found
- `u103`: Voting ended
- `u104`: Voting still active
- `u105`: Insufficient tokens
- `u106`: Invalid amount
- `u107`: Not a homeowner
- `u108`: Already registered as homeowner

## 🤝 Contributing

Feel free to submit issues and enhancement requests!

## 📄 License

This project is open source and available under the MIT License.
```

**Git Commit Message:**
```
feat: implement tokenized HOA voting system with budget management
```

**GitHub Pull Request Title:**
```
🏘️ Add Tokenized HOA Voting System Smart Contract
```

**GitHub Pull Request Description:**
```
## Summary
Added a comprehensive Tokenized HOA Voting System smart contract that enables decentralized homeowner association governance and budget management.

## Features Added
- **Homeowner Registration**: Property value-based token allocation system
- **Proposal Management**: Create and track HOA proposals with budget requests
- **Weighted Voting**: Token-based voting power for fair representation
- **Budget Allocation**: Automatic fund allocation for approved proposals
- **Token Transfers**: Enable trading of voting rights between homeowners
- **Transparent Governance**: Full visibility into votes and budget usage

## Technical Implementation
- Built with Clarity smart contract language for Stacks blockchain
- Implements fungible tokens for voting power representation
- Uses maps for efficient data storage and retrieval
- Includes comprehensive error handling and security checks
- Features read-only functions for transparency

## Testing
- Contract includes input validation and authorization checks
- Implements quorum requirements for proposal execution
- Prevents double voting and unauthorized actions

This system provides HOAs with a transparent, decentralized way to manage community decisions and shared budgets on the blockchain.
