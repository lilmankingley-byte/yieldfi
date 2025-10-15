;; YieldFi Yield Token Contract
;; Manages yield tokens, distributions, and investor participation

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-UNAUTHORIZED (err u202))
(define-constant ERR-INVALID-AMOUNT (err u203))
(define-constant ERR-INSUFFICIENT-BALANCE (err u204))
(define-constant ERR-TOKEN-NOT-ACTIVE (err u205))
(define-constant ERR-ALREADY-CLAIMED (err u206))
(define-constant ERR-INVALID-RECIPIENT (err u207))
(define-constant ERR-DISTRIBUTION-NOT-READY (err u208))
(define-constant ERR-TOKEN-EXPIRED (err u209))
(define-constant ERR-INVALID-TOKEN-METADATA (err u210))
(define-constant ERR-TRANSFER-LOCKED (err u211))
(define-constant ERR-REDEMPTION-PERIOD_ENDED (err u212))

;; Token status constants
(define-constant TOKEN-STATUS-ACTIVE u1)
(define-constant TOKEN-STATUS-DISTRIBUTING u2)
(define-constant TOKEN-STATUS-COMPLETED u3)
(define-constant TOKEN-STATUS-EXPIRED u4)
(define-constant TOKEN-STATUS-CANCELLED u5)

;; Token configuration
(define-constant TOKEN-PRECISION u1000000) ;; 6 decimal places
(define-constant MIN-TOKEN-AMOUNT u1000) ;; Minimum token amount
(define-constant MAX-TOKENS-PER_AGREEMENT u100000000) ;; 100M max tokens
(define-constant TRANSFER-LOCK-PERIOD u1440) ;; ~10 days after purchase
(define-constant REDEMPTION-PERIOD u4320) ;; ~30 days after harvest

;; Data Variables
(define-data-var next-token-id uint u1)
(define-data-var total-token-classes uint u0)
(define-data-var total-tokens-minted uint u0)
(define-data-var total-tokens-redeemed uint u0)
(define-data-var total-yield-distributed uint u0)
(define-data-var active-token-classes uint u0)

;; Data Maps

;; Token class metadata (one per crop agreement)
(define-map token-classes uint {
  agreement-id: uint,
  creator: principal,
  crop-type: uint,
  crop-name: (string-ascii 20),
  total-supply: uint,
  tokens-outstanding: uint,
  yield-per-token: uint,
  price-per-token: uint,
  created-at: uint,
  maturity-date: uint,
  status: uint,
  yield-distributed: uint,
  redemption-deadline: uint
})

;; Individual token holdings
(define-map token-balances { token-class: uint, holder: principal } {
  balance: uint,
  purchase-date: uint,
  avg-purchase-price: uint,
  yield-claimed: uint,
  transfer-locked-until: uint,
  total-yield-earned: uint
})

;; Token transfer history
(define-map token-transfers uint {
  token-class: uint,
  from: principal,
  to: principal,
  amount: uint,
  price: uint,
  transferred-at: uint,
  transfer-type: (string-ascii 10) ;; "mint", "transfer", "redeem"
})

;; Yield distribution records
(define-map yield-distributions { token-class: uint, distribution-id: uint } {
  total-yield: uint,
  yield-per-token: uint,
  distributed-at: uint,
  eligible-tokens: uint,
  claimed-amount: uint,
  distribution-hash: (buff 32)
})

;; User portfolio tracking
(define-map user-portfolios principal {
  total-tokens: uint,
  total-invested: uint,
  total-yield-earned: uint,
  active-token-classes: (list 50 uint),
  completed-investments: uint
})

;; Token marketplace data
(define-map token-market-data uint {
  current-price: uint,
  volume-24h: uint,
  price-change-24h: int,
  highest-bid: uint,
  lowest-ask: uint,
  last-trade-price: uint,
  total-trades: uint
})

