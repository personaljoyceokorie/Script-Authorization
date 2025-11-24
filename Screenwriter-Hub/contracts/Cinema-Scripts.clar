;; Screenplay Licensing Marketplace Smart Contract
;; A decentralized marketplace enabling screenwriters to monetize their work through flexible licensing tiers
;; Buyers can purchase personal, commercial, or exclusive rights with automated royalty distribution
;; Features include reputation system through reviews, creator earnings management, and platform fee collection

;; Error constants for all contract operations
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-SCREENPLAY-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-FUNDS (err u102))
(define-constant ERR-SCREENPLAY-ALREADY-REGISTERED (err u103))
(define-constant ERR-INVALID-LICENSE-TIER (err u104))
(define-constant ERR-LICENSE-EXPIRED (err u105))
(define-constant ERR-SCREENPLAY-UNAVAILABLE (err u106))
(define-constant ERR-INVALID-PRICE (err u107))
(define-constant ERR-PAYMENT-FAILED (err u108))
(define-constant ERR-DUPLICATE-PURCHASE (err u109))
(define-constant ERR-ROYALTY-RATE-EXCEEDED (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-INVALID-RATING (err u112))

;; Platform configuration
(define-constant deployer-address tx-sender)
(define-constant platform-fee-bps u250)
(define-constant max-royalty-rate-bps u1000)
(define-constant blocks-per-year u86400)

;; License type identifiers
(define-constant PERSONAL-LICENSE u1)
(define-constant COMMERCIAL-LICENSE u2)
(define-constant EXCLUSIVE-LICENSE u3)
(define-constant UNLIMITED-LICENSE u4)

;; State management
(define-data-var next-screenplay-id uint u1)
(define-data-var treasury-address principal deployer-address)

;; Screenplay catalog with metadata and pricing information
(define-map screenplays
    uint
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
)

;; License records tracking ownership and expiration
(define-map licenses
    {screenplay-id: uint, buyer: principal, license-type: uint}
    {
        purchased-at-block: uint,
        expires-at-block: (optional uint),
        is-active: bool,
        amount-paid: uint
    }
)

;; Creator earnings ledger
(define-map author-balances
    principal
    {
        total-earned: uint,
        available-balance: uint,
        total-withdrawn: uint
    }
)

;; Platform analytics storage
(define-map platform-stats
    (string-ascii 20)
    uint
)

;; Review system for screenplays
(define-map reviews
    {screenplay-id: uint, reviewer: principal}
    {
        rating: uint,
        comment: (string-utf8 300),
        reviewed-at-block: uint
    }
)

;; Validates string has content
(define-private (is-valid-string (text (string-utf8 500)))
    (> (len text) u0)
)

;; Validates ASCII string format
(define-private (is-valid-ascii (text (string-ascii 64)))
    (and 
        (> (len text) u0)
        (<= (len text) u64)
    )
)

;; Validates IPFS hash format
(define-private (is-valid-ipfs-hash (hash (string-ascii 64)))
    (and 
        (>= (len hash) u44)
        (<= (len hash) u64)
        (> (len hash) u0)
    )
)

;; Checks if address is a user principal
(define-private (is-standard-principal (address principal))
    (not (is-eq address (as-contract tx-sender)))
)

;; Validates license type
(define-private (is-valid-license-type (license-type uint))
    (or 
        (is-eq license-type PERSONAL-LICENSE)
        (is-eq license-type COMMERCIAL-LICENSE)
        (is-eq license-type EXCLUSIVE-LICENSE)
        (is-eq license-type UNLIMITED-LICENSE)
    )
)

;; Validates rating range
(define-private (is-valid-rating (rating uint))
    (and (>= rating u1) (<= rating u5))
)

;; Gets price for specific license type
(define-private (get-license-price (screenplay-id uint) (license-type uint))
    (match (map-get? screenplays screenplay-id)
        screenplay-data
        (if (is-eq license-type PERSONAL-LICENSE)
            (ok (get personal-price screenplay-data))
            (if (is-eq license-type COMMERCIAL-LICENSE)
                (ok (get commercial-price screenplay-data))
                (if (or (is-eq license-type EXCLUSIVE-LICENSE) 
                        (is-eq license-type UNLIMITED-LICENSE))
                    (ok (get exclusive-price screenplay-data))
                    ERR-INVALID-LICENSE-TIER
                )
            )
        )
        ERR-SCREENPLAY-NOT-FOUND
    )
)

;; Calculates platform fee from amount
(define-private (calculate-platform-fee (amount uint))
    (/ (* amount platform-fee-bps) u10000)
)

;; Calculates author payment after platform fee
(define-private (calculate-author-payment (amount uint))
    (- amount (calculate-platform-fee amount))
)

;; Updates author's balance after sale
(define-private (update-author-balance (author principal) (amount uint))
    (let ((current-balance (default-to {total-earned: u0, available-balance: u0, total-withdrawn: u0}
                                      (map-get? author-balances author))))
        (map-set author-balances author
            {
                total-earned: (+ (get total-earned current-balance) amount),
                available-balance: (+ (get available-balance current-balance) amount),
                total-withdrawn: (get total-withdrawn current-balance)
            }
        )
    )
)

;; Lists a new screenplay on the marketplace
(define-public (list-screenplay 
    (title (string-utf8 100))
    (description (string-utf8 500))
    (genre (string-utf8 50))
    (ipfs-hash (string-ascii 64))
    (personal-price uint)
    (commercial-price uint)
    (exclusive-price uint)
    (royalty-rate-bps uint))
    (let ((screenplay-id (var-get next-screenplay-id)))
        ;; Input validation
        (asserts! (is-valid-string title) ERR-INVALID-INPUT)
        (asserts! (is-valid-string description) ERR-INVALID-INPUT)
        (asserts! (is-valid-string genre) ERR-INVALID-INPUT)
        (asserts! (is-valid-ipfs-hash ipfs-hash) ERR-INVALID-INPUT)
        
        ;; Price validation
        (asserts! (> personal-price u0) ERR-INVALID-PRICE)
        (asserts! (> commercial-price u0) ERR-INVALID-PRICE)
        (asserts! (> exclusive-price u0) ERR-INVALID-PRICE)
        (asserts! (<= royalty-rate-bps max-royalty-rate-bps) ERR-ROYALTY-RATE-EXCEEDED)
        (asserts! (is-none (map-get? screenplays screenplay-id)) ERR-SCREENPLAY-ALREADY-REGISTERED)
        
        ;; Create screenplay entry
        (map-set screenplays screenplay-id
            {
                author: tx-sender,
                title: title,
                description: description,
                genre: genre,
                ipfs-hash: ipfs-hash,
                personal-price: personal-price,
                commercial-price: commercial-price,
                exclusive-price: exclusive-price,
                royalty-rate-bps: royalty-rate-bps,
                is-active: true,
                created-at-block: block-height,
                total-sales: u0
            }
        )
        
        ;; Increment ID counter
        (var-set next-screenplay-id (+ screenplay-id u1))
        (ok screenplay-id)
    )
)

;; Purchases a screenplay license
(define-public (buy-license (screenplay-id uint) (license-type uint))
    (let (
        (screenplay-data (unwrap! (map-get? screenplays screenplay-id) ERR-SCREENPLAY-NOT-FOUND))
        (price (unwrap! (get-license-price screenplay-id license-type) ERR-INVALID-LICENSE-TIER))
        (platform-fee (calculate-platform-fee price))
        (author-payment (calculate-author-payment price))
        (license-key {screenplay-id: screenplay-id, buyer: tx-sender, license-type: license-type})
    )
        ;; Validate purchase
        (asserts! (get is-active screenplay-data) ERR-SCREENPLAY-UNAVAILABLE)
        (asserts! (is-valid-license-type license-type) ERR-INVALID-LICENSE-TIER)
        (asserts! (is-none (map-get? licenses license-key)) ERR-DUPLICATE-PURCHASE)
        
        ;; Process payment
        (unwrap! (stx-transfer? price tx-sender (as-contract tx-sender)) ERR-PAYMENT-FAILED)
        
        ;; Distribute funds
        (unwrap! (as-contract (stx-transfer? author-payment tx-sender (get author screenplay-data))) ERR-PAYMENT-FAILED)
        (unwrap! (as-contract (stx-transfer? platform-fee tx-sender (var-get treasury-address))) ERR-PAYMENT-FAILED)
        
        ;; Create license record
        (map-set licenses license-key
            {
                purchased-at-block: block-height,
                expires-at-block: (if (or (is-eq license-type EXCLUSIVE-LICENSE) 
                                   (is-eq license-type UNLIMITED-LICENSE))
                               none
                               (some (+ block-height (* u365 blocks-per-year)))),
                is-active: true,
                amount-paid: price
            }
        )
        
        ;; Update screenplay sales count
        (map-set screenplays screenplay-id
            (merge screenplay-data {total-sales: (+ (get total-sales screenplay-data) u1)})
        )
        
        ;; Credit author
        (update-author-balance (get author screenplay-data) author-payment)
        
        (ok true)
    )
)

;; Withdraws earnings for author
(define-public (withdraw-earnings)
    (let ((balance-data (unwrap! (map-get? author-balances tx-sender) ERR-UNAUTHORIZED-ACCESS)))
        (asserts! (> (get available-balance balance-data) u0) ERR-INSUFFICIENT-FUNDS)
        
        ;; Transfer available balance
        (unwrap! (as-contract (stx-transfer? (get available-balance balance-data) tx-sender tx-sender)) ERR-PAYMENT-FAILED)
        
        ;; Update balance record
        (map-set author-balances tx-sender
            {
                total-earned: (get total-earned balance-data),
                available-balance: u0,
                total-withdrawn: (+ (get total-withdrawn balance-data) (get available-balance balance-data))
            }
        )
        
        (ok (get available-balance balance-data))
    )
)

;; Updates screenplay availability status
(define-public (set-screenplay-status (screenplay-id uint) (is-active bool))
    (let ((screenplay-data (unwrap! (map-get? screenplays screenplay-id) ERR-SCREENPLAY-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get author screenplay-data)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Update status
        (map-set screenplays screenplay-id
            (merge screenplay-data {is-active: is-active})
        )
        
        (ok true)
    )
)

;; Submits a review for a screenplay
(define-public (submit-review (screenplay-id uint) (rating uint) (comment (string-utf8 300)))
    (let (
        (screenplay-data (unwrap! (map-get? screenplays screenplay-id) ERR-SCREENPLAY-NOT-FOUND))
        (review-key {screenplay-id: screenplay-id, reviewer: tx-sender})
        (has-license (is-some (map-get? licenses {screenplay-id: screenplay-id, buyer: tx-sender, license-type: PERSONAL-LICENSE})))
    )
        ;; Validation
        (asserts! (get is-active screenplay-data) ERR-SCREENPLAY-UNAVAILABLE)
        (asserts! (is-valid-rating rating) ERR-INVALID-RATING)
        (asserts! (is-valid-string comment) ERR-INVALID-INPUT)
        (asserts! has-license ERR-UNAUTHORIZED-ACCESS)
        
        ;; Store review
        (map-set reviews review-key
            {
                rating: rating,
                comment: comment,
                reviewed-at-block: block-height
            }
        )
        
        (ok true)
    )
)

;; Updates platform treasury address
(define-public (update-treasury (new-address principal))
    (begin
        (asserts! (is-eq tx-sender deployer-address) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-standard-principal new-address) ERR-INVALID-INPUT)
        (var-set treasury-address new-address)
        (ok true)
    )
)

;; Retrieves screenplay information
(define-read-only (get-screenplay (screenplay-id uint))
    (map-get? screenplays screenplay-id)
)

;; Retrieves license details with expiration check
(define-read-only (get-license (screenplay-id uint) (buyer principal) (license-type uint))
    (match (map-get? licenses {screenplay-id: screenplay-id, buyer: buyer, license-type: license-type})
        license-data
        (let ((is-expired (match (get expires-at-block license-data)
                            expiration-block (> block-height expiration-block)
                            false)))
            (some {
                is-valid: (and (get is-active license-data) (not is-expired)),
                purchased-at-block: (get purchased-at-block license-data),
                expires-at-block: (get expires-at-block license-data),
                amount-paid: (get amount-paid license-data)
            })
        )
        none
    )
)

;; Retrieves author balance information
(define-read-only (get-author-balance (author principal))
    (map-get? author-balances author)
)

;; Retrieves review for a screenplay
(define-read-only (get-review (screenplay-id uint) (reviewer principal))
    (map-get? reviews {screenplay-id: screenplay-id, reviewer: reviewer})
)

;; Checks if license is valid
(define-read-only (is-license-valid (screenplay-id uint) (buyer principal) (license-type uint))
    (match (get-license screenplay-id buyer license-type)
        license-info (get is-valid license-info)
        false
    )
)

;; Gets next available screenplay ID
(define-read-only (get-next-screenplay-id)
    (var-get next-screenplay-id)
)

;; Gets current treasury address
(define-read-only (get-treasury-address)
    (var-get treasury-address)
)