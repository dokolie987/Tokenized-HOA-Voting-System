(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_ALREADY_VOTED (err u101))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u102))
(define-constant ERR_VOTING_ENDED (err u103))
(define-constant ERR_VOTING_ACTIVE (err u104))
(define-constant ERR_INSUFFICIENT_TOKENS (err u105))
(define-constant ERR_INVALID_AMOUNT (err u106))
(define-constant ERR_NOT_HOMEOWNER (err u107))
(define-constant ERR_ALREADY_HOMEOWNER (err u108))

(define-constant ERR_EMERGENCY_ACTIVE (err u109))
(define-constant ERR_EMERGENCY_THRESHOLD_NOT_MET (err u110))
(define-constant ERR_CONTRACT_PAUSED (err u111))
(define-constant EMERGENCY_VOTING_DURATION u144)
(define-constant EMERGENCY_THRESHOLD u75)

(define-data-var emergency-active bool false)
(define-data-var contract-paused bool false)
(define-data-var emergency-proposal-id uint u0)

(define-fungible-token hoa-token)

(define-data-var proposal-counter uint u0)
(define-data-var total-budget uint u0)

(define-map homeowners principal 
  {
    tokens: uint,
    property-value: uint,
    registered-block: uint
  }
)

(define-map proposals uint
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    budget-request: uint,
    proposer: principal,
    start-block: uint,
    end-block: uint,
    yes-votes: uint,
    no-votes: uint,
    total-voting-power: uint,
    executed: bool
  }
)

(define-map votes {proposal-id: uint, voter: principal} bool)

(define-map budget-allocations uint
  {
    proposal-id: uint,
    amount: uint,
    allocated-block: uint,
    spent: uint
  }
)

(define-public (register-homeowner (property-value uint))
  (let ((caller tx-sender))
    (asserts! (> property-value u0) ERR_INVALID_AMOUNT)
    (asserts! (is-none (map-get? homeowners caller)) ERR_ALREADY_HOMEOWNER)
    (let ((tokens-to-mint (/ property-value u1000)))
      (try! (ft-mint? hoa-token tokens-to-mint caller))
      (map-set homeowners caller
        {
          tokens: tokens-to-mint,
          property-value: property-value,
          registered-block: stacks-block-height
        }
      )
      (ok tokens-to-mint)
    )
  )
)

(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (budget-request uint) (voting-duration uint))
  (let (
    (caller tx-sender)
    (proposal-id (+ (var-get proposal-counter) u1))
    (start-block stacks-block-height)
    (end-block (+ stacks-block-height voting-duration))
  )
    (asserts! (is-some (map-get? homeowners caller)) ERR_NOT_HOMEOWNER)
    (asserts! (>= (len title) u1) ERR_INVALID_AMOUNT)
    (asserts! (> voting-duration u0) ERR_INVALID_AMOUNT)
    
    (map-set proposals proposal-id
      {
        title: title,
        description: description,
        budget-request: budget-request,
        proposer: caller,
        start-block: start-block,
        end-block: end-block,
        yes-votes: u0,
        no-votes: u0,
        total-voting-power: u0,
        executed: false
      }
    )
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (vote (proposal-id uint) (support bool))
  (let (
    (caller tx-sender)
    (homeowner-data (unwrap! (map-get? homeowners caller) ERR_NOT_HOMEOWNER))
    (proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (voting-power (get tokens homeowner-data))
  )
    (asserts! (is-none (map-get? votes {proposal-id: proposal-id, voter: caller})) ERR_ALREADY_VOTED)
    (asserts! (<= stacks-block-height (get end-block proposal-data)) ERR_VOTING_ENDED)
    (asserts! (>= stacks-block-height (get start-block proposal-data)) ERR_VOTING_ENDED)
    
    (map-set votes {proposal-id: proposal-id, voter: caller} support)
    
    (if support
      (map-set proposals proposal-id
        (merge proposal-data
          {
            yes-votes: (+ (get yes-votes proposal-data) voting-power),
            total-voting-power: (+ (get total-voting-power proposal-data) voting-power)
          }
        )
      )
      (map-set proposals proposal-id
        (merge proposal-data
          {
            no-votes: (+ (get no-votes proposal-data) voting-power),
            total-voting-power: (+ (get total-voting-power proposal-data) voting-power)
          }
        )
      )
    )
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (total-supply (ft-get-supply hoa-token))
  )
    (asserts! (> stacks-block-height (get end-block proposal-data)) ERR_VOTING_ACTIVE)
    (asserts! (not (get executed proposal-data)) ERR_VOTING_ENDED)
    
    (let (
      (quorum-met (>= (get total-voting-power proposal-data) (/ total-supply u2)))
      (proposal-passed (> (get yes-votes proposal-data) (get no-votes proposal-data)))
    )
      (if (and quorum-met proposal-passed)
        (begin
          (map-set proposals proposal-id (merge proposal-data {executed: true}))
          (if (> (get budget-request proposal-data) u0)
            (begin
              (try! (allocate-budget proposal-id (get budget-request proposal-data)))
              (ok true)
            )
            (ok true)
          )
        )
        (begin
          (map-set proposals proposal-id (merge proposal-data {executed: true}))
          (ok false)
        )
      )
    )
  )
)

