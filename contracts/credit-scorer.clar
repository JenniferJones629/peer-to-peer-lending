;; Credit Scorer Contract
;; Evaluates borrower creditworthiness and manages platform risk

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-score (err u203))
(define-constant err-insufficient-funds (err u204))
(define-constant err-already-exists (err u205))
(define-constant err-pool-inactive (err u206))
(define-constant err-claim-denied (err u207))

;; Risk rating constants
(define-constant rating-aaa u1)
(define-constant rating-aa u2)
(define-constant rating-a u3)
(define-constant rating-bbb u4)
(define-constant rating-bb u5)
(define-constant rating-b u6)
(define-constant rating-high-risk u7)

;; Data Variables
(define-data-var liquidity-pool-nonce uint u0)
(define-data-var insurance-pool-balance uint u0)
(define-data-var total-claims-paid uint u0)
(define-data-var platform-fee-rate uint u250) ;; 2.5%
(define-data-var insurance-coverage-limit uint u1000000)

;; Data Maps
(define-map borrower-profiles
  { borrower: principal }
  {
    credit-score: uint,
    risk-rating: uint,
    total-loans: uint,
    active-loans: uint,
    repaid-loans: uint,
    defaulted-loans: uint,
    on-time-payments: uint,
    late-payments: uint,
    total-borrowed: uint,
    total-repaid: uint,
    account-age: uint,
    last-updated: uint,
    defi-interactions: uint,
    off-chain-verified: bool
  }
)

(define-map risk-interest-rates
  { rating: uint }
  { min-rate: uint, max-rate: uint, recommended-rate: uint }
)

(define-map liquidity-pools
  { pool-id: uint }
  {
    pool-name: (string-ascii 50),
    total-capital: uint,
    available-capital: uint,
    deployed-capital: uint,
    num-lenders: uint,
    num-loans: uint,
    target-return: uint,
    risk-tolerance: uint,
    active: bool,
    creation-block: uint
  }
)

(define-map pool-lenders
  { pool-id: uint, lender: principal }
  {
    capital-contributed: uint,
    share-percentage: uint,
    earnings: uint,
    join-block: uint
  }
)

(define-map insurance-claims
  { claim-id: uint }
  {
    loan-id: uint,
    lender: principal,
    claim-amount: uint,
    approved: bool,
    paid: bool,
    claim-block: uint,
    resolution-block: uint
  }
)

(define-map borrower-analytics
  { borrower: principal }
  {
    avg-loan-size: uint,
    avg-interest-rate: uint,
    debt-to-income-estimate: uint,
    utilization-rate: uint,
    payment-consistency-score: uint
  }
)

(define-map lender-portfolios
  { lender: principal }
  {
    total-invested: uint,
    total-earnings: uint,
    active-loans-count: uint,
    defaulted-loans-count: uint,
    current-exposure: uint,
    portfolio-risk-score: uint
  }
)

(define-data-var claim-nonce uint u0)

;; Read-only functions
(define-read-only (get-borrower-profile (borrower principal))
  (map-get? borrower-profiles { borrower: borrower })
)

(define-read-only (get-risk-rate (rating uint))
  (map-get? risk-interest-rates { rating: rating })
)

(define-read-only (get-liquidity-pool (pool-id uint))
  (map-get? liquidity-pools { pool-id: pool-id })
)

(define-read-only (get-pool-lender-info (pool-id uint) (lender principal))
  (map-get? pool-lenders { pool-id: pool-id, lender: lender })
)

(define-read-only (get-insurance-balance)
  (var-get insurance-pool-balance)
)

(define-read-only (get-borrower-analytics (borrower principal))
  (map-get? borrower-analytics { borrower: borrower })
)

(define-read-only (get-lender-portfolio (lender principal))
  (map-get? lender-portfolios { lender: lender })
)

(define-read-only (calculate-recommended-rate (credit-score uint))
  (if (>= credit-score u850)
    u500   ;; 5% for AAA
    (if (>= credit-score u750)
      u700   ;; 7% for AA
      (if (>= credit-score u650)
        u1000  ;; 10% for A
        (if (>= credit-score u550)
          u1500  ;; 15% for BBB
          (if (>= credit-score u450)
            u2000  ;; 20% for BB
            (if (>= credit-score u350)
              u2500  ;; 25% for B
              u3500  ;; 35% for high-risk
            )
          )
        )
      )
    )
  )
)

(define-read-only (get-risk-rating-from-score (credit-score uint))
  (if (>= credit-score u850)
    rating-aaa
    (if (>= credit-score u750)
      rating-aa
      (if (>= credit-score u650)
        rating-a
        (if (>= credit-score u550)
          rating-bbb
          (if (>= credit-score u450)
            rating-bb
            (if (>= credit-score u350)
              rating-b
              rating-high-risk
            )
          )
        )
      )
    )
  )
)

