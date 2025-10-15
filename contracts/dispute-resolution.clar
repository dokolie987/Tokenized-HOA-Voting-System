(define-constant ERR_NOT_HOMEOWNER (err u107))
(define-constant ERR_DISPUTE_NOT_FOUND (err u300))
(define-constant ERR_ALREADY_VOTED (err u301))
(define-constant ERR_INSUFFICIENT_TOKENS (err u302))
(define-constant ERR_VOTING_ENDED (err u303))
(define-constant ERR_VOTING_ACTIVE (err u304))
(define-constant ERR_INVALID_PARAMETERS (err u305))

(define-data-var dispute-counter uint u0)
(define-constant MIN_VOTING_TOKENS u5)
(define-constant DISPUTE_VOTING_DURATION u288)

(define-map homeowner-tokens principal uint)

(define-map disputes uint
  {
    title: (string-ascii 100),
    description: (string-ascii 400),
    respondent: principal,
    filer: principal,
    filed-block: uint,
    end-block: uint,
    favor-votes: uint,
    against-votes: uint,
    total-voting-power: uint,
    status: (string-ascii 20),
    resolved: bool
  }
)

(define-map dispute-votes {dispute-id: uint, voter: principal} bool)

(define-public (register-homeowner (tokens uint))
  (begin
    (map-set homeowner-tokens tx-sender tokens)
    (ok tokens)
  )
)

(define-public (file-dispute 
  (title (string-ascii 100))
  (description (string-ascii 400))
  (respondent principal))
  (let ((dispute-id (+ (var-get dispute-counter) u1)))
    (asserts! (is-some (map-get? homeowner-tokens tx-sender)) ERR_NOT_HOMEOWNER)
    (asserts! (>= (len title) u5) ERR_INVALID_PARAMETERS)
    (asserts! (not (is-eq tx-sender respondent)) ERR_INVALID_PARAMETERS)
    
    (map-set disputes dispute-id
      {
        title: title,
        description: description,
        respondent: respondent,
        filer: tx-sender,
        filed-block: stacks-block-height,
        end-block: (+ stacks-block-height DISPUTE_VOTING_DURATION),
        favor-votes: u0,
        against-votes: u0,
        total-voting-power: u0,
        status: "active",
        resolved: false
      }
    )
    (var-set dispute-counter dispute-id)
    (ok dispute-id)
  )
)

(define-public (vote-on-dispute (dispute-id uint) (in-favor bool))
  (let (
    (dispute-data (unwrap! (map-get? disputes dispute-id) ERR_DISPUTE_NOT_FOUND))
    (voter-tokens (unwrap! (map-get? homeowner-tokens tx-sender) ERR_NOT_HOMEOWNER))
  )
    (asserts! (>= voter-tokens MIN_VOTING_TOKENS) ERR_INSUFFICIENT_TOKENS)
    (asserts! (is-none (map-get? dispute-votes {dispute-id: dispute-id, voter: tx-sender})) ERR_ALREADY_VOTED)
    (asserts! (<= stacks-block-height (get end-block dispute-data)) ERR_VOTING_ENDED)
    
    (map-set dispute-votes {dispute-id: dispute-id, voter: tx-sender} in-favor)
    
    (if in-favor
      (map-set disputes dispute-id
        (merge dispute-data
          {
            favor-votes: (+ (get favor-votes dispute-data) voter-tokens),
            total-voting-power: (+ (get total-voting-power dispute-data) voter-tokens)
          }
        )
      )
      (map-set disputes dispute-id
        (merge dispute-data
          {
            against-votes: (+ (get against-votes dispute-data) voter-tokens),
            total-voting-power: (+ (get total-voting-power dispute-data) voter-tokens)
          }
        )
      )
    )
    (ok true)
  )
)

(define-public (resolve-dispute (dispute-id uint))
  (let ((dispute-data (unwrap! (map-get? disputes dispute-id) ERR_DISPUTE_NOT_FOUND)))
    (asserts! (> stacks-block-height (get end-block dispute-data)) ERR_VOTING_ACTIVE)
    (asserts! (not (get resolved dispute-data)) ERR_VOTING_ENDED)
    
    (let ((outcome (if (> (get favor-votes dispute-data) (get against-votes dispute-data)) "upheld" "dismissed")))
      (map-set disputes dispute-id
        (merge dispute-data {status: outcome, resolved: true})
      )
      (ok outcome)
    )
  )
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes dispute-id)
)

(define-read-only (get-dispute-count)
  (var-get dispute-counter)
)

(define-read-only (has-voted-on-dispute (dispute-id uint) (voter principal))
  (is-some (map-get? dispute-votes {dispute-id: dispute-id, voter: voter}))
)

(define-read-only (get-homeowner-tokens (homeowner principal))
  (map-get? homeowner-tokens homeowner)
)

