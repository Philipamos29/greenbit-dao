# Greenbit DAO - Renewable Credit System 🌱⚡

## Overview

Greenbit DAO is a decentralized autonomous organization (DAO) built on the Stacks blockchain that tokenizes and tracks renewable energy contributions through solar and wind power generation. The system provides transparency, incentivizes green energy production, and creates a marketplace for renewable energy credits (RECs).

## Vision

Create a transparent, community-driven ecosystem where renewable energy producers can:
- Tokenize their solar/wind energy contributions
- Earn tradeable renewable energy credits
- Participate in governance decisions
- Build a sustainable marketplace for green energy certificates

## Key Features

### 🏛️ DAO Governance
- **Member Registry**: Verified solar/wind energy producers
- **Proposal System**: Community-driven decision making
- **Voting Mechanism**: Weighted by energy contributions and token holdings
- **Quorum Requirements**: Ensures meaningful participation

### 🪙 Greenbit Token (GBIT)
- **SIP-010 Compliant**: Fungible token standard
- **Energy-Backed**: Minted based on verified renewable energy production
- **Governance Rights**: Token holders vote on DAO proposals
- **Tradeable Credits**: Marketplace for buying/selling renewable certificates

### ⚡ Energy Contribution Tracking
- **Solar Integration**: Track photovoltaic energy generation
- **Wind Integration**: Monitor wind turbine production
- **Verification System**: Oracle-based energy production validation
- **Credit Issuance**: Automated token minting for verified contributions

### 🏪 Marketplace Features
- **Credit Listing**: Producers can list RECs for sale
- **Purchase System**: Buyers can acquire verified green energy certificates
- **Price Discovery**: Market-driven pricing for renewable credits
- **Retirement Tracking**: Permanent credit retirement for compliance

## Architecture

### Smart Contracts

#### `greenbit-dao.clar` - DAO Governance Contract
- Member registration and role management
- Proposal creation and voting mechanisms
- Renewable credit issuance and verification
- Marketplace listing and trading functionality
- Treasury and fund management

#### `greenbit-token.clar` - Renewable Credit Token
- SIP-010 fungible token implementation
- Minting restricted to DAO governance
- Transfer and burn capabilities
- Metadata for energy source tracking

### Data Models

#### Member Registry
```clarity
{
  member: principal,
  energy-type: "solar" | "wind" | "hybrid",
  capacity-kw: uint,
  location: string,
  verified: bool,
  join-date: uint
}
```

#### Energy Contribution
```clarity
{
  member: principal,
  energy-kwh: uint,
  timestamp: uint,
  energy-type: string,
  verification-hash: string,
  credits-issued: uint
}
```

#### Marketplace Listing
```clarity
{
  seller: principal,
  credit-amount: uint,
  price-per-credit: uint,
  energy-type: string,
  vintage: uint,
  active: bool
}
```

## Use Cases

### For Renewable Energy Producers
1. **Registration**: Join the DAO as a verified energy producer
2. **Contribution Tracking**: Submit energy generation data
3. **Credit Earning**: Receive GBIT tokens based on production
4. **Marketplace Participation**: List credits for sale
5. **Governance**: Vote on DAO proposals and improvements

### For Credit Buyers
1. **Browse Marketplace**: View available renewable energy credits
2. **Purchase Credits**: Buy verified green energy certificates
3. **Retirement**: Retire credits for compliance or carbon offset
4. **Portfolio Management**: Track purchased and retired credits

### For DAO Members
1. **Proposal Creation**: Submit governance proposals
2. **Voting Rights**: Participate in community decisions
3. **Treasury Management**: Oversee DAO funds and operations
4. **System Upgrades**: Approve contract improvements

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks smart contract development tool
- [Node.js](https://nodejs.org/) v16+ - JavaScript runtime
- [Git](https://git-scm.com/) - Version control

### Installation
```bash
# Clone the repository
git clone https://github.com/macbookprom1/greenbit-dao.git
cd greenbit-dao

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Development Workflow

#### Contract Development
```bash
# Create new contract
clarinet contract new <contract-name>

# Check syntax
clarinet check

# Run console
clarinet console
```

#### Testing
```bash
# Run all tests
npm test

# Run specific test file
npx vitest tests/greenbit-dao.test.ts
```

## Token Economics

### Credit Issuance Formula
```
Credits Issued = (Energy Generated in kWh) × (Verification Factor) × (Energy Type Multiplier)
```

- **Solar Energy**: 1.0x multiplier
- **Wind Energy**: 1.1x multiplier (incentive for wind adoption)
- **Verification Factor**: 0.9-1.0 based on oracle confidence

### Governance Token Distribution
- **Energy Producers**: 70% - Earned through verified contributions
- **DAO Treasury**: 20% - For operations and incentives
- **Community Rewards**: 10% - Governance participation incentives

## Roadmap

### Phase 1: MVP (Current)
- [x] Basic DAO governance structure
- [x] Simple token minting mechanism
- [x] Member registration system
- [x] Basic marketplace functionality

### Phase 2: Enhanced Features
- [ ] Oracle integration for energy verification
- [ ] Advanced voting mechanisms (quadratic voting)
- [ ] Mobile app for energy producers
- [ ] Integration with major renewable energy platforms

### Phase 3: Ecosystem Growth
- [ ] Cross-chain compatibility
- [ ] Institutional partnerships
- [ ] Carbon credit integration
- [ ] DeFi yield farming opportunities

## Security Considerations

- **Access Controls**: Role-based permissions for critical functions
- **Input Validation**: Comprehensive parameter checking
- **Reentrancy Protection**: Safe token transfer mechanisms
- **Oracle Security**: Verified energy data sources only
- **Governance Safeguards**: Time-locked critical changes

## Contributing

We welcome contributions from the community! Please read our [Contributing Guidelines](CONTRIBUTING.md) and submit pull requests for review.

### Development Guidelines
1. Follow Clarity best practices
2. Write comprehensive tests
3. Document all public functions
4. Ensure backwards compatibility
5. Update documentation for changes

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Contact

- **Project Lead**: macbookprom1
- **Email**: Philipamos29@outlook.com
- **GitHub**: https://github.com/macbookprom1/greenbit-dao

---

**Building a sustainable future through blockchain technology** 🌍💚

*Greenbit DAO - Where renewable energy meets decentralized governance*
