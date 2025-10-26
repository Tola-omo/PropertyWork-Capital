# PropertyWorkCapital Smart Contract

A comprehensive smart contract built on the Stacks blockchain for property management service providers to tokenize and manage maintenance invoices using Clarity.

## Overview

PropertyWorkCapital enables property management companies to create, track, and settle maintenance invoices on-chain. The platform provides a complete workflow from invoice creation to payment, including approval mechanisms, dispute resolution, and performance tracking.

## Features

### Core Functionality

**Invoice Management**
- Create detailed maintenance invoices with property ID, amount, description, and category
- Multi-status workflow: Pending, Approved, Rejected, Paid, Cancelled
- Automatic invoice tracking per property
- Comprehensive timestamp tracking for all state changes

**Service Provider System**
- Registration with company details
- Performance ratings (0-100 scale)
- Statistics tracking (total invoices, total earnings)
- Provider activation/deactivation controls

**Property Owner Integration**
- Automatic registration on first invoice
- Invoice approval workflow
- Payment processing with STX transfers
- Complete payment history tracking

**Dispute Resolution**
- Both parties can file disputes with reasons
- Admin-mediated dispute resolution
- Complete dispute history and resolution tracking

**Platform Economics**
- Configurable platform fees (default 2.5%)
- Automatic fee collection on payments
- Fee cap at 10% maximum
- Complete platform revenue tracking

### Advanced Features

**Statistics and Analytics**
- Provider performance metrics
- Property owner payment history
- Per-property invoice tracking
- Platform-wide fee collection data

**Access Control**
- Role-based permissions (Contract Owner, Service Provider, Property Owner)
- Multi-level authorization checks
- Secure payment flows

## Smart Contract Architecture

### Data Structures

**Invoices**
```clarity
{
  property-id: string-ascii 50
  service-provider: principal
  property-owner: principal
  amount: uint
  description: string-ascii 256
  category: string-ascii 50
  created-at: uint
  status: uint
  approved-at: optional uint
  paid-at: optional uint
  cancelled-at: optional uint
  payment-tx: optional buff 32
}
```

**Service Providers**
```clarity
{
  registered: bool
  company-name: string-ascii 100
  registration-date: uint
  total-invoices: uint
  total-earned: uint
  rating: uint
}
```

**Property Owners**
```clarity
{
  total-invoices: uint
  total-paid: uint
  registration-date: uint
}
```

### Invoice Status Flow

1. **Pending** - Initial state when invoice is created
2. **Approved** - Property owner approves the invoice
3. **Paid** - Payment successfully processed
4. **Rejected** - Property owner rejects the invoice
5. **Cancelled** - Service provider cancels pending invoice

