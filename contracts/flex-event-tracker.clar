;; Flex Event Tracker Contract
;; Enrollments, opt-ins, and verified kW shed per event
;; Tracks demand response participation and performance metrics

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-enrolled (err u202))
(define-constant err-not-enrolled (err u203))
(define-constant err-event-not-active (err u204))
(define-constant err-already-opted-in (err u205))
(define-constant err-invalid-kw (err u206))
(define-constant err-unauthorized (err u207))
(define-constant err-event-ended (err u208))

;; Maximum kW shed value
(define-constant max-kw-shed u1000)

;; Data Variables
(define-data-var contract-admin principal contract-owner)
(define-data-var total-drivers uint u0)
(define-data-var total-events uint u0)
(define-data-var total-kw-shed uint u0)
(define-data-var system-active bool true)

;; Data Maps

;; Driver enrollment data
(define-map driver-enrollments
  { driver: principal }
  {
    enrolled: bool,
    enrollment-date: uint,
    region: (string-ascii 50),
    vehicle-capacity: uint,
    total-events-participated: uint,
    total-kw-shed: uint
  }
)

;; Flex event data
(define-map flex-events
  { event-id: uint }
  {
    event-name: (string-ascii 100),
    region: (string-ascii 50),
    start-time: uint,
    end-time: uint,
    target-kw-reduction: uint,
    actual-kw-reduction: uint,
    participants: uint,
    active: bool,
    created-by: principal
  }
)

;; Event participation tracking
(define-map event-participation
  { event-id: uint, driver: principal }
  {
    opted-in: bool,
    opt-in-time: uint,
    baseline-usage: uint,
    actual-usage: uint,
    kw-shed: uint,
    verified: bool,
    verified-by: principal
  }
)

;; Event performance by driver
(define-map driver-event-history
  { driver: principal, event-id: uint }
  {
    participation-date: uint,
    performance-score: uint,
    kw-shed: uint,
    incentive-earned: uint
  }
)

;; Authorized verifiers
(define-map authorized-verifiers
  { verifier: principal }
  { authorized: bool, verifications-count: uint }
)

;; Read-only functions

;; Get driver enrollment status
(define-read-only (get-driver-enrollment (driver principal))
  (ok (map-get? driver-enrollments { driver: driver }))
)

;; Get flex event details
(define-read-only (get-flex-event (event-id uint))
  (ok (map-get? flex-events { event-id: event-id }))
)

;; Get event participation details
(define-read-only (get-event-participation (event-id uint) (driver principal))
  (ok (map-get? event-participation { event-id: event-id, driver: driver }))
)

;; Get driver event history
(define-read-only (get-driver-history (driver principal) (event-id uint))
  (ok (map-get? driver-event-history { driver: driver, event-id: event-id }))
)

;; Check if driver is enrolled
(define-read-only (is-driver-enrolled (driver principal))
  (default-to false (get enrolled (map-get? driver-enrollments { driver: driver })))
)

;; Check if verifier is authorized
(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false (get authorized (map-get? authorized-verifiers { verifier: verifier })))
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-drivers: (var-get total-drivers),
    total-events: (var-get total-events),
    total-kw-shed: (var-get total-kw-shed),
    system-active: (var-get system-active)
  })
)

;; Get total events
(define-read-only (get-total-events)
  (ok (var-get total-events))
)

;; Public functions

;; Enroll a driver in the program
(define-public (enroll-driver
  (region (string-ascii 50))
  (vehicle-capacity uint)
)
  (begin
    (asserts! (var-get system-active) err-unauthorized)
    (asserts! (is-none (map-get? driver-enrollments { driver: tx-sender })) err-already-enrolled)
    
    (map-set driver-enrollments
      { driver: tx-sender }
      {
        enrolled: true,
        enrollment-date: stacks-block-height,
        region: region,
        vehicle-capacity: vehicle-capacity,
        total-events-participated: u0,
        total-kw-shed: u0
      }
    )
    
    (var-set total-drivers (+ (var-get total-drivers) u1))
    (ok true)
  )
)

;; Create a new flex event
(define-public (create-flex-event
  (event-name (string-ascii 100))
  (region (string-ascii 50))
  (start-time uint)
  (end-time uint)
  (target-kw-reduction uint)
)
  (let
    (
      (event-id (+ (var-get total-events) u1))
    )
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    (asserts! (< start-time end-time) err-event-not-active)
    
    (map-set flex-events
      { event-id: event-id }
      {
        event-name: event-name,
        region: region,
        start-time: start-time,
        end-time: end-time,
        target-kw-reduction: target-kw-reduction,
        actual-kw-reduction: u0,
        participants: u0,
        active: true,
        created-by: tx-sender
      }
    )
    
    (var-set total-events event-id)
    (ok event-id)
  )
)

