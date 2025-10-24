# Peer-to-Peer Lending Platform

A decentralised lending marketplace built on the Stacks blockchain that matches borrowers with individual or institutional lenders based on risk and return preferences.

## Overview

This platform revolutionizes traditional lending by creating a trustless, transparent marketplace where borrowers and lenders can interact directly without intermediaries. The system leverages blockchain technology to ensure security, transparency, and fair terms for all participants.

## Key Features

### For Borrowers
- **Flexible Loan Terms**: Customize principal amounts, interest rates, repayment schedules, and term lengths
- **Privacy Protection**: Zero-knowledge proofs ensure borrower privacy while maintaining transparency
- **Multiple Loan Types**: Support for personal loans, business financing, and student loans
- **Collateral Management**: Secure collateral deposits with real-time valuation and liquidation protection
- **Prepayment Options**: Pay off loans early with transparent interest recalculation

### For Lenders
- **Risk-Based Returns**: Match investments with risk appetite through comprehensive credit scoring
- **Portfolio Diversification**: Participate in shared liquidity pools to spread risk across multiple loans
- **Default Protection**: Insurance pools funded by protocol fees protect against borrower defaults
- **Secondary Market**: Trade loan positions for liquidity and portfolio rebalancing
- **Analytics Dashboard**: Real-time portfolio performance tracking and risk exposure analysis

## Smart Contracts

### 1. Loan Originator Contract (`loan-originator.clar`)

Handles the complete loan lifecycle from origination to closure:

- **Loan Creation**: Establishes agreements with customizable parameters
- **Collateral Management**: Tracks deposits, valuations, and triggers margin calls
- **Repayment Tracking**: Monitors payment progress, balances, and accrued interest
- **Loan Modifications**: Enables term extensions and rate adjustments by mutual agreement
- **Payment Processing**: Handles regular payments, prepayments, grace periods, and late fees

### 2. Credit Scorer Contract (`credit-scorer.clar`)

Evaluates creditworthiness and manages risk across the platform:

- **Credit Assessment**: Analyzes on-chain history, DeFi interactions, and opt-in off-chain data
- **Risk Ratings**: Assigns AAA to high-risk ratings with corresponding interest rate recommendations
- **Performance Monitoring**: Adjusts borrower profiles based on payment behavior
- **Liquidity Pool Management**: Coordinates multi-lender funding for risk diversification
- **Insurance Administration**: Manages pools protecting lenders from defaults
- **Liquidation Triggers**: Initiates collateral liquidation for insolvent loans
- **Analytics**: Provides comprehensive portfolio and risk exposure reports

## Architecture

The platform operates through two main smart contracts that work together:

1. **Loan Originator** focuses on individual loan management and borrower interactions
2. **Credit Scorer** provides risk assessment and portfolio-level oversight

This separation ensures modularity, security, and specialized functionality for each aspect of the lending process.

## Credit Scoring System

The platform uses a comprehensive scoring algorithm that evaluates:

- Transaction history and wallet age
- DeFi protocol participation and behavior
- Loan repayment history (on and off-chain)
- Collateralization ratios
- Optional: Employment verification and bank statements (with user consent)

Risk ratings range from AAA (lowest risk) to high-risk, with corresponding interest rate bands ensuring fair pricing.

## Collateral and Risk Management

### Collateral Requirements
- Dynamic collateralization ratios based on asset volatility
- Real-time oracle price feeds for accurate valuations
- Automated margin calls when collateral value drops
- Multi-asset collateral support

### Insurance Mechanism
- Protocol fees fund shared insurance pools
- Coverage limits protect lenders up to specified amounts
- Risk-adjusted premiums based on borrower credit ratings
- Transparent claim processes for defaulted loans

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd peer-to-peer-lending

# Install dependencies
npm install

# Run tests
clarinet test

# Check contract syntax
clarinet check
```

### Development

```bash
# Create new contract
clarinet contract new <contract-name>

# Run local devnet
clarinet integrate

# Deploy to testnet
clarinet deploy --testnet
```

## Testing

The project includes comprehensive test suites for both contracts:

```bash
# Run all tests
npm test

# Run specific contract tests
clarinet test tests/loan-originator.test.ts
clarinet test tests/credit-scorer.test.ts
```

## Security Considerations

- All contracts undergo rigorous security audits
- Time-locked admin functions prevent rapid malicious changes
- Multi-signature requirements for critical operations
- Emergency pause mechanisms for incident response
- Regular third-party security reviews

## Roadmap

- **Phase 1**: Core lending and credit scoring functionality
- **Phase 2**: Secondary market for loan trading
- **Phase 3**: Advanced analytics and risk models
- **Phase 4**: Cross-chain collateral support
- **Phase 5**: Institutional lending partnerships

## Contributing

Contributions are welcome! Please read our contributing guidelines and submit pull requests for any enhancements.

## License

This project is licensed under the MIT License.

## Support

For questions and support:
- Documentation: [Link to docs]
- Community: [Link to Discord/Forum]
- Issues: [Link to GitHub issues]

## Disclaimer

This platform is experimental technology. Users should understand the risks involved in decentralized lending, including smart contract vulnerabilities, market volatility, and potential loss of funds. Always conduct your own research and never invest more than you can afford to lose.
