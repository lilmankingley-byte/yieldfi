# YieldFi - Crop Sharing Contracts 🌾💰

## Overview

YieldFi is a decentralized crop sharing platform built on Stacks blockchain using Clarity smart contracts. It enables farmers to tokenize their crop yields and share profits with investors through transparent, automated smart contracts.

## Problem Statement

Small-scale farmers often face significant challenges:
- Limited access to capital for crop production
- High upfront costs for seeds, equipment, and labor
- Weather and market risks affecting profitability
- Difficulty finding investors willing to share agricultural risks
- Complex traditional financing arrangements

## Solution

YieldFi offers a blockchain-based crop sharing platform that:
- Tokenizes crop yield expectations into tradeable assets
- Connects farmers with investors through smart contracts
- Automates profit sharing based on actual harvest results
- Provides transparent, tamper-proof yield reporting
- Reduces intermediary costs and complexity

## Features

### Core Functionality
- **Crop Agreement Creation**: Farmers can create tokenized crop sharing contracts
- **Yield Tokenization**: Expected yields are converted into tradeable tokens
- **Investor Participation**: Investors can buy yield tokens to fund farming operations
- **Automated Distribution**: Smart contracts handle profit sharing based on actual yields
- **Yield Reporting**: Transparent reporting system for harvest results
- **Risk Sharing**: Distributed risk between farmers and multiple investors

### Smart Contracts

#### 1. Crop Sharing Contract
- Manages crop agreements between farmers and investors
- Handles yield token creation and distribution
- Processes harvest reporting and validation
- Calculates and distributes profits based on actual yields
- Tracks contract status and completion

#### 2. Yield Token Contract
- Manages yield token lifecycle and ownership
- Handles token transfers and trading
- Processes yield distributions to token holders
- Maintains investor records and participation levels
- Manages token redemption after harvest

## System Architecture

