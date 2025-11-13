# EV Smart Charging Performance Payments

## Overview

Pay drivers for demand response and low-carbon charging windows. This smart contract system incentivizes EV drivers to charge their vehicles during optimal times based on grid carbon intensity and demand response events.

## Description

The EV Smart Charging Performance Payments system is a blockchain-based solution that rewards electric vehicle owners for participating in grid-friendly charging behaviors. By aligning charging patterns with renewable energy availability and grid needs, this system helps reduce carbon emissions and stabilize the electrical grid.

## System Components

### 1. Grid Intensity Oracle
Provides real-time carbon intensity data (CI/kWh) from marginal emissions models by region and time. This contract serves as the foundation for calculating environmental impact and determining optimal charging windows.

**Key Features:**
- Regional carbon intensity tracking
- Time-based emissions data
- Marginal emissions modeling
- Data validation and updates

### 2. Flex Event Tracker
Manages demand response program enrollments, opt-ins, and tracks verified kilowatt (kW) reductions during grid events. This contract coordinates participation in demand response programs.

**Key Features:**
- Driver enrollment management
- Event opt-in tracking
- Verified kW shed calculation
- Performance metrics per event
- Participation history

### 3. Incentive Payouts
Calculates and distributes dynamic payments ($/kWh) for energy shifted to low-carbon periods, with bonus rewards for charging during coincident peak reduction events.

**Key Features:**
- Dynamic rate calculation
- Bonus multipliers for peak events
- Automated payout processing
- Performance-based rewards
- Transparent incentive structure

## How It Works

1. **Registration**: EV drivers register with the system and opt into demand response programs
2. **Monitoring**: The Grid Intensity Oracle continuously updates carbon intensity data
3. **Events**: Flex events are announced when grid conditions require demand response
4. **Participation**: Drivers shift charging to low-carbon windows or reduce consumption during peak events
5. **Verification**: The system verifies actual kW shed and charging behavior
6. **Rewards**: Incentive payouts are calculated and distributed based on performance

## Benefits

- **Environmental**: Reduces carbon emissions by aligning EV charging with renewable energy availability
- **Economic**: Provides financial incentives for flexible charging behavior
- **Grid Stability**: Helps balance electricity demand and reduces strain during peak periods
- **Transparency**: Blockchain-based tracking ensures verifiable and auditable performance metrics

## Smart Contract Architecture

This project uses Clarity smart contracts on the Stacks blockchain, ensuring:
- Transparent and immutable transaction records
- Automated incentive calculations
- Verifiable performance metrics
- Decentralized governance potential

## Getting Started

### Prerequisites
- Clarinet CLI
- Node.js and npm
- Stacks wallet

### Installation

```bash
# Clone the repository
git clone https://github.com/tvtf620-art/EV-Smart-Charging-Performance-Payments.git

# Navigate to project directory
cd EV-Smart-Charging-Performance-Payments

# Install dependencies
npm install

# Check contract syntax
clarinet check
```

### Testing

```bash
# Run all tests
npm test

# Run specific contract tests
clarinet test
```

## Contract Deployment

Contracts can be deployed to Stacks testnet or mainnet using Clarinet:

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Usage Examples

### For EV Drivers
1. Register your vehicle and wallet address
2. Opt into flex events in your region
3. Charge during recommended low-carbon windows
4. Receive automated payouts based on performance

### For Grid Operators
1. Submit carbon intensity data through the oracle
2. Announce flex events when demand response is needed
3. Monitor participation and kW shed metrics
4. Validate performance for accurate payouts

## Development

### Project Structure
```
├── contracts/
│   ├── grid-intensity-oracle.clar
│   ├── flex-event-tracker.clar
│   └── incentive-payouts.clar
├── tests/
├── settings/
├── Clarinet.toml
└── package.json
```

### Adding New Features
1. Create a new branch for your feature
2. Implement changes in the relevant contract
3. Add comprehensive tests
4. Run `clarinet check` to validate syntax
5. Submit a pull request

## Security Considerations

- All payout calculations are transparent and verifiable on-chain
- Oracle data includes validation mechanisms
- Access controls prevent unauthorized modifications
- Regular security audits recommended before mainnet deployment

## Roadmap

- [ ] Phase 1: Core contract deployment and testing
- [ ] Phase 2: Integration with charging station APIs
- [ ] Phase 3: Mobile app for driver interface
- [ ] Phase 4: Multi-region expansion
- [ ] Phase 5: Advanced analytics and reporting

## Contributing

Contributions are welcome! Please follow these steps:
1. Fork the repository
2. Create a feature branch
3. Make your changes with tests
4. Ensure all tests pass
5. Submit a pull request

## License

MIT License - See LICENSE file for details

## Contact

For questions, suggestions, or support:
- GitHub: [@tvtf620-art](https://github.com/tvtf620-art)
- Email: tvtf620@gmail.com

## Acknowledgments

- Stacks Foundation for blockchain infrastructure
- Grid operators and utilities providing emissions data
- EV charging networks enabling smart charging integration
- Open source community contributors

---

**Note**: This is a development project. Always test thoroughly before deploying to production environments.
