;; Grid Intensity Oracle Contract
;; CI/kWh from marginal emissions models by region and time
;; Provides real-time carbon intensity data for EV charging optimization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-region (err u101))
(define-constant err-invalid-intensity (err u102))
(define-constant err-data-not-found (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-timestamp (err u105))

;; Maximum carbon intensity value (gCO2/kWh)
(define-constant max-carbon-intensity u1000)

;; Data Variables
(define-data-var oracle-admin principal contract-owner)
(define-data-var total-regions uint u0)
(define-data-var total-data-points uint u0)
(define-data-var oracle-active bool true)

;; Data Maps

;; Store carbon intensity data by region and timestamp
(define-map carbon-intensity-data
  { region: (string-ascii 50), timestamp: uint }
  {
    intensity: uint,
    marginal-emissions: uint,
    updated-by: principal,
    verified: bool
  }
)

;; Store region metadata
(define-map region-info
  { region: (string-ascii 50) }
  {
    region-name: (string-ascii 100),
    country: (string-ascii 50),
    active: bool,
    data-count: uint,
    last-update: uint
  }
)

;; Track authorized data providers
(define-map authorized-providers
  { provider: principal }
  { authorized: bool, data-submissions: uint }
)

;; Historical averages by region
(define-map region-averages
  { region: (string-ascii 50), period: uint }
  {
    avg-intensity: uint,
    min-intensity: uint,
    max-intensity: uint,
    sample-count: uint
  }
)

;; Read-only functions

;; Get carbon intensity for a specific region and time
(define-read-only (get-carbon-intensity (region (string-ascii 50)) (timestamp uint))
  (ok (map-get? carbon-intensity-data { region: region, timestamp: timestamp }))
)

;; Get region information
(define-read-only (get-region-info (region (string-ascii 50)))
  (ok (map-get? region-info { region: region }))
)

;; Get current carbon intensity (most recent data point)
(define-read-only (get-current-intensity (region (string-ascii 50)))
  (let
    (
      (region-data (unwrap! (map-get? region-info { region: region }) err-invalid-region))
      (last-update (get last-update region-data))
    )
    (ok (map-get? carbon-intensity-data { region: region, timestamp: last-update }))
  )
)

;; Check if a provider is authorized
(define-read-only (is-authorized-provider (provider principal))
  (default-to false (get authorized (map-get? authorized-providers { provider: provider })))
)

;; Get region average for a specific period
(define-read-only (get-region-average (region (string-ascii 50)) (period uint))
  (ok (map-get? region-averages { region: region, period: period }))
)

;; Get oracle status
(define-read-only (get-oracle-status)
  (ok {
    admin: (var-get oracle-admin),
    active: (var-get oracle-active),
    total-regions: (var-get total-regions),
    total-data-points: (var-get total-data-points)
  })
)

;; Get total data points
(define-read-only (get-total-data-points)
  (ok (var-get total-data-points))
)

;; Public functions

;; Register a new region
(define-public (register-region 
  (region (string-ascii 50))
  (region-name (string-ascii 100))
  (country (string-ascii 50))
)
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-admin)) err-owner-only)
    (asserts! (is-none (map-get? region-info { region: region })) err-invalid-region)
    
    (map-set region-info
      { region: region }
      {
        region-name: region-name,
        country: country,
        active: true,
        data-count: u0,
        last-update: u0
      }
    )
    
    (var-set total-regions (+ (var-get total-regions) u1))
    (ok true)
  )
)

;; Submit carbon intensity data
(define-public (submit-intensity-data
  (region (string-ascii 50))
  (timestamp uint)
  (intensity uint)
  (marginal-emissions uint)
)
  (let
    (
      (region-data (unwrap! (map-get? region-info { region: region }) err-invalid-region))
    )
    (asserts! (var-get oracle-active) err-unauthorized)
    (asserts! (is-authorized-provider tx-sender) err-unauthorized)
    (asserts! (<= intensity max-carbon-intensity) err-invalid-intensity)
    (asserts! (> timestamp u0) err-invalid-timestamp)
    (asserts! (get active region-data) err-invalid-region)
    
    ;; Store the carbon intensity data
    (map-set carbon-intensity-data
      { region: region, timestamp: timestamp }
      {
        intensity: intensity,
        marginal-emissions: marginal-emissions,
        updated-by: tx-sender,
        verified: true
      }
    )
    
    ;; Update region info
    (map-set region-info
      { region: region }
      (merge region-data {
        data-count: (+ (get data-count region-data) u1),
        last-update: timestamp
      })
    )
    
    ;; Update provider stats
    (match (map-get? authorized-providers { provider: tx-sender })
      provider-data (map-set authorized-providers
        { provider: tx-sender }
        (merge provider-data { data-submissions: (+ (get data-submissions provider-data) u1) })
      )
      false
    )
    
    (var-set total-data-points (+ (var-get total-data-points) u1))
    (ok true)
  )
)

;; Authorize a data provider
(define-public (authorize-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-admin)) err-owner-only)
    
    (map-set authorized-providers
      { provider: provider }
      { authorized: true, data-submissions: u0 }
    )
    (ok true)
  )
)

;; Revoke provider authorization
(define-public (revoke-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-admin)) err-owner-only)
    
    (map-set authorized-providers
      { provider: provider }
      { authorized: false, data-submissions: u0 }
    )
    (ok true)
  )
)

;; Update region average for a period
(define-public (update-region-average
  (region (string-ascii 50))
  (period uint)
  (avg-intensity uint)
  (min-intensity uint)
  (max-intensity uint)
  (sample-count uint)
)
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-admin)) err-owner-only)
    (asserts! (is-some (map-get? region-info { region: region })) err-invalid-region)
    
    (map-set region-averages
      { region: region, period: period }
      {
        avg-intensity: avg-intensity,
        min-intensity: min-intensity,
        max-intensity: max-intensity,
        sample-count: sample-count
      }
    )
    (ok true)
  )
)

;; Toggle region active status
(define-public (toggle-region-status (region (string-ascii 50)))
  (let
    (
      (region-data (unwrap! (map-get? region-info { region: region }) err-invalid-region))
    )
    (asserts! (is-eq tx-sender (var-get oracle-admin)) err-owner-only)
    
    (map-set region-info
      { region: region }
      (merge region-data { active: (not (get active region-data)) })
    )
    (ok true)
  )
)

;; Toggle oracle active status
(define-public (toggle-oracle-status)
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-admin)) err-owner-only)
    (var-set oracle-active (not (var-get oracle-active)))
    (ok (var-get oracle-active))
  )
)

;; Transfer admin rights
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-admin)) err-owner-only)
    (var-set oracle-admin new-admin)
    (ok true)
  )
)

;; title: grid-intensity-oracle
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

