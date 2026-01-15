## Overview

BadgeDAO is a decentralized credentialing platform that automatically issues verifiable badges for completed courses. Built on the Stacks blockchain using Clarity smart contracts, it enables organizations to create courses, verify learner completions, and issue immutable credentials on-chain.

## Features

- **Course Management**: Create and manage educational courses with metadata
- **Automated Badge Issuance**: Auto-issue badges upon verified course completion
- **Verifiable Credentials**: On-chain verification of learner achievements
- **Role-Based Access**: Admin controls for course creation and badge issuance
- **Immutable Records**: Permanent, tamper-proof credential history
- **Badge Metadata**: Rich badge information including course details, timestamps, and verification status

## Smart Contract Architecture

The BadgeDAO contract implements:

1. **Course Registry**: Store and manage course information
2. **Badge System**: Issue and track learner credentials
3. **Verification Logic**: Validate course completion and badge authenticity
4. **Admin Controls**: Manage authorized course creators and verifiers
5. **Query Functions**: Retrieve badge and course information

## Key Functions

### Administrative
- `initialize`: Set up contract owner
- `add-admin`: Grant admin privileges
- `remove-admin`: Revoke admin privileges

### Course Management
- `create-course`: Register new courses
- `update-course-status`: Enable/disable courses
- `get-course`: Retrieve course details

### Badge Operations
- `issue-badge`: Award badges to learners
- `revoke-badge`: Remove invalid credentials
- `verify-badge`: Check badge authenticity
- `get-badge`: Retrieve badge information

### Queries
- `get-learner-badges`: View all badges for a user
- `get-course-badge-count`: Count badges issued per course
- `has-badge`: Check if learner has specific course badge

## Data Structures

### Course
- Course ID (uint)
- Title (string-utf8)
- Description (string-utf8)
- Creator (principal)
- Creation timestamp
- Status (active/inactive)
- Total completions

### Badge
- Badge ID (uint)
- Owner (principal)
- Course ID
- Issue timestamp
- Verification status
- Issuer (admin principal)

## Setup

```bash
# Clone and navigate to project
cd badgedao

# Check contract syntax
clarinet check

# Run tests
npm test

# Deploy to devnet
clarinet integrate
```

## Usage Example

```clarity
;; Admin creates a course
(contract-call? .badgedao create-course 
  u1 
  "Blockchain Fundamentals" 
  "Introduction to blockchain technology and smart contracts")

;; Admin issues badge to learner
(contract-call? .badgedao issue-badge 
  'ST1LEARNER-ADDRESS
  u1)

;; Verify badge
(contract-call? .badgedao verify-badge u1)
```

## Security Considerations

- Only admins can create courses and issue badges
- Badge revocation requires admin privileges
- All operations are logged on-chain for transparency
- Immutable badge history ensures credential integrity

## Development

Built with:
- Clarity Language
- Clarinet Development Tool
- Stacks Blockchain

## License

MIT

## Contributing

Contributions welcome! Please ensure all tests pass before submitting PRs.
