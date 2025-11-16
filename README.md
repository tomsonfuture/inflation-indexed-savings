
A blockchain-based savings mechanism that automatically adjusts account values based on Consumer Price Index (CPI) data to protect purchasing power against inflation.

## Overview

This smart contract provides a savings product where deposited funds are continuously adjusted according to inflation rates. Users can deposit STX tokens into savings accounts that maintain their real value over time through automated CPI-based adjustments.

## Core Features

### Deposit Management
- Open savings accounts with minimum deposit requirements
- Add funds to existing accounts at any time
- Track principal amounts and inflation-adjusted balances

### Inflation Adjustment System
- CPI oracle updates managed by authorized administrators
- Automatic balance recalculation based on inflation rates
- Historical CPI data storage for transparency
- Monthly adjustment periods with precise timestamp tracking

### Withdrawal Operations
- Full or partial withdrawals from adjusted balances
- Minimum balance enforcement
- Withdrawal fee structure
- Account closure with automatic cleanup

### Administrative Controls
- Multi-administrator support
- CPI data updates with validation
- Fee configuration management
- Emergency pause functionality

## Contract Architecture

### Data Structures

**Savings Account**
- Principal deposited amount
- Last adjustment timestamp
- CPI index at last adjustment
- Total accumulated interest
- Account status flags

**CPI Records**
- Monthly inflation rate percentage
- Timestamp of update
- Cumulative index value
- Data source validation

**System Configuration**
- Minimum deposit thresholds
- Withdrawal fee percentages
- Maximum adjustment rates
- Administrative addresses

## Key Functions

### User Functions
- `deposit-funds`: Create or add to savings account
- `withdraw-funds`: Remove adjusted balance from account
- `get-adjusted-balance`: View current inflation-adjusted value
- `calculate-real-value`: Compute purchasing power equivalent

### Administrative Functions
- `update-cpi-data`: Submit new inflation measurements
- `set-minimum-deposit`: Adjust entry requirements
- `update-withdrawal-fee`: Modify fee structure
- `pause-contract`: Emergency stop mechanism

### Read-Only Functions
- `get-account-details`: Full account information
- `get-current-cpi`: Latest inflation index
- `calculate-inflation-adjustment`: Projected balance changes
- `get-historical-cpi`: Past inflation data retrieval

## Security Measures

- Principal protection through minimum balance requirements
- Rate limiting on CPI updates to prevent manipulation
- Administrator authorization checks
- Overflow protection in balance calculations
- Account ownership verification

## Usage Workflow

1. **Account Creation**: Users deposit minimum required STX to open account
2. **Inflation Updates**: Administrators regularly update CPI data from trusted sources
3. **Balance Adjustment**: Contract automatically recalculates account values based on new CPI
4. **Withdrawals**: Users can withdraw adjusted balances maintaining purchasing power
5. **Monitoring**: Track real value preservation through read-only functions

## Economic Model

The contract uses a CPI-based multiplier system where:
- Base CPI index starts at 1000000 (representing 100.0000%)
- Each CPI update includes rate change in basis points
- Balances multiply by cumulative inflation factor
- Fees are calculated on nominal withdrawal amounts

## Technical Specifications

- **Language**: Clarity
- **Token Standard**: STX native token
- **Precision**: 6 decimal places for CPI calculations
- **Update Frequency**: Monthly CPI adjustments
- **Fee Range**: 0-5% withdrawal fees

## Development

Built with Clarinet CLI for Stacks blockchain development.

### Commands
```bash
clarinet check          # Validate contract syntax
clarinet test          # Run test suite
clarinet console       # Interactive REPL
```

## Limitations

- Relies on honest CPI oracle data
- No cross-contract integrations
- Single token support (STX only)
- Centralized CPI updates

## Future Enhancements

- Decentralized oracle integration
- Multi-token support
- Yield generation on deposits
- Insurance mechanisms for CPI data integrity
