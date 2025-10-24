;; Loan Originator Contract
;; Manages the complete loan lifecycle from creation to closure

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-collateral (err u105))
(define-constant err-loan-not-active (err u106))
(define-constant err-payment-failed (err u107))
(define-constant err-loan-defaulted (err u108))
(define-constant err-invalid-status (err u109))

;; Loan status constants
(define-constant status-pending u0)
(define-constant status-active u1)
(define-constant status-repaid u2)
(define-constant status-defaulted u3)
(define-constant status-liquidated u4)

;; Data Variables
(define-data-var loan-nonce uint u0)
(define-data-var total-loans-created uint u0)
(define-data-var total-active-loans uint u0)
(define-data-var grace-period-blocks uint u144) ;; ~1 day
(define-data-var late-fee-percentage uint u5) ;; 5%

;; Data Maps
(define-map loans
  { loan-id: uint }
  {
    borrower: principal,
    lender: principal,
    principal-amount: uint,
    interest-rate: uint,
    term-length: uint,
    repayment-schedule: uint,
    collateral-amount: uint,
    collateral-token: (optional principal),
    outstanding-balance: uint,
    accrued-interest: uint,
    payments-made: uint,
    total-payments: uint,
    start-block: uint,
    end-block: uint,
    last-payment-block: uint,
    status: uint,
    loan-type: (string-ascii 20),
    prepayment-penalty: uint
  }
)

(define-map loan-modifications
  { loan-id: uint, modification-id: uint }
  {
    proposer: principal,
    new-interest-rate: (optional uint),
    new-term-length: (optional uint),
    approved-by-borrower: bool,
    approved-by-lender: bool,
    executed: bool,
    proposal-block: uint
  }
)

(define-map collateral-valuations
  { loan-id: uint }
  {
    current-value: uint,
    liquidation-threshold: uint,
    last-valuation-block: uint,
    margin-call-triggered: bool
  }
)

(define-map borrower-loans
  { borrower: principal, index: uint }
  { loan-id: uint }
)

(define-map lender-loans
  { lender: principal, index: uint }
  { loan-id: uint }
)

(define-map borrower-loan-count { borrower: principal } { count: uint })
(define-map lender-loan-count { lender: principal } { count: uint })

;; Read-only functions
(define-read-only (get-loan (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

(define-read-only (get-loan-modification (loan-id uint) (modification-id uint))
  (map-get? loan-modifications { loan-id: loan-id, modification-id: modification-id })
)

(define-read-only (get-collateral-valuation (loan-id uint))
  (map-get? collateral-valuations { loan-id: loan-id })
)

(define-read-only (get-total-loans)
  (var-get total-loans-created)
)

(define-read-only (get-active-loans)
  (var-get total-active-loans)
)

(define-read-only (calculate-interest (principal-amount uint) (interest-rate uint) (blocks uint))
  (let
    (
      (rate-per-block (/ interest-rate u52560)) ;; Annual rate / blocks per year
      (interest (* (* principal-amount rate-per-block) blocks))
    )
    (/ interest u10000)
  )
)

(define-read-only (get-loan-status (loan-id uint))
  (match (map-get? loans { loan-id: loan-id })
    loan (ok (get status loan))
    err-not-found
  )
)

(define-read-only (is-payment-overdue (loan-id uint))
  (match (map-get? loans { loan-id: loan-id })
    loan
      (let
        (
          (blocks-since-payment (- stacks-block-height (get last-payment-block loan)))
          (payment-interval (get repayment-schedule loan))
          (grace-blocks (var-get grace-period-blocks))
        )
        (ok (> blocks-since-payment (+ payment-interval grace-blocks)))
      )
    err-not-found
  )
)

;; Public functions
(define-public (create-loan
  (lender principal)
  (principal-amount uint)
  (interest-rate uint)
  (term-length uint)
  (repayment-schedule uint)
  (collateral-amount uint)
  (loan-type (string-ascii 20))
  (prepayment-penalty uint)
)
  (let
    (
      (loan-id (var-get loan-nonce))
      (total-payments (/ term-length repayment-schedule))
      (borrower-count (default-to u0 (get count (map-get? borrower-loan-count { borrower: tx-sender }))))
      (lender-count (default-to u0 (get count (map-get? lender-loan-count { lender: lender }))))
    )
    (asserts! (> principal-amount u0) err-invalid-amount)
    (asserts! (> collateral-amount u0) err-insufficient-collateral)
    
    (map-set loans
      { loan-id: loan-id }
      {
        borrower: tx-sender,
        lender: lender,
        principal-amount: principal-amount,
        interest-rate: interest-rate,
        term-length: term-length,
        repayment-schedule: repayment-schedule,
        collateral-amount: collateral-amount,
        collateral-token: none,
        outstanding-balance: principal-amount,
        accrued-interest: u0,
        payments-made: u0,
        total-payments: total-payments,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height term-length),
        last-payment-block: stacks-block-height,
        status: status-pending,
        loan-type: loan-type,
        prepayment-penalty: prepayment-penalty
      }
    )
    
    (map-set collateral-valuations
      { loan-id: loan-id }
      {
        current-value: collateral-amount,
        liquidation-threshold: (/ (* collateral-amount u80) u100),
        last-valuation-block: stacks-block-height,
        margin-call-triggered: false
      }
    )
    
    (map-set borrower-loans { borrower: tx-sender, index: borrower-count } { loan-id: loan-id })
    (map-set lender-loans { lender: lender, index: lender-count } { loan-id: loan-id })
    (map-set borrower-loan-count { borrower: tx-sender } { count: (+ borrower-count u1) })
    (map-set lender-loan-count { lender: lender } { count: (+ lender-count u1) })
    
    (var-set loan-nonce (+ loan-id u1))
    (var-set total-loans-created (+ (var-get total-loans-created) u1))
    
    (ok loan-id)
  )
)

(define-public (activate-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
    )
    (asserts! (is-eq (get lender loan) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status loan) status-pending) err-invalid-status)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan { status: status-active })
    )
    
    (var-set total-active-loans (+ (var-get total-active-loans) u1))
    (ok true)
  )
)

