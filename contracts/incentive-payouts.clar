;; Incentive Payouts Contract
;; Dynamic $/kWh shifted with bonuses for coincidence with peaks
;; Calculates and distributes performance-based payments to EV drivers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-insufficient-balance (err u302))
(define-constant err-already-claimed (err u303))
(define-constant err-invalid-amount (err u304))
(define-constant err-unauthorized (err u305))
(define-constant err-payout-not-ready (err u306))
(define-constant err-invalid-rate (err u307))

;; Base rate in micro-STX per kWh (1 STX = 1,000,000 micro-STX)
(define-constant base-rate-per-kwh u100000)

;; Bonus multipliers (in basis points, 10000 = 1x)
(define-constant peak-coincidence-bonus u15000) ;; 1.5x
(define-constant high-performance-bonus u12000) ;; 1.2x
(define-constant consistency-bonus u11000) ;; 1.1x

;; Data Variables
(define-data-var contract-admin principal contract-owner)
(define-data-var treasury-balance uint u0)
(define-data-var total-payouts-made uint u0)
(define-data-var total-drivers-paid uint u0)
(define-data-var current-rate-per-kwh uint base-rate-per-kwh)
(define-data-var system-active bool true)

;; Data Maps

;; Payout records by driver and event
(define-map payout-records
  { driver: principal, event-id: uint }
  {
    kw-shed: uint,
    base-payout: uint,
    bonus-amount: uint,
    total-payout: uint,
    claimed: bool,
    claim-date: uint,
    rate-applied: uint
  }
)

;; Driver payout history and totals
(define-map driver-payouts
  { driver: principal }
  {
    total-earned: uint,
    total-claimed: uint,
    pending-amount: uint,
    events-count: uint,
    last-payout: uint
  }
)

;; Event payout pool
(define-map event-payout-pools
  { event-id: uint }
  {
    total-allocated: uint,
    total-distributed: uint,
    participants-paid: uint,
    pool-active: bool,
    created-at: uint
  }
)

;; Bonus eligibility tracking
(define-map bonus-eligibility
  { driver: principal, event-id: uint }
  {
    peak-coincidence: bool,
    high-performance: bool,
    consistency-bonus: bool,
    total-bonus-multiplier: uint
  }
)

;; Treasury deposits tracking
(define-map treasury-deposits
  { deposit-id: uint }
  {
    amount: uint,
    depositor: principal,
    timestamp: uint
  }
)

(define-data-var next-deposit-id uint u1)

;; Read-only functions

;; Get payout record for driver and event
(define-read-only (get-payout-record (driver principal) (event-id uint))
  (ok (map-get? payout-records { driver: driver, event-id: event-id }))
)

;; Get driver total payouts
(define-read-only (get-driver-payouts (driver principal))
  (ok (map-get? driver-payouts { driver: driver }))
)

;; Get event payout pool details
(define-read-only (get-event-pool (event-id uint))
  (ok (map-get? event-payout-pools { event-id: event-id }))
)

;; Get bonus eligibility
(define-read-only (get-bonus-eligibility (driver principal) (event-id uint))
  (ok (map-get? bonus-eligibility { driver: driver, event-id: event-id }))
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
  (ok (var-get treasury-balance))
)

;; Get current rate per kWh
(define-read-only (get-current-rate)
  (ok (var-get current-rate-per-kwh))
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    treasury-balance: (var-get treasury-balance),
    total-payouts-made: (var-get total-payouts-made),
    total-drivers-paid: (var-get total-drivers-paid),
    current-rate: (var-get current-rate-per-kwh),
    system-active: (var-get system-active)
  })
)

;; Calculate potential payout for given kW shed
(define-read-only (calculate-payout (kw-shed uint) (has-peak-bonus bool) (has-performance-bonus bool))
  (let
    (
      (base-amount (* kw-shed (var-get current-rate-per-kwh)))
      (peak-bonus (if has-peak-bonus (/ (* base-amount (- peak-coincidence-bonus u10000)) u10000) u0))
      (perf-bonus (if has-performance-bonus (/ (* base-amount (- high-performance-bonus u10000)) u10000) u0))
      (total-bonus (+ peak-bonus perf-bonus))
    )
    (ok {
      base-amount: base-amount,
      bonus-amount: total-bonus,
      total-payout: (+ base-amount total-bonus)
    })
  )
)

;; Public functions

;; Deposit funds to treasury
(define-public (deposit-to-treasury (amount uint))
  (let
    (
      (deposit-id (var-get next-deposit-id))
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set treasury-deposits
      { deposit-id: deposit-id }
      {
        amount: amount,
        depositor: tx-sender,
        timestamp: stacks-block-height
      }
    )
    
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    (var-set next-deposit-id (+ deposit-id u1))
    (ok deposit-id)
  )
)