```
┌─────────────┐    ┌──────────────────┐    ┌─────────────────┐
│   Farmers   │    │  Crop Sharing    │    │  Yield Token    │
│             │◄──►│   Contract       │◄──►│   Contract      │
│- Create     │    │- Agreements      │    │- Token Mgmt     │
│  Agreements │    │- Yield Reports   │    │- Distributions  │
│- Report     │    │- Profit Calc     │    │- Transfers      │
│  Harvests   │    │- Validation      │    │- Redemption     │
└─────────────┘    └──────────────────┘    └─────────────────┘
       ▲                     ▲                       ▲
       │                     │                       │
       ▼                     ▼                       ▼
┌─────────────┐    ┌──────────────────┐    ┌─────────────────┐
│  Investors  │    │   Yield Oracle   │    │   Marketplace   │
│             │    │                  │    │                 │
│- Buy Tokens │    │- Price Feeds     │    │- Token Trading  │
│- Receive    │    │- Weather Data    │    │- Liquidity      │
│  Profits    │    │- Harvest Verify  │    │- Price Disc.    │
│- Trade      │    │- Market Rates    │    │- Volume Track   │
│  Positions  │    │                  │    │                 │
└─────────────┘    └──────────────────┘    └─────────────────┘
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js (for testing)
- Stacks wallet for interaction

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd yieldfi
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

### Usage

#### For Farmers

1. **Create Crop Agreement**
   - Specify crop type and expected yield
   - Set profit sharing percentage
   - Define harvest timeline
   - Submit collateral if required

2. **Issue Yield Tokens**
   - Tokenize expected crop yield
   - Set token price and quantity
   - Launch fundraising campaign
   - Manage investor communications

3. **Report Harvest Results**
   - Submit actual yield data
   - Provide verification documentation
   - Trigger profit distribution
   - Complete contract fulfillment

#### For Investors

1. **Browse Available Contracts**
   - Review crop details and farmer history
   - Analyze risk-reward profiles
   - Check weather and market conditions
   - Evaluate profit sharing terms

2. **Purchase Yield Tokens**
   - Buy tokens representing yield shares
   - Diversify across multiple crops
   - Track investment portfolio
   - Monitor crop progress

3. **Receive Distributions**
   - Automatic profit sharing based on yields
   - Proportional to token holdings
   - Transparent calculation process
   - Reinvestment opportunities

## Contract Functions

### Crop Sharing Contract
- `create-agreement(crop-type, expected-yield, profit-share, harvest-date)`: Create new crop agreement
- `fund-agreement(agreement-id, amount)`: Fund a crop agreement by purchasing tokens
- `report-harvest(agreement-id, actual-yield, verification-hash)`: Report harvest results
- `distribute-profits(agreement-id)`: Calculate and distribute profits to investors
- `get-agreement(agreement-id)`: Retrieve agreement details
- `get-farmer-agreements(farmer)`: Get all agreements for a farmer

### Yield Token Contract
- `mint-tokens(agreement-id, amount, price)`: Mint yield tokens for agreement
- `transfer-tokens(token-id, amount, recipient)`: Transfer tokens between users
- `redeem-tokens(token-id, amount)`: Redeem tokens after harvest
- `distribute-yield(token-id, total-distribution)`: Distribute yields to token holders
- `get-token-info(token-id)`: Get token details and metadata
- `get-user-tokens(user)`: Get all tokens owned by user

## Crop Types Supported

1. **Grain Crops**: Wheat, Corn, Rice, Barley
2. **Cash Crops**: Cotton, Soybeans, Canola
3. **Specialty Crops**: Organic vegetables, herbs, fruits
4. **Seasonal Crops**: Summer and winter varieties

## Risk Management

### For Farmers
- Diversified funding sources reduce dependency risk
- Transparent reporting builds investor trust
- Smart contract automation reduces execution risk
- Collateral requirements ensure commitment

### For Investors
- Portfolio diversification across multiple crops
- Real-time monitoring and reporting
- Automated profit distribution
- Weather and market risk sharing

## Economic Model

- **Token Pricing**: Based on expected yield value and market rates
- **Profit Sharing**: Typically 60-80% to investors, 20-40% to farmers
- **Platform Fees**: 2-5% of total transaction value
- **Collateral Requirements**: 10-20% of expected yield value

## Testing

Run the test suite:
```bash
clarinet test
```

Run specific contract tests:
```bash
clarinet test tests/crop-sharing_test.ts
clarinet test tests/yield-token_test.ts
```

## Deployment

Deploy to testnet:
```bash
clarinet deploy --testnet
```

Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

## Security Features

- Multi-signature validation for large agreements
- Time-locked distributions until harvest completion
- Oracle integration for yield verification
- Fraud detection and dispute resolution
- Insurance integration for crop failures

## Integration Partners

- **Weather Services**: Real-time weather data and forecasting
- **Agricultural Oracles**: Crop price feeds and market data
- **Insurance Providers**: Crop insurance integration
- **Financial Services**: DeFi lending and yield farming
- **Supply Chain**: Direct buyer connections

## Governance

- Community voting on platform parameters
- Dispute resolution mechanisms
- Fee structure adjustments
- New crop type additions
- Oracle selection and validation

## Roadmap

- [ ] Integration with IoT sensors for automated yield reporting
- [ ] Mobile app for farmers and investors
- [ ] Cross-chain compatibility for broader access
- [ ] Derivatives and options trading on yield tokens
- [ ] Integration with carbon credit markets
- [ ] Expansion to livestock and aquaculture

## Contributing

1. Fork the repository
2. Create feature branch
3. Add comprehensive tests
4. Ensure all tests pass
5. Submit pull request

## Support

For support and questions:
- Documentation: [Link to detailed docs]
- Community: [Discord/Telegram link]
- Issues: [GitHub issues]
- Email: support@yieldfi.io

## Legal Disclaimer

This platform facilitates crop sharing agreements but does not provide:
- Agricultural advice or recommendations
- Investment advice or guarantees
- Insurance coverage for crop failures
- Legal representation in disputes

Always consult with agricultural and financial professionals before participating.

## License

MIT License - see LICENSE file for details

## Acknowledgments

Special thanks to:
- Agricultural extension services for crop data
- DeFi community for tokenization standards
- Farmers and investors for platform feedback
- Open source contributors and maintainers