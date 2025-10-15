;; YieldFi Crop Sharing Contract
;; Manages crop agreements, yield tokenization, and profit distribution

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-AGREEMENT-EXPIRED (err u104))
(define-constant ERR-AGREEMENT-CLOSED (err u105))
(define-constant ERR-INSUFFICIENT-FUNDS (err u106))
(define-constant ERR-INVALID-CROP-TYPE (err u107))
(define-constant ERR-HARVEST-ALREADY-REPORTED (err u108))
(define-constant ERR-FUNDING-PERIOD-ENDED (err u109))
(define-constant ERR-INVALID-PROFIT-SHARE (err u110))
(define-constant ERR-MINIMUM-FUNDING-NOT-MET (err u111))
(define-constant ERR-ALREADY-FUNDED (err u112))

;; Agreement status constants
(define-constant STATUS-OPEN u1)
(define-constant STATUS-FUNDED u2)
(define-constant STATUS-ACTIVE u3)
(define-constant STATUS-HARVESTED u4)
(define-constant STATUS-COMPLETED u5)
(define-constant STATUS-CANCELLED u6)

;; Crop type constants
(define-constant CROP-WHEAT u1)
(define-constant CROP-CORN u2)
(define-constant CROP-RICE u3)
(define-constant CROP-SOYBEANS u4)
(define-constant CROP-COTTON u5)
(define-constant CROP-BARLEY u6)
(define-constant CROP-VEGETABLES u7)
(define-constant CROP-FRUITS u8)

;; Platform configuration
(define-constant PLATFORM-FEE-RATE u300) ;; 3% in basis points
(define-constant MIN-FUNDING-PERIOD u4320) ;; ~30 days
(define-constant MAX-FUNDING-PERIOD u17280) ;; ~120 days
(define-constant MIN-PROFIT-SHARE u2000) ;; 20% to investors
(define-constant MAX-PROFIT-SHARE u8000) ;; 80% to investors
(define-constant MIN-FUNDING-TARGET u1000000) ;; 1 STX minimum

;; Data Variables
(define-data-var next-agreement-id uint u1)
(define-data-var total-agreements uint u0)
(define-data-var total-funded-amount uint u0)
(define-data-var total-profits-distributed uint u0)
(define-data-var platform-fees-collected uint u0)

;; Data Maps

;; Crop Agreement structure
(define-map agreements uint {
  farmer: principal,
  crop-type: uint,
  expected-yield: uint,
  yield-price: uint, ;; price per unit of yield
  funding-target: uint,
  funding-raised: uint,
  profit-share: uint, ;; percentage to investors (basis points)
  created-at: uint,
  funding-deadline: uint,
  harvest-deadline: uint,
  actual-yield: uint,
  harvest-reported-at: uint,
  status: uint,
  collateral-amount: uint,
  verification-hash: (optional (buff 32))
})

;; Investor participation tracking
(define-map investor-participation { agreement-id: uint, investor: principal } {
  amount-invested: uint,
  tokens-received: uint,
  profits-claimed: uint,
  investment-date: uint
})

;; Farmer agreement tracking
(define-map farmer-agreements principal (list 50 uint))

;; Investor portfolio tracking
(define-map investor-agreements principal (list 100 uint))

;; Agreement statistics
(define-map agreement-stats uint {
  total-investors: uint,
  avg-investment: uint,
  yield-efficiency: uint, ;; actual vs expected yield percentage
  profit-distributed: uint,
  completion-date: uint
})

;; Crop type metadata
(define-map crop-metadata uint {
  name: (string-ascii 20),
  season-length: uint, ;; blocks
  avg-yield-per-acre: uint,
  market-price-range: { min: uint, max: uint }
})

;; Platform statistics
(define-map daily-stats uint {
  date: uint,
  agreements-created: uint,
  total-funding: uint,
  harvests-reported: uint,
  profits-distributed: uint
})

;; Public Functions

