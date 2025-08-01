# Agricultural Commodity Trading and Price Stabilization System

A comprehensive blockchain-based system for agricultural commodity trading, farmer protection, and market stabilization built on the Stacks blockchain using Clarity smart contracts.

## System Overview

This system consists of five interconnected smart contracts that work together to create a fair, transparent, and automated agricultural trading ecosystem:

### 1. Crop Futures Contract (`crop-futures.clar`)
- Automates agricultural commodity trades based on predetermined market conditions
- Manages futures contracts with automatic execution
- Handles collateral requirements and margin calls
- Supports multiple commodity types (wheat, corn, soybeans, rice, etc.)

### 2. Farmer Payment Guarantee Contract (`farmer-guarantee.clar`)
- Ensures farmers receive agreed-upon payments regardless of buyer financial status
- Creates escrow mechanisms for secure transactions
- Provides payment insurance through pooled funds
- Handles dispute resolution and emergency payments

### 3. Quality Certification Tracking Contract (`quality-certification.clar`)
- Verifies and tracks organic, fair trade, and sustainable farming certifications
- Maintains immutable certification records
- Manages certification authority permissions
- Provides certification verification for buyers

### 4. Weather-Based Crop Insurance Contract (`weather-insurance.clar`)
- Automatically pays farmers for weather-related crop losses
- Integrates with satellite data feeds (simulated via oracle inputs)
- Calculates payouts based on weather conditions and crop types
- Manages insurance pools and premium collections

### 5. Global Food Price Monitoring Contract (`price-monitoring.clar`)
- Tracks commodity prices to prevent market manipulation
- Maintains historical price data
- Implements price volatility alerts
- Provides fair pricing references for contracts

## Key Features

- **Automated Execution**: Smart contracts automatically execute based on predefined conditions
- **Farmer Protection**: Multiple layers of protection ensure farmers receive fair compensation
- **Transparency**: All transactions and certifications are recorded on-chain
- **Market Stability**: Price monitoring and automated mechanisms prevent manipulation
- **Insurance Coverage**: Weather-based insurance protects against natural disasters
- **Quality Assurance**: Certification tracking ensures product quality and standards

## Contract Architecture

Each contract is designed to be independent while supporting the overall ecosystem:

- **Data Integrity**: All contracts maintain their own state and validation
- **Security**: Comprehensive error handling and access controls
- **Scalability**: Efficient data structures and minimal cross-contract dependencies
- **Upgradability**: Admin functions for system maintenance and updates

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm for testing
- Basic understanding of Clarity smart contracts

### Installation
\`\`\`bash
git clone <repository-url>
cd agricultural-trading-system
npm install
clarinet check
\`\`\`

### Testing
\`\`\`bash
npm test
\`\`\`

### Deployment
\`\`\`bash
clarinet deploy --testnet
\`\`\`

## Usage Examples

### Creating a Futures Contract
\`\`\`clarity
(contract-call? .crop-futures create-futures-contract
"wheat"
u1000
u50000
u1640995200)
\`\`\`

### Registering for Payment Guarantee
\`\`\`clarity
(contract-call? .farmer-guarantee register-farmer
"John's Farm"
"wheat,corn")
\`\`\`

### Adding Quality Certification
\`\`\`clarity
(contract-call? .quality-certification add-certification
'SP1FARMER123
"organic"
u1672531200
u1704067200)
\`\`\`

## Security Considerations

- All contracts implement proper access controls
- Input validation prevents malicious data entry
- Emergency pause mechanisms for critical situations
- Multi-signature requirements for administrative functions

## Contributing

Please read our contributing guidelines and submit pull requests for any improvements.

## License

This project is licensed under the MIT License - see the LICENSE file for details.
