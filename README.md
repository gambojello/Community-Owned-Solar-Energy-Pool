# ☀️ Community-Owned Solar Energy Pool

A decentralized smart contract system for community solar energy ownership and profit distribution on the Stacks blockchain.

## 🌟 Features

- 🔗 **Tokenized Ownership**: Purchase shares in the solar energy pool
- ⚡ **Energy Tracking**: Authorized reporters log energy generation
- 💰 **Profit Distribution**: Automatic profit sharing based on ownership percentage
- 🔒 **Secure Governance**: Owner-controlled pool management and reporter authorization
- 📊 **Transparent Analytics**: Real-time pool statistics and user profit shares

## 🚀 Quick Start

### Purchase Shares
```clarity
(contract-call? .Community-Owned-Solar-Energy-Pool purchase-shares u500)
```

### Check Your Ownership
```clarity
(contract-call? .Community-Owned-Solar-Energy-Pool get-user-shares 'SP1ABC...)
(contract-call? .Community-Owned-Solar-Energy-Pool get-user-profit-share 'SP1ABC...)
```

### Claim Profits
```clarity
(contract-call? .Community-Owned-Solar-Energy-Pool claim-profits u1)
```

## 📋 Contract Functions

### 👥 User Functions
- `purchase-shares(amount)` - Buy ownership shares (1 STX per share)
- `transfer-shares(amount, recipient)` - Transfer shares to another user
- `claim-profits(period)` - Claim distributed profits for a specific period
- `get-user-shares(user)` - View user's share count
- `get-user-profit-share(user)` - View user's ownership percentage

### 🔧 Owner Functions
- `distribute-profits(total-amount)` - Distribute profits to all shareholders
- `add-authorized-reporter(reporter)` - Authorize energy reporters
- `remove-authorized-reporter(reporter)` - Remove reporter authorization
- `set-pool-status(active)` - Enable/disable pool operations
- `set-min-share-purchase(amount)` - Set minimum share purchase amount
- `transfer-ownership(new-owner)` - Transfer contract ownership
- `emergency-withdraw()` - Emergency fund withdrawal (pool must be inactive)

### ⚡ Reporter Functions
- `report-energy-generation(amount)` - Log energy generation data

### 📊 Read-Only Functions
- `get-pool-stats()` - Complete pool statistics
- `get-energy-report(report-id)` - View specific energy report
- `get-profit-distribution(period)` - View profit distribution details
- `has-claimed-profits(user, period)` - Check if user claimed profits
- `calculate-user-profits(user, period)` - Calculate claimable profits

## 🔄 Workflow

1. **🏗️ Setup**: Contract owner authorizes energy reporters
2. **💳 Investment**: Users purchase shares with STX
3. **⚡ Generation**: Reporters log energy production data
4. **💵 Profits**: Owner distributes profits based on energy sales
5. **🎯 Claims**: Shareholders claim their proportional profits

## 💡 Example Usage

```clarity
;; Owner authorizes a solar farm operator
(contract-call? .Community-Owned-Solar-Energy-Pool add-authorized-reporter 'SP2REPORTER...)

;; User buys 1000 shares
(contract-call? .Community-Owned-Solar-Energy-Pool purchase-shares u1000)

;; Reporter logs 5000 kWh generated
(contract-call? .Community-Owned-Solar-Energy-Pool report-energy-generation u5000)

;; Owner distributes 100 STX profits
(contract-call? .Community-Owned-Solar-Energy-Pool distribute-profits u100000000)

;; User claims their share of profits
(contract-call? .Community-Owned-Solar-Energy-Pool claim-profits u1)
```

## 🛡️ Security Features

- Owner-only administrative functions
- Authorized reporter system for energy data
- Anti-double-claiming mechanism
- Emergency withdrawal for pool deactivation
- Input validation on all functions

## 📈 Economics

- **Share Cost**: 1 STX per share
- **Minimum Purchase**: 100 shares (configurable)
- **Profit Distribution**: Proportional to ownership percentage
- **No Fees**: Direct profit sharing to shareholders

## 🧪 Testing

```bash
clarinet test
```

## 📄 License

MIT License - Feel free to fork and modify for your community solar projects! 🌱