;; Initialize crop metadata (admin function)
(define-public (initialize-crop-types)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    
    ;; Initialize crop type metadata
    (map-set crop-metadata CROP-WHEAT { name: "Wheat", season-length: u17280, avg-yield-per-acre: u40, market-price-range: { min: u500000, max: u800000 }})
    (map-set crop-metadata CROP-CORN { name: "Corn", season-length: u21600, avg-yield-per-acre: u150, market-price-range: { min: u300000, max: u600000 }})
    (map-set crop-metadata CROP-RICE { name: "Rice", season-length: u25920, avg-yield-per-acre: u80, market-price-range: { min: u400000, max: u700000 }})
    (map-set crop-metadata CROP-SOYBEANS { name: "Soybeans", season-length: u19440, avg-yield-per-acre: u50, market-price-range: { min: u600000, max: u1000000 }})
    (map-set crop-metadata CROP-COTTON { name: "Cotton", season-length: u23760, avg-yield-per-acre: u800, market-price-range: { min: u700000, max: u1200000 }})
    (map-set crop-metadata CROP-BARLEY { name: "Barley", season-length: u15840, avg-yield-per-acre: u60, market-price-range: { min: u350000, max: u550000 }})
    (map-set crop-metadata CROP-VEGETABLES { name: "Vegetables", season-length: u12960, avg-yield-per-acre: u200, market-price-range: { min: u800000, max: u1500000 }})
    (map-set crop-metadata CROP-FRUITS { name: "Fruits", season-length: u34560, avg-yield-per-acre: u300, market-price-range: { min: u1000000, max: u2000000 }})
    
    (ok true)
  )
)

;; Create a new crop agreement
(define-public (create-agreement (crop-type uint) (expected-yield uint) (yield-price uint) (funding-target uint) (profit-share uint) (harvest-deadline uint) (collateral-amount uint))
  (let (
    (agreement-id (var-get next-agreement-id))
    (current-block stacks-block-height)
    (funding-deadline (+ current-block MIN-FUNDING-PERIOD))
  )
    ;; Validate inputs
    (asserts! (is-valid-crop-type crop-type) ERR-INVALID-CROP-TYPE)
    (asserts! (> expected-yield u0) ERR-INVALID-AMOUNT)
    (asserts! (> yield-price u0) ERR-INVALID-AMOUNT)
    (asserts! (>= funding-target MIN-FUNDING-TARGET) ERR-INVALID-AMOUNT)
    (asserts! (and (>= profit-share MIN-PROFIT-SHARE) (<= profit-share MAX-PROFIT-SHARE)) ERR-INVALID-PROFIT-SHARE)
    (asserts! (> harvest-deadline (+ current-block MIN-FUNDING-PERIOD)) ERR-INVALID-AMOUNT)
    
    ;; Process collateral if required
    (if (> collateral-amount u0)
      (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))
      true
    )
    
    ;; Create agreement
    (map-set agreements agreement-id {
      farmer: tx-sender,
      crop-type: crop-type,
      expected-yield: expected-yield,
      yield-price: yield-price,
      funding-target: funding-target,
      funding-raised: u0,
      profit-share: profit-share,
      created-at: current-block,
      funding-deadline: funding-deadline,
      harvest-deadline: harvest-deadline,
      actual-yield: u0,
      harvest-reported-at: u0,
      status: STATUS-OPEN,
      collateral-amount: collateral-amount,
      verification-hash: none
    })
    
    ;; Initialize agreement stats
    (map-set agreement-stats agreement-id {
      total-investors: u0,
      avg-investment: u0,
      yield-efficiency: u0,
      profit-distributed: u0,
      completion-date: u0
    })
    
    ;; Update farmer's agreement list
    (let ((farmer-list (default-to (list) (map-get? farmer-agreements tx-sender))))
      (map-set farmer-agreements tx-sender (unwrap! (as-max-len? (append farmer-list agreement-id) u50) ERR-INVALID-AMOUNT))
    )
    
    ;; Update global counters
    (var-set next-agreement-id (+ agreement-id u1))
    (var-set total-agreements (+ (var-get total-agreements) u1))
    
    (ok agreement-id)
  )
)

