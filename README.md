# 🚀 Stable Payment Rails for Africa/Asia

## 🌍 Overview

A blockchain-powered payment infrastructure that provides **BTC-backed stable tokens** for cross-border payments and remittances. Merchants receive stable value instead of volatile cryptocurrency, solving payment reliability issues across Africa and Asia.

## ✨ Key Features

- 💰 **BTC-Backed Stability**: Tokens backed by Bitcoin collateral for price stability
- 🌐 **Cross-Border Payments**: Seamless international transfers with low fees
- 🏪 **Merchant Settlement**: Batch payment processing for businesses
- 🔒 **Collateralized System**: Minimum 150% collateral ratio for security
- 📱 **Real-time Rate Updates**: Dynamic BTC/USD pricing mechanism

## 🛠 Contract Functions

### 📊 Read-Only Functions

- `get-balance(user)` - Check token balance
- `get-btc-rate()` - Current BTC/USD exchange rate
- `get-total-supply()` - Total stable tokens in circulation
- `get-collateral-ratio()` - System collateralization level
- `is-merchant(user)` - Check merchant status
- `get-payment-request(id)` - Retrieve payment details

### 💼 Public Functions

#### 🏦 Token Management
- `deposit-collateral(btc-amount)` - Deposit BTC, mint stable tokens
- `burn-stable-tokens(amount)` - Burn tokens, withdraw BTC
- `mint-stable-tokens(btc-amount, recipient)` - Admin mint function

#### 👨‍💼 Merchant Operations
- `register-merchant()` - Register as merchant
- `merchant-settle-batch(payment-ids)` - Batch settle payments

#### 💸 Payment Processing
- `create-payment-request(recipient, amount, reference)` - Create payment
- `settle-payment(payment-id)` - Execute payment settlement
- `cross-border-transfer(recipient, amount, country)` - International transfer

#### 🌐 Cross-Border Rails
- `setup-cross-border-rail(country, fee-rate)` - Setup payment rail
- `emergency-pause-rail(rail-principal)` - Admin pause rail

#### ⚙️ System Administration
- `update-btc-rate(new-rate)` - Update exchange rate (owner only)
- `withdraw-collateral(amount)` - Withdraw excess collateral

## 🚦 Getting Started

### 1. Deploy Contract
```bash
clarinet deploy --testnet
```

### 2. Register as Merchant
```clarity
(contract-call? .stable-payment-rails register-merchant)
```

### 3. Deposit Collateral & Mint Tokens
```clarity
(contract-call? .stable-payment-rails deposit-collateral u100000000) ;; 1 BTC
```

### 4. Create Cross-Border Rail
```clarity
(contract-call? .stable-payment-rails setup-cross-border-rail "Nigeria" u50) ;; 0.5% fee
```

### 5. Process Payments
```clarity
;; Create payment request
(contract-call? .stable-payment-rails create-payment-request 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1000 "invoice-001")

;; Settle payment
(contract-call? .stable-payment-rails settle-payment u1)
```

## 💡 Use Cases

- 🛒 **E-commerce**: Online merchants accept stable payments
- 💰 **Remittances**: Workers send money home without volatility risk  
- 🏪 **Retail**: Physical stores accept crypto with stable value
- 🌍 **Cross-border Trade**: International business transactions
- 📱 **Mobile Payments**: P2P transfers in emerging markets

## 🔧 Technical Specifications

- **Minimum Collateral Ratio**: 150%
- **Rate Update Cooldown**: 10 blocks
- **Max Batch Size**: 10 payments
- **Fee Structure**: Variable by payment rail
- **Token Standard**: SIP-010 Fungible Token

## 🛡️ Security Features

- ✅ Collateralization requirements
- ✅ Owner-only rate updates  
- ✅ Emergency pause functionality
- ✅ Input validation on all functions
- ✅ Overflow protection

## 📈 Error Codes

| Code | Description |
|------|-------------|
| u100 | Unauthorized access |
| u101 | Insufficient funds |
| u102 | Invalid amount |
| u103 | Payment not found |
| u104 | Payment already settled |
| u105 | Invalid recipient |
| u106 | Rate update too frequent |
| u107 | Invalid collateral ratio |

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Submit pull request with tests

## 📄 License

MIT License - Open source payment infrastructure for global adoption.
