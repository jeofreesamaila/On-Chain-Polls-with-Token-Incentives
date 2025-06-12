(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-poll-ended (err u103))
(define-constant err-poll-active (err u104))
(define-constant err-insufficient-balance (err u105))
(define-constant err-invalid-option (err u106))

(define-fungible-token poll-token)

(define-data-var next-poll-id uint u1)
(define-data-var token-reward-per-vote uint u10)

(define-map polls
  { poll-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    creator: principal,
    end-block: uint,
    total-votes: uint,
    reward-pool: uint,
    is-finalized: bool
  }
)

(define-map poll-options
  { poll-id: uint, option-id: uint }
  {
    text: (string-ascii 200),
    vote-count: uint
  }
)

(define-map poll-option-count
  { poll-id: uint }
  { count: uint }
)

(define-map user-votes
  { poll-id: uint, voter: principal }
  { option-id: uint, stacks-block-height: uint }
)

(define-map user-balances
  { user: principal }
  { balance: uint }
)

(define-read-only (get-poll (poll-id uint))
  (map-get? polls { poll-id: poll-id })
)

(define-read-only (get-poll-option (poll-id uint) (option-id uint))
  (map-get? poll-options { poll-id: poll-id, option-id: option-id })
)

(define-read-only (get-user-vote (poll-id uint) (voter principal))
  (map-get? user-votes { poll-id: poll-id, voter: voter })
)

(define-read-only (get-user-balance (user principal))
  (default-to u0 (get balance (map-get? user-balances { user: user })))
)

(define-read-only (get-token-balance (user principal))
  (ft-get-balance poll-token user)
)

(define-read-only (get-next-poll-id)
  (var-get next-poll-id)
)

(define-read-only (get-reward-per-vote)
  (var-get token-reward-per-vote)
)

(define-read-only (get-poll-results (poll-id uint))
  (let ((poll-data (unwrap! (get-poll poll-id) (err err-not-found))))
    (ok {
      poll: poll-data,
      option-1: (get-poll-option poll-id u1),
      option-2: (get-poll-option poll-id u2),
      option-3: (get-poll-option poll-id u3),
      option-4: (get-poll-option poll-id u4)
    })
  )
)

(define-public (create-poll (title (string-ascii 100)) (description (string-ascii 500)) (duration-blocks uint) (option1 (string-ascii 200)) (option2 (string-ascii 200)) (option3 (optional (string-ascii 200))) (option4 (optional (string-ascii 200))))
  (let (
    (poll-id (var-get next-poll-id))
    (end-block (+ stacks-block-height duration-blocks))
  )
    (map-set polls
      { poll-id: poll-id }
      {
        title: title,
        description: description,
        creator: tx-sender,
        end-block: end-block,
        total-votes: u0,
        reward-pool: u0,
        is-finalized: false
      }
    )
    (map-set poll-options
      { poll-id: poll-id, option-id: u1 }
      { text: option1, vote-count: u0 }
    )
    (map-set poll-options
      { poll-id: poll-id, option-id: u2 }
      { text: option2, vote-count: u0 }
    )
    (match option3
      some-option3 (map-set poll-options
        { poll-id: poll-id, option-id: u3 }
        { text: some-option3, vote-count: u0 }
      )
      true
    )
    (match option4
      some-option4 (map-set poll-options
        { poll-id: poll-id, option-id: u4 }
        { text: some-option4, vote-count: u0 }
      )
      true
    )
    (map-set poll-option-count
      { poll-id: poll-id }
      { count: (if (is-some option4) u4 (if (is-some option3) u3 u2)) }
    )
    (var-set next-poll-id (+ poll-id u1))
    (ok poll-id)
  )
)

(define-public (vote (poll-id uint) (option-id uint))
  (let (
    (poll-data (unwrap! (get-poll poll-id) err-not-found))
    (option-data (unwrap! (get-poll-option poll-id option-id) err-invalid-option))
    (existing-vote (get-user-vote poll-id tx-sender))
    (reward-amount (var-get token-reward-per-vote))
  )
    (asserts! (< stacks-block-height (get end-block poll-data)) err-poll-ended)
    (asserts! (is-none existing-vote) err-already-voted)
    
    (map-set user-votes
      { poll-id: poll-id, voter: tx-sender }
      { option-id: option-id, stacks-block-height: stacks-block-height }
    )
    
    (map-set poll-options
      { poll-id: poll-id, option-id: option-id }
      {
        text: (get text option-data),
        vote-count: (+ (get vote-count option-data) u1)
      }
    )
    
    (map-set polls
      { poll-id: poll-id }
      {
        title: (get title poll-data),
        description: (get description poll-data),
        creator: (get creator poll-data),
        end-block: (get end-block poll-data),
        total-votes: (+ (get total-votes poll-data) u1),
        reward-pool: (+ (get reward-pool poll-data) reward-amount),
        is-finalized: (get is-finalized poll-data)
      }
    )
    
    (try! (ft-mint? poll-token reward-amount tx-sender))
    
    (ok true)
  )
)

(define-public (finalize-poll (poll-id uint))
  (let (
    (poll-data (unwrap! (get-poll poll-id) err-not-found))
  )
    (asserts! (>= stacks-block-height (get end-block poll-data)) err-poll-active)
    (asserts! (not (get is-finalized poll-data)) err-poll-ended)
    
    (map-set polls
      { poll-id: poll-id }
      {
        title: (get title poll-data),
        description: (get description poll-data),
        creator: (get creator poll-data),
        end-block: (get end-block poll-data),
        total-votes: (get total-votes poll-data),
        reward-pool: (get reward-pool poll-data),
        is-finalized: true
      }
    )
    
    (ok true)
  )
)

(define-public (set-reward-per-vote (new-reward uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set token-reward-per-vote new-reward)
    (ok true)
  )
)

(define-public (mint-tokens (recipient principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ft-mint? poll-token amount recipient)
  )
)

(define-public (transfer-tokens (amount uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) err-owner-only)
    (ft-transfer? poll-token amount sender recipient)
  )
)

(define-read-only (get-winning-option (poll-id uint))
  (let (
    (poll-data (unwrap! (get-poll poll-id) err-not-found))
    (option1 (default-to { text: "", vote-count: u0 } (get-poll-option poll-id u1)))
    (option2 (default-to { text: "", vote-count: u0 } (get-poll-option poll-id u2)))
    (option3 (default-to { text: "", vote-count: u0 } (get-poll-option poll-id u3)))
    (option4 (default-to { text: "", vote-count: u0 } (get-poll-option poll-id u4)))
  )
    (if (and (>= (get vote-count option1) (get vote-count option2))
             (>= (get vote-count option1) (get vote-count option3))
             (>= (get vote-count option1) (get vote-count option4)))
      (ok { option-id: u1, text: (get text option1), vote-count: (get vote-count option1) })
      (if (and (>= (get vote-count option2) (get vote-count option3))
               (>= (get vote-count option2) (get vote-count option4)))
        (ok { option-id: u2, text: (get text option2), vote-count: (get vote-count option2) })
        (if (>= (get vote-count option3) (get vote-count option4))
          (ok { option-id: u3, text: (get text option3), vote-count: (get vote-count option3) })
          (ok { option-id: u4, text: (get text option4), vote-count: (get vote-count option4) })
        )
      )
    )
  )
)