;; Fund a crop agreement
(define-public (fund-agreement (agreement-id uint) (amount uint))
  (let (
    (agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND))
    (current-block stacks-block-height)
    (remaining-needed (- (get funding-target agreement) (get funding-raised agreement)))
    (investment-amount (if (<= amount remaining-needed) amount remaining-needed))
    (tokens-to-mint (calculate-tokens-for-investment investment-amount (get yield-price agreement)))
  )
    ;; Validate funding
    (asserts! (is-eq (get status agreement) STATUS-OPEN) ERR-AGREEMENT-CLOSED)
    (asserts! (< current-block (get funding-deadline agreement)) ERR-FUNDING-PERIOD-ENDED)
    (asserts! (> investment-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= investment-amount remaining-needed) ERR-INVALID-AMOUNT)
    
    ;; Process STX investment
    (try! (stx-transfer? investment-amount tx-sender (as-contract tx-sender)))
    
    ;; Update agreement funding
    (let ((new-funding-raised (+ (get funding-raised agreement) investment-amount)))
      (map-set agreements agreement-id (merge agreement {
        funding-raised: new-funding-raised,
        status: (if (>= new-funding-raised (get funding-target agreement)) STATUS-FUNDED STATUS-OPEN)
      }))
    )
    
    ;; Track investor participation
    (let ((existing-participation (default-to { amount-invested: u0, tokens-received: u0, profits-claimed: u0, investment-date: u0 } 
                                               (map-get? investor-participation { agreement-id: agreement-id, investor: tx-sender }))))
      (map-set investor-participation { agreement-id: agreement-id, investor: tx-sender } {
        amount-invested: (+ (get amount-invested existing-participation) investment-amount),
        tokens-received: (+ (get tokens-received existing-participation) tokens-to-mint),
        profits-claimed: (get profits-claimed existing-participation),
        investment-date: current-block
      })
    )
    
    ;; Update investor's agreement list
    (let ((investor-list (default-to (list) (map-get? investor-agreements tx-sender))))
      (if (is-none (index-of investor-list agreement-id))
        (map-set investor-agreements tx-sender (unwrap! (as-max-len? (append investor-list agreement-id) u100) ERR-INVALID-AMOUNT))
        true
      )
    )
    
    ;; Update global funding counter
    (var-set total-funded-amount (+ (var-get total-funded-amount) investment-amount))
    
    (ok tokens-to-mint)
  )
)

;; Report harvest results
(define-public (report-harvest (agreement-id uint) (actual-yield uint) (verification-hash (buff 32)))
  (let (
    (agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND))
    (current-block stacks-block-height)
  )
    ;; Validate harvest reporting
    (asserts! (is-eq tx-sender (get farmer agreement)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) STATUS-FUNDED) ERR-AGREEMENT-CLOSED)
    (asserts! (is-eq (get harvest-reported-at agreement) u0) ERR-HARVEST-ALREADY-REPORTED)
    (asserts! (> actual-yield u0) ERR-INVALID-AMOUNT)
    
    ;; Update agreement with harvest data
    (map-set agreements agreement-id (merge agreement {
      actual-yield: actual-yield,
      harvest-reported-at: current-block,
      status: STATUS-HARVESTED,
      verification-hash: (some verification-hash)
    }))
    
    ;; Update agreement statistics
    (let ((stats (default-to { total-investors: u0, avg-investment: u0, yield-efficiency: u0, profit-distributed: u0, completion-date: u0 } 
                              (map-get? agreement-stats agreement-id))))
      (map-set agreement-stats agreement-id (merge stats {
        yield-efficiency: (/ (* actual-yield u10000) (get expected-yield agreement)),
        completion-date: current-block
      }))
    )
    
    (ok true)
  )
)

;; Distribute profits to investors
(define-public (distribute-profits (agreement-id uint))
  (let (
    (agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND))
    (total-revenue (* (get actual-yield agreement) (get yield-price agreement)))
    (platform-fee (/ (* total-revenue PLATFORM-FEE-RATE) u10000))
    (net-revenue (- total-revenue platform-fee))
    (farmer-profit (/ (* net-revenue (- u10000 (get profit-share agreement))) u10000))
    (investor-profit (- net-revenue farmer-profit))
  )
    ;; Validate distribution
    (asserts! (is-eq (get status agreement) STATUS-HARVESTED) ERR-AGREEMENT-CLOSED)
    (asserts! (> total-revenue u0) ERR-INVALID-AMOUNT)
    
    ;; Pay platform fee
    (if (> platform-fee u0)
      (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT-OWNER)))
      true
    )
    
    ;; Pay farmer profit
    (if (> farmer-profit u0)
      (try! (as-contract (stx-transfer? farmer-profit tx-sender (get farmer agreement))))
      true
    )
    
    ;; Return collateral to farmer
    (if (> (get collateral-amount agreement) u0)
      (try! (as-contract (stx-transfer? (get collateral-amount agreement) tx-sender (get farmer agreement))))
      true
    )
    
    ;; Mark agreement as completed
    (map-set agreements agreement-id (merge agreement { status: STATUS-COMPLETED }))
    
    ;; Update global statistics
    (var-set total-profits-distributed (+ (var-get total-profits-distributed) net-revenue))
    (var-set platform-fees-collected (+ (var-get platform-fees-collected) platform-fee))
    
    (ok {
      total-revenue: total-revenue,
      farmer-profit: farmer-profit,
      investor-profit: investor-profit,
      platform-fee: platform-fee
    })
  )
)

