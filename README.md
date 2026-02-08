A blockchain-based solution for managing city parking permits, renewals, and space ownership using Clarity smart contracts on the Stacks blockchain.

## Overview

This system provides a decentralized platform for city parking permit management, enabling transparent ownership tracking, automated renewals, and flexible permit transfers. Citizens can purchase parking permits backed by cryptocurrency, renew them before expiration, and transfer ownership when needed.

## Features

- **Permit Registration**: Register new parking permits with specific zones, durations, and vehicle information
- **Ownership Tracking**: Transparent blockchain-based ownership records for all permits
- **Renewal Management**: Extend permit validity periods with automated expiration tracking
- **Transfer Capability**: Transfer permits between wallet addresses
- **Zone Management**: Administrative controls for creating and managing parking zones
- **Rate Configuration**: Flexible pricing structures per zone and duration
- **Revocation System**: Administrative ability to revoke permits when necessary
- **Query Functions**: Comprehensive read-only functions for permit and zone information

## Technical Architecture

### Smart Contract Components

- **Permit Storage**: Maps storing permit details including owner, zone, vehicle, and validity
- **Zone Management**: Configuration system for parking zones with pricing and restrictions
- **Administrative Controls**: Contract owner functions for system governance
- **Financial Tracking**: Revenue collection and distribution mechanisms

### Data Structures

- Permits contain: ID, owner, zone, vehicle identifier, start/end dates, status
- Zones contain: ID, name, hourly rate, capacity, active status
- Administrative records: contract owner, total permits issued, revenue collected

## Setup Instructions

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for deployment

### Installation

```bash
# Navigate to project directory
cd parking-permit-system

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Usage

### For Citizens

1. **Purchase Permit**: Call `register-permit` with zone ID, vehicle ID, and duration
2. **Renew Permit**: Use `renew-permit` before expiration with additional payment
3. **Transfer Permit**: Execute `transfer-permit` to move ownership to another address
4. **Check Status**: Query `get-permit-details` to view permit information

### For Administrators

1. **Create Zone**: Initialize new parking zones with `create-zone`
2. **Update Rates**: Modify pricing using `update-zone-rate`
3. **Revoke Permits**: Remove invalid permits with `revoke-permit`
4. **Manage Capacity**: Adjust zone capacities as needed

## Contract Functions

### Public Functions

- `register-permit(zone-id, vehicle-id, duration-hours)`
- `renew-permit(permit-id, additional-hours)`
- `transfer-permit(permit-id, new-owner)`
- `create-zone(zone-name, hourly-rate, capacity)`
- `update-zone-rate(zone-id, new-rate)`
- `revoke-permit(permit-id)`

### Read-Only Functions

- `get-permit-details(permit-id)`
- `get-zone-info(zone-id)`
- `get-active-permits-count(zone-id)`
- `get-owner-permits(address)`
- `is-permit-valid(permit-id)`

## Security Considerations

- Only contract deployer can create zones and revoke permits
- Permit transfers require current owner authorization
- Payment validation ensures correct amounts for registrations and renewals
- Expiration checks prevent usage of invalid permits

## Development

Built with Clarinet for Clarity smart contract development on Stacks blockchain.

## License

MIT License