;; Opt into a flex event
(define-public (opt-in-event
  (event-id uint)
  (baseline-usage uint)
)
  (let
    (
      (driver-data (unwrap! (map-get? driver-enrollments { driver: tx-sender }) err-not-enrolled))
      (event-data (unwrap! (map-get? flex-events { event-id: event-id }) err-not-found))
    )
    (asserts! (get enrolled driver-data) err-not-enrolled)
    (asserts! (get active event-data) err-event-not-active)
    (asserts! (is-none (map-get? event-participation { event-id: event-id, driver: tx-sender })) err-already-opted-in)
    
    (map-set event-participation
      { event-id: event-id, driver: tx-sender }
      {
        opted-in: true,
        opt-in-time: stacks-block-height,
        baseline-usage: baseline-usage,
        actual-usage: u0,
        kw-shed: u0,
        verified: false,
        verified-by: contract-owner
      }
    )
    
    ;; Update event participants count
    (map-set flex-events
      { event-id: event-id }
      (merge event-data { participants: (+ (get participants event-data) u1) })
    )
    
    (ok true)
  )
)

;; Verify and record kW shed for a participant
(define-public (verify-kw-shed
  (event-id uint)
  (driver principal)
  (actual-usage uint)
  (kw-shed uint)
)
  (let
    (
      (participation-data (unwrap! (map-get? event-participation { event-id: event-id, driver: driver }) err-not-found))
      (event-data (unwrap! (map-get? flex-events { event-id: event-id }) err-not-found))
      (driver-data (unwrap! (map-get? driver-enrollments { driver: driver }) err-not-enrolled))
    )
    (asserts! (is-authorized-verifier tx-sender) err-unauthorized)
    (asserts! (<= kw-shed max-kw-shed) err-invalid-kw)
    (asserts! (get opted-in participation-data) err-not-enrolled)
    
    ;; Update participation data
    (map-set event-participation
      { event-id: event-id, driver: driver }
      (merge participation-data {
        actual-usage: actual-usage,
        kw-shed: kw-shed,
        verified: true,
        verified-by: tx-sender
      })
    )
    
    ;; Update event totals
    (map-set flex-events
      { event-id: event-id }
      (merge event-data {
        actual-kw-reduction: (+ (get actual-kw-reduction event-data) kw-shed)
      })
    )
    
    ;; Update driver totals
    (map-set driver-enrollments
      { driver: driver }
      (merge driver-data {
        total-events-participated: (+ (get total-events-participated driver-data) u1),
        total-kw-shed: (+ (get total-kw-shed driver-data) kw-shed)
      })
    )
    
    ;; Record in history
    (map-set driver-event-history
      { driver: driver, event-id: event-id }
      {
        participation-date: stacks-block-height,
        performance-score: (if (> kw-shed u0) u100 u0),
        kw-shed: kw-shed,
        incentive-earned: u0
      }
    )
    
    ;; Update verifier stats
    (match (map-get? authorized-verifiers { verifier: tx-sender })
      verifier-data (map-set authorized-verifiers
        { verifier: tx-sender }
        (merge verifier-data { verifications-count: (+ (get verifications-count verifier-data) u1) })
      )
      false
    )
    
    (var-set total-kw-shed (+ (var-get total-kw-shed) kw-shed))
    (ok true)
  )
)

;; Authorize a verifier
(define-public (authorize-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    
    (map-set authorized-verifiers
      { verifier: verifier }
      { authorized: true, verifications-count: u0 }
    )
    (ok true)
  )
)

;; Revoke verifier authorization
(define-public (revoke-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    
    (map-set authorized-verifiers
      { verifier: verifier }
      { authorized: false, verifications-count: u0 }
    )
    (ok true)
  )
)

;; End a flex event
(define-public (end-flex-event (event-id uint))
  (let
    (
      (event-data (unwrap! (map-get? flex-events { event-id: event-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get contract-admin)) err-owner-only)
    (asserts! (get active event-data) err-event-ended)
    
    (map-set flex-events
      { event-id: event-id }
      (merge event-data { active: false })
    )
    (ok true)
  )
)

;; Toggle system active status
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

;; title: flex-event-tracker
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

