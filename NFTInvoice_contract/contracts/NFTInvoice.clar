;; title: NFTInvoice
;; version: 1.0.0
;; summary: Invoice protocol for NFT sales with royalty automation and secondary market payment tracking
;; description: This contract manages invoices for NFT sales, automates royalty payments,
;;              and tracks payment history for both primary and secondary market transactions.

;; traits
(define-trait nft-trait
  (
    (get-owner (uint) (response (optional principal) uint))
    (transfer (uint principal principal) (response bool uint))
  )
)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-paid (err u103))
(define-constant err-invoice-expired (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-invalid-royalty (err u106))
(define-constant err-payment-failed (err u107))
(define-constant err-already-exists (err u108))

;; Maximum royalty percentage (10% = 1000 basis points)
(define-constant max-royalty-bps u1000)

;; data vars
(define-data-var invoice-nonce uint u0)
(define-data-var protocol-fee-bps uint u250) ;; 2.5% protocol fee

;; data maps

;; Invoice structure for NFT sales
(define-map invoices
  { invoice-id: uint }
  {
    seller: principal,
    buyer: (optional principal),
    nft-contract: principal,
    nft-id: uint,
    amount: uint,
    royalty-recipient: principal,
    royalty-bps: uint,
    is-paid: bool,
    is-secondary: bool,
    created-at: uint,
    paid-at: (optional uint),
    expires-at: (optional uint)
  }
)

;; Track payment history
(define-map payment-history
  { invoice-id: uint }
  {
    payer: principal,
    amount-paid: uint,
    royalty-paid: uint,
    protocol-fee-paid: uint,
    seller-received: uint,
    timestamp: uint
  }
)

;; NFT royalty settings
(define-map nft-royalties
  { nft-contract: principal, nft-id: uint }
  {
    creator: principal,
    royalty-bps: uint
  }
)

;; Track sales count per NFT for primary/secondary market identification
(define-map nft-sales-count
  { nft-contract: principal, nft-id: uint }
  uint
)

;; Accumulated protocol fees
(define-data-var total-protocol-fees uint u0)

;; public functions

;; Create an invoice for NFT sale
(define-public (create-invoice
  (nft-contract principal)
  (nft-id uint)
  (amount uint)
  (buyer (optional principal))
  (royalty-recipient principal)
  (royalty-bps uint)
  (expires-at (optional uint)))

  (let
    (
      (invoice-id (+ (var-get invoice-nonce) u1))
      (sales-count (default-to u0 (map-get? nft-sales-count { nft-contract: nft-contract, nft-id: nft-id })))
      (is-secondary (> sales-count u0))
    )

    ;; Validations
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= royalty-bps max-royalty-bps) err-invalid-royalty)

    ;; Store invoice
    (map-set invoices
      { invoice-id: invoice-id }
      {
        seller: tx-sender,
        buyer: buyer,
        nft-contract: nft-contract,
        nft-id: nft-id,
        amount: amount,
        royalty-recipient: royalty-recipient,
        royalty-bps: royalty-bps,
        is-paid: false,
        is-secondary: is-secondary,
        created-at: stacks-block-height,
        paid-at: none,
        expires-at: expires-at
      }
    )

    ;; Update nonce
    (var-set invoice-nonce invoice-id)

    ;; Store royalty info for this NFT if it's the first sale
    (if (is-eq sales-count u0)
      (map-set nft-royalties
        { nft-contract: nft-contract, nft-id: nft-id }
        { creator: royalty-recipient, royalty-bps: royalty-bps }
      )
      true
    )

    (ok invoice-id)
  )
)

