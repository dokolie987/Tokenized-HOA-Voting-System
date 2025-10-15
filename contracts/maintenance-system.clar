(define-constant ERR_NOT_HOMEOWNER (err u107))
(define-constant ERR_REQUEST_NOT_FOUND (err u200))
(define-constant ERR_ALREADY_SCORED (err u201))
(define-constant ERR_INVALID_PARAMETERS (err u202))

(define-data-var request-counter uint u0)

(define-map maintenance-requests uint
  {
    title: (string-ascii 80),
    description: (string-ascii 300),
    category: (string-ascii 30),
    urgency: uint,
    estimated-cost: uint,
    requestor: principal,
    submit-block: uint,
    priority-score: uint,
    community-votes: uint,
    status: (string-ascii 20)
  }
)

(define-map homeowner-tokens principal uint)
(define-map request-votes {request-id: uint, voter: principal} bool)

(define-public (register-homeowner (tokens uint))
  (begin
    (map-set homeowner-tokens tx-sender tokens)
    (ok tokens)
  )
)

(define-public (submit-maintenance-request 
  (title (string-ascii 80))
  (description (string-ascii 300))
  (category (string-ascii 30))
  (urgency uint)
  (estimated-cost uint))
  (let ((request-id (+ (var-get request-counter) u1)))
    (asserts! (is-some (map-get? homeowner-tokens tx-sender)) ERR_NOT_HOMEOWNER)
    (asserts! (and (>= urgency u1) (<= urgency u5)) ERR_INVALID_PARAMETERS)
    (asserts! (> estimated-cost u0) ERR_INVALID_PARAMETERS)
    
    (let ((base-score (calculate-priority-score urgency estimated-cost)))
      (map-set maintenance-requests request-id
        {
          title: title,
          description: description,
          category: category,
          urgency: urgency,
          estimated-cost: estimated-cost,
          requestor: tx-sender,
          submit-block: stacks-block-height,
          priority-score: base-score,
          community-votes: u0,
          status: "pending"
        }
      )
      (var-set request-counter request-id)
      (ok request-id)
    )
  )
)

(define-public (vote-request-priority (request-id uint))
  (let ((request-data (unwrap! (map-get? maintenance-requests request-id) ERR_REQUEST_NOT_FOUND)))
    (asserts! (is-some (map-get? homeowner-tokens tx-sender)) ERR_NOT_HOMEOWNER)
    (asserts! (is-none (map-get? request-votes {request-id: request-id, voter: tx-sender})) ERR_ALREADY_SCORED)
    
    (map-set request-votes {request-id: request-id, voter: tx-sender} true)
    (map-set maintenance-requests request-id
      (merge request-data
        {
          community-votes: (+ (get community-votes request-data) u1),
          priority-score: (+ (get priority-score request-data) u5)
        }
      )
    )
    (ok true)
  )
)

(define-private (calculate-priority-score (urgency uint) (cost uint))
  (let (
    (urgency-weight (* urgency u20))
    (cost-factor (if (<= cost u1000) u25 (if (<= cost u5000) u15 u5)))
  )
    (+ urgency-weight cost-factor)
  )
)

(define-read-only (get-maintenance-request (request-id uint))
  (map-get? maintenance-requests request-id)
)

(define-read-only (get-request-count)
  (var-get request-counter)
)

(define-read-only (has-voted (request-id uint) (voter principal))
  (is-some (map-get? request-votes {request-id: request-id, voter: voter}))
)