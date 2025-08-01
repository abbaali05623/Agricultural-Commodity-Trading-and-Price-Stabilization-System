;; Weather-Based Crop Insurance Contract
;; Automatically pays farmers for weather-related crop losses using satellite data

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-INVALID-POLICY (err u401))
(define-constant ERR-INSUFFICIENT-PREMIUM (err u402))
(define-constant ERR-POLICY-NOT-FOUND (err u403))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u404))
(define-constant ERR-INVALID-WEATHER-DATA (err u405))
(define-constant ERR-INSUFFICIENT-POOL (err u406))

;; Data Variables
(define-data-var policy-counter uint u0)
(define-data-var insurance-pool uint u0)
(define-data-var emergency-pause bool false)

;; Data Maps
(define-map insurance-policies
  { policy-id: uint }
  {
    farmer: principal,
    crop-type: (string-ascii 20),
    coverage-amount: uint,
    premium-paid: uint,
    location: (string-ascii 50),
    start-date: uint,
    end-date: uint,
    status: (string-ascii 10)
  }
)

(define-map weather-data
  { location: (string-ascii 50), date: uint }
  {
    temperature: int,
    rainfall: uint,
    humidity: uint,
    wind-speed: uint,
    data-source: (string-ascii 30)
  }
)

(define-map insurance-claims
  { policy-id: uint }
  {
    claim-amount: uint,
    weather-event: (string-ascii 30),
    claim-date: uint,
    status: (string-ascii 15),
    payout-amount: uint
  }
)

(define-map farmer-premiums
  { farmer: principal }
  { total-paid: uint, policies-count: uint }
)

(define-map crop-risk-factors
  { crop-type: (string-ascii 20) }
  {
    drought-threshold: uint,
    flood-threshold: uint,
    temperature-min: int,
    temperature-max: int,
    base-premium-rate: uint
  }
)

;; Read-only functions
(define-read-only (get-policy (policy-id uint))
  (map-get? insurance-policies { policy-id: policy-id })
)

(define-read-only (get-weather-data (location (string-ascii 50)) (date uint))
  (map-get? weather-data { location: location, date: date })
)

(define-read-only (get-insurance-claim (policy-id uint))
  (map-get? insurance-claims { policy-id: policy-id })
)

(define-read-only (get-farmer-premium-info (farmer principal))
  (default-to { total-paid: u0, policies-count: u0 }
              (map-get? farmer-premiums { farmer: farmer }))
)

(define-read-only (get-crop-risk-factor (crop-type (string-ascii 20)))
  (map-get? crop-risk-factors { crop-type: crop-type })
)

(define-read-only (get-insurance-pool-balance)
  (var-get insurance-pool)
)

;; Private functions
(define-private (is-valid-crop-type (crop-type (string-ascii 20)))
  (or (is-eq crop-type "wheat")
      (or (is-eq crop-type "corn")
          (or (is-eq crop-type "soybeans")
              (or (is-eq crop-type "rice")
                  (is-eq crop-type "cotton")))))
)

(define-private (calculate-premium (crop-type (string-ascii 20)) (coverage-amount uint))
  (match (get-crop-risk-factor crop-type)
    risk-data (/ (* coverage-amount (get base-premium-rate risk-data)) u100)
    (/ (* coverage-amount u5) u100) ;; Default 5% premium rate
  )
)

(define-private (assess-weather-damage
  (crop-type (string-ascii 20))
  (temperature int)
  (rainfall uint)
  (humidity uint))
  (match (get-crop-risk-factor crop-type)
    risk-data
    (let
      (
        (drought-damage (if (< rainfall (get drought-threshold risk-data)) u30 u0))
        (flood-damage (if (> rainfall (get flood-threshold risk-data)) u40 u0))
        (temp-damage (if (or (< temperature (get temperature-min risk-data))
                            (> temperature (get temperature-max risk-data))) u25 u0))
      )
      (+ drought-damage (+ flood-damage temp-damage))
    )
    u0
  )
)

;; Public functions
(define-public (initialize-crop-risk-factors)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Initialize risk factors for different crops
    (map-set crop-risk-factors
      { crop-type: "wheat" }
      {
        drought-threshold: u200, ;; mm rainfall
        flood-threshold: u800,
        temperature-min: 5, ;; Celsius
        temperature-max: 35,
        base-premium-rate: u4 ;; 4%
      }
    )

    (map-set crop-risk-factors
      { crop-type: "corn" }
      {
        drought-threshold: u300,
        flood-threshold: u900,
        temperature-min: 10,
        temperature-max: 40,
        base-premium-rate: u5 ;; 5%
      }
    )

    (map-set crop-risk-factors
      { crop-type: "rice" }
      {
        drought-threshold: u500,
        flood-threshold: u1200,
        temperature-min: 15,
        temperature-max: 38,
        base-premium-rate: u6 ;; 6%
      }
    )

    (ok true)
  )
)

