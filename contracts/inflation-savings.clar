;; Inflation-Indexed Savings Product Smart Contract
;; Maintains stable purchasing power through CPI-based balance adjustments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-account-not-found (err u104))
(define-constant err-minimum-deposit (err u105))
(define-constant err-contract-paused (err u106))
(define-constant err-invalid-cpi (err u107))
(define-constant err-cpi-too-recent (err u108))
(define-constant err-withdrawal-too-large (err u109))
(define-constant err-account-exists (err u110))
(define-constant err-invalid-fee (err u111))
(define-constant err-calculation-overflow (err u112))

;; Base CPI index representing 100.0000%
(define-constant base-cpi-index u1000000)
(define-constant precision-multiplier u1000000)
(define-constant max-withdrawal-fee u500000) ;; 50% max fee
(define-constant min-update-interval u2592000) ;; 30 days in seconds
(define-constant max-cpi-change u200000) ;; 20% max change per update

;; Data Variables
(define-data-var minimum-deposit uint u1000000) ;; 1 STX minimum
(define-data-var withdrawal-fee-rate uint u20000) ;; 2% default fee
(define-data-var current-cpi-index uint base-cpi-index)
(define-data-var last-cpi-update uint u0)
(define-data-var total-deposits uint u0)
(define-data-var total-accounts uint u0)
(define-data-var contract-paused bool false)
(define-data-var total-adjusted-value uint u0)

;; Data Maps
(define-map savings-accounts
  principal
  {
    principal-amount: uint,
    adjusted-balance: uint,
    last-adjustment-timestamp: uint,
    cpi-at-last-adjustment: uint,
    total-interest-earned: uint,
    account-opened: uint,
    withdrawal-count: uint,
    active: bool
  }
)

(define-map cpi-history
  uint ;; timestamp
  {
    cpi-index: uint,
    inflation-rate: int,
    update-block: uint,
    previous-index: uint
  }
)

(define-map administrators principal bool)

(define-map monthly-statistics
  uint ;; month-year identifier
  {
    total-deposits-month: uint,
    total-withdrawals-month: uint,
    average-cpi: uint,
    accounts-opened: uint,
    accounts-closed: uint
  }
)

;; Initialize contract owner as administrator
(map-set administrators contract-owner true)

;; Authorization Functions
(define-private (is-administrator (caller principal))
  (default-to false (map-get? administrators caller))
)

(define-private (is-contract-active)
  (not (var-get contract-paused))
)

;; Administrative Functions
(define-public (add-administrator (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set administrators new-admin true))
  )
)

(define-public (remove-administrator (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq admin contract-owner)) err-not-authorized)
    (ok (map-set administrators admin false))
  )
)

(define-public (set-minimum-deposit (new-minimum uint))
  (begin
    (asserts! (is-administrator tx-sender) err-not-authorized)
    (asserts! (> new-minimum u0) err-invalid-amount)
    (ok (var-set minimum-deposit new-minimum))
  )
)

(define-public (update-withdrawal-fee (new-fee uint))
  (begin
    (asserts! (is-administrator tx-sender) err-not-authorized)
    (asserts! (<= new-fee max-withdrawal-fee) err-invalid-fee)
    (ok (var-set withdrawal-fee-rate new-fee))
  )
)

(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set contract-paused (not (var-get contract-paused))))
  )
)

(define-public (update-cpi-data (new-cpi-index uint) (inflation-rate int))
  (let
    (
      (current-time stacks-block-height)
      (last-update (var-get last-cpi-update))
      (current-index (var-get current-cpi-index))
      (time-diff (- current-time last-update))
    )
    (asserts! (is-administrator tx-sender) err-not-authorized)
    (asserts! (> new-cpi-index u0) err-invalid-cpi)
    (asserts! (>= time-diff min-update-interval) err-cpi-too-recent)
    
    ;; Validate CPI change is within reasonable bounds
    (asserts! 
      (and
        (<= new-cpi-index (+ current-index max-cpi-change))
        (>= new-cpi-index (- current-index max-cpi-change))
      )
      err-invalid-cpi
    )
    
    (map-set cpi-history current-time {
      cpi-index: new-cpi-index,
      inflation-rate: inflation-rate,
      update-block: current-time,
      previous-index: current-index
    })
    
    (var-set current-cpi-index new-cpi-index)
    (var-set last-cpi-update current-time)
    (ok true)
  )
)