;; Claim investor profits
(define-public (claim-investor-profits (agreement-id uint))
  (let (
    (agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND))
    (participation (unwrap! (map-get? investor-participation { agreement-id: agreement-id, investor: tx-sender }) ERR-NOT-FOUND))
    (total-revenue (* (get actual-yield agreement) (get yield-price agreement)))
    (platform-fee (/ (* total-revenue PLATFORM-FEE-RATE) u10000))
    (net-revenue (- total-revenue platform-fee))
    (investor-total-profit (/ (* net-revenue (get profit-share agreement)) u10000))
    (investor-share (/ (* investor-total-profit (get amount-invested participation)) (get funding-raised agreement)))
  )
    ;; Validate claim
    (asserts! (is-eq (get status agreement) STATUS-COMPLETED) ERR-AGREEMENT-CLOSED)
    (asserts! (is-eq (get profits-claimed participation) u0) ERR-ALREADY-FUNDED)
    (asserts! (> investor-share u0) ERR-INVALID-AMOUNT)
    
    ;; Transfer profits to investor
    (try! (as-contract (stx-transfer? investor-share tx-sender tx-sender)))
    
    ;; Mark profits as claimed
    (map-set investor-participation { agreement-id: agreement-id, investor: tx-sender } 
             (merge participation { profits-claimed: investor-share }))
    
    (ok investor-share)
  )
)

;; Cancel agreement (before funding deadline)
(define-public (cancel-agreement (agreement-id uint))
  (let ((agreement (unwrap! (map-get? agreements agreement-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get farmer agreement)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) STATUS-OPEN) ERR-AGREEMENT-CLOSED)
    
    ;; Return collateral if any
    (if (> (get collateral-amount agreement) u0)
      (try! (as-contract (stx-transfer? (get collateral-amount agreement) tx-sender tx-sender)))
      true
    )
    
    (map-set agreements agreement-id (merge agreement { status: STATUS-CANCELLED }))
    (ok true)
  )
)

;; Read-only Functions

;; Get agreement details
(define-read-only (get-agreement (agreement-id uint))
  (map-get? agreements agreement-id)
)

;; Get agreement statistics
(define-read-only (get-agreement-stats (agreement-id uint))
  (map-get? agreement-stats agreement-id)
)

;; Get farmer's agreements
(define-read-only (get-farmer-agreements (farmer principal))
  (default-to (list) (map-get? farmer-agreements farmer))
)

;; Get investor's agreements  
(define-read-only (get-investor-agreements (investor principal))
  (default-to (list) (map-get? investor-agreements investor))
)

;; Get investor participation
(define-read-only (get-investor-participation (agreement-id uint) (investor principal))
  (map-get? investor-participation { agreement-id: agreement-id, investor: investor })
)

;; Get crop metadata
(define-read-only (get-crop-metadata (crop-type uint))
  (map-get? crop-metadata crop-type)
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-agreements: (var-get total-agreements),
    total-funded-amount: (var-get total-funded-amount),
    total-profits-distributed: (var-get total-profits-distributed),
    platform-fees-collected: (var-get platform-fees-collected)
  }
)

;; Check if agreement is fundable
(define-read-only (is-agreement-fundable (agreement-id uint))
  (match (map-get? agreements agreement-id)
    agreement (and 
              (is-eq (get status agreement) STATUS-OPEN)
              (< stacks-block-height (get funding-deadline agreement))
              (< (get funding-raised agreement) (get funding-target agreement))
             )
    false
  )
)

;; Calculate expected return for investment
(define-read-only (calculate-expected-return (agreement-id uint) (investment-amount uint))
  (match (map-get? agreements agreement-id)
    agreement (
      let (
        (expected-revenue (* (get expected-yield agreement) (get yield-price agreement)))
        (platform-fee (/ (* expected-revenue PLATFORM-FEE-RATE) u10000))
        (net-revenue (- expected-revenue platform-fee))
        (investor-share (/ (* investment-amount (get profit-share agreement)) (get funding-target agreement)))
      )
      (ok (/ (* net-revenue investor-share) u10000))
    )
    ERR-NOT-FOUND
  )
)

;; Private Functions

;; Validate crop type
(define-private (is-valid-crop-type (crop-type uint))
  (or 
    (is-eq crop-type CROP-WHEAT)
    (is-eq crop-type CROP-CORN)
    (is-eq crop-type CROP-RICE)
    (is-eq crop-type CROP-SOYBEANS)
    (is-eq crop-type CROP-COTTON)
    (is-eq crop-type CROP-BARLEY)
    (is-eq crop-type CROP-VEGETABLES)
    (is-eq crop-type CROP-FRUITS)
  )
)

;; Calculate tokens to mint for investment
(define-private (calculate-tokens-for-investment (investment-amount uint) (yield-price uint))
  (/ investment-amount yield-price)
)

