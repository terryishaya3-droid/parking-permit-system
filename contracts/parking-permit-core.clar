;; Crypto-Backed City Parking Permit Management System
;; A decentralized solution for managing city parking permits with blockchain transparency

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-zone (err u103))
(define-constant err-insufficient-payment (err u104))
(define-constant err-permit-expired (err u105))
(define-constant err-zone-full (err u106))
(define-constant err-invalid-duration (err u107))
(define-constant err-already-exists (err u108))
(define-constant err-permit-revoked (err u109))
(define-constant err-zone-inactive (err u110))

;; Data Variables
(define-data-var permit-counter uint u0)
(define-data-var zone-counter uint u0)
(define-data-var total-revenue uint u0)
(define-data-var contract-paused bool false)

;; Data Maps

;; Parking permit details
(define-map permits
  { permit-id: uint }
  {
    owner: principal,
    zone-id: uint,
    vehicle-id: (string-ascii 50),
    start-block: uint,
    end-block: uint,
    total-paid: uint,
    active: bool,
    revoked: bool,
    transfer-count: uint
  }
)

;; Parking zone configuration
(define-map zones
  { zone-id: uint }
  {
    zone-name: (string-ascii 100),
    hourly-rate: uint,
    max-capacity: uint,
    current-occupancy: uint,
    active: bool,
    created-at: uint
  }
)

;; Track permits by owner
(define-map owner-permits
  { owner: principal, permit-id: uint }
  { exists: bool }
)

;; Track permits by vehicle
(define-map vehicle-permits
  { vehicle-id: (string-ascii 50) }
  { current-permit-id: uint, active: bool }
)

;; Zone statistics
(define-map zone-stats
  { zone-id: uint }
  {
    total-permits-issued: uint,
    total-revenue: uint,
    active-permits: uint
  }
)

;; Administrative functions