;; Redemption claims
(define-map redemption-claims { token-class: uint, claimer: principal } {
  tokens-redeemed: uint,
  stx-received: uint,
  claimed-at: uint,
  final-yield-rate: uint
})

;; Token class statistics
(define-map token-stats uint {
  unique-holders: uint,
  avg-holding-size: uint,
  total-trades: uint,
  yield-efficiency: uint, ;; actual vs projected
  completion-rate: uint
})

;; Public Functions

;; Mint new token class for crop agreement
(define-public (mint-token-class (agreement-id uint) (crop-type uint) (crop-name (string-ascii 20)) (total-supply uint) (price-per-token uint) (maturity-date uint))
  (let (
    (token-class-id (var-get next-token-id))
    (current-block stacks-block-height)
    (redemption-deadline (+ maturity-date REDEMPTION-PERIOD))
  )
    ;; Validate token class creation
    (asserts! (> total-supply u0) ERR-INVALID-AMOUNT)
    (asserts! (<= total-supply MAX-TOKENS-PER_AGREEMENT) ERR-INVALID-AMOUNT)
    (asserts! (> price-per-token u0) ERR-INVALID-AMOUNT)
    (asserts! (> maturity-date current-block) ERR-INVALID-AMOUNT)
    
    ;; Create token class
    (map-set token-classes token-class-id {
      agreement-id: agreement-id,
      creator: tx-sender,
      crop-type: crop-type,
      crop-name: crop-name,
      total-supply: total-supply,
      tokens-outstanding: u0,
      yield-per-token: u0,
      price-per-token: price-per-token,
      created-at: current-block,
      maturity-date: maturity-date,
      status: TOKEN-STATUS-ACTIVE,
      yield-distributed: u0,
      redemption-deadline: redemption-deadline
    })
    
    ;; Initialize token statistics
    (map-set token-stats token-class-id {
      unique-holders: u0,
      avg-holding-size: u0,
      total-trades: u0,
      yield-efficiency: u0,
      completion-rate: u0
    })
    
    ;; Initialize market data
    (map-set token-market-data token-class-id {
      current-price: price-per-token,
      volume-24h: u0,
      price-change-24h: 0,
      highest-bid: u0,
      lowest-ask: u0,
      last-trade-price: price-per-token,
      total-trades: u0
    })
    
    ;; Update global counters
    (var-set next-token-id (+ token-class-id u1))
    (var-set total-token-classes (+ (var-get total-token-classes) u1))
    (var-set active-token-classes (+ (var-get active-token-classes) u1))
    
    (ok token-class-id)
  )
)

;; Purchase tokens (mint to investor)
(define-public (purchase-tokens (token-class uint) (amount uint))
  (let (
    (token-info (unwrap! (map-get? token-classes token-class) ERR-NOT-FOUND))
    (current-block stacks-block-height)
    (total-cost (* amount (get price-per-token token-info)))
    (transfer-id (get-next-transfer-id))
  )
    ;; Validate purchase
    (asserts! (is-eq (get status token-info) TOKEN-STATUS-ACTIVE) ERR-TOKEN-NOT-ACTIVE)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= amount MIN-TOKEN-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts! (<= (+ (get tokens-outstanding token-info) amount) (get total-supply token-info)) ERR-INVALID-AMOUNT)
    (asserts! (< current-block (get maturity-date token-info)) ERR-TOKEN-EXPIRED)
    
    ;; Process STX payment
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    ;; Update token class
    (map-set token-classes token-class (merge token-info {
      tokens-outstanding: (+ (get tokens-outstanding token-info) amount)
    }))
    
    ;; Update or create token balance
    (let (
      (existing-balance (default-to { balance: u0, purchase-date: u0, avg-purchase-price: u0, yield-claimed: u0, transfer-locked-until: u0, total-yield-earned: u0 } 
                                    (map-get? token-balances { token-class: token-class, holder: tx-sender })))
      (new-balance (+ (get balance existing-balance) amount))
      (new-avg-price (/ (+ (* (get balance existing-balance) (get avg-purchase-price existing-balance)) total-cost) new-balance))
    )
      (map-set token-balances { token-class: token-class, holder: tx-sender } {
        balance: new-balance,
        purchase-date: current-block,
        avg-purchase-price: new-avg-price,
        yield-claimed: (get yield-claimed existing-balance),
        transfer-locked-until: (+ current-block TRANSFER-LOCK-PERIOD),
        total-yield-earned: (get total-yield-earned existing-balance)
      })
    )
    
    ;; Record transfer
    (map-set token-transfers transfer-id {
      token-class: token-class,
      from: (as-contract tx-sender),
      to: tx-sender,
      amount: amount,
      price: (get price-per-token token-info),
      transferred-at: current-block,
      transfer-type: "mint"
    })
    
    ;; Update user portfolio
    (update-user-portfolio tx-sender token-class amount total-cost)
    
    ;; Update global counters
    (var-set total-tokens-minted (+ (var-get total-tokens-minted) amount))
    
    (ok amount)
  )
)

