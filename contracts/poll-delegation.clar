(define-constant err-not-found (err u200))
(define-constant err-self-delegation (err u201))
(define-constant err-circular-delegation (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-already-voted (err u204))

(define-fungible-token voting-power)

(define-data-var total-voting-power uint u0)

(define-map delegations
  { delegator: principal }
  { delegate: principal, delegation-block: uint }
)

(define-map delegate-power
  { delegate: principal }
  { total-power: uint, delegator-count: uint }
)

(define-map poll-delegate-votes
  { poll-id: uint, delegate: principal }
  { option-id: uint, power-used: uint, vote-block: uint }
)

(define-map user-voting-power
  { user: principal }
  { base-power: uint, delegated-power: uint }
)

(define-read-only (get-delegation (delegator principal))
  (map-get? delegations { delegator: delegator })
)

(define-read-only (get-delegate-power (delegate principal))
  (default-to { total-power: u0, delegator-count: u0 } 
    (map-get? delegate-power { delegate: delegate }))
)

(define-read-only (get-user-voting-power (user principal))
  (default-to { base-power: u0, delegated-power: u0 }
    (map-get? user-voting-power { user: user }))
)

(define-read-only (get-effective-voting-power (user principal))
  (let ((user-power (get-user-voting-power user)))
    (+ (get base-power user-power) (get delegated-power user-power)))
)

(define-read-only (get-poll-delegate-vote (poll-id uint) (delegate principal))
  (map-get? poll-delegate-votes { poll-id: poll-id, delegate: delegate })
)

(define-private (check-circular-delegation (delegator principal) (delegate principal) (depth uint))
  (if (> depth u10)
    false
    (if (is-eq delegator delegate)
      false
      (match (get-delegation delegate)
        next-delegate (check-circular-delegation delegator (get delegate next-delegate) (+ depth u1))
        true
      )
    )
  )
)

(define-public (mint-voting-power (recipient principal) (amount uint))
  (let ((current-power (get-user-voting-power recipient)))
    (map-set user-voting-power
      { user: recipient }
      { 
        base-power: (+ (get base-power current-power) amount),
        delegated-power: (get delegated-power current-power)
      }
    )
    (var-set total-voting-power (+ (var-get total-voting-power) amount))
    (ft-mint? voting-power amount recipient)
  )
)

(define-public (delegate-voting-power (delegate principal))
  (let (
    (current-delegation (get-delegation tx-sender))
    (delegator-power (get-user-voting-power tx-sender))
    (current-delegate-power (get-delegate-power delegate))
    (base-power (get base-power delegator-power))
  )
    (asserts! (not (is-eq tx-sender delegate)) err-self-delegation)
    (asserts! (check-circular-delegation tx-sender delegate u0) err-circular-delegation)
    (asserts! (> base-power u0) err-not-found)
    
    (match current-delegation
      existing-delegation (begin
        (let ((old-delegate (get delegate existing-delegation)))
          (let ((old-delegate-power (get-delegate-power old-delegate)))
            (map-set delegate-power
              { delegate: old-delegate }
              {
                total-power: (- (get total-power old-delegate-power) base-power),
                delegator-count: (- (get delegator-count old-delegate-power) u1)
              }
            )
          )
        )
      )
      true
    )
    
    (map-set delegations
      { delegator: tx-sender }
      { delegate: delegate, delegation-block: stacks-block-height }
    )
    
    (map-set delegate-power
      { delegate: delegate }
      {
        total-power: (+ (get total-power current-delegate-power) base-power),
        delegator-count: (+ (get delegator-count current-delegate-power) u1)
      }
    )
    
    (ok true)
  )
)

(define-public (revoke-delegation)
  (let (
    (current-delegation (unwrap! (get-delegation tx-sender) err-not-found))
    (delegate (get delegate current-delegation))
    (delegator-power (get-user-voting-power tx-sender))
    (current-delegate-power (get-delegate-power delegate))
    (base-power (get base-power delegator-power))
  )
    (map-delete delegations { delegator: tx-sender })
    
    (map-set delegate-power
      { delegate: delegate }
      {
        total-power: (- (get total-power current-delegate-power) base-power),
        delegator-count: (- (get delegator-count current-delegate-power) u1)
      }
    )
    
    (ok true)
  )
)

(define-public (delegate-vote (poll-id uint) (option-id uint))
  (let (
    (delegate-power-data (get-delegate-power tx-sender))
    (total-power (get total-power delegate-power-data))
    (existing-vote (get-poll-delegate-vote poll-id tx-sender))
  )
    (asserts! (> total-power u0) err-unauthorized)
    (asserts! (is-none existing-vote) err-already-voted)
    
    (map-set poll-delegate-votes
      { poll-id: poll-id, delegate: tx-sender }
      { 
        option-id: option-id, 
        power-used: total-power,
        vote-block: stacks-block-height
      }
    )
    
    (ok total-power)
  )
)

(define-public (transfer-voting-power (amount uint) (recipient principal))
  (let (
    (sender-power (get-user-voting-power tx-sender))
    (recipient-power (get-user-voting-power recipient))
    (sender-base (get base-power sender-power))
  )
    (asserts! (>= sender-base amount) err-unauthorized)
    
    (map-set user-voting-power
      { user: tx-sender }
      {
        base-power: (- sender-base amount),
        delegated-power: (get delegated-power sender-power)
      }
    )
    
    (map-set user-voting-power
      { user: recipient }
      {
        base-power: (+ (get base-power recipient-power) amount),
        delegated-power: (get delegated-power recipient-power)
      }
    )
    
    (ft-transfer? voting-power amount tx-sender recipient)
  )
)
