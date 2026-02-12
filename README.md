# Refactor-Procrastination-Tracker

A Clarity smart contract system that documents your urge to rewrite working code in new frameworks instead of shipping features.

## Overview

The Refactor-Procrastination-Tracker is a blockchain-based system designed to track and measure developer procrastination patterns, specifically focusing on premature optimization and framework migration fatigue. This project provides transparency and accountability for development teams struggling with the constant temptation to refactor instead of delivering value.

## Purpose

This smart contract system addresses two critical developer productivity metrics:

1. **Premature Optimization Guilt Meter** - Measures time spent bikeshedding folder structure versus solving actual user problems
2. **Migration Fatigue Coefficient** - Tracks JavaScript framework rewrites across the endless cycle: jQuery → Angular → React → Vue → Svelte → ...

## Features

### Premature Optimization Guilt Meter Contract

- Track time spent on non-productive refactoring activities
- Record bikeshedding sessions with timestamps and descriptions
- Calculate guilt coefficients based on time wasted vs. user value delivered
- Generate reports on optimization patterns
- Set thresholds for acceptable optimization time
- Lock mechanisms to prevent excessive refactoring

### Migration Fatigue Coefficient Contract

- Log framework migration attempts and completions
- Track the full lifecycle of framework adoption and abandonment
- Calculate fatigue scores based on migration frequency
- Record reasons for each migration
- Monitor team burnout indicators
- Provide historical data on framework trends

## Smart Contract Architecture

The system consists of two independent Clarity smart contracts:

1. `premature-optimization-guilt-meter.clar` - Handles optimization tracking and guilt calculation
2. `migration-fatigue-coefficient.clar` - Manages framework migration history and fatigue metrics

Both contracts operate independently without cross-contract calls or trait dependencies, ensuring maximum simplicity and reliability.

## Technical Stack

- **Language**: Clarity (Smart Contract Language for Stacks Blockchain)
- **Development Tool**: Clarinet
- **Blockchain**: Stacks
- **Testing Framework**: Vitest

## Installation

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet/getting-started) installed
- Node.js (for testing)
- Git

### Setup

```bash
# Clone the repository
git clone <repository-url>
cd Refactor-Procrastination-Tracker

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Contract Usage

### Premature Optimization Guilt Meter

```clarity
;; Record a bikeshedding session
(contract-call? .premature-optimization-guilt-meter record-optimization-session 
  "Spent 4 hours debating tabs vs spaces" 
  u240)

;; Get guilt coefficient
(contract-call? .premature-optimization-guilt-meter get-guilt-coefficient tx-sender)

;; Generate optimization report
(contract-call? .premature-optimization-guilt-meter generate-report tx-sender)
```

### Migration Fatigue Coefficient

```clarity
;; Log framework migration
(contract-call? .migration-fatigue-coefficient log-migration 
  "React" 
  "Svelte" 
  "Better DX and smaller bundle size")

;; Calculate fatigue score
(contract-call? .migration-fatigue-coefficient calculate-fatigue-score tx-sender)

;; Get migration history
(contract-call? .migration-fatigue-coefficient get-migration-history tx-sender)
```

## Data Models

### Optimization Session
- Session ID
- Developer address
- Description
- Time spent (minutes)
- Timestamp
- User value delivered (boolean)

### Migration Record
- Migration ID
- Developer address
- From framework
- To framework
- Reason
- Completion status
- Timestamp

## Development Workflow

1. **Main Branch**: Contains project initialization files and documentation
2. **Development Branch**: Contains all contract implementations and tests
3. **Pull Requests**: All contract changes must go through PR review process

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch from `development`
3. Write tests for new functionality
4. Ensure `clarinet check` passes
5. Submit a pull request with detailed description

## Testing

```bash
# Check contract syntax
clarinet check

# Run unit tests
npm test

# Run specific test file
npm test -- premature-optimization-guilt-meter.test.ts
```

## License

MIT License - See LICENSE file for details

## Acknowledgments

Built with Clarity and Clarinet on the Stacks blockchain.

## Contact

For questions or support, please open an issue in the repository.

---

**Warning**: This project is for educational and tracking purposes. Use responsibly and remember: shipping features > endless refactoring.