;; Transfer tokens between users
(define-public (transfer-tokens (token-class uint) (amount uint) (recipient principal))
  (let (
    (token-info (unwrap! (map-get? token-classes token-class) ERR-NOT-FOUND))
    (sender-balance (unwrap! (map-get? token-balances { token-class: token-class, holder: tx-sender }) ERR-NOT-FOUND))
    (current-block stacks-block-height)
    (transfer-id (get-next-transfer-id))
  )
    ;; Validate transfer
    (asserts! (not (is-eq tx-sender recipient)) ERR-INVALID-RECIPIENT)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (get balance sender-balance) amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (< current-block (get transfer-locked-until sender-balance)) ERR-TRANSFER-LOCKED)
    (asserts! (is-eq (get status token-info) TOKEN-STATUS-ACTIVE) ERR-TOKEN-NOT-ACTIVE)
    
    ;; Update sender balance
    (map-set token-balances { token-class: token-class, holder: tx-sender } 
             (merge sender-balance { balance: (- (get balance sender-balance) amount) }))
    
    ;; Update recipient balance
    (let (
      (recipient-balance (default-to { balance: u0, purchase-date: u0, avg-purchase-price: u0, yield-claimed: u0, transfer-locked-until: u0, total-yield-earned: u0 } 
                                     (map-get? token-balances { token-class: token-class, holder: recipient })))
    )
      (map-set token-balances { token-class: token-class, holder: recipient } 
               (merge recipient-balance { 
                 balance: (+ (get balance recipient-balance) amount),
                 transfer-locked-until: (+ current-block TRANSFER-LOCK-PERIOD)
               }))
    )
    
    ;; Record transfer
    (map-set token-transfers transfer-id {
      token-class: token-class,
      from: tx-sender,
      to: recipient,
      amount: amount,
      price: (get price-per-token token-info),
      transferred-at: current-block,
      transfer-type: "transfer"
    })
    
    (ok true)
  )
)

;; Distribute yield to token holders
(define-public (distribute-yield (token-class uint) (total-yield uint) (distribution-hash (buff 32)))
  (let (
    (token-info (unwrap! (map-get? token-classes token-class) ERR-NOT-FOUND))
    (current-block stacks-block-height)
    (distribution-id (get-next-distribution-id token-class))
    (yield-per-token (/ (* total-yield TOKEN-PRECISION) (get tokens-outstanding token-info)))
  )
    ;; Validate distribution (only creator can distribute)
    (asserts! (is-eq tx-sender (get creator token-info)) ERR-UNAUTHORIZED)
    (asserts! (> total-yield u0) ERR-INVALID-AMOUNT)
    (asserts! (> (get tokens-outstanding token-info) u0) ERR-INVALID-AMOUNT)
    
    ;; Update token class status
    (map-set token-classes token-class (merge token-info {
      status: TOKEN-STATUS-DISTRIBUTING,
      yield-per-token: yield-per-token,
      yield-distributed: total-yield
    }))
    
    ;; Record yield distribution
    (map-set yield-distributions { token-class: token-class, distribution-id: distribution-id } {
      total-yield: total-yield,
      yield-per-token: yield-per-token,
      distributed-at: current-block,
      eligible-tokens: (get tokens-outstanding token-info),
      claimed-amount: u0,
      distribution-hash: distribution-hash
    })
    
    ;; Update global yield counter
    (var-set total-yield-distributed (+ (var-get total-yield-distributed) total-yield))
    
    (ok distribution-id)
  )
)

