# Screenplay Licensing Marketplace Contract

A decentralized smart contract built on Stacks blockchain that enables screenwriters to monetize their creative work through flexible licensing options. The marketplace automates royalty distribution, manages licensing rights, and provides a reputation system through reviews.

## Overview

This smart contract creates a marketplace where screenwriters can list their screenplays and buyers can purchase different tiers of licensing rights. The platform handles all financial transactions, fee distribution, and license management automatically.

## Features

### Core Functionality
- **Screenplay Listing**: Authors can register their screenplays with metadata and pricing tiers
- **Multi-Tier Licensing**: Four distinct license types with different usage rights and pricing
- **Automated Payment Distribution**: Smart contract handles platform fees and author payments
- **Earnings Management**: Authors can track and withdraw their accumulated earnings
- **License Verification**: Built-in validation to check license status and expiration
- **Review System**: Licensed buyers can rate and review screenplays

### License Types

1. **Personal License** - For individual, non-commercial use with 1-year validity
2. **Commercial License** - For commercial projects with 1-year validity
3. **Exclusive License** - Exclusive rights with unlimited duration
4. **Unlimited License** - Unlimited usage rights with no expiration

## Contract Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u100)` - Caller lacks required permissions
- `ERR-SCREENPLAY-NOT-FOUND (u101)` - Screenplay ID does not exist
- `ERR-INSUFFICIENT-FUNDS (u102)` - Insufficient balance for operation
- `ERR-SCREENPLAY-ALREADY-REGISTERED (u103)` - Duplicate screenplay registration
- `ERR-INVALID-LICENSE-TIER (u104)` - Invalid license type specified
- `ERR-LICENSE-EXPIRED (u105)` - License has expired
- `ERR-SCREENPLAY-UNAVAILABLE (u106)` - Screenplay is inactive
- `ERR-INVALID-PRICE (u107)` - Price validation failed
- `ERR-PAYMENT-FAILED (u108)` - STX transfer failed
- `ERR-DUPLICATE-PURCHASE (u109)` - License already purchased
- `ERR-ROYALTY-RATE-EXCEEDED (u110)` - Royalty rate above maximum
- `ERR-INVALID-INPUT (u111)` - Input validation failed
- `ERR-INVALID-RATING (u112)` - Rating outside valid range

### Platform Configuration
- **Platform Fee**: 2.5% (250 basis points)
- **Maximum Royalty Rate**: 10% (1000 basis points)
- **Blocks Per Year**: 86,400 (for expiration calculations)

## Public Functions

### list-screenplay
Lists a new screenplay on the marketplace.

**Parameters:**
- `title` (string-utf8 100) - Screenplay title
- `description` (string-utf8 500) - Detailed description
- `genre` (string-utf8 50) - Genre classification
- `ipfs-hash` (string-ascii 64) - IPFS content hash
- `personal-price` (uint) - Price for personal license in microSTX
- `commercial-price` (uint) - Price for commercial license in microSTX
- `exclusive-price` (uint) - Price for exclusive/unlimited license in microSTX
- `royalty-rate-bps` (uint) - Royalty rate in basis points (max 1000)

**Returns:** `(response uint uint)` - Screenplay ID on success

**Validations:**
- All string fields must have content
- IPFS hash must be between 44-64 characters
- All prices must be greater than zero
- Royalty rate cannot exceed 10%

### buy-license
Purchases a license for a screenplay.

**Parameters:**
- `screenplay-id` (uint) - ID of the screenplay
- `license-type` (uint) - License tier (1-4)

**Returns:** `(response bool uint)`

**Process:**
1. Validates screenplay exists and is active
2. Verifies license type is valid
3. Checks for duplicate purchase
4. Transfers payment from buyer
5. Distributes funds (author payment + platform fee)
6. Creates license record
7. Updates screenplay sales count
8. Credits author balance

### withdraw-earnings
Allows authors to withdraw their accumulated earnings.

**Parameters:** None

**Returns:** `(response uint uint)` - Amount withdrawn on success

**Requirements:**
- Caller must have available balance
- Balance must be greater than zero

### set-screenplay-status
Enables or disables a screenplay listing.

**Parameters:**
- `screenplay-id` (uint) - Screenplay to update
- `is-active` (bool) - New status

**Returns:** `(response bool uint)`

**Authorization:** Only the screenplay author can update status

### submit-review
Submits a rating and review for a screenplay.

