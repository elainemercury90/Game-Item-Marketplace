# 🎮 Game Item Marketplace

A decentralized marketplace for trading game items with auction functionality built on Stacks blockchain. This smart contract implements ERC-1155-like multi-token standard with integrated auction system.

## 🚀 Features

- ✨ **Multi-Token Support**: Create and manage multiple game item types
- 🎯 **Batch Operations**: Transfer multiple items in a single transaction
- 🔨 **Auction System**: Create time-based auctions for your items
- 💰 **Bidding Mechanism**: Place bids with automatic refunds
- 🛡️ **Access Control**: Approval system for third-party transfers
- 📊 **Item Management**: Mint additional items as creator

## 📋 Contract Functions

### 🎨 Item Management

#### `create-item`
Create a new game item type
```clarity
(create-item "Legendary Sword" u100 "weapon")
```

#### `mint-additional`
Mint additional items (creator only)
```clarity
(mint-additional u1 u50 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

#### `transfer`
Transfer items between accounts
```clarity
(transfer tx-sender 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1 u10)
```

#### `batch-transfer`
Transfer multiple items at once
```clarity
(batch-transfer tx-sender 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  (list {item-id: u1, amount: u5} {item-id: u2, amount: u3}))
```

### 🏛️ Auction System

#### `create-auction`
Create an auction for your items
```clarity
(create-auction u1 u10 u1000000 u144)
```
- `item-id`: ID of the item to auction
- `amount`: Quantity to auction
- `starting-price`: Minimum bid in microSTX
- `duration`: Auction duration in blocks

#### `place-bid`
Place a bid on an active auction
```clarity
(place-bid u1 u1500000)
```

#### `end-auction`
End an auction and transfer items/payment
```clarity
(end-auction u1)
```

### 🔍 Read-Only Functions

#### `get-item`
Get item information
```clarity
(get-item u1)
```

#### `get-balance`
Check item balance for an account
```clarity
(get-balance 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1)
```

#### `get-auction`
Get auction details
```clarity
(get-auction u1)
```

#### `is-auction-active`
Check if auction is still active
```clarity
(is-auction-active u1)
```

## 🛠️ Setup & Deployment

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation

```bash
clarinet new game-marketplace
cd game-marketplace
```

Copy the contract code to `contracts/game-item-marketplace.clar`

### Testing

```bash
clarinet console
```

### Deploy to Testnet

```bash
clarinet deploy --testnet
```

## 📖 Usage Examples

### Creating and Trading Items

1. **Create a new weapon**:
```clarity
(contract-call? .game-item-marketplace create-item "Magic Staff" u50 "weapon")
```

2. **Transfer items to another player**:
````clarity
(contract-call? .game-item-marketplace transfer tx-sender 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86