;; Claim yield distribution
(define-public (claim-yield (token-class uint))
  (let (
    (token-info (unwrap! (map-get? token-classes token-class) ERR-NOT-FOUND))
    (holder-balance (unwrap! (map-get? token-balances { token-class: token-class, holder: tx-sender }) ERR-NOT-FOUND))
    (yield-amount (/ (* (get balance holder-balance) (get yield-per-token token-info)) TOKEN-PRECISION))
  )
    ;; Validate yield claim
    (asserts! (is-eq (get status token-info) TOKEN-STATUS-DISTRIBUTING) ERR-DISTRIBUTION-NOT-READY)
    (asserts! (is-eq (get yield-claimed holder-balance) u0) ERR-ALREADY-CLAIMED)
    (asserts! (> yield-amount u0) ERR-INVALID-AMOUNT)
    
    ;; Transfer yield to holder
    (try! (as-contract (stx-transfer? yield-amount tx-sender tx-sender)))
    
    ;; Mark yield as claimed
    (map-set token-balances { token-class: token-class, holder: tx-sender } 
             (merge holder-balance { 
               yield-claimed: yield-amount,
               total-yield-earned: (+ (get total-yield-earned holder-balance) yield-amount)
             }))
    
    (ok yield-amount)
  )
)

;; Redeem tokens after maturity
(define-public (redeem-tokens (token-class uint) (amount uint))
  (let (
    (token-info (unwrap! (map-get? token-classes token-class) ERR-NOT-FOUND))
    (holder-balance (unwrap! (map-get? token-balances { token-class: token-class, holder: tx-sender }) ERR-NOT-FOUND))
    (current-block stacks-block-height)
    (redemption-value (* amount (get price-per-token token-info)))
    (transfer-id (get-next-transfer-id))
  )
    ;; Validate redemption
    (asserts! (>= current-block (get maturity-date token-info)) ERR-DISTRIBUTION-NOT-READY)
    (asserts! (< current-block (get redemption-deadline token-info)) ERR-REDEMPTION-PERIOD_ENDED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (get balance holder-balance) amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Process redemption
    (try! (as-contract (stx-transfer? redemption-value tx-sender tx-sender)))
    
    ;; Update holder balance
    (map-set token-balances { token-class: token-class, holder: tx-sender } 
             (merge holder-balance { balance: (- (get balance holder-balance) amount) }))
    
    ;; Update token class
    (map-set token-classes token-class (merge token-info {
      tokens-outstanding: (- (get tokens-outstanding token-info) amount)
    }))
    
    ;; Record redemption
    (let (
      (existing-redemption (default-to { tokens-redeemed: u0, stx-received: u0, claimed-at: u0, final-yield-rate: u0 } 
                                       (map-get? redemption-claims { token-class: token-class, claimer: tx-sender })))
    )
      (map-set redemption-claims { token-class: token-class, claimer: tx-sender } {
        tokens-redeemed: (+ (get tokens-redeemed existing-redemption) amount),
        stx-received: (+ (get stx-received existing-redemption) redemption-value),
        claimed-at: current-block,
        final-yield-rate: (get yield-per-token token-info)
      })
    )
    
    ;; Record transfer
    (map-set token-transfers transfer-id {
      token-class: token-class,
      from: tx-sender,
      to: (as-contract tx-sender),
      amount: amount,
      price: (get price-per-token token-info),
      transferred-at: current-block,
      transfer-type: "redeem"
    })
    
    ;; Update global redemption counter
    (var-set total-tokens-redeemed (+ (var-get total-tokens-redeemed) amount))
    
    (ok redemption-value)
  )
)

;; Mark token class as completed
(define-public (complete-token-class (token-class uint))
  (let ((token-info (unwrap! (map-get? token-classes token-class) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get creator token-info)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status token-info) TOKEN-STATUS-DISTRIBUTING) ERR-TOKEN-NOT-ACTIVE)
    
    (map-set token-classes token-class (merge token-info { status: TOKEN-STATUS-COMPLETED }))
    (var-set active-token-classes (- (var-get active-token-classes) u1))
    
    (ok true)
  )
)

