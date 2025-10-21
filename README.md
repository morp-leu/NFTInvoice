# NFTInvoice

A decentralized invoice protocol for NFT sales built on the Stacks blockchain, featuring automated royalty distribution and comprehensive payment tracking for both primary and secondary market transactions.

## Overview

NFTInvoice is a Clarity smart contract that streamlines NFT sales by creating verifiable invoices, automating royalty payments to creators, and maintaining a transparent payment history. The protocol automatically distinguishes between primary and secondary market sales, ensuring creators receive royalties on all subsequent transactions.

## Features

- **Invoice Creation**: Generate invoices for NFT sales with customizable amounts, buyers, and expiration dates
- **Automated Royalty Distribution**: Automatically calculate and distribute royalties to NFT creators on every sale
- **Primary/Secondary Market Detection**: Track sales count to automatically identify and handle secondary market transactions
- **Payment Tracking**: Comprehensive payment history for all transactions
- **Protocol Fee Management**: Configurable protocol fees with owner-controlled fee collection
- **Flexible Buyer Specification**: Create invoices for specific buyers or open to anyone
- **Invoice Expiration**: Optional expiration timestamps for time-limited offers
- **Royalty Persistence**: Store and retrieve royalty information for NFTs across all sales
- **Payment Breakdown Calculator**: Preview payment distribution before executing transactions

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Contract Name**: NFTInvoice
- **Version**: 1.0.0

### Constants

- **Maximum Royalty**: 10% (1000 basis points)
- **Default Protocol Fee**: 2.5% (250 basis points)
- **Maximum Protocol Fee**: 10% (1000 basis points)

### Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-found | Invoice not found |
| u102 | err-unauthorized | Caller not authorized for this action |
| u103 | err-already-paid | Invoice already paid |
| u104 | err-invoice-expired | Invoice has expired |
| u105 | err-invalid-amount | Invalid amount provided |
| u106 | err-invalid-royalty | Royalty percentage exceeds maximum |
| u107 | err-payment-failed | Payment transfer failed |
| u108 | err-already-exists | Resource already exists |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/NFTInvoice.git
cd NFTInvoice
```

2. Navigate to the contract directory:
```bash
cd NFTInvoice_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check the contract:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Creating an Invoice

Create an invoice for an NFT sale with royalty information:

```clarity
;; Create invoice for primary sale
(contract-call? .NFTInvoice create-invoice
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM.nft-contract  ;; NFT contract
  u1                                                        ;; NFT ID
  u1000000                                                  ;; Amount (1 STX)
  none                                                      ;; Buyer (none = open to anyone)
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM            ;; Royalty recipient (creator)
  u500                                                      ;; Royalty (5%)
  none                                                      ;; Expiration (none = no expiry)
)
;; Returns: (ok u1) - invoice ID
```

### Paying an Invoice

Execute payment for an existing invoice:

```clarity
;; Pay invoice #1
(contract-call? .NFTInvoice pay-invoice u1)
;; Returns: (ok true)
;; Automatically distributes:
;; - Seller amount (after fees and royalties)
;; - Royalty to creator
;; - Protocol fee to contract
```

### Checking Payment Breakdown

Preview how payment will be distributed:

```clarity
;; Calculate breakdown for 1 STX with 5% royalty
(contract-call? .NFTInvoice calculate-payment-breakdown u1000000 u500)
;; Returns:
;; (ok {
;;   total: u1000000,
;;   seller-receives: u925000,
;;   royalty-amount: u50000,
;;   protocol-fee: u25000
;; })
```

### Retrieving Invoice Information

```clarity
;; Get invoice details
(contract-call? .NFTInvoice get-invoice u1)

;; Get payment history
(contract-call? .NFTInvoice get-payment-history u1)

;; Get NFT royalty info
(contract-call? .NFTInvoice get-nft-royalty
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM.nft-contract
  u1
)

;; Check if NFT is on secondary market
(contract-call? .NFTInvoice is-secondary-market
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM.nft-contract
  u1
)
```

### Canceling an Invoice

Sellers can cancel unpaid invoices:

```clarity
;; Cancel invoice #1 (seller only)
(contract-call? .NFTInvoice cancel-invoice u1)
;; Returns: (ok true)
```

## Contract Functions Documentation

### Public Functions

#### create-invoice

Creates a new invoice for an NFT sale.

**Parameters:**
- `nft-contract` (principal): The NFT contract address
- `nft-id` (uint): The NFT token ID
- `amount` (uint): Sale price in microSTX
- `buyer` (optional principal): Specific buyer address, or none for open sale
- `royalty-recipient` (principal): Address to receive royalty payments
- `royalty-bps` (uint): Royalty percentage in basis points (500 = 5%)
- `expires-at` (optional uint): Block height for expiration, or none

**Returns:** `(response uint uint)` - Invoice ID on success

**Validations:**
- Amount must be greater than 0
- Royalty must not exceed 10% (1000 basis points)

#### pay-invoice

Executes payment for an existing invoice with automatic fee distribution.

**Parameters:**
- `invoice-id` (uint): The invoice ID to pay

**Returns:** `(response bool uint)` - true on success

**Validations:**
- Invoice must exist
- Invoice must not be already paid
- Invoice must not be expired
- Caller must be authorized (if buyer specified)

**Payment Distribution:**
1. Royalty payment to creator
2. Protocol fee to contract
3. Remaining amount to seller

#### cancel-invoice

Cancels an unpaid invoice (seller only).

**Parameters:**
- `invoice-id` (uint): The invoice ID to cancel

**Returns:** `(response bool uint)` - true on success

**Validations:**
- Caller must be the seller
- Invoice must not be paid

#### set-protocol-fee

Updates the protocol fee percentage (owner only).

