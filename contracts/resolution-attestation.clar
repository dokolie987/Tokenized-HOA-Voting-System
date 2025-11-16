(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u106))
(define-constant ERR_RESOLUTION_NOT_FOUND (err u410))
(define-constant ERR_ALREADY_FINALIZED (err u411))
(define-constant ERR_ALREADY_ATTESTED (err u412))
(define-constant ERR_NOT_COMMITTEE_MEMBER (err u404))

(define-map committee-members principal bool)

(define-map resolutions uint
  {
    document-hash: (buff 32),
    document-uri: (string-ascii 120),
    created-by: principal,
    created-block: uint,
    finalized: bool,
    attestation-count: uint
  }
)

(define-map attestations {proposal-id: uint, approver: principal} bool)

(define-data-var approval-threshold uint u2)

(define-public (add-committee-member (member principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-set committee-members member true)
    (ok true)
  )
)

(define-public (remove-committee-member (member principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-delete committee-members member)
    (ok true)
  )
)

(define-public (set-approval-threshold (threshold uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (> threshold u0) ERR_INVALID_AMOUNT)
    (var-set approval-threshold threshold)
    (ok threshold)
  )
)

(define-public (register-resolution (proposal-id uint) (doc-hash (buff 32)) (doc-uri (string-ascii 120)))
  (match (map-get? resolutions proposal-id)
    existing-resolution
      (begin
        (asserts! (not (get finalized existing-resolution)) ERR_ALREADY_FINALIZED)
        (asserts! (> (len doc-uri) u0) ERR_INVALID_AMOUNT)
        (map-set resolutions proposal-id (merge existing-resolution {document-hash: doc-hash, document-uri: doc-uri}))
        (ok true)
      )
    (begin
      (asserts! (> (len doc-uri) u0) ERR_INVALID_AMOUNT)
      (map-set resolutions proposal-id
        {
          document-hash: doc-hash,
          document-uri: doc-uri,
          created-by: tx-sender,
          created-block: stacks-block-height,
          finalized: false,
          attestation-count: u0
        }
      )
      (ok true)
    )
  )
)

(define-public (attest-resolution (proposal-id uint))
  (let (
    (is-committee (default-to false (map-get? committee-members tx-sender)))
    (resolution-data (unwrap! (map-get? resolutions proposal-id) ERR_RESOLUTION_NOT_FOUND))
    (threshold (var-get approval-threshold))
  )
    (asserts! is-committee ERR_NOT_COMMITTEE_MEMBER)
    (asserts! (not (get finalized resolution-data)) ERR_ALREADY_FINALIZED)
    (asserts! (is-none (map-get? attestations {proposal-id: proposal-id, approver: tx-sender})) ERR_ALREADY_ATTESTED)
    
    (map-set attestations {proposal-id: proposal-id, approver: tx-sender} true)
    (let ((new-count (+ (get attestation-count resolution-data) u1)))
      (map-set resolutions proposal-id
        (merge resolution-data {attestation-count: new-count, finalized: (>= new-count threshold)})
      )
      (ok (>= new-count threshold))
    )
  )
)

(define-read-only (get-resolution (proposal-id uint))
  (map-get? resolutions proposal-id)
)

(define-read-only (get-approval-threshold)
  (var-get approval-threshold)
)

(define-read-only (is-committee-member (member principal))
  (default-to false (map-get? committee-members member))
)

(define-read-only (has-attested (proposal-id uint) (approver principal))
  (is-some (map-get? attestations {proposal-id: proposal-id, approver: approver}))
)