(define-public (create-insurance-policy
  (crop-type (string-ascii 20))
  (coverage-amount uint)
  (location (string-ascii 50))
  (duration-blocks uint))
  (let
    (
      (policy-id (+ (var-get policy-counter) u1))
      (premium-amount (calculate-premium crop-type coverage-amount))
      (farmer-info (get-farmer-premium-info tx-sender))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-crop-type crop-type) ERR-INVALID-POLICY)
    (asserts! (> coverage-amount u0) ERR-INVALID-POLICY)
    (asserts! (> duration-blocks u0) ERR-INVALID-POLICY)

    ;; Transfer premium to contract
    (try! (stx-transfer? premium-amount tx-sender (as-contract tx-sender)))

    (map-set insurance-policies
      { policy-id: policy-id }
      {
        farmer: tx-sender,
        crop-type: crop-type,
        coverage-amount: coverage-amount,
        premium-paid: premium-amount,
        location: location,
        start-date: block-height,
        end-date: (+ block-height duration-blocks),
        status: "active"
      }
    )

    ;; Add premium to insurance pool
    (var-set insurance-pool (+ (var-get insurance-pool) premium-amount))

    ;; Update farmer premium info
    (map-set farmer-premiums
      { farmer: tx-sender }
      {
        total-paid: (+ (get total-paid farmer-info) premium-amount),
        policies-count: (+ (get policies-count farmer-info) u1)
      }
    )

    (var-set policy-counter policy-id)
    (ok policy-id)
  )
)

(define-public (submit-weather-data
  (location (string-ascii 50))
  (date uint)
  (temperature int)
  (rainfall uint)
  (humidity uint)
  (wind-speed uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED) ;; Only oracle can submit
    (asserts! (<= date block-height) ERR-INVALID-WEATHER-DATA)

    (map-set weather-data
      { location: location, date: date }
      {
        temperature: temperature,
        rainfall: rainfall,
        humidity: humidity,
        wind-speed: wind-speed,
        data-source: "satellite-oracle"
      }
    )
    (ok true)
  )
)

(define-public (file-insurance-claim (policy-id uint) (weather-event (string-ascii 30)))
  (let
    (
      (policy (unwrap! (get-policy policy-id) ERR-POLICY-NOT-FOUND))
      (farmer (get farmer policy))
      (location (get location policy))
      (crop-type (get crop-type policy))
      (coverage-amount (get coverage-amount policy))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq tx-sender farmer) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status policy) "active") ERR-INVALID-POLICY)
    (asserts! (and (>= block-height (get start-date policy))
                   (<= block-height (get end-date policy))) ERR-INVALID-POLICY)
    (asserts! (is-none (get-insurance-claim policy-id)) ERR-CLAIM-ALREADY-PROCESSED)

    ;; Get recent weather data for the location
    (match (get-weather-data location (- block-height u1))
      weather-info
      (let
        (
          (damage-percentage (assess-weather-damage
                             crop-type
                             (get temperature weather-info)
                             (get rainfall weather-info)
                             (get humidity weather-info)))
          (payout-amount (/ (* coverage-amount damage-percentage) u100))
        )
        (asserts! (> damage-percentage u0) ERR-INVALID-WEATHER-DATA)
        (asserts! (>= (var-get insurance-pool) payout-amount) ERR-INSUFFICIENT-POOL)

        ;; Record the claim
        (map-set insurance-claims
          { policy-id: policy-id }
          {
            claim-amount: coverage-amount,
            weather-event: weather-event,
            claim-date: block-height,
            status: "approved",
            payout-amount: payout-amount
          }
        )

        ;; Process payout
        (try! (as-contract (stx-transfer? payout-amount tx-sender farmer)))
        (var-set insurance-pool (- (var-get insurance-pool) payout-amount))

        ;; Update policy status
        (map-set insurance-policies
          { policy-id: policy-id }
          (merge policy { status: "claimed" })
        )

        (ok payout-amount)
      )
      ERR-INVALID-WEATHER-DATA
    )
  )
)

(define-public (add-to-insurance-pool (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-POLICY)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set insurance-pool (+ (var-get insurance-pool) amount))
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
