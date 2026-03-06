;; title: deliverx-core
;; version:
;; summary:
;; description:
;; DeliverX - Blockchain Courier Tracking System
;; Proof-of-Delivery NFT Platform

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-courier (err u105))
(define-constant err-invalid-package (err u106))
(define-constant err-courier-not-registered (err u107))
(define-constant err-invalid-transition (err u108))
(define-constant err-package-not-assigned (err u109))
(define-constant err-already-delivered (err u110))
(define-constant err-insufficient-payment (err u111))
(define-constant err-transfer-failed (err u112))

;; Status constants
(define-constant STATUS-REGISTERED u1)
(define-constant STATUS-ASSIGNED u2)
(define-constant STATUS-IN-TRANSIT u3)
(define-constant STATUS-DELIVERED u4)
(define-constant STATUS-CANCELLED u5)
(define-constant STATUS-DISPUTED u6)

;; Minimum delivery fee (0.1 STX)
(define-constant MIN-DELIVERY-FEE u100000)

;; Data Variables
(define-data-var package-id-nonce uint u0)
(define-data-var nft-id-nonce uint u0)
(define-data-var total-packages uint u0)
(define-data-var total-couriers uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee

;; NFT Definition for Proof-of-Delivery
(define-non-fungible-token delivery-proof uint)

;; Data Maps

;; Package Information
(define-map packages
  { package-id: uint }
  {
    sender: principal,
    recipient-name: (string-ascii 100),
    recipient-address: (string-ascii 200),
    recipient-principal: (optional principal),
    courier: (optional principal),
    status: uint,
    delivery-fee: uint,
    description: (string-ascii 500),
    weight-grams: uint,
    created-at: uint,
    assigned-at: (optional uint),
    picked-up-at: (optional uint),
    delivered-at: (optional uint),
    proof-nft-id: (optional uint),
    is-disputed: bool,
    dispute-reason: (optional (string-ascii 500))
  }
)

;; Courier Information
(define-map couriers
  { courier: principal }
  {
    name: (string-ascii 100),
    registered-at: uint,
    is-active: bool,
    completed-deliveries: uint,
    cancelled-deliveries: uint,
    disputed-deliveries: uint,
    total-earnings: uint,
    reputation-score: uint, ;; out of 100
    active-deliveries: uint
  }
)

;; NFT Metadata
(define-map delivery-nfts
  { nft-id: uint }
  {
    package-id: uint,
    courier: principal,
    sender: principal,
    recipient: (optional principal),
    delivered-at: uint,
    delivery-fee: uint,
    signature-hash: (optional (buff 32))
  }
)

;; Package Status History
(define-map status-history
  { package-id: uint, sequence: uint }
  {
    status: uint,
    updated-by: principal,
    updated-at: uint,
    notes: (optional (string-ascii 500))
  }
)

;; Tracking status history sequence
(define-map package-history-count
  { package-id: uint }
  { count: uint }
)

;; Courier Active Packages
(define-map courier-packages
  { courier: principal, package-id: uint }
  { is-active: bool }
)

;; Read-only functions

(define-read-only (get-package-info (package-id uint))
  (map-get? packages { package-id: package-id })
)

(define-read-only (get-courier-info (courier principal))
  (map-get? couriers { courier: courier })
)

(define-read-only (get-delivery-nft (nft-id uint))
  (map-get? delivery-nfts { nft-id: nft-id })
)

(define-read-only (get-nft-owner (nft-id uint))
  (ok (nft-get-owner? delivery-proof nft-id))
)

(define-read-only (get-package-status (package-id uint))
  (ok (get status (unwrap! (map-get? packages { package-id: package-id }) err-not-found)))
)

(define-read-only (get-courier-stats (courier principal))
  (let
    (
      (courier-info (unwrap! (map-get? couriers { courier: courier }) err-not-found))
    )
    (ok {
      completed: (get completed-deliveries courier-info),
      cancelled: (get cancelled-deliveries courier-info),
      disputed: (get disputed-deliveries courier-info),
      reputation: (get reputation-score courier-info),
      earnings: (get total-earnings courier-info),
      active: (get active-deliveries courier-info)
    })
  )
)

(define-read-only (get-total-packages)
  (ok (var-get total-packages))
)

(define-read-only (get-total-couriers)
  (ok (var-get total-couriers))
)

(define-read-only (is-courier-registered (courier principal))
  (ok (is-some (map-get? couriers { courier: courier })))
)

(define-read-only (get-status-history (package-id uint) (sequence uint))
  (map-get? status-history { package-id: package-id, sequence: sequence })
)

(define-read-only (get-history-count (package-id uint))
  (default-to { count: u0 } (map-get? package-history-count { package-id: package-id }))
)

;; Private functions

(define-private (add-status-history (package-id uint) (status uint) (notes (optional (string-ascii 500))))
  (let
    (
      (current-count (get count (get-history-count package-id)))
      (next-sequence (+ current-count u1))
    )
    (map-set status-history
      { package-id: package-id, sequence: next-sequence }
      {
        status: status,
        updated-by: tx-sender,
        updated-at: burn-block-height,
        notes: notes
      }
    )
    (map-set package-history-count
      { package-id: package-id }
      { count: next-sequence }
    )
    (ok true)
  )
)

(define-private (calculate-courier-payment (delivery-fee uint))
  (let
    (
      (platform-fee (/ (* delivery-fee (var-get platform-fee-percentage)) u100))
      (courier-payment (- delivery-fee platform-fee))
    )
    { platform-fee: platform-fee, courier-payment: courier-payment }
  )
)

(define-private (update-courier-reputation (courier principal) (is-successful bool))
  (let
    (
      (courier-info (unwrap! (map-get? couriers { courier: courier }) err-not-found))
      (current-reputation (get reputation-score courier-info))
      (completed (get completed-deliveries courier-info))
      (disputed (get disputed-deliveries courier-info))
      (total-deliveries (+ completed disputed))
      (new-reputation 
        (if is-successful
          (if (< current-reputation u100)
            (+ current-reputation u1)
            u100
          )
          (if (> current-reputation u0)
            (- current-reputation u5)
            u0
          )
        )
      )
    )
    (map-set couriers
      { courier: courier }
      (merge courier-info { reputation-score: new-reputation })
    )
    (ok true)
  )
)

;; Public functions

(define-public (register-courier (name (string-ascii 100)))
  (let
    (
      (courier-principal tx-sender)
    )
    (asserts! (is-none (map-get? couriers { courier: courier-principal })) err-already-exists)
    (map-set couriers
      { courier: courier-principal }
      {
        name: name,
        registered-at: burn-block-height,
        is-active: true,
        completed-deliveries: u0,
        cancelled-deliveries: u0,
        disputed-deliveries: u0,
        total-earnings: u0,
        reputation-score: u50, ;; Start with neutral reputation
        active-deliveries: u0
      }
    )
    (var-set total-couriers (+ (var-get total-couriers) u1))
    (ok courier-principal)
  )
)

(define-public (register-package 
  (recipient-name (string-ascii 100))
  (recipient-address (string-ascii 200))
  (recipient-principal-opt (optional principal))
  (description (string-ascii 500))
  (weight-grams uint)
  (delivery-fee uint)
)
  (let
    (
      (new-package-id (+ (var-get package-id-nonce) u1))
      (sender tx-sender)
    )
    (asserts! (>= delivery-fee MIN-DELIVERY-FEE) err-insufficient-payment)
    
    ;; Transfer delivery fee to contract
    (unwrap! (stx-transfer? delivery-fee sender (as-contract tx-sender)) err-transfer-failed)
    
    (map-set packages
      { package-id: new-package-id }
      {
        sender: sender,
        recipient-name: recipient-name,
        recipient-address: recipient-address,
        recipient-principal: recipient-principal-opt,
        courier: none,
        status: STATUS-REGISTERED,
        delivery-fee: delivery-fee,
        description: description,
        weight-grams: weight-grams,
        created-at: burn-block-height,
        assigned-at: none,
        picked-up-at: none,
        delivered-at: none,
        proof-nft-id: none,
        is-disputed: false,
        dispute-reason: none
      }
    )
    
    (unwrap! (add-status-history new-package-id STATUS-REGISTERED (some "Package registered")) err-invalid-status)
    
    (var-set package-id-nonce new-package-id)
    (var-set total-packages (+ (var-get total-packages) u1))
    (ok new-package-id)
  )
)

(define-public (assign-courier (package-id uint) (courier principal))
  (let
    (
      (package (unwrap! (map-get? packages { package-id: package-id }) err-not-found))
      (courier-info (unwrap! (map-get? couriers { courier: courier }) err-courier-not-registered))
    )
    (asserts! (is-eq tx-sender (get sender package)) err-unauthorized)
    (asserts! (is-eq (get status package) STATUS-REGISTERED) err-invalid-transition)
    (asserts! (get is-active courier-info) err-invalid-courier)
    
    (map-set packages
      { package-id: package-id }
      (merge package {
        courier: (some courier),
        status: STATUS-ASSIGNED,
        assigned-at: (some burn-block-height)
      })
    )
    
    (map-set courier-packages
      { courier: courier, package-id: package-id }
      { is-active: true }
    )
    
    (map-set couriers
      { courier: courier }
      (merge courier-info {
        active-deliveries: (+ (get active-deliveries courier-info) u1)
      })
    )
    
    (unwrap! (add-status-history package-id STATUS-ASSIGNED (some "Courier assigned")) err-invalid-status)
    (ok true)
  )
)

(define-public (start-delivery (package-id uint))
  (let
    (
      (package (unwrap! (map-get? packages { package-id: package-id }) err-not-found))
      (assigned-courier (unwrap! (get courier package) err-package-not-assigned))
    )
    (asserts! (is-eq tx-sender assigned-courier) err-unauthorized)
    (asserts! (is-eq (get status package) STATUS-ASSIGNED) err-invalid-transition)
    
    (map-set packages
      { package-id: package-id }
      (merge package {
        status: STATUS-IN-TRANSIT,
        picked-up-at: (some burn-block-height)
      })
    )
    
    (unwrap! (add-status-history package-id STATUS-IN-TRANSIT (some "Package in transit")) err-invalid-status)
    (ok true)
  )
)

(define-public (complete-delivery (package-id uint) (signature-hash (optional (buff 32))))
  (let
    (
      (package (unwrap! (map-get? packages { package-id: package-id }) err-not-found))
      (assigned-courier (unwrap! (get courier package) err-package-not-assigned))
      (new-nft-id (+ (var-get nft-id-nonce) u1))
      (delivery-fee (get delivery-fee package))
      (payment-breakdown (calculate-courier-payment delivery-fee))
      (courier-payment (get courier-payment payment-breakdown))
      (courier-info (unwrap! (map-get? couriers { courier: assigned-courier }) err-not-found))
    )
    (asserts! (is-eq tx-sender assigned-courier) err-unauthorized)
    (asserts! (is-eq (get status package) STATUS-IN-TRANSIT) err-invalid-transition)
    
    ;; Mint NFT proof-of-delivery to recipient (or sender if no recipient principal)
    (let
      (
        (nft-recipient (default-to (get sender package) (get recipient-principal package)))
      )
      (unwrap! (nft-mint? delivery-proof new-nft-id nft-recipient) err-already-exists)
    )
    
    ;; Store NFT metadata
    (map-set delivery-nfts
      { nft-id: new-nft-id }
      {
        package-id: package-id,
        courier: assigned-courier,
        sender: (get sender package),
        recipient: (get recipient-principal package),
        delivered-at: burn-block-height,
        delivery-fee: delivery-fee,
        signature-hash: signature-hash
      }
    )
    
    ;; Update package
    (map-set packages
      { package-id: package-id }
      (merge package {
        status: STATUS-DELIVERED,
        delivered-at: (some burn-block-height),
        proof-nft-id: (some new-nft-id)
      })
    )
    
    ;; Pay courier
    (unwrap! (as-contract (stx-transfer? courier-payment tx-sender assigned-courier)) err-transfer-failed)
    
    ;; Update courier stats
    (map-set couriers
      { courier: assigned-courier }
      (merge courier-info {
        completed-deliveries: (+ (get completed-deliveries courier-info) u1),
        total-earnings: (+ (get total-earnings courier-info) courier-payment),
        active-deliveries: (- (get active-deliveries courier-info) u1)
      })
    )
    
    ;; Update courier reputation positively
    (unwrap! (update-courier-reputation assigned-courier true) err-not-found)
    
    (map-set courier-packages
      { courier: assigned-courier, package-id: package-id }
      { is-active: false }
    )
    
    (unwrap! (add-status-history package-id STATUS-DELIVERED (some "Package delivered")) err-invalid-status)
    
    (var-set nft-id-nonce new-nft-id)
    (ok new-nft-id)
  )
)

(define-public (cancel-package (package-id uint) (reason (string-ascii 500)))
  (let
    (
      (package (unwrap! (map-get? packages { package-id: package-id }) err-not-found))
      (current-status (get status package))
    )
    (asserts! (is-eq tx-sender (get sender package)) err-unauthorized)
    (asserts! (or (is-eq current-status STATUS-REGISTERED) 
                  (is-eq current-status STATUS-ASSIGNED)) err-invalid-transition)
    
    ;; Refund delivery fee to sender
    (let
      (
        (refund-amount (get delivery-fee package))
      )
      (unwrap! (as-contract (stx-transfer? refund-amount tx-sender (get sender package))) err-transfer-failed)
    )
    
    ;; If courier was assigned, update their stats
    (match (get courier package)
      assigned-courier
        (let
          (
            (courier-info (unwrap! (map-get? couriers { courier: assigned-courier }) err-not-found))
          )
          (map-set couriers
            { courier: assigned-courier }
            (merge courier-info {
              cancelled-deliveries: (+ (get cancelled-deliveries courier-info) u1),
              active-deliveries: (if (> (get active-deliveries courier-info) u0)
                                    (- (get active-deliveries courier-info) u1)
                                    u0)
            })
          )
          (map-set courier-packages
            { courier: assigned-courier, package-id: package-id }
            { is-active: false }
          )
        )
      true
    )
    
    (map-set packages
      { package-id: package-id }
      (merge package { status: STATUS-CANCELLED })
    )
    
    (unwrap! (add-status-history package-id STATUS-CANCELLED (some reason)) err-invalid-status)
    (ok true)
  )
)

(define-public (dispute-delivery (package-id uint) (reason (string-ascii 500)))
  (let
    (
      (package (unwrap! (map-get? packages { package-id: package-id }) err-not-found))
      (assigned-courier (unwrap! (get courier package) err-package-not-assigned))
      (courier-info (unwrap! (map-get? couriers { courier: assigned-courier }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get sender package)) err-unauthorized)
    (asserts! (or (is-eq (get status package) STATUS-DELIVERED)
                  (is-eq (get status package) STATUS-IN-TRANSIT)) err-invalid-transition)
    
    (map-set packages
      { package-id: package-id }
      (merge package {
        status: STATUS-DISPUTED,
        is-disputed: true,
        dispute-reason: (some reason)
      })
    )
    
    ;; Update courier disputed count
    (map-set couriers
      { courier: assigned-courier }
      (merge courier-info {
        disputed-deliveries: (+ (get disputed-deliveries courier-info) u1)
      })
    )
    
    ;; Negatively impact courier reputation
    (unwrap! (update-courier-reputation assigned-courier false) err-not-found)
    
    (unwrap! (add-status-history package-id STATUS-DISPUTED (some reason)) err-invalid-status)
    (ok true)
  )
)

(define-public (update-courier-status (is-active bool))
  (let
    (
      (courier-info (unwrap! (map-get? couriers { courier: tx-sender }) err-courier-not-registered))
    )
    (map-set couriers
      { courier: tx-sender }
      (merge courier-info { is-active: is-active })
    )
    (ok true)
  )
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-status) ;; Max 20% fee
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

(define-public (withdraw-platform-fees (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (unwrap! (as-contract (stx-transfer? amount tx-sender recipient)) err-transfer-failed)
    (ok true)
  )
)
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