;; Create a new parking zone
(define-public (create-zone (zone-name (string-ascii 100)) (hourly-rate uint) (max-capacity uint))
  (let
    (
      (new-zone-id (+ (var-get zone-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> hourly-rate u0) (err u111))
    (asserts! (> max-capacity u0) (err u112))
    
    (map-set zones
      { zone-id: new-zone-id }
      {
        zone-name: zone-name,
        hourly-rate: hourly-rate,
        max-capacity: max-capacity,
        current-occupancy: u0,
        active: true,
        created-at: stacks-block-height
      }
    )
    
    (map-set zone-stats
      { zone-id: new-zone-id }
      {
        total-permits-issued: u0,
        total-revenue: u0,
        active-permits: u0
      }
    )
    
    (var-set zone-counter new-zone-id)
    (ok new-zone-id)
  )
)

;; Update zone hourly rate
(define-public (update-zone-rate (zone-id uint) (new-rate uint))
  (let
    (
      (zone (unwrap! (map-get? zones { zone-id: zone-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-rate u0) (err u111))
    
    (map-set zones
      { zone-id: zone-id }
      (merge zone { hourly-rate: new-rate })
    )
    (ok true)
  )
)

;; Toggle zone active status
(define-public (toggle-zone-status (zone-id uint))
  (let
    (
      (zone (unwrap! (map-get? zones { zone-id: zone-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set zones
      { zone-id: zone-id }
      (merge zone { active: (not (get active zone)) })
    )
    (ok true)
  )
)

;; Update zone capacity
(define-public (update-zone-capacity (zone-id uint) (new-capacity uint))
  (let
    (
      (zone (unwrap! (map-get? zones { zone-id: zone-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= new-capacity (get current-occupancy zone)) (err u113))
    
    (map-set zones
      { zone-id: zone-id }
      (merge zone { max-capacity: new-capacity })
    )
    (ok true)
  )
)

;; Core permit functions

;; Register a new parking permit
(define-public (register-permit (zone-id uint) (vehicle-id (string-ascii 50)) (duration-hours uint))
  (let
    (
      (zone (unwrap! (map-get? zones { zone-id: zone-id }) err-invalid-zone))
      (new-permit-id (+ (var-get permit-counter) u1))
      (cost (calculate-permit-cost zone-id duration-hours))
      (duration-blocks (* duration-hours u10))
      (vehicle-permit (map-get? vehicle-permits { vehicle-id: vehicle-id }))
      (stats (default-to 
        { total-permits-issued: u0, total-revenue: u0, active-permits: u0 }
        (map-get? zone-stats { zone-id: zone-id })
      ))
    )
    (asserts! (not (var-get contract-paused)) (err u114))
    (asserts! (get active zone) err-zone-inactive)
    (asserts! (> duration-hours u0) err-invalid-duration)
    (asserts! (< (get current-occupancy zone) (get max-capacity zone)) err-zone-full)
    (asserts! (is-none vehicle-permit) err-already-exists)
    
    (try! (stx-transfer? cost tx-sender contract-owner))
    
    (map-set permits
      { permit-id: new-permit-id }
      {
        owner: tx-sender,
        zone-id: zone-id,
        vehicle-id: vehicle-id,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration-blocks),
        total-paid: cost,
        active: true,
        revoked: false,
        transfer-count: u0
      }
    )
    
    (map-set owner-permits
      { owner: tx-sender, permit-id: new-permit-id }
      { exists: true }
    )
    
    (map-set vehicle-permits
      { vehicle-id: vehicle-id }
      { current-permit-id: new-permit-id, active: true }
    )
    
    (map-set zones
      { zone-id: zone-id }
      (merge zone { current-occupancy: (+ (get current-occupancy zone) u1) })
    )
    
    (map-set zone-stats
      { zone-id: zone-id }
      {
        total-permits-issued: (+ (get total-permits-issued stats) u1),
        total-revenue: (+ (get total-revenue stats) cost),
        active-permits: (+ (get active-permits stats) u1)
      }
    )
    
    (var-set permit-counter new-permit-id)
    (var-set total-revenue (+ (var-get total-revenue) cost))
    (ok new-permit-id)
  )
)

;; Renew an existing permit
(define-public (renew-permit (permit-id uint) (additional-hours uint))
  (let
    (
      (permit (unwrap! (map-get? permits { permit-id: permit-id }) err-not-found))
      (zone (unwrap! (map-get? zones { zone-id: (get zone-id permit) }) err-invalid-zone))
      (cost (calculate-permit-cost (get zone-id permit) additional-hours))
      (additional-blocks (* additional-hours u10))
      (stats (unwrap! (map-get? zone-stats { zone-id: (get zone-id permit) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner permit)) err-unauthorized)
    (asserts! (get active permit) err-permit-expired)
    (asserts! (not (get revoked permit)) err-permit-revoked)
    (asserts! (> additional-hours u0) err-invalid-duration)
    
    (try! (stx-transfer? cost tx-sender contract-owner))
    
    (map-set permits
      { permit-id: permit-id }
      (merge permit {
        end-block: (+ (get end-block permit) additional-blocks),
        total-paid: (+ (get total-paid permit) cost)
      })
    )
    
    (map-set zone-stats
      { zone-id: (get zone-id permit) }
      (merge stats { total-revenue: (+ (get total-revenue stats) cost) })
    )
    
    (var-set total-revenue (+ (var-get total-revenue) cost))
    (ok true)
  )
)

;; Transfer permit to another owner
(define-public (transfer-permit (permit-id uint) (new-owner principal))
  (let
    (
      (permit (unwrap! (map-get? permits { permit-id: permit-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner permit)) err-unauthorized)
    (asserts! (get active permit) err-permit-expired)
    (asserts! (not (get revoked permit)) err-permit-revoked)
    (asserts! (not (is-eq new-owner tx-sender)) (err u115))
    
    (map-delete owner-permits { owner: tx-sender, permit-id: permit-id })
    
    (map-set owner-permits
      { owner: new-owner, permit-id: permit-id }
      { exists: true }
    )
    
    (map-set permits
      { permit-id: permit-id }
      (merge permit {
        owner: new-owner,
        transfer-count: (+ (get transfer-count permit) u1)
      })
    )
    
    (ok true)
  )
)

;; Revoke a permit (admin only)
(define-public (revoke-permit (permit-id uint))
  (let
    (
      (permit (unwrap! (map-get? permits { permit-id: permit-id }) err-not-found))
      (zone (unwrap! (map-get? zones { zone-id: (get zone-id permit) }) err-invalid-zone))
      (stats (unwrap! (map-get? zone-stats { zone-id: (get zone-id permit) }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active permit) err-permit-expired)
    (asserts! (not (get revoked permit)) err-permit-revoked)
    
    (map-set permits
      { permit-id: permit-id }
      (merge permit { active: false, revoked: true })
    )
    
    (map-set vehicle-permits
      { vehicle-id: (get vehicle-id permit) }
      { current-permit-id: permit-id, active: false }
    )
    
    (map-set zones
      { zone-id: (get zone-id permit) }
      (merge zone { current-occupancy: (- (get current-occupancy zone) u1) })
    )
    
    (map-set zone-stats
      { zone-id: (get zone-id permit) }
      (merge stats { active-permits: (- (get active-permits stats) u1) })
    )
    
    (ok true)
  )
)

;; Deactivate expired permit
(define-public (deactivate-expired-permit (permit-id uint))
  (let
    (
      (permit (unwrap! (map-get? permits { permit-id: permit-id }) err-not-found))
      (zone (unwrap! (map-get? zones { zone-id: (get zone-id permit) }) err-invalid-zone))
      (stats (unwrap! (map-get? zone-stats { zone-id: (get zone-id permit) }) err-not-found))
    )
    (asserts! (get active permit) err-permit-expired)
    (asserts! (>= stacks-block-height (get end-block permit)) (err u116))
    
    (map-set permits
      { permit-id: permit-id }
      (merge permit { active: false })
    )
    
    (map-set vehicle-permits
      { vehicle-id: (get vehicle-id permit) }
      { current-permit-id: permit-id, active: false }
    )
    
    (map-set zones
      { zone-id: (get zone-id permit) }
      (merge zone { current-occupancy: (- (get current-occupancy zone) u1) })
    )
    
    (map-set zone-stats
      { zone-id: (get zone-id permit) }
      (merge stats { active-permits: (- (get active-permits stats) u1) })
    )
    
    (ok true)
  )
)

;; Toggle contract pause status
(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Read-only functions

;; Calculate permit cost based on zone and duration
(define-read-only (calculate-permit-cost (zone-id uint) (duration-hours uint))
  (let
    (
      (zone (unwrap! (map-get? zones { zone-id: zone-id }) u0))
    )
    (* (get hourly-rate zone) duration-hours)
  )
)

;; Get permit details
(define-read-only (get-permit-details (permit-id uint))
  (map-get? permits { permit-id: permit-id })
)

;; Get zone information
(define-read-only (get-zone-info (zone-id uint))
  (map-get? zones { zone-id: zone-id })
)

;; Get zone statistics
(define-read-only (get-zone-stats (zone-id uint))
  (map-get? zone-stats { zone-id: zone-id })
)

;; Check if permit is currently valid
(define-read-only (is-permit-valid (permit-id uint))
  (match (map-get? permits { permit-id: permit-id })
    permit
      (and
        (get active permit)
        (not (get revoked permit))
        (< stacks-block-height (get end-block permit))
      )
    false
  )
)

;; Check if owner has specific permit
(define-read-only (has-permit (owner principal) (permit-id uint))
  (default-to
    false
    (get exists (map-get? owner-permits { owner: owner, permit-id: permit-id }))
  )
)

;; Get vehicle's current permit
(define-read-only (get-vehicle-permit (vehicle-id (string-ascii 50)))
  (map-get? vehicle-permits { vehicle-id: vehicle-id })
)

;; Get total permits issued
(define-read-only (get-total-permits)
  (var-get permit-counter)
)

;; Get total zones created
(define-read-only (get-total-zones)
  (var-get zone-counter)
)

;; Get total revenue collected
(define-read-only (get-total-revenue)
  (var-get total-revenue)
)

;; Get contract owner
(define-read-only (get-contract-owner)
  contract-owner
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

;; Get remaining validity blocks for a permit
(define-read-only (get-remaining-blocks (permit-id uint))
  (match (map-get? permits { permit-id: permit-id })
    permit
      (if (>= stacks-block-height (get end-block permit))
        u0
        (- (get end-block permit) stacks-block-height)
      )
    u0
  )
)

;; Check zone availability
(define-read-only (is-zone-available (zone-id uint))
  (match (map-get? zones { zone-id: zone-id })
    zone
      (and
        (get active zone)
        (< (get current-occupancy zone) (get max-capacity zone))
      )
    false
  )
)

;; Get zone occupancy percentage
(define-read-only (get-zone-occupancy-rate (zone-id uint))
  (match (map-get? zones { zone-id: zone-id })
    zone
      (if (> (get max-capacity zone) u0)
        (/ (* (get current-occupancy zone) u100) (get max-capacity zone))
        u0
      )
    u0
  )
)

;; title: parking-permit-core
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

