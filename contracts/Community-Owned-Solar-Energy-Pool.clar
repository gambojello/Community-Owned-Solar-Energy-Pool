(define-constant ERR-NOT-AUTHORIZED (err u1))
(define-constant ERR-INVALID-AMOUNT (err u2))
(define-constant ERR-INSUFFICIENT-SHARES (err u3))
(define-constant ERR-POOL-NOT-ACTIVE (err u4))
(define-constant ERR-ALREADY-CLAIMED (err u5))
(define-constant ERR-NO-PROFITS (err u6))
(define-constant ERR-INVALID-PERIOD (err u7))

(define-constant ERR-MILESTONE-ALREADY-SET (err u8))
(define-constant ERR-MILESTONE-NOT-REACHED (err u9))
(define-constant ERR-MILESTONE-ALREADY-CLAIMED (err u10))

(define-constant ERR-SHARES-LOCKED (err u11))
(define-constant ERR-LOCK-PERIOD-NOT-ENDED (err u12))
(define-constant ERR-NO-LOCKED-SHARES (err u13))
(define-constant ERR-INVALID-LOCK-DURATION (err u14))

(define-constant ERR-BUYBACK-NOT-ACTIVE (err u15))
(define-constant ERR-BUYBACK-ACTIVE (err u16))
(define-constant ERR-BUYBACK-LIMIT-EXCEEDED (err u17))

(define-data-var buyback-active bool false)
(define-data-var buyback-premium-rate uint u100)
(define-data-var buyback-max-per-user uint u0)
(define-data-var buyback-period-id uint u1)

(define-data-var next-milestone-id uint u1)
(define-data-var milestone-reward-pool uint u0)

(define-data-var contract-owner principal tx-sender)
(define-data-var total-shares uint u0)
(define-data-var total-energy-generated uint u0)
(define-data-var total-profits uint u0)
(define-data-var current-profit-period uint u1)
(define-data-var pool-active bool true)
(define-data-var min-share-purchase uint u100)

(define-map user-shares principal uint)
(define-map energy-reports uint {reporter: principal, amount: uint, timestamp: uint})
(define-map profit-distributions uint {total-amount: uint, per-share: uint, distributed: bool})
(define-map user-claims {user: principal, period: uint} bool)
(define-map authorized-reporters principal bool)

(define-read-only (get-contract-owner)
  (var-get contract-owner))

(define-read-only (get-user-shares (user principal))
  (default-to u0 (map-get? user-shares user)))

(define-read-only (get-total-shares)
  (var-get total-shares))

(define-read-only (get-total-energy)
  (var-get total-energy-generated))

(define-read-only (get-total-profits)
  (var-get total-profits))

(define-read-only (get-current-period)
  (var-get current-profit-period))

(define-read-only (is-pool-active)
  (var-get pool-active))

(define-read-only (is-authorized-reporter (reporter principal))
  (default-to false (map-get? authorized-reporters reporter)))

(define-read-only (get-energy-report (report-id uint))
  (map-get? energy-reports report-id))

(define-read-only (get-profit-distribution (period uint))
  (map-get? profit-distributions period))

(define-read-only (has-claimed-profits (user principal) (period uint))
  (default-to false (map-get? user-claims {user: user, period: period})))

(define-read-only (calculate-user-profits (user principal) (period uint))
  (let ((user-share-count (get-user-shares user))
        (distribution (map-get? profit-distributions period)))
    (match distribution
      dist-data (if (get distributed dist-data)
                  (some (* user-share-count (get per-share dist-data)))
                  none)
      none)))

(define-public (purchase-shares (amount uint))
  (let ((current-shares (get-user-shares tx-sender))
        (purchase-cost (* amount u1000000)))
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (asserts! (>= amount (var-get min-share-purchase)) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? purchase-cost tx-sender (var-get contract-owner)))
    (map-set user-shares tx-sender (+ current-shares amount))
    (var-set total-shares (+ (var-get total-shares) amount))
    (ok amount)))