;; Create payout pool for an event
(define-public (create-event-pool (event-id uint) (allocated-amount uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    (asserts! (>= (var-get treasury-balance) allocated-amount) err-insufficient-balance)
    (asserts! (is-none (map-get? event-payout-pools { event-id: event-id })) err-not-found)
    
    (map-set event-payout-pools
      { event-id: event-id }
      {
        total-allocated: allocated-amount,
        total-distributed: u0,
        participants-paid: u0,
        pool-active: true,
        created-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Calculate and record payout for driver
(define-public (calculate-driver-payout
  (driver principal)
  (event-id uint)
  (kw-shed uint)
  (peak-bonus bool)
  (performance-bonus bool)
)
  (let
    (
      (base-amount (* kw-shed (var-get current-rate-per-kwh)))
      (peak-bonus-amt (if peak-bonus (/ (* base-amount (- peak-coincidence-bonus u10000)) u10000) u0))
      (perf-bonus-amt (if performance-bonus (/ (* base-amount (- high-performance-bonus u10000)) u10000) u0))
      (total-bonus (+ peak-bonus-amt perf-bonus-amt))
      (total-payout (+ base-amount total-bonus))
      (pool-data (unwrap! (map-get? event-payout-pools { event-id: event-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    (asserts! (is-none (map-get? payout-records { driver: driver, event-id: event-id })) err-already-claimed)
    (asserts! (get pool-active pool-data) err-payout-not-ready)
    
    ;; Record payout
    (map-set payout-records
      { driver: driver, event-id: event-id }
      {
        kw-shed: kw-shed,
        base-payout: base-amount,
        bonus-amount: total-bonus,
        total-payout: total-payout,
        claimed: false,
        claim-date: u0,
        rate-applied: (var-get current-rate-per-kwh)
      }
    )
    
    ;; Record bonus eligibility
    (map-set bonus-eligibility
      { driver: driver, event-id: event-id }
      {
        peak-coincidence: peak-bonus,
        high-performance: performance-bonus,
        consistency-bonus: false,
        total-bonus-multiplier: (+ (if peak-bonus peak-coincidence-bonus u0)
                                    (if performance-bonus high-performance-bonus u0))
      }
    )
    
    ;; Update driver totals
    (match (map-get? driver-payouts { driver: driver })
      existing (map-set driver-payouts
        { driver: driver }
        (merge existing {
          total-earned: (+ (get total-earned existing) total-payout),
          pending-amount: (+ (get pending-amount existing) total-payout),
          events-count: (+ (get events-count existing) u1)
        })
      )
      (map-set driver-payouts
        { driver: driver }
        {
          total-earned: total-payout,
          total-claimed: u0,
          pending-amount: total-payout,
          events-count: u1,
          last-payout: u0
        }
      )
    )
    
    (ok total-payout)
  )
)

;; Claim payout for a specific event
(define-public (claim-payout (event-id uint))
  (let
    (
      (payout-data (unwrap! (map-get? payout-records { driver: tx-sender, event-id: event-id }) err-not-found))
      (payout-amount (get total-payout payout-data))
      (pool-data (unwrap! (map-get? event-payout-pools { event-id: event-id }) err-not-found))
    )
    (asserts! (not (get claimed payout-data)) err-already-claimed)
    (asserts! (>= (var-get treasury-balance) payout-amount) err-insufficient-balance)
    (asserts! (get pool-active pool-data) err-payout-not-ready)
    
    ;; Transfer payout
    (try! (as-contract (stx-transfer? payout-amount tx-sender tx-sender)))
    
    ;; Update payout record
    (map-set payout-records
      { driver: tx-sender, event-id: event-id }
      (merge payout-data {
        claimed: true,
        claim-date: stacks-block-height
      })
    )
    
    ;; Update driver totals
    (match (map-get? driver-payouts { driver: tx-sender })
      driver-data (map-set driver-payouts
        { driver: tx-sender }
        (merge driver-data {
          total-claimed: (+ (get total-claimed driver-data) payout-amount),
          pending-amount: (- (get pending-amount driver-data) payout-amount),
          last-payout: stacks-block-height
        })
      )
      false
    )
    
    ;; Update pool totals
    (map-set event-payout-pools
      { event-id: event-id }
      (merge pool-data {
        total-distributed: (+ (get total-distributed pool-data) payout-amount),
        participants-paid: (+ (get participants-paid pool-data) u1)
      })
    )
    
    ;; Update global stats
    (var-set treasury-balance (- (var-get treasury-balance) payout-amount))
    (var-set total-payouts-made (+ (var-get total-payouts-made) payout-amount))
    (var-set total-drivers-paid (+ (var-get total-drivers-paid) u1))
    
    (ok payout-amount)
  )
)

;; Update rate per kWh
(define-public (update-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    (asserts! (> new-rate u0) err-invalid-rate)
    (var-set current-rate-per-kwh new-rate)
    (ok new-rate)
  )
)

;; Close event pool
(define-public (close-event-pool (event-id uint))
  (let
    (
      (pool-data (unwrap! (map-get? event-payout-pools { event-id: event-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    
    (map-set event-payout-pools
      { event-id: event-id }
      (merge pool-data { pool-active: false })
    )
    (ok true)
  )
)

;; Toggle system status
(define-public (toggle-system-status)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    (var-set system-active (not (var-get system-active)))
    (ok (var-get system-active))
  )
)

;; Transfer admin rights
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

;; title: incentive-payouts
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