;; Core Savings Functions
(define-public (deposit-funds (amount uint))
  (let
    (
      (caller tx-sender)
      (current-cpi (var-get current-cpi-index))
      (current-time stacks-block-height)
      (existing-account (map-get? savings-accounts caller))
    )
    (asserts! (is-contract-active) err-contract-paused)
    (asserts! (>= amount (var-get minimum-deposit)) err-minimum-deposit)
    
    (match existing-account
      account
      ;; Existing account - add to balance
      (let
        (
          (adjusted-current (calculate-adjusted-balance-internal 
            (get principal-amount account)
            (get cpi-at-last-adjustment account)
            current-cpi
          ))
          (new-principal (+ (get principal-amount account) amount))
          (new-adjusted (+ adjusted-current amount))
          (interest-gained (- adjusted-current (get principal-amount account)))
        )
        (try! (stx-transfer? amount caller (as-contract tx-sender)))
        (map-set savings-accounts caller {
          principal-amount: new-principal,
          adjusted-balance: new-adjusted,
          last-adjustment-timestamp: current-time,
          cpi-at-last-adjustment: current-cpi,
          total-interest-earned: (+ (get total-interest-earned account) interest-gained),
          account-opened: (get account-opened account),
          withdrawal-count: (get withdrawal-count account),
          active: true
        })
        (var-set total-deposits (+ (var-get total-deposits) amount))
        (ok new-adjusted)
      )
      ;; New account
      (begin
        (try! (stx-transfer? amount caller (as-contract tx-sender)))
        (map-set savings-accounts caller {
          principal-amount: amount,
          adjusted-balance: amount,
          last-adjustment-timestamp: current-time,
          cpi-at-last-adjustment: current-cpi,
          total-interest-earned: u0,
          account-opened: current-time,
          withdrawal-count: u0,
          active: true
        })
        (var-set total-accounts (+ (var-get total-accounts) u1))
        (var-set total-deposits (+ (var-get total-deposits) amount))
        (ok amount)
      )
    )
  )
)

(define-public (withdraw-funds (amount uint))
  (let
    (
      (caller tx-sender)
      (account (unwrap! (map-get? savings-accounts caller) err-account-not-found))
      (current-cpi (var-get current-cpi-index))
      (current-time stacks-block-height)
      (adjusted-balance (calculate-adjusted-balance-internal
        (get principal-amount account)
        (get cpi-at-last-adjustment account)
        current-cpi
      ))
      (fee-amount (/ (* amount (var-get withdrawal-fee-rate)) precision-multiplier))
      (net-withdrawal (- amount fee-amount))
    )
    (asserts! (is-contract-active) err-contract-paused)
    (asserts! (get active account) err-account-not-found)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount adjusted-balance) err-insufficient-balance)
    
    (let
      (
        (remaining-balance (- adjusted-balance amount))
        (new-principal (if (is-eq remaining-balance u0)
          u0
          (/ (* (get principal-amount account) remaining-balance) adjusted-balance)
        ))
      )
      (try! (as-contract (stx-transfer? net-withdrawal tx-sender caller)))
      
      (if (is-eq remaining-balance u0)
        ;; Close account
        (map-set savings-accounts caller {
          principal-amount: u0,
          adjusted-balance: u0,
          last-adjustment-timestamp: current-time,
          cpi-at-last-adjustment: current-cpi,
          total-interest-earned: (get total-interest-earned account),
          account-opened: (get account-opened account),
          withdrawal-count: (+ (get withdrawal-count account) u1),
          active: false
        })
        ;; Update account
        (map-set savings-accounts caller {
          principal-amount: new-principal,
          adjusted-balance: remaining-balance,
          last-adjustment-timestamp: current-time,
          cpi-at-last-adjustment: current-cpi,
          total-interest-earned: (get total-interest-earned account),
          account-opened: (get account-opened account),
          withdrawal-count: (+ (get withdrawal-count account) u1),
          active: true
        })
      )
      (ok net-withdrawal)
    )
  )
)