;; Read-only Functions

;; Get token class information
(define-read-only (get-token-class (token-class uint))
  (map-get? token-classes token-class)
)

;; Get token balance
(define-read-only (get-token-balance (token-class uint) (holder principal))
  (map-get? token-balances { token-class: token-class, holder: holder })
)

;; Get token statistics
(define-read-only (get-token-stats (token-class uint))
  (map-get? token-stats token-class)
)

;; Get user portfolio
(define-read-only (get-user-portfolio (user principal))
  (map-get? user-portfolios user)
)

;; Get market data
(define-read-only (get-market-data (token-class uint))
  (map-get? token-market-data token-class)
)

;; Get yield distribution info
(define-read-only (get-yield-distribution (token-class uint) (distribution-id uint))
  (map-get? yield-distributions { token-class: token-class, distribution-id: distribution-id })
)

;; Get redemption info
(define-read-only (get-redemption-info (token-class uint) (claimer principal))
  (map-get? redemption-claims { token-class: token-class, claimer: claimer })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-token-classes: (var-get total-token-classes),
    active-token-classes: (var-get active-token-classes),
    total-tokens-minted: (var-get total-tokens-minted),
    total-tokens-redeemed: (var-get total-tokens-redeemed),
    total-yield-distributed: (var-get total-yield-distributed)
  }
)

;; Calculate potential yield for token amount
(define-read-only (calculate-potential-yield (token-class uint) (token-amount uint))
  (match (map-get? token-classes token-class)
    token-info (
      if (> (get yield-per-token token-info) u0)
        (ok (/ (* token-amount (get yield-per-token token-info)) TOKEN-PRECISION))
        (ok u0)
    )
    ERR-NOT-FOUND
  )
)

;; Check if tokens are transferable
(define-read-only (are-tokens-transferable (token-class uint) (holder principal))
  (match (map-get? token-balances { token-class: token-class, holder: holder })
    balance (< stacks-block-height (get transfer-locked-until balance))
    false
  )
)

;; Private Functions

;; Update user portfolio
(define-private (update-user-portfolio (user principal) (token-class uint) (tokens-purchased uint) (amount-invested uint))
  (let (
    (portfolio (default-to { total-tokens: u0, total-invested: u0, total-yield-earned: u0, active-token-classes: (list), completed-investments: u0 } 
                           (map-get? user-portfolios user)))
    (current-classes (get active-token-classes portfolio))
  )
    (map-set user-portfolios user {
      total-tokens: (+ (get total-tokens portfolio) tokens-purchased),
      total-invested: (+ (get total-invested portfolio) amount-invested),
      total-yield-earned: (get total-yield-earned portfolio),
      active-token-classes: (if (is-none (index-of current-classes token-class))
                             (unwrap-panic (as-max-len? (append current-classes token-class) u50))
                             current-classes),
      completed-investments: (get completed-investments portfolio)
    })
  )
)

;; Get next transfer ID
(define-private (get-next-transfer-id)
  (+ (* stacks-block-height u1000000) (+ (var-get total-tokens-minted) (var-get total-tokens-redeemed)))
)

;; Get next distribution ID for token class
(define-private (get-next-distribution-id (token-class uint))
  (+ (* token-class u1000) stacks-block-height)
)

