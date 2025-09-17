# ⚡ P2P Energy Settlement (kWh Tokens)

A blockchain-based smart contract system for peer-to-peer energy trading between households using tokenized kWh units.

## 🌟 Features

- 🏠 **Household Registration** - Register as energy producer, consumer, or both
- 🔋 **Energy Tokenization** - Convert generated kWh into fungible tokens
- 🤝 **P2P Trading** - Direct energy trades between neighbors
- 💰 **Automated Settlement** - Smart contract-based payment processing
- 🌐 **Neighbor Networks** - Build trusted trading relationships
- 📊 **Reputation System** - Track trading history and reliability
- 📈 **Analytics** - Monitor total energy traded and balances

## 🚀 Quick Start

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd P2P-Energy-Settlement-kWh-Tokens
clarinet check
```

## 📖 Usage Guide

### 1. Register Your Household 🏡
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens register-household true true)
```
Parameters: `is-producer` `is-consumer` (both booleans)

### 2. Add Neighbors 👥
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens add-neighbor 'ST1NEIGHBOR...)
```

### 3. Record Energy Generation 🌞
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens record-energy-generation u100)
```
Generates 100 kWh tokens for energy producers

### 4. Create Trade Offers 💼
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens create-trade-offer u50 u10)
```
Sell 50 kWh at 10 microSTX per kWh

### 5. Accept Trades ✅
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens accept-trade u1)
```
Purchase energy from trade ID 1

### 6. Direct Neighbor Transfers 🔄
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens direct-transfer 'ST1NEIGHBOR... u25)
```
Send 25 kWh directly to a neighbor

## 🔍 Read-Only Functions

### Check Balances 💳
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens get-kwh-balance 'ST1USER...)
```

### View Household Info 🏠
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens get-household 'ST1USER...)
```

### Check Trade Details 📋
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens get-trade u1)
```

### Network Statistics 📊
```clarity
(contract-call? .P2P-Energy-Settlement-kWh-Tokens get-total-supply)
(contract-call? .P2P-Energy-Settlement-kWh-Tokens get-total-traded)
```

## 🏗️ Contract Architecture

### Data Structures
- **kWh Tokens** - Fungible tokens representing energy units
- **Households** - User profiles with producer/consumer status
- **Energy Trades** - Marketplace transactions with pricing
- **Neighbor Networks** - Trusted trading relationships

### Key Components
- **Token Management** - Minting, transfers, and balance tracking
- **Trading Engine** - Order creation, matching, and settlement
- **Reputation System** - Trust scoring based on transaction history
- **Access Control** - Neighbor-based trading permissions

## ⚠️ Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner only operation |
| u101 | Not authorized |
| u102 | Insufficient balance |
| u103 | Invalid amount |
| u104 | Already registered |
| u105 | Not registered |
| u106 | Trade not found |
| u107 | Invalid trade operation |

## 🧪 Testing

```bash
clarinet test
```

Run the test suite to verify all contract functions work correctly.

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is open source and available under the MIT License.

## 🌱 Sustainability Impact

This smart contract enables:
- ♻️ **Renewable Energy Sharing** - Maximize use of solar/wind generation
- 🌍 **Carbon Footprint Reduction** - Local energy reduces transmission losses
- 💡 **Grid Decentralization** - Peer-to-peer energy independence
- 📉 **Cost Reduction** - Direct trading eliminates middleman fees

---

Built with ❤️ for a sustainable energy future 🌍⚡