(define-public (add-to-budget (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (var-set total-budget (+ (var-get total-budget) amount))
    (ok (var-get total-budget))
  )
)

(define-private (allocate-budget (proposal-id uint) (amount uint))
  (begin
    (asserts! (<= amount (var-get total-budget)) ERR_INSUFFICIENT_TOKENS)
    (var-set total-budget (- (var-get total-budget) amount))
    (map-set budget-allocations proposal-id
      {
        proposal-id: proposal-id,
        amount: amount,
        allocated-block: stacks-block-height,
        spent: u0
      }
    )
    (ok true)
  )
)

(define-public (spend-allocation (proposal-id uint) (amount uint))
  (let (
    (allocation-data (unwrap! (map-get? budget-allocations proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get proposer proposal-data)) ERR_NOT_AUTHORIZED)
    (asserts! (<= (+ (get spent allocation-data) amount) (get amount allocation-data)) ERR_INSUFFICIENT_TOKENS)
    
    (map-set budget-allocations proposal-id
      (merge allocation-data {spent: (+ (get spent allocation-data) amount)})
    )
    (ok true)
  )
)

(define-public (transfer-tokens (recipient principal) (amount uint))
  (let ((sender-data (unwrap! (map-get? homeowners tx-sender) ERR_NOT_HOMEOWNER)))
    (asserts! (>= (get tokens sender-data) amount) ERR_INSUFFICIENT_TOKENS)
    (try! (ft-transfer? hoa-token amount tx-sender recipient))
    
    (map-set homeowners tx-sender
      (merge sender-data {tokens: (- (get tokens sender-data) amount)})
    )
    
    (match (map-get? homeowners recipient)
      recipient-data (map-set homeowners recipient
        (merge recipient-data {tokens: (+ (get tokens recipient-data) amount)})
      )
      (map-set homeowners recipient
        {
          tokens: amount,
          property-value: u0,
          registered-block: stacks-block-height
        }
      )
    )
    (ok true)
  )
)

(define-read-only (get-homeowner-info (homeowner principal))
  (map-get? homeowners homeowner)
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes {proposal-id: proposal-id, voter: voter})
)

(define-read-only (get-budget-allocation (proposal-id uint))
  (map-get? budget-allocations proposal-id)
)

(define-read-only (get-total-budget)
  (var-get total-budget)
)

(define-read-only (get-proposal-count)
  (var-get proposal-counter)
)

(define-read-only (get-token-balance (owner principal))
  (ft-get-balance hoa-token owner)
)

(define-read-only (get-total-token-supply)
  (ft-get-supply hoa-token)
)


(define-map emergency-votes {proposal-id: uint, voter: principal} bool)
(define-map emergency-proposals uint
  {
    title: (string-ascii 100),
    emergency-type: (string-ascii 50),
    requested-amount: uint,
    proposer: principal,
    start-block: uint,
    end-block: uint,
    yes-votes: uint,
    total-voting-power: uint,
    executed: bool
  }
)

(define-public (create-emergency-proposal (title (string-ascii 100)) (emergency-type (string-ascii 50)) (requested-amount uint))
  (let (
    (caller tx-sender)
    (proposal-id (+ (var-get emergency-proposal-id) u1))
    (homeowner-data (unwrap! (map-get? homeowners caller) ERR_NOT_HOMEOWNER))
  )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (not (var-get emergency-active)) ERR_EMERGENCY_ACTIVE)
    (asserts! (>= (get tokens homeowner-data) u10) ERR_INSUFFICIENT_TOKENS)
    
    (map-set emergency-proposals proposal-id
      {
        title: title,
        emergency-type: emergency-type,
        requested-amount: requested-amount,
        proposer: caller,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height EMERGENCY_VOTING_DURATION),
        yes-votes: u0,
        total-voting-power: u0,
        executed: false
      }
    )
    (var-set emergency-proposal-id proposal-id)
    (var-set emergency-active true)
    (ok proposal-id)
  )
)

