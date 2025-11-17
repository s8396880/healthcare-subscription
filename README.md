
A blockchain-based community healthcare subscription system that allows members to pay small monthly fees for prepaid clinic services. This smart contract manages member subscriptions, payment processing, service claims, and clinic provider relationships in a transparent and automated manner.

## Overview

This smart contract enables a tokenized healthcare subscription model where:

- **Members** subscribe by paying monthly fees in STX tokens
- **Clinic Providers** register to offer prepaid services to subscribers
- **Services** are claimed and tracked on-chain for transparency
- **Treasury** manages the pooled subscription funds
- **Automatic renewals** and expiration handling

## Core Features

### Member Management
- Register new members with subscription plans
- Multiple tier options (basic, standard, premium)
- Automatic subscription status tracking
- Renewal and cancellation functionality

### Payment Processing
- Monthly subscription fee collection
- Automated payment distribution to providers
- Refund mechanisms for unused subscriptions
- Treasury balance management

### Service Claims
- Members claim prepaid services from registered clinics
- Track service usage and limits per subscription tier
- Prevent over-utilization beyond plan limits
- Historical claim records

### Provider Network
- Clinic registration and verification
- Provider fee collection from claims
- Service capacity management
- Rating and reputation tracking

## Subscription Tiers

1. **Basic Plan** - 10 STX/month
   - 2 clinic visits per month
   - Basic consultations only

2. **Standard Plan** - 25 STX/month
   - 5 clinic visits per month
   - Consultations and lab tests

3. **Premium Plan** - 50 STX/month
   - Unlimited clinic visits
   - Full service access including specialists

## Technical Details

- Built with Clarity smart contract language
- Compatible with Stacks blockchain
- No external dependencies or cross-contract calls
- Pure on-chain logic for transparency

## Project Structure

```
healthcare-subscription/
├── contracts/
│   └── healthcare-subscription.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
cd healthcare-subscription
npm install
```

### Testing

```bash
clarinet check
clarinet test
```

## Usage Examples

### For Members
1. Register with chosen subscription tier
2. Pay monthly subscription fee
3. Claim services at registered clinics
4. Renew or cancel subscription

### For Providers
1. Register clinic with service offerings
2. Accept member service claims
3. Receive payments from treasury
4. Update service availability

## Security Considerations

- Only contract owner can register providers
- Members can only claim services within their tier limits
- Payments are locked during claim processing
- Automatic expiration prevents stale subscriptions

## Future Enhancements

- Multi-token payment support
- Family plan subscriptions
- Emergency service priority
- Provider reward mechanisms
- Geographic service zones

## License

MIT License

## Contact

For questions and support, please open an issue in the repository.