(define-public (close-account)
  (let
    (
      (caller tx-sender)
      (account (unwrap! (map-get? savings-accounts caller) err-account-not-found))
      (current-cpi (var-get current-cpi-index))
      (adjusted-balance (calculate-adjusted-balance-internal
        (get principal-amount account)
        (get cpi-at-last-adjustment account)
        current-cpi
      ))
    )
    (asserts! (get active account) err-account-not-found)
    (withdraw-funds adjusted-balance)
  )
)

;; Calculation Functions
(define-private (calculate-adjusted-balance-internal (principal uint) (old-cpi uint) (new-cpi uint))
  (if (is-eq old-cpi u0)
    principal
    (/ (* principal new-cpi) old-cpi)
  )
)

(define-read-only (calculate-adjusted-balance (account-holder principal))
  (let
    (
      (account (unwrap! (map-get? savings-accounts account-holder) err-account-not-found))
      (current-cpi (var-get current-cpi-index))
    )
    (ok (calculate-adjusted-balance-internal
      (get principal-amount account)
      (get cpi-at-last-adjustment account)
      current-cpi
    ))
  )
)

(define-read-only (calculate-inflation-adjustment (principal-amt uint) (months uint))
  (let
    (
      (current-cpi (var-get current-cpi-index))
      (estimated-future-cpi (+ current-cpi (* months u1000)))
    )
    (ok (/ (* principal-amt estimated-future-cpi) current-cpi))
  )
)

(define-read-only (calculate-real-value (nominal-amount uint))
  (let
    (
      (current-cpi (var-get current-cpi-index))
    )
    (ok (/ (* nominal-amount base-cpi-index) current-cpi))
  )
)

(define-read-only (calculate-withdrawal-fee (amount uint))
  (ok (/ (* amount (var-get withdrawal-fee-rate)) precision-multiplier))
)

;; Read-Only Query Functions
(define-read-only (get-account-details (account-holder principal))
  (ok (map-get? savings-accounts account-holder))
)

(define-read-only (get-current-cpi)
  (ok (var-get current-cpi-index))
)

(define-read-only (get-last-cpi-update)
  (ok (var-get last-cpi-update))
)

(define-read-only (get-historical-cpi (timestamp uint))
  (ok (map-get? cpi-history timestamp))
)

(define-read-only (get-minimum-deposit)
  (ok (var-get minimum-deposit))
)

(define-read-only (get-withdrawal-fee-rate)
  (ok (var-get withdrawal-fee-rate))
)

(define-read-only (get-total-deposits)
  (ok (var-get total-deposits))
)

(define-read-only (get-total-accounts)
  (ok (var-get total-accounts))
)

(define-read-only (get-contract-status)
  (ok {
    paused: (var-get contract-paused),
    total-deposits: (var-get total-deposits),
    total-accounts: (var-get total-accounts),
    current-cpi: (var-get current-cpi-index),
    last-update: (var-get last-cpi-update),
    minimum-deposit: (var-get minimum-deposit),
    withdrawal-fee: (var-get withdrawal-fee-rate)
  })
)

(define-read-only (is-account-active (account-holder principal))
  (match (map-get? savings-accounts account-holder)
    account (ok (get active account))
    (ok false)
  )
)

(define-read-only (get-account-interest-earned (account-holder principal))
  (let
    (
      (account (unwrap! (map-get? savings-accounts account-holder) err-account-not-found))
      (current-cpi (var-get current-cpi-index))
      (adjusted-balance (calculate-adjusted-balance-internal
        (get principal-amount account)
        (get cpi-at-last-adjustment account)
        current-cpi
      ))
    )
    (ok (+ (get total-interest-earned account) (- adjusted-balance (get principal-amount account))))
  )
)

(define-read-only (check-administrator (address principal))
  (ok (is-administrator address))
)

(define-read-only (get-account-age (account-holder principal))
  (let
    (
      (account (unwrap! (map-get? savings-accounts account-holder) err-account-not-found))
      (current-time stacks-block-height)
    )
    (ok (- current-time (get account-opened account)))
  )
)

;; title: inflation-savings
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