**Parameters:**
- `screenplay-id` (uint) - Screenplay to review
- `rating` (uint) - Rating from 1-5
- `comment` (string-utf8 300) - Review text

**Returns:** `(response bool uint)`

**Requirements:**
- Screenplay must be active
- Rating must be between 1-5
- Reviewer must own a personal license for the screenplay

### update-treasury
Updates the platform treasury address (admin only).

**Parameters:**
- `new-address` (principal) - New treasury address

**Returns:** `(response bool uint)`

**Authorization:** Only contract deployer can update

## Read-Only Functions

### get-screenplay
Retrieves complete screenplay information.

**Parameters:** `screenplay-id` (uint)

**Returns:** `(optional {screenplay-data})`

### get-license
Retrieves license details with expiration validation.

**Parameters:**
- `screenplay-id` (uint)
- `buyer` (principal)
- `license-type` (uint)

**Returns:** `(optional {license-info})` including validity status

### get-author-balance
Retrieves author's earnings information.

**Parameters:** `author` (principal)

**Returns:** `(optional {balance-data})` with total earned, available, and withdrawn amounts

### get-review
Retrieves a specific review.

**Parameters:**
- `screenplay-id` (uint)
- `reviewer` (principal)

**Returns:** `(optional {review-data})`

### is-license-valid
Checks if a license is currently valid.

**Parameters:**
- `screenplay-id` (uint)
- `buyer` (principal)
- `license-type` (uint)

**Returns:** `bool`

### get-next-screenplay-id
Returns the next available screenplay ID.

**Returns:** `uint`

### get-treasury-address
Returns the current treasury address.

**Returns:** `principal`

## Data Structures

### Screenplay Record
```clarity
{
    author: principal,
    title: (string-utf8 100),
    description: (string-utf8 500),
    genre: (string-utf8 50),
    ipfs-hash: (string-ascii 64),
    personal-price: uint,
    commercial-price: uint,
    exclusive-price: uint,
    royalty-rate-bps: uint,
    is-active: bool,
    created-at-block: uint,
    total-sales: uint
}
```

### License Record
```clarity
{
    purchased-at-block: uint,
    expires-at-block: (optional uint),
    is-active: bool,
    amount-paid: uint
}
```

### Author Balance
```clarity
{
    total-earned: uint,
    available-balance: uint,
    total-withdrawn: uint
}
```

### Review Record
```clarity
{
    rating: uint,
    comment: (string-utf8 300),
    reviewed-at-block: uint
}
```

## Usage Examples

### Listing a Screenplay
```clarity
(contract-call? .screenplay-marketplace list-screenplay
    u"The Last Frontier"
    u"A sci-fi thriller set in deep space..."
    u"Science Fiction"
    "QmX7H8VzPKPQkJHRRQDhQZ2dKj9wXNBYQZkJHRRQDhQZ2dKj"
    u1000000  ;; 1 STX for personal
    u5000000  ;; 5 STX for commercial
    u10000000 ;; 10 STX for exclusive
    u500      ;; 5% royalty
)
```

### Purchasing a License
```clarity
(contract-call? .screenplay-marketplace buy-license
    u1           ;; screenplay-id
    u2           ;; COMMERCIAL-LICENSE
)
```

### Withdrawing Earnings
```clarity
(contract-call? .screenplay-marketplace withdraw-earnings)
```

### Submitting a Review
```clarity
(contract-call? .screenplay-marketplace submit-review
    u1           ;; screenplay-id
    u5           ;; 5-star rating
    u"Excellent screenplay with compelling characters!"
)
```

## Security Considerations

- All price validations prevent zero or negative amounts
- Duplicate purchase protection prevents double-spending
- Authorization checks ensure only authors can modify their screenplays
- Platform fee calculation uses integer arithmetic to prevent precision loss
- License expiration is validated on each read operation
- Review system requires license ownership to prevent spam

## License Expiration

Personal and commercial licenses expire after 365 years worth of blocks (calculated as 365 * 86,400 blocks). Exclusive and unlimited licenses have no expiration. The contract automatically checks expiration status when retrieving license information.

## Platform Economics

- Platform collects 2.5% fee on all transactions
- Authors receive 97.5% of each sale
- Fees are automatically distributed during purchase
- Authors can withdraw earnings at any time
- All amounts are denominated in microSTX (1 STX = 1,000,000 microSTX)