(define-public (emergency-vote (proposal-id uint))
  (let (
    (caller tx-sender)
    (homeowner-data (unwrap! (map-get? homeowners caller) ERR_NOT_HOMEOWNER))
    (proposal-data (unwrap! (map-get? emergency-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (voting-power (get tokens homeowner-data))
  )
    (asserts! (is-none (map-get? emergency-votes {proposal-id: proposal-id, voter: caller})) ERR_ALREADY_VOTED)
    (asserts! (<= stacks-block-height (get end-block proposal-data)) ERR_VOTING_ENDED)
    
    (map-set emergency-votes {proposal-id: proposal-id, voter: caller} true)
    (map-set emergency-proposals proposal-id
      (merge proposal-data
        {
          yes-votes: (+ (get yes-votes proposal-data) voting-power),
          total-voting-power: (+ (get total-voting-power proposal-data) voting-power)
        }
      )
    )
    (ok true)
  )
)

(define-public (execute-emergency-proposal (proposal-id uint))
  (let (
    (proposal-data (unwrap! (map-get? emergency-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (total-supply (ft-get-supply hoa-token))
  )
    (asserts! (> stacks-block-height (get end-block proposal-data)) ERR_VOTING_ACTIVE)
    (asserts! (not (get executed proposal-data)) ERR_VOTING_ENDED)
    
    (let ((threshold-met (>= (* (get total-voting-power proposal-data) u100) (* total-supply EMERGENCY_THRESHOLD))))
      (if threshold-met
        (begin
          (map-set emergency-proposals proposal-id (merge proposal-data {executed: true}))
          (if (> (get requested-amount proposal-data) u0)
            (begin
              (try! (emergency-allocate-funds proposal-id (get requested-amount proposal-data)))
              (var-set emergency-active false)
              (ok true)
            )
            (begin
              (var-set emergency-active false)
              (ok true)
            )
          )
        )
        (begin
          (map-set emergency-proposals proposal-id (merge proposal-data {executed: true}))
          (var-set emergency-active false)
          (ok false)
        )
      )
    )
  )
)

(define-private (emergency-allocate-funds (proposal-id uint) (amount uint))
  (begin
    (var-set total-budget (+ (var-get total-budget) amount))
    (try! (allocate-budget proposal-id amount))
    (ok true)
  )
)

(define-read-only (get-emergency-proposal (proposal-id uint))
  (map-get? emergency-proposals proposal-id)
)

(define-read-only (is-emergency-active)
  (var-get emergency-active)
)
