# Player-Created Content Rewards Smart Contract

## Overview

The Player-Created Content Rewards Smart Contract is a decentralized platform built on the Stacks blockchain that enables creators to submit digital content, allows community voting for quality assurance, and distributes rewards based on content approval. The contract implements a stake-based voting system with moderation capabilities and automated reward distribution.

## Features

- **Content Submission**: Creators can submit various types of content with stake requirements
- **Community Voting**: Stake-based voting system for content quality assessment
- **Automated Rewards**: Reward distribution based on approval rates and community engagement
- **Moderation System**: Designated moderators can take actions on flagged content
- **Reputation Tracking**: User statistics and reputation scores based on content performance
- **Multiple Categories**: Support for Art, Music, Video, Writing, and Game Modifications

## Contract Constants

### Error Codes
- `ERR-UNAUTHORIZED (100)`: User lacks required permissions
- `ERR-NOT-FOUND (101)`: Content or data not found
- `ERR-ALREADY-EXISTS (102)`: Duplicate entry or action
- `ERR-INVALID-AMOUNT (103)`: Invalid stake or amount value
- `ERR-INSUFFICIENT-FUNDS (104)`: Insufficient contract funds
- `ERR-VOTING-CLOSED (105)`: Voting period has ended
- `ERR-ALREADY-VOTED (106)`: User has already voted on content
- `ERR-CONTENT-LOCKED (107)`: Content status prevents action
- `ERR-INVALID-STATUS (108)`: Invalid content status
- `ERR-REWARD-ALREADY-CLAIMED (109)`: Reward has been claimed
- `ERR-VOTING-STILL-ACTIVE (110)`: Voting period is still active
- `ERR-INVALID-CATEGORY (111)`: Invalid content category
- `ERR-INVALID-INPUT (112)`: Invalid input parameters

### Content Categories
- `CATEGORY-ART (1)`: Digital art and visual content
- `CATEGORY-MUSIC (2)`: Music and audio content
- `CATEGORY-VIDEO (3)`: Video content and animations
- `CATEGORY-WRITING (4)`: Written content and literature
- `CATEGORY-GAME-MOD (5)`: Game modifications and assets

### Content Status
- `STATUS-PENDING (1)`: Awaiting community vote
- `STATUS-APPROVED (2)`: Approved by community vote
- `STATUS-REJECTED (3)`: Rejected by community vote
- `STATUS-FLAGGED (4)`: Flagged by moderators

## Contract Parameters

### Default Configuration
- **Minimum Stake**: 1,000,000 microSTX (1 STX)
- **Voting Period**: 144 blocks (approximately 24 hours)
- **Quality Threshold**: 70% approval rate required
- **Platform Fee**: 5% (500 basis points)

## Data Structures

### Content Submission
```clarity
{
  creator: principal,
  title: (string-ascii 100),
  description: (string-ascii 500),
  content-hash: (buff 32),
  category: uint,
  stake-amount: uint,
  created-at: uint,
  voting-end: uint,
  status: uint,
  total-votes: uint,
  approval-votes: uint,
  reward-claimed: bool
}
```

### Content Vote
```clarity
{
  vote: bool,
  stake: uint,
  voted-at: uint
}
```

### User Statistics
```clarity
{
  total-submissions: uint,
  approved-submissions: uint,
  total-earned: uint,
  reputation-score: uint,
  is-moderator: bool
}
```

## Public Functions

### Content Management

#### `submit-content`
Submit new content for community review.

**Parameters:**
- `title`: Content title (max 100 characters)
- `description`: Content description (max 500 characters)
- `content-hash`: 32-byte hash of the content
- `category`: Content category (1-5)
- `stake-amount`: Stake amount (minimum 1 STX)

**Returns:** Content ID

#### `vote-on-content`
Vote on submitted content during the voting period.

**Parameters:**
- `content-id`: ID of content to vote on
- `approve`: true for approval, false for rejection
- `voter-stake`: Amount to stake with vote (minimum 0.1 STX)

**Returns:** Success boolean

#### `finalize-content`
Finalize voting results after voting period ends.

**Parameters:**
- `content-id`: ID of content to finalize

**Returns:** Approval status boolean

#### `claim-reward`
Claim rewards for approved content.

**Parameters:**
- `content-id`: ID of approved content

**Returns:** Reward amount claimed

### Moderation

#### `moderate-content`
Moderator action on content (requires moderator privileges).

**Parameters:**
- `content-id`: ID of content to moderate
- `action`: Moderation action (1=approve, 2=reject, 3=flag)
- `reason`: Reason for action (max 200 characters)

**Returns:** Success boolean

### Administration

#### `add-moderator`
Add a new moderator (contract owner only).

**Parameters:**
- `user`: Principal address of new moderator

**Returns:** Success boolean

#### `remove-moderator`
Remove moderator privileges (contract owner only).

**Parameters:**
- `user`: Principal address of moderator to remove

**Returns:** Success boolean

#### `update-contract-params`
Update contract parameters (contract owner only).

**Parameters:**
- `min-stake`: Minimum stake amount
- `voting-period-blocks`: Voting period in blocks
- `quality-threshold-percent`: Quality threshold percentage (1-100)
- `platform-fee-bp`: Platform fee in basis points (max 1000)

**Returns:** Success boolean

#### `fund-reward-pool`
Add funds to the reward pool.

**Parameters:**
- `amount`: Amount to add to reward pool

**Returns:** Success boolean

#### `withdraw-platform-fees`
Withdraw platform fees (contract owner only).

**Parameters:**
- `amount`: Amount to withdraw

**Returns:** Success boolean

## Read-Only Functions

### `get-content`
Retrieve content submission details.

### `get-vote`
Get voting information for specific voter and content.

### `get-user-stats`
Retrieve user statistics and reputation.

### `get-contract-info`
Get current contract configuration.

### `calculate-reward`
Calculate potential reward for content.

### `is-moderator`
Check if user has moderator privileges.

### `get-voting-status`
Get current voting status for content.

## Reward Calculation

Rewards are calculated based on multiple factors:

1. **Base Reward**: Fixed percentage of reward pool
2. **Quality Bonus**: Additional reward for high-quality content (50% of base)
3. **Stake Bonus**: Bonus based on creator's stake amount

Formula:
```
Total Reward = Base Reward + Quality Bonus + Stake Bonus
```

## Usage Examples

### Submitting Content
```clarity
(contract-call? .content-rewards submit-content
  "My Digital Art"
  "A beautiful digital landscape created with AI tools"
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
  u1  ;; Art category
  u1000000)  ;; 1 STX stake
```

### Voting on Content
```clarity
(contract-call? .content-rewards vote-on-content
  u1      ;; Content ID
  true    ;; Approve
  u100000) ;; 0.1 STX voter stake
```

### Claiming Rewards
```clarity
(contract-call? .content-rewards claim-reward u1)
```

## Security Features

- **Stake Requirements**: Minimum stakes prevent spam submissions
- **Time-locked Voting**: Fixed voting periods ensure fair evaluation
- **Moderation System**: Trusted moderators can handle violations
- **Access Controls**: Admin functions restricted to contract owner
- **Input Validation**: Comprehensive validation of all inputs