(define-public (transfer-shares (amount uint) (recipient principal))
  (let ((current-shares (get-user-shares tx-sender))
        (recipient-shares (get-user-shares recipient)))
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (asserts! (>= current-shares amount) ERR-INSUFFICIENT-SHARES)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (map-set user-shares tx-sender (- current-shares amount))
    (map-set user-shares recipient (+ recipient-shares amount))
    (ok amount)))

(define-public (report-energy-generation (amount uint))
  (let ((report-id (+ (var-get total-energy-generated) u1))
        (current-block stacks-block-height))
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (asserts! (is-authorized-reporter tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (map-set energy-reports report-id {
      reporter: tx-sender,
      amount: amount,
      timestamp: current-block
    })
    (var-set total-energy-generated (+ (var-get total-energy-generated) amount))
    (ok report-id)))

(define-public (distribute-profits (total-amount uint))
  (let ((current-period (var-get current-profit-period))
        (total-share-count (var-get total-shares))
        (per-share-amount (/ total-amount total-share-count)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (asserts! (> total-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> total-share-count u0) ERR-INVALID-AMOUNT)
    (map-set profit-distributions current-period {
      total-amount: total-amount,
      per-share: per-share-amount,
      distributed: true
    })
    (var-set total-profits (+ (var-get total-profits) total-amount))
    (var-set current-profit-period (+ current-period u1))
    (ok current-period)))

(define-public (claim-profits (period uint))
  (let ((user-share-count (get-user-shares tx-sender))
        (distribution (map-get? profit-distributions period))
        (claim-key {user: tx-sender, period: period}))
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (asserts! (> user-share-count u0) ERR-INSUFFICIENT-SHARES)
    (asserts! (not (has-claimed-profits tx-sender period)) ERR-ALREADY-CLAIMED)
    (match distribution
      dist-data (begin
        (asserts! (get distributed dist-data) ERR-NO-PROFITS)
        (let ((profit-amount (* user-share-count (get per-share dist-data))))
          (asserts! (> profit-amount u0) ERR-NO-PROFITS)
          (map-set user-claims claim-key true)
          (try! (as-contract (stx-transfer? profit-amount tx-sender tx-sender)))
          (ok profit-amount)))
      ERR-INVALID-PERIOD)))

(define-public (add-authorized-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (map-set authorized-reporters reporter true)
    (ok true)))

(define-public (remove-authorized-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (map-delete authorized-reporters reporter)
    (ok true)))

(define-public (set-pool-status (active bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (var-set pool-active active)
    (ok active)))

(define-public (set-min-share-purchase (amount uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (var-set min-share-purchase amount)
    (ok amount)))

(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (var-set contract-owner new-owner)
    (ok new-owner)))

(define-public (emergency-withdraw)
  (let ((contract-balance (stx-get-balance (as-contract tx-sender))))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (not (var-get pool-active)) ERR-POOL-NOT-ACTIVE)
    (try! (as-contract (stx-transfer? contract-balance tx-sender (var-get contract-owner))))
    (ok contract-balance)))

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender)))

(define-read-only (get-user-profit-share (user principal))
  (let ((user-share-count (get-user-shares user))
        (total-share-count (var-get total-shares)))
    (if (> total-share-count u0)
      (/ (* user-share-count u100) total-share-count)
      u0)))

(define-read-only (get-pool-stats)
  {
    total-shares: (var-get total-shares),
    total-energy: (var-get total-energy-generated),
    total-profits: (var-get total-profits),
    current-period: (var-get current-profit-period),
    pool-active: (var-get pool-active),
    contract-balance: (stx-get-balance (as-contract tx-sender))
  })

(map-set authorized-reporters (var-get contract-owner) true)



(define-map energy-milestones 
  uint 
  {
    energy-threshold: uint,
    reward-amount: uint,
    created-at: uint,
    achieved: bool,
    achievement-block: uint
  })

(define-map milestone-user-claims {milestone-id: uint, user: principal} bool)

(define-read-only (get-milestone-details (milestone-id uint))
  (map-get? energy-milestones milestone-id))

(define-read-only (get-active-milestones)
  (let ((current-energy (var-get total-energy-generated)))
    (filter check-milestone-active (list u1 u2 u3 u4 u5))))

(define-read-only (check-milestone-active (milestone-id uint))
  (match (map-get? energy-milestones milestone-id)
    milestone (and 
      (not (get achieved milestone))
      (>= (var-get total-energy-generated) (get energy-threshold milestone)))
    false))

(define-read-only (calculate-milestone-reward (user principal) (milestone-id uint))
  (let ((user-share-count (get-user-shares user))
        (total-shares-count (var-get total-shares)))
    (match (map-get? energy-milestones milestone-id)
      milestone (if (and (get achieved milestone) (> total-shares-count u0))
        (some (/ (* user-share-count (get reward-amount milestone)) total-shares-count))
        none)
      none)))

(define-public (create-milestone (energy-threshold uint) (reward-amount uint))
  (let ((milestone-id (var-get next-milestone-id)))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (> energy-threshold (var-get total-energy-generated)) ERR-INVALID-AMOUNT)
    (asserts! (> reward-amount u0) ERR-INVALID-AMOUNT)
    (map-set energy-milestones milestone-id {
      energy-threshold: energy-threshold,
      reward-amount: reward-amount,
      created-at: stacks-block-height,
      achieved: false,
      achievement-block: u0
    })
    (var-set next-milestone-id (+ milestone-id u1))
    (var-set milestone-reward-pool (+ (var-get milestone-reward-pool) reward-amount))
    (ok milestone-id)))