;; Pay an invoice
(define-public (pay-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
      (amount (get amount invoice))
      (protocol-fee (/ (* amount (var-get protocol-fee-bps)) u10000))
      (royalty-amount (/ (* amount (get royalty-bps invoice)) u10000))
      (seller-amount (- (- amount protocol-fee) royalty-amount))
    )

    ;; Validations
    (asserts! (not (get is-paid invoice)) err-already-paid)
    (asserts!
      (match (get expires-at invoice)
        expires (< stacks-block-height expires)
        true
      )
      err-invoice-expired
    )
    (asserts!
      (match (get buyer invoice)
        specified-buyer (is-eq tx-sender specified-buyer)
        true
      )
      err-unauthorized
    )

    ;; Transfer payment to seller
    (unwrap! (stx-transfer? seller-amount tx-sender (get seller invoice)) err-payment-failed)

    ;; Transfer royalty
    (if (> royalty-amount u0)
      (unwrap! (stx-transfer? royalty-amount tx-sender (get royalty-recipient invoice)) err-payment-failed)
      true
    )

    ;; Transfer protocol fee to contract
    (if (> protocol-fee u0)
      (unwrap! (stx-transfer? protocol-fee tx-sender (as-contract tx-sender)) err-payment-failed)
      true
    )

    ;; Update invoice status
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice {
        is-paid: true,
        paid-at: (some stacks-block-height)
      })
    )

    ;; Record payment history
    (map-set payment-history
      { invoice-id: invoice-id }
      {
        payer: tx-sender,
        amount-paid: amount,
        royalty-paid: royalty-amount,
        protocol-fee-paid: protocol-fee,
        seller-received: seller-amount,
        timestamp: stacks-block-height
      }
    )

    ;; Increment sales count
    (map-set nft-sales-count
      { nft-contract: (get nft-contract invoice), nft-id: (get nft-id invoice) }
      (+ (default-to u0 (map-get? nft-sales-count {
        nft-contract: (get nft-contract invoice),
        nft-id: (get nft-id invoice)
      })) u1)
    )

    ;; Update total protocol fees
    (var-set total-protocol-fees (+ (var-get total-protocol-fees) protocol-fee))

    (ok true)
  )
)

;; Cancel an unpaid invoice (seller only)
(define-public (cancel-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-not-found))
    )

    ;; Only seller can cancel
    (asserts! (is-eq tx-sender (get seller invoice)) err-unauthorized)
    ;; Can only cancel unpaid invoices
    (asserts! (not (get is-paid invoice)) err-already-paid)

    ;; Delete invoice
    (map-delete invoices { invoice-id: invoice-id })

    (ok true)
  )
)

;; Update protocol fee (owner only)
(define-public (set-protocol-fee (new-fee-bps uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-bps u1000) err-invalid-amount) ;; Max 10%
    (var-set protocol-fee-bps new-fee-bps)
    (ok true)
  )
)

;; Withdraw protocol fees (owner only)
(define-public (withdraw-protocol-fees (recipient principal))
  (let
    (
      (balance (stx-get-balance (as-contract tx-sender)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> balance u0) err-invalid-amount)

    (as-contract (stx-transfer? balance tx-sender recipient))
  )
)

;; read only functions

;; Get invoice details
(define-read-only (get-invoice (invoice-id uint))
  (ok (map-get? invoices { invoice-id: invoice-id }))
)

;; Get payment history
(define-read-only (get-payment-history (invoice-id uint))
  (ok (map-get? payment-history { invoice-id: invoice-id }))
)

;; Get NFT royalty info
(define-read-only (get-nft-royalty (nft-contract principal) (nft-id uint))
  (ok (map-get? nft-royalties { nft-contract: nft-contract, nft-id: nft-id }))
)

;; Get NFT sales count
(define-read-only (get-nft-sales-count (nft-contract principal) (nft-id uint))
  (ok (default-to u0 (map-get? nft-sales-count { nft-contract: nft-contract, nft-id: nft-id })))
)

;; Check if NFT is on secondary market
(define-read-only (is-secondary-market (nft-contract principal) (nft-id uint))
  (ok (> (default-to u0 (map-get? nft-sales-count { nft-contract: nft-contract, nft-id: nft-id })) u0))
)

;; Get current invoice nonce
(define-read-only (get-invoice-nonce)
  (ok (var-get invoice-nonce))
)

;; Get protocol fee
(define-read-only (get-protocol-fee)
  (ok (var-get protocol-fee-bps))
)

;; Get total protocol fees collected
(define-read-only (get-total-protocol-fees)
  (ok (var-get total-protocol-fees))
)

;; Calculate payment breakdown
(define-read-only (calculate-payment-breakdown (amount uint) (royalty-bps uint))
  (let
    (
      (protocol-fee (/ (* amount (var-get protocol-fee-bps)) u10000))
      (royalty-amount (/ (* amount royalty-bps) u10000))
      (seller-amount (- (- amount protocol-fee) royalty-amount))
    )
    (ok {
      total: amount,
      seller-receives: seller-amount,
      royalty-amount: royalty-amount,
      protocol-fee: protocol-fee
    })
  )
)