;; Public functions
(define-public (initialize-borrower-profile (borrower principal))
  (let
    (
      (existing (map-get? borrower-profiles { borrower: borrower }))
    )
    (asserts! (is-none existing) err-already-exists)
    
    (map-set borrower-profiles
      { borrower: borrower }
      {
        credit-score: u500,
        risk-rating: rating-bbb,
        total-loans: u0,
        active-loans: u0,
        repaid-loans: u0,
        defaulted-loans: u0,
        on-time-payments: u0,
        late-payments: u0,
        total-borrowed: u0,
        total-repaid: u0,
        account-age: u0,
        last-updated: stacks-block-height,
        defi-interactions: u0,
        off-chain-verified: false
      }
    )
    
    (map-set borrower-analytics
      { borrower: borrower }
      {
        avg-loan-size: u0,
        avg-interest-rate: u0,
        debt-to-income-estimate: u0,
        utilization-rate: u0,
        payment-consistency-score: u100
      }
    )
    
    (ok true)
  )
)

(define-public (update-credit-score
  (borrower principal)
  (on-time-payment bool)
  (loan-amount uint)
  (loan-repaid bool)
)
  (let
    (
      (profile (unwrap! (map-get? borrower-profiles { borrower: borrower }) err-not-found))
      (current-score (get credit-score profile))
      (score-adjustment
        (if on-time-payment
          (if loan-repaid u50 u10)
          (if loan-repaid u0 (- u0 u30))
        )
      )
      (new-score
        (if (>= (+ current-score score-adjustment) u1000)
          u1000
          (if (<= (+ current-score score-adjustment) u0)
            u0
            (+ current-score score-adjustment)
          )
        )
      )
      (new-rating (get-risk-rating-from-score new-score))
    )
    (map-set borrower-profiles
      { borrower: borrower }
      (merge profile {
        credit-score: new-score,
        risk-rating: new-rating,
        on-time-payments: (if on-time-payment (+ (get on-time-payments profile) u1) (get on-time-payments profile)),
        late-payments: (if on-time-payment (get late-payments profile) (+ (get late-payments profile) u1)),
        repaid-loans: (if loan-repaid (+ (get repaid-loans profile) u1) (get repaid-loans profile)),
        total-repaid: (+ (get total-repaid profile) loan-amount),
        last-updated: stacks-block-height
      })
    )
    
    (ok { new-score: new-score, new-rating: new-rating })
  )
)