(define-public (achieve-milestone (milestone-id uint))
  (let ((current-energy (var-get total-energy-generated)))
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (match (map-get? energy-milestones milestone-id)
      milestone (begin
        (asserts! (not (get achieved milestone)) ERR-MILESTONE-ALREADY-CLAIMED)
        (asserts! (>= current-energy (get energy-threshold milestone)) ERR-MILESTONE-NOT-REACHED)
        (map-set energy-milestones milestone-id (merge milestone {
          achieved: true,
          achievement-block: stacks-block-height
        }))
        (ok true))
      ERR-INVALID-PERIOD)))

(define-public (claim-milestone-reward (milestone-id uint))
  (let ((user tx-sender)
        (claim-key {milestone-id: milestone-id, user: user}))
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (asserts! (not (default-to false (map-get? milestone-user-claims claim-key))) ERR-MILESTONE-ALREADY-CLAIMED)
    (match (calculate-milestone-reward user milestone-id)
      reward-amount (begin
        (asserts! (> reward-amount u0) ERR-NO-PROFITS)
        (map-set milestone-user-claims claim-key true)
        (try! (as-contract (stx-transfer? reward-amount tx-sender user)))
        (ok reward-amount))
      ERR-NO-PROFITS)))

(define-map share-locks 
  principal 
  {
    locked-amount: uint,
    unlock-block: uint,
    lock-duration: uint
  })

(define-read-only (get-lock-info (user principal))
  (map-get? share-locks user))

(define-read-only (get-lock-bonus-multiplier (lock-duration uint))
  (if (>= lock-duration u520)
    u200
    (if (>= lock-duration u260)
      u150
      (if (>= lock-duration u52)
        u120
        u100))))

(define-read-only (calculate-locked-share-bonus (user principal))
  (match (map-get? share-locks user)
    lock-info (let ((multiplier (get-lock-bonus-multiplier (get lock-duration lock-info))))
      (some (- multiplier u100)))
    none))

(define-public (lock-shares (amount uint) (duration uint))
  (let ((current-shares (get-user-shares tx-sender))
        (existing-lock (map-get? share-locks tx-sender))
        (unlock-height (+ stacks-block-height duration)))
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (asserts! (>= current-shares amount) ERR-INSUFFICIENT-SHARES)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (or (>= duration u52) (>= duration u260) (>= duration u520)) ERR-INVALID-LOCK-DURATION)
    (asserts! (is-none existing-lock) ERR-SHARES-LOCKED)
    (map-set share-locks tx-sender {
      locked-amount: amount,
      unlock-block: unlock-height,
      lock-duration: duration
    })
    (ok {locked: amount, until: unlock-height})))