## Installation and Deployment

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for deployment
- Node.js and npm (for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd PropertyWork-Capital
```

2. Check contract syntax:
```bash
clarinet check
```

3. Run tests:
```bash
clarinet test
```

4. Deploy to testnet:
```bash
clarinet deploy --testnet
```

## Usage Guide

### For Contract Owners

**Register a Service Provider**
```clarity
(contract-call? .PropertyWork-Capital register-service-provider 
  'ST1PROVIDER... 
  "ABC Property Services")
```

**Update Platform Fee**
```clarity
(contract-call? .PropertyWork-Capital update-platform-fee u300) ;; 3%
```

**Resolve Dispute**
```clarity
(contract-call? .PropertyWork-Capital resolve-dispute 
  u1 
  "Invoice approved after verification")
```

**Update Provider Rating**
```clarity
(contract-call? .PropertyWork-Capital update-provider-rating 
  'ST1PROVIDER... 
  u95)
```

### For Service Providers

**Create Invoice**
```clarity
(contract-call? .PropertyWork-Capital create-invoice
  "PROP-123"
  'ST1OWNER...
  u1000000 ;; 1 STX in microSTX
  "Kitchen sink repair and replacement"
  "Plumbing")
```

**Cancel Pending Invoice**
```clarity
(contract-call? .PropertyWork-Capital cancel-invoice u1)
```

**File Dispute**
```clarity
(contract-call? .PropertyWork-Capital file-dispute 
  u1 
  "Work completed as specified")
```

### For Property Owners

**Approve Invoice**
```clarity
(contract-call? .PropertyWork-Capital approve-invoice u1)
```

**Reject Invoice**
```clarity
(contract-call? .PropertyWork-Capital reject-invoice 
  u1 
  "Work not completed to specification")
```

**Pay Invoice**
```clarity
(contract-call? .PropertyWork-Capital pay-invoice u1)
```

## Read-Only Functions

### Query Invoice Information

```clarity
;; Get specific invoice
(contract-call? .PropertyWork-Capital get-invoice u1)

;; Get invoice count
(contract-call? .PropertyWork-Capital get-invoice-count)

;; Get property invoice count
(contract-call? .PropertyWork-Capital get-property-invoice-count "PROP-123")

;; Get invoice dispute
(contract-call? .PropertyWork-Capital get-invoice-dispute u1)
```

### Query Provider/Owner Information

```clarity
;; Get service provider info
(contract-call? .PropertyWork-Capital get-service-provider-info 'ST1PROVIDER...)

;; Check if registered provider
(contract-call? .PropertyWork-Capital is-service-provider 'ST1PROVIDER...)

;; Get property owner info
(contract-call? .PropertyWork-Capital get-property-owner-info 'ST1OWNER...)
```

### Query Platform Information

```clarity
;; Get platform fee percentage
(contract-call? .PropertyWork-Capital get-platform-fee-percentage)

;; Get total platform fees collected
(contract-call? .PropertyWork-Capital get-total-platform-fees)

;; Calculate fee for amount
(contract-call? .PropertyWork-Capital calculate-platform-fee u1000000)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-found | Requested resource not found |
| u102 | err-unauthorized | Caller not authorized for operation |
| u103 | err-already-paid | Invoice already paid |
| u104 | err-invalid-amount | Amount is invalid or out of range |
| u105 | err-already-approved | Invoice already approved |
| u106 | err-not-approved | Invoice not yet approved |
| u107 | err-already-rejected | Invoice already rejected |
| u108 | err-cannot-cancel | Cannot cancel invoice in current state |
| u109 | err-invalid-status | Invalid status for operation |
| u110 | err-provider-exists | Provider already registered |
| u111 | err-provider-not-found | Provider not found |

## Security Considerations

**Access Control**
- All sensitive operations include authorization checks
- Role-based permissions enforced at contract level
- Only contract owner can register/deactivate providers

**Payment Safety**
- Invoices must be approved before payment
- Prevents double payment through status checks
- Platform fees automatically deducted and transferred

**Data Integrity**
- Immutable audit trail for all invoice state changes
- Timestamp tracking for all critical operations
- Dispute records permanently stored

## Fee Structure

**Default Platform Fee**: 2.5% (250 basis points)

**Fee Calculation**:
```
Platform Fee = (Invoice Amount × Fee Percentage) / 10000
Provider Receives = Invoice Amount - Platform Fee
```

**Example**:
- Invoice Amount: 100 STX
- Platform Fee (2.5%): 2.5 STX
- Provider Receives: 97.5 STX

## Testing

The contract includes comprehensive test coverage for:

- Invoice lifecycle management
- Payment processing and fee calculation
- Authorization and access control
- Dispute filing and resolution
- Provider and owner statistics
- Edge cases and error conditions

Run tests with:
```bash
clarinet test
```

## Roadmap

Future enhancements planned:

- Multi-signature approval for high-value invoices
- Escrow functionality for dispute resolution
- Automated payment scheduling
- Integration with property NFTs
- Reputation system based on completion history
- Invoice templates and recurring invoices

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## License

MIT License - see LICENSE file for details

## Support

For issues, questions, or contributions:
- Open an issue on GitHub
- Review existing documentation
- Check Clarity language documentation at docs.stacks.co

## Acknowledgments

Built with Clarity for the Stacks blockchain ecosystem.