(define-public (record-new-loan (borrower principal) (loan-amount uint))
  (let
    (
      (profile (unwrap! (map-get? borrower-profiles { borrower: borrower }) err-not-found))
    )
    (map-set borrower-profiles
      { borrower: borrower }
      (merge profile {
        total-loans: (+ (get total-loans profile) u1),
        active-loans: (+ (get active-loans profile) u1),
        total-borrowed: (+ (get total-borrowed profile) loan-amount),
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (record-loan-default (borrower principal))
  (let
    (
      (profile (unwrap! (map-get? borrower-profiles { borrower: borrower }) err-not-found))
      (current-score (get credit-score profile))
      (new-score (if (>= current-score u150) (- current-score u150) u0))
      (new-rating (get-risk-rating-from-score new-score))
    )
    (map-set borrower-profiles
      { borrower: borrower }
      (merge profile {
        credit-score: new-score,
        risk-rating: new-rating,
        defaulted-loans: (+ (get defaulted-loans profile) u1),
        active-loans: (- (get active-loans profile) u1),
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (create-liquidity-pool
  (pool-name (string-ascii 50))
  (initial-capital uint)
  (target-return uint)
  (risk-tolerance uint)
)
  (let
    (
      (pool-id (var-get liquidity-pool-nonce))
    )
    (asserts! (> initial-capital u0) err-invalid-score)
    
    (map-set liquidity-pools
      { pool-id: pool-id }
      {
        pool-name: pool-name,
        total-capital: initial-capital,
        available-capital: initial-capital,
        deployed-capital: u0,
        num-lenders: u1,
        num-loans: u0,
        target-return: target-return,
        risk-tolerance: risk-tolerance,
        active: true,
        creation-block: stacks-block-height
      }
    )
    
    (map-set pool-lenders
      { pool-id: pool-id, lender: tx-sender }
      {
        capital-contributed: initial-capital,
        share-percentage: u10000,
        earnings: u0,
        join-block: stacks-block-height
      }
    )
    
    (var-set liquidity-pool-nonce (+ pool-id u1))
    (ok pool-id)
  )
)

(define-public (join-liquidity-pool (pool-id uint) (capital uint))
  (let
    (
      (pool (unwrap! (map-get? liquidity-pools { pool-id: pool-id }) err-not-found))
      (existing-lender (map-get? pool-lenders { pool-id: pool-id, lender: tx-sender }))
      (new-total-capital (+ (get total-capital pool) capital))
      (share-pct (/ (* capital u10000) new-total-capital))
    )
    (asserts! (get active pool) err-pool-inactive)
    (asserts! (> capital u0) err-invalid-score)
    
    (map-set liquidity-pools
      { pool-id: pool-id }
      (merge pool {
        total-capital: new-total-capital,
        available-capital: (+ (get available-capital pool) capital),
        num-lenders: (if (is-none existing-lender) (+ (get num-lenders pool) u1) (get num-lenders pool))
      })
    )
    
    (match existing-lender
      lender-info
        (map-set pool-lenders
          { pool-id: pool-id, lender: tx-sender }
          (merge lender-info {
            capital-contributed: (+ (get capital-contributed lender-info) capital)
          })
        )
      (map-set pool-lenders
        { pool-id: pool-id, lender: tx-sender }
        {
          capital-contributed: capital,
          share-percentage: share-pct,
          earnings: u0,
          join-block: stacks-block-height
        }
      )
    )
    
    (ok true)
  )
)

(define-public (contribute-to-insurance-pool (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-score)
    (var-set insurance-pool-balance (+ (var-get insurance-pool-balance) amount))
    (ok true)
  )
)

(define-public (file-insurance-claim (loan-id uint) (claim-amount uint))
  (let
    (
      (claim-id (var-get claim-nonce))
      (available-balance (var-get insurance-pool-balance))
      (coverage-limit (var-get insurance-coverage-limit))
    )
    (asserts! (> claim-amount u0) err-invalid-score)
    (asserts! (<= claim-amount coverage-limit) err-claim-denied)
    (asserts! (<= claim-amount available-balance) err-insufficient-funds)
    
    (map-set insurance-claims
      { claim-id: claim-id }
      {
        loan-id: loan-id,
        lender: tx-sender,
        claim-amount: claim-amount,
        approved: false,
        paid: false,
        claim-block: stacks-block-height,
        resolution-block: u0
      }
    )
    
    (var-set claim-nonce (+ claim-id u1))
    (ok claim-id)
  )
)

(define-public (approve-insurance-claim (claim-id uint))
  (let
    (
      (claim (unwrap! (map-get? insurance-claims { claim-id: claim-id }) err-not-found))
      (claim-amount (get claim-amount claim))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get approved claim)) err-already-exists)
    
    (map-set insurance-claims
      { claim-id: claim-id }
      (merge claim {
        approved: true,
        paid: true,
        resolution-block: stacks-block-height
      })
    )
    
    (var-set insurance-pool-balance (- (var-get insurance-pool-balance) claim-amount))
    (var-set total-claims-paid (+ (var-get total-claims-paid) claim-amount))
    
    (ok true)
  )
)

(define-public (update-lender-portfolio
  (lender principal)
  (investment-amount uint)
  (is-new-loan bool)
  (is-default bool)
)
  (let
    (
      (portfolio (default-to
        {
          total-invested: u0,
          total-earnings: u0,
          active-loans-count: u0,
          defaulted-loans-count: u0,
          current-exposure: u0,
          portfolio-risk-score: u0
        }
        (map-get? lender-portfolios { lender: lender })
      ))
    )
    (map-set lender-portfolios
      { lender: lender }
      {
        total-invested: (if is-new-loan (+ (get total-invested portfolio) investment-amount) (get total-invested portfolio)),
        total-earnings: (get total-earnings portfolio),
        active-loans-count: (if is-new-loan (+ (get active-loans-count portfolio) u1) (get active-loans-count portfolio)),
        defaulted-loans-count: (if is-default (+ (get defaulted-loans-count portfolio) u1) (get defaulted-loans-count portfolio)),
        current-exposure: (if is-new-loan
          (+ (get current-exposure portfolio) investment-amount)
          (if is-default
            (- (get current-exposure portfolio) investment-amount)
            (get current-exposure portfolio)
          )
        ),
        portfolio-risk-score: (get portfolio-risk-score portfolio)
      }
    )
    
    (ok true)
  )
)

(define-public (set-platform-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-rate u1000) err-invalid-score)
    (var-set platform-fee-rate new-rate)
    (ok true)
  )
)

(define-public (verify-off-chain-data (borrower principal))
  (let
    (
      (profile (unwrap! (map-get? borrower-profiles { borrower: borrower }) err-not-found))
      (current-score (get credit-score profile))
      (bonus-score u100)
      (new-score (if (<= (+ current-score bonus-score) u1000) (+ current-score bonus-score) u1000))
      (new-rating (get-risk-rating-from-score new-score))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set borrower-profiles
      { borrower: borrower }
      (merge profile {
        credit-score: new-score,
        risk-rating: new-rating,
        off-chain-verified: true,
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; title: credit-scorer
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