(define-public (unlock-shares)
  (let ((lock-info (map-get? share-locks tx-sender)))
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (match lock-info
      lock-data (begin
        (asserts! (>= stacks-block-height (get unlock-block lock-data)) ERR-LOCK-PERIOD-NOT-ENDED)
        (map-delete share-locks tx-sender)
        (ok (get locked-amount lock-data)))
      ERR-NO-LOCKED-SHARES)))

(define-public (claim-profits-with-lock-bonus (period uint))
  (let ((user-share-count (get-user-shares tx-sender))
        (distribution (map-get? profit-distributions period))
        (claim-key {user: tx-sender, period: period})
        (lock-info (map-get? share-locks tx-sender)))
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (asserts! (> user-share-count u0) ERR-INSUFFICIENT-SHARES)
    (asserts! (not (has-claimed-profits tx-sender period)) ERR-ALREADY-CLAIMED)
    (match distribution
      dist-data (begin
        (asserts! (get distributed dist-data) ERR-NO-PROFITS)
        (let ((base-profit (* user-share-count (get per-share dist-data)))
              (bonus-multiplier (match lock-info
                lock-data (get-lock-bonus-multiplier (get lock-duration lock-data))
                u100))
              (total-profit (/ (* base-profit bonus-multiplier) u100)))
          (asserts! (> total-profit u0) ERR-NO-PROFITS)
          (map-set user-claims claim-key true)
          (try! (as-contract (stx-transfer? total-profit tx-sender tx-sender)))
          (ok total-profit)))
      ERR-INVALID-PERIOD)))


(define-map buyback-user-sold {user: principal, period: uint} uint)

(define-read-only (get-buyback-status)
  {
    active: (var-get buyback-active),
    premium-rate: (var-get buyback-premium-rate),
    max-per-user: (var-get buyback-max-per-user),
    period-id: (var-get buyback-period-id)
  })

(define-read-only (get-user-buyback-sold (user principal))
  (default-to u0 (map-get? buyback-user-sold {user: user, period: (var-get buyback-period-id)})))

(define-read-only (calculate-buyback-price (amount uint))
  (let ((base-price (* amount u1000000)))
    (/ (* base-price (var-get buyback-premium-rate)) u100)))

(define-public (start-buyback (premium-rate uint) (max-per-user uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (not (var-get buyback-active)) ERR-BUYBACK-ACTIVE)
    (asserts! (>= premium-rate u100) ERR-INVALID-AMOUNT)
    (asserts! (> max-per-user u0) ERR-INVALID-AMOUNT)
    (var-set buyback-active true)
    (var-set buyback-premium-rate premium-rate)
    (var-set buyback-max-per-user max-per-user)
    (ok {period: (var-get buyback-period-id), rate: premium-rate})))

(define-public (sell-shares-to-pool (amount uint))
  (let ((current-shares (get-user-shares tx-sender))
        (already-sold (get-user-buyback-sold tx-sender))
        (buyback-price (calculate-buyback-price amount))
        (contract-principal (as-contract tx-sender)))
    (asserts! (var-get buyback-active) ERR-BUYBACK-NOT-ACTIVE)
    (asserts! (var-get pool-active) ERR-POOL-NOT-ACTIVE)
    (asserts! (>= current-shares amount) ERR-INSUFFICIENT-SHARES)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= (+ already-sold amount) (var-get buyback-max-per-user)) ERR-BUYBACK-LIMIT-EXCEEDED)
    (asserts! (>= (stx-get-balance contract-principal) buyback-price) ERR-INVALID-AMOUNT)
    (map-set user-shares tx-sender (- current-shares amount))
    (var-set total-shares (- (var-get total-shares) amount))
    (map-set buyback-user-sold {user: tx-sender, period: (var-get buyback-period-id)} (+ already-sold amount))
    (try! (as-contract (stx-transfer? buyback-price tx-sender tx-sender)))
    (ok {amount: amount, price: buyback-price})))

(define-public (end-buyback)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (var-get buyback-active) ERR-BUYBACK-NOT-ACTIVE)
    (var-set buyback-active false)
    (var-set buyback-period-id (+ (var-get buyback-period-id) u1))
    (ok (var-get buyback-period-id))))