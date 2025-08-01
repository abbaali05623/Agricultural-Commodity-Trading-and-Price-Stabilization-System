;; Crop Futures Contract
;; Automates agricultural commodity trades based on predetermined market conditions

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-COMMODITY (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-INVALID-PRICE (err u103))
(define-constant ERR-CONTRACT-NOT-FOUND (err u104))
(define-constant ERR-CONTRACT-EXPIRED (err u105))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u106))
(define-constant ERR-CONTRACT-ALREADY-EXECUTED (err u107))

;; Data Variables
(define-data-var contract-counter uint u0)
(define-data-var emergency-pause bool false)

;; Data Maps
(define-map futures-contracts
  { contract-id: uint }
  {
    seller: principal,
    buyer: (optional principal),
    commodity: (string-ascii 20),
    quantity: uint,
    strike-price: uint,
    expiry-date: uint,
    collateral-amount: uint,
    status: (string-ascii 10),
    created-at: uint
  }
)

(define-map user-collateral
  { user: principal }
  { amount: uint }
)

(define-map commodity-prices
  { commodity: (string-ascii 20) }
  { current-price: uint, last-updated: uint }
)

;; Read-only functions
(define-read-only (get-contract (contract-id uint))
  (map-get? futures-contracts { contract-id: contract-id })
)

(define-read-only (get-user-collateral (user principal))
  (default-to u0 (get amount (map-get? user-collateral { user: user })))
)

(define-read-only (get-commodity-price (commodity (string-ascii 20)))
  (map-get? commodity-prices { commodity: commodity })
)

(define-read-only (is-contract-expired (contract-id uint))
  (match (get-contract contract-id)
    contract-data (> block-height (get expiry-date contract-data))
    false
  )
)

;; Private functions
(define-private (is-valid-commodity (commodity (string-ascii 20)))
  (or (is-eq commodity "wheat")
      (or (is-eq commodity "corn")
          (or (is-eq commodity "soybeans")
              (or (is-eq commodity "rice")
                  (is-eq commodity "cotton")))))
)

(define-private (calculate-required-collateral (quantity uint) (price uint))
  (/ (* quantity price) u10) ;; 10% collateral requirement
)

;; Public functions
(define-public (create-futures-contract
  (commodity (string-ascii 20))
  (quantity uint)
  (strike-price uint)
  (expiry-date uint))
  (let
    (
      (contract-id (+ (var-get contract-counter) u1))
      (required-collateral (calculate-required-collateral quantity strike-price))
      (user-collateral-balance (get-user-collateral tx-sender))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-commodity commodity) ERR-INVALID-COMMODITY)
    (asserts! (> quantity u0) ERR-INVALID-AMOUNT)
    (asserts! (> strike-price u0) ERR-INVALID-PRICE)
    (asserts! (> expiry-date block-height) ERR-CONTRACT-EXPIRED)
    (asserts! (>= user-collateral-balance required-collateral) ERR-INSUFFICIENT-COLLATERAL)

    (map-set futures-contracts
      { contract-id: contract-id }
      {
        seller: tx-sender,
        buyer: none,
        commodity: commodity,
        quantity: quantity,
        strike-price: strike-price,
        expiry-date: expiry-date,
        collateral-amount: required-collateral,
        status: "open",
        created-at: block-height
      }
    )

    (map-set user-collateral
      { user: tx-sender }
      { amount: (- user-collateral-balance required-collateral) }
    )

    (var-set contract-counter contract-id)
    (ok contract-id)
  )
)

(define-public (buy-futures-contract (contract-id uint))
  (let
    (
      (contract-data (unwrap! (get-contract contract-id) ERR-CONTRACT-NOT-FOUND))
      (required-collateral (get collateral-amount contract-data))
      (user-collateral-balance (get-user-collateral tx-sender))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status contract-data) "open") ERR-CONTRACT-ALREADY-EXECUTED)
    (asserts! (not (is-contract-expired contract-id)) ERR-CONTRACT-EXPIRED)
    (asserts! (>= user-collateral-balance required-collateral) ERR-INSUFFICIENT-COLLATERAL)

    (map-set futures-contracts
      { contract-id: contract-id }
      (merge contract-data { buyer: (some tx-sender), status: "active" })
    )

    (map-set user-collateral
      { user: tx-sender }
      { amount: (- user-collateral-balance required-collateral) }
    )

    (ok true)
  )
)

(define-public (execute-contract (contract-id uint))
  (let
    (
      (contract-data (unwrap! (get-contract contract-id) ERR-CONTRACT-NOT-FOUND))
      (current-price-data (unwrap! (get-commodity-price (get commodity contract-data)) ERR-INVALID-COMMODITY))
      (current-price (get current-price current-price-data))
      (strike-price (get strike-price contract-data))
      (quantity (get quantity contract-data))
      (seller (get seller contract-data))
      (buyer (unwrap! (get buyer contract-data) ERR-CONTRACT-NOT-FOUND))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status contract-data) "active") ERR-CONTRACT-ALREADY-EXECUTED)
    (asserts! (>= block-height (get expiry-date contract-data)) ERR-CONTRACT-EXPIRED)

    (if (> current-price strike-price)
      ;; Buyer profits
      (let ((profit (* (- current-price strike-price) quantity)))
        (map-set user-collateral
          { user: buyer }
          { amount: (+ (get-user-collateral buyer) profit) }
        )
        (map-set user-collateral
          { user: seller }
          { amount: (- (get-user-collateral seller) profit) }
        )
      )
      ;; Seller profits or break-even
      (let ((profit (* (- strike-price current-price) quantity)))
        (map-set user-collateral
          { user: seller }
          { amount: (+ (get-user-collateral seller) profit) }
        )
        (map-set user-collateral
          { user: buyer }
          { amount: (- (get-user-collateral buyer) profit) }
        )
      )
    )

    (map-set futures-contracts
      { contract-id: contract-id }
      (merge contract-data { status: "executed" })
    )

    (ok true)
  )
)

(define-public (deposit-collateral (amount uint))
  (let ((current-balance (get-user-collateral tx-sender)))
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set user-collateral
      { user: tx-sender }
      { amount: (+ current-balance amount) }
    )
    (ok true)
  )
)

(define-public (withdraw-collateral (amount uint))
  (let ((current-balance (get-user-collateral tx-sender)))
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= current-balance amount) ERR-INSUFFICIENT-COLLATERAL)
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (map-set user-collateral
      { user: tx-sender }
      { amount: (- current-balance amount) }
    )
    (ok true)
  )
)

(define-public (update-commodity-price (commodity (string-ascii 20)) (price uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-commodity commodity) ERR-INVALID-COMMODITY)
    (asserts! (> price u0) ERR-INVALID-PRICE)
    (map-set commodity-prices
      { commodity: commodity }
      { current-price: price, last-updated: block-height }
    )
    (ok true)
  )
)

(define-public (emergency-pause-toggle)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set emergency-pause (not (var-get emergency-pause)))
    (ok (var-get emergency-pause))
  )
)