(define-public (make-payment (loan-id uint) (payment-amount uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (blocks-elapsed (- stacks-block-height (get last-payment-block loan)))
      (new-interest (calculate-interest (get outstanding-balance loan) (get interest-rate loan) blocks-elapsed))
      (total-interest (+ (get accrued-interest loan) new-interest))
      (interest-payment (if (<= total-interest payment-amount) total-interest payment-amount))
      (principal-payment (if (> payment-amount interest-payment) (- payment-amount interest-payment) u0))
      (new-balance (- (get outstanding-balance loan) principal-payment))
      (new-payments-made (+ (get payments-made loan) u1))
    )
    (asserts! (is-eq (get borrower loan) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status loan) status-active) err-loan-not-active)
    (asserts! (> payment-amount u0) err-invalid-amount)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan {
        outstanding-balance: new-balance,
        accrued-interest: (if (> total-interest interest-payment) (- total-interest interest-payment) u0),
        payments-made: new-payments-made,
        last-payment-block: stacks-block-height,
        status: (if (is-eq new-balance u0) status-repaid (get status loan))
      })
    )
    
    (if (is-eq new-balance u0)
      (var-set total-active-loans (- (var-get total-active-loans) u1))
      true
    )
    
    (ok { principal-paid: principal-payment, interest-paid: interest-payment, remaining-balance: new-balance })
  )
)

(define-public (prepay-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (blocks-elapsed (- stacks-block-height (get last-payment-block loan)))
      (final-interest (calculate-interest (get outstanding-balance loan) (get interest-rate loan) blocks-elapsed))
      (penalty (/ (* (get outstanding-balance loan) (get prepayment-penalty loan)) u10000))
      (total-payment (+ (+ (get outstanding-balance loan) final-interest) penalty))
    )
    (asserts! (is-eq (get borrower loan) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status loan) status-active) err-loan-not-active)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan {
        outstanding-balance: u0,
        accrued-interest: u0,
        status: status-repaid,
        last-payment-block: stacks-block-height
      })
    )
    
    (var-set total-active-loans (- (var-get total-active-loans) u1))
    (ok { total-payment: total-payment, penalty: penalty })
  )
)

(define-public (update-collateral-value (loan-id uint) (new-value uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (valuation (unwrap! (map-get? collateral-valuations { loan-id: loan-id }) err-not-found))
      (threshold (get liquidation-threshold valuation))
      (margin-call (< new-value threshold))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get lender loan))) err-unauthorized)
    
    (map-set collateral-valuations
      { loan-id: loan-id }
      (merge valuation {
        current-value: new-value,
        last-valuation-block: stacks-block-height,
        margin-call-triggered: margin-call
      })
    )
    
    (ok margin-call)
  )
)

(define-public (liquidate-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (valuation (unwrap! (map-get? collateral-valuations { loan-id: loan-id }) err-not-found))
    )
    (asserts! (is-eq (get lender loan) tx-sender) err-unauthorized)
    (asserts! (get margin-call-triggered valuation) err-invalid-status)
    (asserts! (is-eq (get status loan) status-active) err-loan-not-active)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan { status: status-liquidated })
    )
    
    (var-set total-active-loans (- (var-get total-active-loans) u1))
    (ok true)
  )
)

(define-public (mark-loan-defaulted (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (overdue (unwrap! (is-payment-overdue loan-id) err-not-found))
    )
    (asserts! (is-eq (get lender loan) tx-sender) err-unauthorized)
    (asserts! overdue err-invalid-status)
    (asserts! (is-eq (get status loan) status-active) err-loan-not-active)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan { status: status-defaulted })
    )
    
    (var-set total-active-loans (- (var-get total-active-loans) u1))
    (ok true)
  )
)

(define-public (set-grace-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set grace-period-blocks new-period)
    (ok true)
  )
)

(define-public (set-late-fee-percentage (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u100) err-invalid-amount)
    (var-set late-fee-percentage new-fee)
    (ok true)
  )
)

;; title: loan-originator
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

