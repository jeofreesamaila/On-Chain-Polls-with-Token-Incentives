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
    is-finalized: bool,
    weighted-voting-enabled: bool,
    total-voting-power: uint
  }
)

(define-constant err-quorum-not-set (err u120))
(define-constant err-quorum-not-met (err u121))

(define-map poll-quorums
  { poll-id: uint }
  { threshold: uint, use-voting-power: bool }
)

(define-read-only (get-quorum (poll-id uint))
  (map-get? poll-quorums { poll-id: poll-id })
)

(define-public (set-poll-quorum (poll-id uint) (threshold uint) (use-voting-power bool))
  (let (
    (poll-data (unwrap! (get-poll poll-id) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set poll-quorums
      { poll-id: poll-id }
      { threshold: threshold, use-voting-power: use-voting-power }
    )
    (ok true)
  )
)

(define-read-only (get-quorum-status (poll-id uint))
  (let (
    (poll-data (unwrap! (get-poll poll-id) err-not-found))
    (q (unwrap! (get-quorum poll-id) err-quorum-not-set))
    (total (if (get use-voting-power q) (get total-voting-power poll-data) (get total-votes poll-data)))
    (met (>= total (get threshold q)))
  )
    (ok {
      threshold: (get threshold q),
      use-voting-power: (get use-voting-power q),
      total: total,
      met: met
    })
  )
)

(define-public (finalize-poll-with-quorum (poll-id uint))
  (let (
    (poll-data (unwrap! (get-poll poll-id) err-not-found))
    (q (unwrap! (get-quorum poll-id) err-quorum-not-set))
    (total (if (get use-voting-power q) (get total-voting-power poll-data) (get total-votes poll-data)))
    (met (>= total (get threshold q)))
  )
    (asserts! (>= stacks-block-height (get end-block poll-data)) err-poll-active)
    (asserts! (not (get is-finalized poll-data)) err-poll-ended)
    (asserts! met err-quorum-not-met)
    (map-set polls
      { poll-id: poll-id }
      {
        title: (get title poll-data),
        description: (get description poll-data),
        creator: (get creator poll-data),
        end-block: (get end-block poll-data),
        total-votes: (get total-votes poll-data),
        reward-pool: (get reward-pool poll-data),
        is-finalized: true,
        weighted-voting-enabled: (get weighted-voting-enabled poll-data),
        total-voting-power: (get total-voting-power poll-data)
      }
    )
    (ok true)
  )
)

(define-map poll-options
  { poll-id: uint, option-id: uint }
  {
    text: (string-ascii 200),
    vote-count: uint,
    weighted-vote-count: uint
  }
)

(define-map poll-option-count
  { poll-id: uint }
  { count: uint }
)

(define-map user-votes
  { poll-id: uint, voter: principal }
  { option-id: uint, vote-block: uint, voting-power: uint }
)

(define-map weighted-voter-snapshots
  { poll-id: uint, voter: principal }
  { token-balance-at-vote: uint, computed-voting-power: uint }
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

(define-public (create-weighted-poll (title (string-ascii 100)) (description (string-ascii 500)) (duration-blocks uint) (option1 (string-ascii 200)) (option2 (string-ascii 200)) (option3 (optional (string-ascii 200))) (option4 (optional (string-ascii 200))) (enable-weighted-voting bool))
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
        is-finalized: false,
        weighted-voting-enabled: enable-weighted-voting,
        total-voting-power: u0
      }
    )
    (map-set poll-options
      { poll-id: poll-id, option-id: u1 }
      { text: option1, vote-count: u0, weighted-vote-count: u0 }
    )
    (map-set poll-options
      { poll-id: poll-id, option-id: u2 }
      { text: option2, vote-count: u0, weighted-vote-count: u0 }
    )
    (match option3
      some-option3 (map-set poll-options
        { poll-id: poll-id, option-id: u3 }
        { text: some-option3, vote-count: u0, weighted-vote-count: u0 }
      )
      true
    )
    (match option4
      some-option4 (map-set poll-options
        { poll-id: poll-id, option-id: u4 }
        { text: some-option4, vote-count: u0, weighted-vote-count: u0 }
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
      { option-id: option-id, vote-block: stacks-block-height, voting-power: u1 }
    )
    
    (map-set poll-options
      { poll-id: poll-id, option-id: option-id }
      {
        text: (get text option-data),
        vote-count: (+ (get vote-count option-data) u1),
        weighted-vote-count: (+ (get weighted-vote-count option-data) u1)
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
        is-finalized: (get is-finalized poll-data),
        weighted-voting-enabled: (get weighted-voting-enabled poll-data),
        total-voting-power: (+ (get total-voting-power poll-data) u1)
      }
    )
    
    (try! (ft-mint? poll-token reward-amount tx-sender))
    
    (ok true)
  )
)

(define-public (weighted-vote (poll-id uint) (option-id uint))
  (let (
    (poll-data (unwrap! (get-poll poll-id) err-not-found))
    (option-data (unwrap! (get-poll-option poll-id option-id) err-invalid-option))
    (existing-vote (get-user-vote poll-id tx-sender))
    (reward-amount (var-get token-reward-per-vote))
    (voter-token-balance (ft-get-balance poll-token tx-sender))
    (voting-power (calculate-voting-power voter-token-balance))
  )
    (asserts! (get weighted-voting-enabled poll-data) err-weighted-voting-disabled)
    (asserts! (< stacks-block-height (get end-block poll-data)) err-poll-ended)
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (> voting-power u0) err-insufficient-voting-power)
    
    (map-set user-votes
      { poll-id: poll-id, voter: tx-sender }
      { option-id: option-id, vote-block: stacks-block-height, voting-power: voting-power }
    )
    
    (map-set weighted-voter-snapshots
      { poll-id: poll-id, voter: tx-sender }
      { token-balance-at-vote: voter-token-balance, computed-voting-power: voting-power }
    )
    
    (map-set poll-options
      { poll-id: poll-id, option-id: option-id }
      {
        text: (get text option-data),
        vote-count: (+ (get vote-count option-data) u1),
        weighted-vote-count: (+ (get weighted-vote-count option-data) voting-power)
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
        is-finalized: (get is-finalized poll-data),
        weighted-voting-enabled: (get weighted-voting-enabled poll-data),
        total-voting-power: (+ (get total-voting-power poll-data) voting-power)
      }
    )
    
    (try! (ft-mint? poll-token reward-amount tx-sender))
    
    (ok voting-power)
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
        is-finalized: true,
        weighted-voting-enabled: (get weighted-voting-enabled poll-data),
        total-voting-power: (get total-voting-power poll-data)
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


(define-constant err-invalid-poll (err u202))
(define-constant err-already-analyzed (err u203))
(define-constant err-pool-not-found (err u204))
(define-constant err-insufficient-pool-balance (err u205))
(define-constant err-insufficient-voting-power (err u206))
(define-constant err-weighted-voting-disabled (err u207))
(define-constant err-cannot-delegate-to-self (err u208))
(define-constant err-delegation-cycle-detected (err u209))
(define-constant err-no-delegation-found (err u210))

(define-data-var total-polls-analyzed uint u0)
(define-data-var total-unique-voters uint u0)
(define-data-var next-pool-id uint u1)
(define-data-var total-community-contributions uint u0)

(define-map user-analytics
  { user: principal }
  {
    total-votes: uint,
    polls-participated: uint,
    reputation-score: uint,
    early-voter-count: uint,
    last-vote-block: uint,
    streak-count: uint,
    average-participation-time: uint
  }
)

(define-map poll-analytics
  { poll-id: uint }
  {
    participation-rate: uint,
    average-vote-time: uint,
    early-voters: uint,
    late-voters: uint,
    peak-voting-block: uint,
    voter-diversity-score: uint,
    is-analyzed: bool
  }
)

(define-map voting-timeline
  { poll-id: uint, block-height: uint }
  { votes-at-block: uint }
)

(define-map user-poll-timing
  { user: principal, poll-id: uint }
  {
    vote-block: uint,
    relative-timing: uint,
    was-early-voter: bool
  }
)

(define-map reputation-milestones
  { user: principal }
  {
    bronze-achieved: bool,
    silver-achieved: bool,
    gold-achieved: bool,
    platinum-achieved: bool
  }
)

(define-map community-pools
  { pool-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    total-balance: uint,
    contributors-count: uint,
    multiplier-bonus: uint,
    is-active: bool,
    created-block: uint
  }
)

(define-map user-pool-contributions
  { user: principal, pool-id: uint }
  {
    amount-contributed: uint,
    reputation-earned: uint,
    contribution-block: uint
  }
)

(define-map delegations
  { delegator: principal }
  {
    delegate: principal,
    delegation-block: uint,
    is-active: bool
  }
)

(define-map delegation-received
  { delegate: principal }
  { total-delegators: uint, total-delegated-power: uint }
)

(define-read-only (get-user-analytics (user principal))
  (map-get? user-analytics { user: user })
)

(define-read-only (get-poll-analytics (poll-id uint))
  (map-get? poll-analytics { poll-id: poll-id })
)

(define-read-only (get-user-reputation (user principal))
  (default-to u0 (get reputation-score (map-get? user-analytics { user: user })))
)

(define-read-only (get-reputation-tier (user principal))
  (let ((reputation (get-user-reputation user)))
    (if (>= reputation u1000)
      "Platinum"
      (if (>= reputation u500)
        "Gold"
        (if (>= reputation u200)
          "Silver"
          (if (>= reputation u50)
            "Bronze"
            "Novice"
          )
        )
      )
    )
  )
)

(define-read-only (get-voting-timeline (poll-id uint) (target-block-height uint))
  (map-get? voting-timeline { poll-id: poll-id, block-height: target-block-height })
)

(define-private (max (a uint) (b uint))
  (if (>= a b) a b)
)

(define-private (min (a uint) (b uint))
  (if (<= a b) a b)
)

(define-read-only (get-platform-stats)
  (ok {
    total-polls-analyzed: (var-get total-polls-analyzed),
    total-unique-voters: (var-get total-unique-voters),
    average-reputation: u0 ;; On-chain calculation not possible, set to 0 or use off-chain aggregation
  })
)

(define-read-only (get-user-milestones (user principal))
  (map-get? reputation-milestones { user: user })
)

(define-read-only (get-community-pool (pool-id uint))
  (map-get? community-pools { pool-id: pool-id })
)

(define-read-only (get-user-pool-contribution (user principal) (pool-id uint))
  (map-get? user-pool-contributions { user: user, pool-id: pool-id })
)

(define-read-only (get-next-pool-id)
  (var-get next-pool-id)
)

(define-read-only (get-total-community-contributions)
  (var-get total-community-contributions)
)

(define-read-only (get-weighted-voter-snapshot (poll-id uint) (voter principal))
  (map-get? weighted-voter-snapshots { poll-id: poll-id, voter: voter })
)

(define-read-only (get-delegation (delegator principal))
  (map-get? delegations { delegator: delegator })
)

(define-read-only (get-delegation-received (delegate principal))
  (map-get? delegation-received { delegate: delegate })
)

(define-read-only (get-active-delegate (user principal))
  (let ((delegation-data (get-delegation user)))
    (match delegation-data
      some-delegation (if (get is-active some-delegation)
                        (some (get delegate some-delegation))
                        none)
      none
    )
  )
)

(define-private (calculate-voting-power (token-balance uint))
  (if (< token-balance u100)
    u1
    (if (< token-balance u1000)
      (/ token-balance u10)
      (+ u100 (/ (- token-balance u1000) u50))
    )
  )
)

(define-public (record-vote-analytics (poll-id uint) (voter principal) (vote-block uint) (poll-start-block uint) (poll-end-block uint))
  (let (
    (existing-user-data (default-to 
      { total-votes: u0, polls-participated: u0, reputation-score: u0, early-voter-count: u0, last-vote-block: u0, streak-count: u0, average-participation-time: u0 }
      (get-user-analytics voter)
    ))
    (poll-duration (- poll-end-block poll-start-block))
    (vote-timing (- vote-block poll-start-block))
    (relative-timing (/ (* vote-timing u100) poll-duration))
    (is-early-voter (< relative-timing u25))
    (reputation-bonus (if is-early-voter u15 u10))
    (streak-bonus (if (and (> (get last-vote-block existing-user-data) u0) 
                          (< (- vote-block (get last-vote-block existing-user-data)) u1000)) u5 u0))
  )
    (map-set user-analytics
      { user: voter }
      {
        total-votes: (+ (get total-votes existing-user-data) u1),
        polls-participated: (+ (get polls-participated existing-user-data) u1),
        reputation-score: (+ (get reputation-score existing-user-data) reputation-bonus streak-bonus),
        early-voter-count: (+ (get early-voter-count existing-user-data) (if is-early-voter u1 u0)),
        last-vote-block: vote-block,
        streak-count: (if (> streak-bonus u0) (+ (get streak-count existing-user-data) u1) u0),
        average-participation-time: (/ (+ (* (get average-participation-time existing-user-data) (get polls-participated existing-user-data)) relative-timing) (+ (get polls-participated existing-user-data) u1))
      }
    )
    
    (map-set user-poll-timing
      { user: voter, poll-id: poll-id }
      {
        vote-block: vote-block,
        relative-timing: relative-timing,
        was-early-voter: is-early-voter
      }
    )
    
    (let ((timeline-entry (default-to { votes-at-block: u0 } (get-voting-timeline poll-id vote-block))))
      (map-set voting-timeline
        { poll-id: poll-id, block-height: vote-block }
        { votes-at-block: (+ (get votes-at-block timeline-entry) u1) }
      )
    )
    
    (unwrap! (update-reputation-milestones voter) (err u999))
    (ok true)
  )
)

(define-public (analyze-poll-completion (poll-id uint) (total-votes uint) (poll-duration uint) (total-eligible-voters uint))
  (let (
    (existing-analytics (get-poll-analytics poll-id))
    (participation-rate (/ (* total-votes u100) (max total-eligible-voters u1)))
    (early-voters (fold + (map count-early-voters-for-poll (list poll-id)) u0))
    (late-voters (- total-votes early-voters))
  )
    (asserts! (is-none existing-analytics) err-already-analyzed)
    
    (map-set poll-analytics
      { poll-id: poll-id }
      {
        participation-rate: participation-rate,
        average-vote-time: (/ poll-duration u2),
        early-voters: early-voters,
        late-voters: late-voters,
        peak-voting-block: u0,
        voter-diversity-score: (min participation-rate u100),
        is-analyzed: true
      }
    )
    
    (var-set total-polls-analyzed (+ (var-get total-polls-analyzed) u1))
    (ok true)
  )
)

(define-private (count-early-voters-for-poll (poll-id uint))
  u0
)

(define-private (update-reputation-milestones (user principal))
  (let (
    (user-rep (get-user-reputation user))
    (existing-milestones (default-to 
      { bronze-achieved: false, silver-achieved: false, gold-achieved: false, platinum-achieved: false }
      (get-user-milestones user)
    ))
  )
    (map-set reputation-milestones
      { user: user }
      {
        bronze-achieved: (or (get bronze-achieved existing-milestones) (>= user-rep u50)),
        silver-achieved: (or (get silver-achieved existing-milestones) (>= user-rep u200)),
        gold-achieved: (or (get gold-achieved existing-milestones) (>= user-rep u500)),
        platinum-achieved: (or (get platinum-achieved existing-milestones) (>= user-rep u1000))
      }
    )
    (ok true)
  )
)

(define-public (get-user-voting-pattern (user principal))
  (let ((user-data (get-user-analytics user)))
    (match user-data
      some-data (ok {
        participation-level: (if (> (get polls-participated some-data) u20) "High" 
                            (if (> (get polls-participated some-data) u5) "Medium" "Low")),
        voting-style: (if (> (get early-voter-count some-data) (/ (get polls-participated some-data) u2)) "Early" "Regular"),
        consistency: (if (> (get streak-count some-data) u5) "Consistent" "Occasional"),
        reputation-tier: (get-reputation-tier user)
      })
      err-not-found
    )
  )
)

(define-public (get-poll-insights (poll-id uint))
  (let ((analytics (get-poll-analytics poll-id)))
    (match analytics
      some-analytics (ok {
        engagement-level: (if (> (get participation-rate some-analytics) u70) "High"
                         (if (> (get participation-rate some-analytics) u30) "Medium" "Low")),
        voting-pattern: (if (> (get early-voters some-analytics) (get late-voters some-analytics)) "Front-loaded" "Distributed"),
        community-interest: (get voter-diversity-score some-analytics)
      })
      err-not-found
    )
  )
)

(define-read-only (get-leaderboard)
  (ok {
    message: "Leaderboard functionality requires off-chain aggregation",
    instruction: "Query user-analytics map for all users and sort by reputation-score"
  })
)

(define-public (create-community-pool (name (string-ascii 50)) (description (string-ascii 200)) (multiplier-bonus uint))
  (let (
    (pool-id (var-get next-pool-id))
  )
    (asserts! (> multiplier-bonus u0) err-invalid-option)
    (asserts! (<= multiplier-bonus u50) err-invalid-option)
    
    (map-set community-pools
      { pool-id: pool-id }
      {
        name: name,
        description: description,
        total-balance: u0,
        contributors-count: u0,
        multiplier-bonus: multiplier-bonus,
        is-active: true,
        created-block: stacks-block-height
      }
    )
    
    (var-set next-pool-id (+ pool-id u1))
    (ok pool-id)
  )
)

(define-public (contribute-to-pool (pool-id uint) (amount uint))
  (let (
    (pool-data (unwrap! (get-community-pool pool-id) err-pool-not-found))
    (existing-contribution (default-to 
      { amount-contributed: u0, reputation-earned: u0, contribution-block: u0 }
      (get-user-pool-contribution tx-sender pool-id)
    ))
    (reputation-bonus (/ amount u5))
  )
    (asserts! (get is-active pool-data) err-invalid-option)
    (asserts! (> amount u0) err-insufficient-balance)
    
    (try! (ft-transfer? poll-token amount tx-sender (as-contract tx-sender)))
    
    (map-set community-pools
      { pool-id: pool-id }
      {
        name: (get name pool-data),
        description: (get description pool-data),
        total-balance: (+ (get total-balance pool-data) amount),
        contributors-count: (if (is-eq (get amount-contributed existing-contribution) u0) 
                            (+ (get contributors-count pool-data) u1) 
                            (get contributors-count pool-data)),
        multiplier-bonus: (get multiplier-bonus pool-data),
        is-active: (get is-active pool-data),
        created-block: (get created-block pool-data)
      }
    )
    
    (map-set user-pool-contributions
      { user: tx-sender, pool-id: pool-id }
      {
        amount-contributed: (+ (get amount-contributed existing-contribution) amount),
        reputation-earned: (+ (get reputation-earned existing-contribution) reputation-bonus),
        contribution-block: stacks-block-height
      }
    )
    
    (let ((existing-user-data (default-to 
      { total-votes: u0, polls-participated: u0, reputation-score: u0, early-voter-count: u0, last-vote-block: u0, streak-count: u0, average-participation-time: u0 }
      (get-user-analytics tx-sender)
    )))
      (map-set user-analytics
        { user: tx-sender }
        {
          total-votes: (get total-votes existing-user-data),
          polls-participated: (get polls-participated existing-user-data),
          reputation-score: (+ (get reputation-score existing-user-data) reputation-bonus),
          early-voter-count: (get early-voter-count existing-user-data),
          last-vote-block: (get last-vote-block existing-user-data),
          streak-count: (get streak-count existing-user-data),
          average-participation-time: (get average-participation-time existing-user-data)
        }
      )
    )
    
    (var-set total-community-contributions (+ (var-get total-community-contributions) amount))
    (ok true)
  )
)

(define-public (claim-enhanced-voting-reward (poll-id uint) (pool-id uint))
  (let (
    (pool-data (unwrap! (get-community-pool pool-id) err-pool-not-found))
    (user-vote (unwrap! (get-user-vote poll-id tx-sender) err-not-found))
    (user-contribution (unwrap! (get-user-pool-contribution tx-sender pool-id) err-not-found))
    (base-reward (var-get token-reward-per-vote))
    (multiplier (get multiplier-bonus pool-data))
    (enhanced-reward (/ (* base-reward multiplier) u10))
    (total-reward (+ base-reward enhanced-reward))
  )
    (asserts! (get is-active pool-data) err-invalid-option)
    (asserts! (>= (get total-balance pool-data) enhanced-reward) err-insufficient-pool-balance)
    (asserts! (> (get amount-contributed user-contribution) u0) err-not-found)
    
    (try! (as-contract (ft-transfer? poll-token enhanced-reward tx-sender tx-sender)))
    
    (map-set community-pools
      { pool-id: pool-id }
      {
        name: (get name pool-data),
        description: (get description pool-data),
        total-balance: (- (get total-balance pool-data) enhanced-reward),
        contributors-count: (get contributors-count pool-data),
        multiplier-bonus: (get multiplier-bonus pool-data),
        is-active: (get is-active pool-data),
        created-block: (get created-block pool-data)
      }
    )
    
    (ok total-reward)
  )
)

(define-public (toggle-pool-status (pool-id uint))
  (let (
    (pool-data (unwrap! (get-community-pool pool-id) err-pool-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set community-pools
      { pool-id: pool-id }
      {
        name: (get name pool-data),
        description: (get description pool-data),
        total-balance: (get total-balance pool-data),
        contributors-count: (get contributors-count pool-data),
        multiplier-bonus: (get multiplier-bonus pool-data),
        is-active: (not (get is-active pool-data)),
        created-block: (get created-block pool-data)
      }
    )
    
    (ok (not (get is-active pool-data)))
  )
)

(define-read-only (get-enhanced-reward-preview (poll-id uint) (pool-id uint))
  (let (
    (pool-data (unwrap! (get-community-pool pool-id) err-pool-not-found))
    (base-reward (var-get token-reward-per-vote))
    (multiplier (get multiplier-bonus pool-data))
    (enhanced-reward (/ (* base-reward multiplier) u10))
  )
    (ok {
      base-reward: base-reward,
      enhanced-reward: enhanced-reward,
      total-reward: (+ base-reward enhanced-reward),
      pool-balance: (get total-balance pool-data),
      multiplier: multiplier
    })
  )
)

(define-read-only (get-weighted-poll-results (poll-id uint))
  (let ((poll-data (unwrap! (get-poll poll-id) (err err-not-found))))
    (ok {
      poll: poll-data,
      option-1: (get-poll-option poll-id u1),
      option-2: (get-poll-option poll-id u2),
      option-3: (get-poll-option poll-id u3),
      option-4: (get-poll-option poll-id u4),
      total-voting-power: (get total-voting-power poll-data),
      weighted-voting-enabled: (get weighted-voting-enabled poll-data)
    })
  )
)

(define-read-only (get-weighted-winning-option (poll-id uint))
  (let (
    (poll-data (unwrap! (get-poll poll-id) err-not-found))
    (option1 (default-to { text: "", vote-count: u0, weighted-vote-count: u0 } (get-poll-option poll-id u1)))
    (option2 (default-to { text: "", vote-count: u0, weighted-vote-count: u0 } (get-poll-option poll-id u2)))
    (option3 (default-to { text: "", vote-count: u0, weighted-vote-count: u0 } (get-poll-option poll-id u3)))
    (option4 (default-to { text: "", vote-count: u0, weighted-vote-count: u0 } (get-poll-option poll-id u4)))
  )
    (asserts! (get weighted-voting-enabled poll-data) err-weighted-voting-disabled)
    (if (and (>= (get weighted-vote-count option1) (get weighted-vote-count option2))
             (>= (get weighted-vote-count option1) (get weighted-vote-count option3))
             (>= (get weighted-vote-count option1) (get weighted-vote-count option4)))
      (ok { option-id: u1, text: (get text option1), weighted-vote-count: (get weighted-vote-count option1) })
      (if (and (>= (get weighted-vote-count option2) (get weighted-vote-count option3))
               (>= (get weighted-vote-count option2) (get weighted-vote-count option4)))
        (ok { option-id: u2, text: (get text option2), weighted-vote-count: (get weighted-vote-count option2) })
        (if (>= (get weighted-vote-count option3) (get weighted-vote-count option4))
          (ok { option-id: u3, text: (get text option3), weighted-vote-count: (get weighted-vote-count option3) })
          (ok { option-id: u4, text: (get text option4), weighted-vote-count: (get weighted-vote-count option4) })
        )
      )
    )
  )
)

(define-read-only (get-voting-power-preview (user principal))
  (let ((token-balance (ft-get-balance poll-token user)))
    (ok {
      current-balance: token-balance,
      voting-power: (calculate-voting-power token-balance),
      power-tier: (if (< token-balance u100) "Novice" 
                   (if (< token-balance u1000) "Regular" "Power Voter"))
    })
  )
)

(define-read-only (has-active-delegation-to (potential-delegator principal) (potential-delegate principal))
  (let ((delegation-info (get-delegation potential-delegate)))
    (match delegation-info
      some-delegation (and (get is-active some-delegation)
                          (is-eq (get delegate some-delegation) potential-delegator))
      false
    )
  )
)

(define-public (delegate-voting-power (delegate principal))
  (let (
    (delegator-balance (ft-get-balance poll-token tx-sender))
    (delegator-voting-power (calculate-voting-power delegator-balance))
    (existing-delegation (get-delegation tx-sender))
    (delegate-received-data (default-to 
      { total-delegators: u0, total-delegated-power: u0 }
      (get-delegation-received delegate)
    ))
  )
    (asserts! (not (is-eq tx-sender delegate)) err-cannot-delegate-to-self)
    (asserts! (not (has-active-delegation-to tx-sender delegate)) err-delegation-cycle-detected)
    
    (match existing-delegation
      some-existing (if (get is-active some-existing)
                     (let ((old-delegate (get delegate some-existing))
                           (old-delegate-data (unwrap! (get-delegation-received old-delegate) err-not-found)))
                       (map-set delegation-received
                         { delegate: old-delegate }
                         {
                           total-delegators: (- (get total-delegators old-delegate-data) u1),
                           total-delegated-power: (- (get total-delegated-power old-delegate-data) delegator-voting-power)
                         }
                       )
                     )
                     true)
      true
    )
    
    (map-set delegations
      { delegator: tx-sender }
      {
        delegate: delegate,
        delegation-block: stacks-block-height,
        is-active: true
      }
    )
    
    (map-set delegation-received
      { delegate: delegate }
      {
        total-delegators: (+ (get total-delegators delegate-received-data) u1),
        total-delegated-power: (+ (get total-delegated-power delegate-received-data) delegator-voting-power)
      }
    )
    
    (ok true)
  )
)

(define-public (revoke-delegation)
  (let (
    (delegation-data (unwrap! (get-delegation tx-sender) err-no-delegation-found))
    (delegate (get delegate delegation-data))
    (delegator-balance (ft-get-balance poll-token tx-sender))
    (delegator-voting-power (calculate-voting-power delegator-balance))
    (delegate-received-data (unwrap! (get-delegation-received delegate) err-not-found))
  )
    (asserts! (get is-active delegation-data) err-no-delegation-found)
    
    (map-set delegations
      { delegator: tx-sender }
      {
        delegate: delegate,
        delegation-block: (get delegation-block delegation-data),
        is-active: false
      }
    )
    
    (map-set delegation-received
      { delegate: delegate }
      {
        total-delegators: (- (get total-delegators delegate-received-data) u1),
        total-delegated-power: (- (get total-delegated-power delegate-received-data) delegator-voting-power)
      }
    )
    
    (ok true)
  )
)

(define-public (vote-as-delegate (poll-id uint) (option-id uint))
  (let (
    (poll-data (unwrap! (get-poll poll-id) err-not-found))
    (option-data (unwrap! (get-poll-option poll-id option-id) err-invalid-option))
    (existing-vote (get-user-vote poll-id tx-sender))
    (reward-amount (var-get token-reward-per-vote))
    (delegate-balance (ft-get-balance poll-token tx-sender))
    (delegate-power (calculate-voting-power delegate-balance))
    (delegation-info (default-to 
      { total-delegators: u0, total-delegated-power: u0 }
      (get-delegation-received tx-sender)
    ))
    (total-voting-power (+ delegate-power (get total-delegated-power delegation-info)))
  )
    (asserts! (get weighted-voting-enabled poll-data) err-weighted-voting-disabled)
    (asserts! (< stacks-block-height (get end-block poll-data)) err-poll-ended)
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (> total-voting-power u0) err-insufficient-voting-power)
    
    (map-set user-votes
      { poll-id: poll-id, voter: tx-sender }
      { option-id: option-id, vote-block: stacks-block-height, voting-power: total-voting-power }
    )
    
    (map-set weighted-voter-snapshots
      { poll-id: poll-id, voter: tx-sender }
      { token-balance-at-vote: delegate-balance, computed-voting-power: total-voting-power }
    )
    
    (map-set poll-options
      { poll-id: poll-id, option-id: option-id }
      {
        text: (get text option-data),
        vote-count: (+ (get vote-count option-data) u1),
        weighted-vote-count: (+ (get weighted-vote-count option-data) total-voting-power)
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
        is-finalized: (get is-finalized poll-data),
        weighted-voting-enabled: (get weighted-voting-enabled poll-data),
        total-voting-power: (+ (get total-voting-power poll-data) total-voting-power)
      }
    )
    
    (try! (ft-mint? poll-token reward-amount tx-sender))
    
    (ok total-voting-power)
  )
)

(define-read-only (get-delegation-stats (user principal))
  (let (
    (user-balance (ft-get-balance poll-token user))
    (user-voting-power (calculate-voting-power user-balance))
    (delegation-out (get-delegation user))
    (delegation-in (get-delegation-received user))
  )
    (ok {
      personal-voting-power: user-voting-power,
      delegated-to: (match delegation-out
                     some-del (if (get is-active some-del)
                              (some (get delegate some-del))
                              none)
                     none),
      delegations-received: (match delegation-in
                             some-recv (get total-delegators some-recv)
                             u0),
      delegated-power-received: (match delegation-in
                                 some-recv (get total-delegated-power some-recv)
                                 u0),
      total-available-power: (+ user-voting-power 
                               (match delegation-in
                                some-recv (get total-delegated-power some-recv)
                                u0))
    })
  )
)