**Parameters:**
- `new-fee-bps` (uint): New protocol fee in basis points

**Returns:** `(response bool uint)` - true on success

**Validations:**
- Caller must be contract owner
- Fee must not exceed 10%

#### withdraw-protocol-fees

Withdraws accumulated protocol fees (owner only).

**Parameters:**
- `recipient` (principal): Address to receive fees

**Returns:** `(response bool uint)` - true on success

**Validations:**
- Caller must be contract owner
- Balance must be greater than 0

### Read-Only Functions

#### get-invoice

Retrieves invoice details by ID.

**Parameters:**
- `invoice-id` (uint): The invoice ID

**Returns:** `(response (optional {...}) uint)` - Invoice data or none

#### get-payment-history

Retrieves payment history for an invoice.

**Parameters:**
- `invoice-id` (uint): The invoice ID

**Returns:** `(response (optional {...}) uint)` - Payment history or none

#### get-nft-royalty

Retrieves stored royalty information for an NFT.

**Parameters:**
- `nft-contract` (principal): The NFT contract address
- `nft-id` (uint): The NFT token ID

**Returns:** `(response (optional {...}) uint)` - Royalty info or none

#### get-nft-sales-count

Returns the number of times an NFT has been sold.

**Parameters:**
- `nft-contract` (principal): The NFT contract address
- `nft-id` (uint): The NFT token ID

**Returns:** `(response uint uint)` - Sales count

#### is-secondary-market

Checks if an NFT is on the secondary market.

**Parameters:**
- `nft-contract` (principal): The NFT contract address
- `nft-id` (uint): The NFT token ID

**Returns:** `(response bool uint)` - true if secondary market

#### get-invoice-nonce

Returns the current invoice counter.

**Returns:** `(response uint uint)` - Current nonce

#### get-protocol-fee

Returns the current protocol fee percentage.

**Returns:** `(response uint uint)` - Protocol fee in basis points

#### get-total-protocol-fees

Returns the total protocol fees collected.

**Returns:** `(response uint uint)` - Total fees in microSTX

#### calculate-payment-breakdown

Calculates how a payment will be distributed.

**Parameters:**
- `amount` (uint): Payment amount in microSTX
- `royalty-bps` (uint): Royalty percentage in basis points

**Returns:** `(response {...} uint)` - Payment breakdown object

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `NFTInvoice_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
cd NFTInvoice_contract
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Review and update `NFTInvoice_contract/settings/Mainnet.toml`

2. Ensure thorough testing has been completed

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

### Using Stacks CLI

Alternatively, deploy using the Stacks CLI:

```bash
stacks deploy contracts/NFTInvoice.clar \
  --network testnet \
  --fee 1000
```

## Security Notes

### Audit Status

This contract has not been professionally audited. Use at your own risk in production environments.

### Security Considerations

1. **Payment Atomicity**: All payment distributions (seller, royalty, protocol fee) happen atomically within a single transaction

2. **Reentrancy Protection**: The contract updates state before making external transfers, following the checks-effects-interactions pattern

3. **Access Control**: Critical functions like fee management and withdrawal are restricted to the contract owner

4. **Integer Overflow**: Clarity's built-in overflow protection prevents arithmetic errors

5. **Expiration Validation**: Invoice expiration is checked using block height to prevent expired invoice payments

6. **Input Validation**: All public functions validate inputs including amount, royalty percentages, and authorization

### Best Practices for Integration

1. **Verify Invoice Details**: Always check invoice details before payment
2. **Monitor Expiration**: Track invoice expiration if time-sensitive
3. **Validate Payment Breakdown**: Use `calculate-payment-breakdown` to preview distributions
4. **Handle Errors**: Implement proper error handling for all contract calls
5. **Test Thoroughly**: Test all edge cases on testnet before mainnet deployment

### Known Limitations

1. **NFT Transfer**: The contract does not handle NFT transfers; integrate with NFT contracts separately
2. **Currency Support**: Only supports STX payments; does not support SIP-010 tokens
3. **Partial Payments**: Does not support partial or installment payments
4. **Dispute Resolution**: No built-in mechanism for payment disputes
5. **Batch Operations**: No native support for batch invoice creation or payment

## Data Structures

### Invoice Structure

```clarity
{
  seller: principal,              ;; NFT seller
  buyer: (optional principal),    ;; Specific buyer or none
  nft-contract: principal,        ;; NFT contract address
  nft-id: uint,                   ;; NFT token ID
  amount: uint,                   ;; Sale price in microSTX
  royalty-recipient: principal,   ;; Royalty recipient
  royalty-bps: uint,              ;; Royalty in basis points
  is-paid: bool,                  ;; Payment status
  is-secondary: bool,             ;; Secondary market flag
  created-at: uint,               ;; Creation block height
  paid-at: (optional uint),       ;; Payment block height
  expires-at: (optional uint)     ;; Expiration block height
}
```

### Payment History Structure

```clarity
{
  payer: principal,           ;; Address that paid
  amount-paid: uint,          ;; Total amount paid
  royalty-paid: uint,         ;; Royalty amount
  protocol-fee-paid: uint,    ;; Protocol fee amount
  seller-received: uint,      ;; Amount seller received
  timestamp: uint             ;; Payment block height
}
```

### NFT Royalty Structure

```clarity
{
  creator: principal,    ;; Original creator
  royalty-bps: uint      ;; Royalty percentage
}
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

This project is licensed under the MIT License. See the LICENSE file for details.

## Support

For issues, questions, or contributions:

- Open an issue on GitHub
- Submit a pull request
- Contact the maintainers

## Acknowledgments

Built with Clarity on the Stacks blockchain, enabling Bitcoin-secured smart contracts for NFT commerce.
