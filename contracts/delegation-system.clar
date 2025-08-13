(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_ALREADY_VOTED (err u101))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u102))
(define-constant ERR_VOTING_ENDED (err u103))
(define-constant ERR_NOT_HOMEOWNER (err u107))
(define-constant ERR_CANNOT_DELEGATE_TO_SELF (err u200))
(define-constant ERR_DELEGATE_NOT_HOMEOWNER (err u201))
(define-constant ERR_NO_DELEGATION_FOUND (err u202))
(define-constant ERR_CIRCULAR_DELEGATION (err u203))

(define-map delegations principal principal)
(define-map delegation-counts principal uint)
(define-map homeowner-tokens principal uint)

(define-public (register-for-delegation (tokens uint))
  (begin
    (map-set homeowner-tokens tx-sender tokens)
    (ok tokens)
  )
)

(define-public (delegate-voting-power (delegate principal))
  (let ((caller tx-sender))
    (asserts! (not (is-eq caller delegate)) ERR_CANNOT_DELEGATE_TO_SELF)
    (asserts! (is-some (map-get? homeowner-tokens delegate)) ERR_DELEGATE_NOT_HOMEOWNER)
    (asserts! (is-some (map-get? homeowner-tokens caller)) ERR_NOT_HOMEOWNER)
    (asserts! (is-none (map-get? delegations delegate)) ERR_CIRCULAR_DELEGATION)
    
    (match (map-get? delegations caller)
      old-delegate (map-set delegation-counts old-delegate 
        (- (default-to u0 (map-get? delegation-counts old-delegate)) u1))
      true
    )
    
    (map-set delegations caller delegate)
    (map-set delegation-counts delegate 
      (+ (default-to u0 (map-get? delegation-counts delegate)) u1))
    (ok delegate)
  )
)

(define-public (revoke-delegation)
  (let ((caller tx-sender))
    (match (map-get? delegations caller)
      delegate (begin
        (map-delete delegations caller)
        (map-set delegation-counts delegate 
          (- (default-to u0 (map-get? delegation-counts delegate)) u1))
        (ok true)
      )
      ERR_NO_DELEGATION_FOUND
    )
  )
)

(define-public (get-voting-power-with-delegation (homeowner principal))
  (let (
    (base-power (default-to u0 (map-get? homeowner-tokens homeowner)))
    (delegated-power (calculate-delegated-power homeowner))
  )
    (ok (+ base-power delegated-power))
  )
)

(define-private (calculate-delegated-power (delegate principal))
  (let ((delegation-count (default-to u0 (map-get? delegation-counts delegate))))
    (if (> delegation-count u0)
      (* delegation-count u10)
      u0
    )
  )
)

(define-read-only (get-delegation (homeowner principal))
  (map-get? delegations homeowner)
)

(define-read-only (get-delegation-count (delegate principal))
  (default-to u0 (map-get? delegation-counts delegate))
)

(define-read-only (get-effective-voting-power (homeowner principal))
  (let (
    (base-power (default-to u0 (map-get? homeowner-tokens homeowner)))
    (delegated-power (calculate-delegated-power homeowner))
  )
    (+ base-power delegated-power)
  )
)

(define-read-only (has-delegation (homeowner principal))
  (is-some (map-get? delegations homeowner))
)

(define-read-only (get-homeowner-tokens (homeowner principal))
  (map-get? homeowner-tokens homeowner)
)