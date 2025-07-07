# 🗳️ On-Chain Polls with Token Incentives

A Clarity smart contract that enables decentralized polling with token rewards for participation! 🎉

## 📋 Overview

This contract allows users to create polls, vote on them, and earn tokens as rewards for their participation. It's designed to incentivize community engagement through a simple token-based reward system.

## ✨ Features

- 🆕 **Create Polls**: Anyone can create polls with 2-4 options
- 🗳️ **Vote & Earn**: Get rewarded with tokens for every vote
- ⏰ **Time-Limited**: Polls have configurable duration
- 🏆 **Results Tracking**: View poll results and winning options
- 💰 **Token System**: Built-in fungible token for rewards
- 🔒 **Anti-Spam**: One vote per user per poll

## 🚀 Getting Started

### Prerequisites
- Clarinet installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
clarinet new my-polls-project
cd my-polls-project
```

Replace the contents of `contracts/on-chain-polls.clar` with the provided contract code.

## 📖 Usage

### Creating a Poll

```clarity
(contract-call? .on-chain-polls create-poll 
  "Favorite Programming Language?" 
  "Vote for your preferred language for blockchain development"
  u1000  ;; Duration in blocks
  "Clarity"
  "Solidity"
  (some "Rust")
  (some "JavaScript"))
```

### Voting on a Poll

```clarity
(contract-call? .on-chain-polls vote u1 u1)  ;; Vote for option 1 on poll 1
```

### Checking Results

```clarity
(contract-call? .on-chain-polls get-poll-results u1)
```

### Getting Token Balance

```clarity
(contract-call? .on-chain-polls get-token-balance 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## 🔧 Contract Functions

### Public Functions

| Function | Description |
|----------|-------------|
| `create-poll` | Create a new poll with options and duration |
| `vote` | Vote on a poll and earn tokens |
| `finalize-poll` | Mark a poll as finalized after end block |
| `set-reward-per-vote` | Admin function to set token reward amount |
| `mint-tokens` | Admin function to mint tokens |
| `transfer-tokens` | Transfer tokens between users |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-poll` | Get poll information |
| `get-poll-option` | Get specific option details |
| `get-user-vote` | Check if user voted on a poll |
| `get-token-balance` | Get user's token balance |
| `get-poll-results` | Get complete poll results |
| `get-winning-option` | Get the winning option of a poll |

## 💡 Key Concepts

### Token Rewards 🪙
- Default reward: 10 tokens per vote
- Tokens are minted when users vote
- Configurable by contract owner

### Poll Lifecycle 🔄
1. **Created**: Poll is active and accepting votes
2. **Active**: Users can vote and earn tokens
3. **Ended**: Past end-block, no more votes accepted
4. **Finalized**: Results are locked in

### Voting Rules 📏
- One vote per user per poll
- Must vote before end block
- Invalid option IDs are rejected
- Immediate token reward upon voting

## 🛠️ Development

### Testing

```bash
clarinet test
```

### Console

```bash
clarinet console
```

## 🎯 Use Cases

- 📊 **Community Governance**: Let token holders vote on proposals
- 🎮 **Gaming**: Polls for game features with token rewards
- 📈 **Market Research**: Incentivized surveys and feedback
- 🏛️ **DAO Decisions**: Decentralized decision making
- 🎪 **Events**: Community polls for event planning

## 🔐 Security Features

- Owner-only administrative functions
- Duplicate vote prevention
- Time-based poll expiration
- Input validation for all parameters

## 📊 Example Workflow

1. 👤 Alice creates a poll about the next community event
2. 🗳️ Bob votes for "Hackathon" and receives 10 tokens
3. 🗳️ Carol votes for "Workshop" and receives 10 tokens
4. ⏰ Poll duration expires
5. 🏁 Anyone can finalize the poll
6. 🏆 Results show "Hackathon" won with more votes

## 🤝 Contributing

Feel free to submit issues and enhancement requests!

## 📄 License

This project is open source and available under the MIT License.

---

*Built with ❤️ using Clarity and Stacks blockchain*
```

**Git Commit Message:**
```
feat: implement on-chain polls with token incentives MVP
```

**GitHub Pull Request Title:**
```
🗳️ Add On-Chain Polls with Token Incentives Contract# On-Chain Polls with Token Incentives

