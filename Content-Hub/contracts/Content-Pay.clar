;; Player-Created Content Rewards Smart Contract
;; This contract manages content submission, voting, rewards, and moderation

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-VOTING-CLOSED (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-CONTENT-LOCKED (err u107))
(define-constant ERR-INVALID-STATUS (err u108))
(define-constant ERR-REWARD-ALREADY-CLAIMED (err u109))
(define-constant ERR-VOTING-STILL-ACTIVE (err u110))
(define-constant ERR-INVALID-CATEGORY (err u111))
(define-constant ERR-INVALID-INPUT (err u112))

;; Data Variables
(define-data-var next-content-id uint u1)
(define-data-var reward-pool uint u0)
(define-data-var min-stake-amount uint u1000000) ;; 1 STX in microSTX
(define-data-var voting-period uint u144) ;; ~24 hours in blocks
(define-data-var quality-threshold uint u70) ;; 70% approval needed
(define-data-var platform-fee uint u500) ;; 5% fee (basis points)

;; Content Categories
(define-constant CATEGORY-ART u1)
(define-constant CATEGORY-MUSIC u2)
(define-constant CATEGORY-VIDEO u3)
(define-constant CATEGORY-WRITING u4)
(define-constant CATEGORY-GAME-MOD u5)

;; Content Status
(define-constant STATUS-PENDING u1)
(define-constant STATUS-APPROVED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-FLAGGED u4)

;; Data Maps
(define-map content-submissions
  { content-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    content-hash: (buff 32),
    category: uint,
    stake-amount: uint,
    created-at: uint,
    voting-end: uint,
    status: uint,
    total-votes: uint,
    approval-votes: uint,
    reward-claimed: bool
  }
)

(define-map content-votes
  { content-id: uint, voter: principal }
  {
    vote: bool, ;; true for approve, false for reject
    stake: uint,
    voted-at: uint
  }
)

(define-map user-stats
  { user: principal }
  {
    total-submissions: uint,
    approved-submissions: uint,
    total-earned: uint,
    reputation-score: uint,
    is-moderator: bool
  }
)

(define-map moderator-actions
  { content-id: uint, moderator: principal }
  {
    action: uint, ;; 1=approve, 2=reject, 3=flag
    reason: (string-ascii 200),
    timestamp: uint
  }
)

;; Read-only functions
(define-read-only (get-content (content-id uint))
  (map-get? content-submissions { content-id: content-id })
)

(define-read-only (get-vote (content-id uint) (voter principal))
  (map-get? content-votes { content-id: content-id, voter: voter })
)

(define-read-only (get-user-stats (user principal))
  (default-to 
    { total-submissions: u0, approved-submissions: u0, total-earned: u0, reputation-score: u0, is-moderator: false }
    (map-get? user-stats { user: user })
  )
)

(define-read-only (get-contract-info)
  {
    next-content-id: (var-get next-content-id),
    reward-pool: (var-get reward-pool),
    min-stake: (var-get min-stake-amount),
    voting-period: (var-get voting-period),
    quality-threshold: (var-get quality-threshold),
    platform-fee: (var-get platform-fee)
  }
)

(define-read-only (calculate-reward (content-id uint))
  (match (get-content content-id)
    content
    (let
      ((base-reward (/ (var-get reward-pool) u100))
       (quality-bonus (if (>= (* (get approval-votes content) u100) 
                              (* (get total-votes content) (var-get quality-threshold)))
                         (/ base-reward u2) u0))
       (stake-bonus (/ (get stake-amount content) u100000))) ;; Bonus based on stake
      (+ base-reward quality-bonus stake-bonus))
    u0
  )
)

(define-read-only (is-moderator (user principal))
  (get is-moderator (get-user-stats user))
)

(define-read-only (get-voting-status (content-id uint))
  (match (get-content content-id)
    content
    {
      is-active: (< stacks-block-height (get voting-end content)),
      votes-needed: (if (> (get total-votes content) u0)
                       (- (/ (* (get total-votes content) (var-get quality-threshold)) u100)
                          (get approval-votes content))
                       u1),
      approval-rate: (if (> (get total-votes content) u0)
                        (/ (* (get approval-votes content) u100) (get total-votes content))
                        u0)
    }
    { is-active: false, votes-needed: u0, approval-rate: u0 }
  )
)

;; Private functions
(define-private (is-valid-category (category uint))
  (and (>= category u1) (<= category u5))
)

(define-private (is-valid-content-hash (content-hash (buff 32)))
  ;; Check that content hash is not empty (all zeros)
  (not (is-eq content-hash 0x0000000000000000000000000000000000000000000000000000000000000000))
)

(define-private (is-valid-content-id (content-id uint))
  (and (> content-id u0) (< content-id (var-get next-content-id)))
)

(define-private (is-valid-moderator-action (action uint))
  (and (>= action u1) (<= action u3))
)

(define-private (is-valid-string (str (string-ascii 500)))
  (> (len str) u0)
)

(define-private (is-valid-reason (reason (string-ascii 200)))
  (and (> (len reason) u0) (<= (len reason) u200))
)

(define-private (update-user-stats (user principal) (approved bool) (earned uint))
  (let
    ((current-stats (get-user-stats user))
     (new-submissions (+ (get total-submissions current-stats) u1))
     (new-approved (if approved 
                      (+ (get approved-submissions current-stats) u1)
                      (get approved-submissions current-stats)))
     (new-earned (+ (get total-earned current-stats) earned))
     (new-reputation (/ (* new-approved u100) new-submissions)))
    (map-set user-stats
      { user: user }
      {
        total-submissions: new-submissions,
        approved-submissions: new-approved,
        total-earned: new-earned,
        reputation-score: new-reputation,
        is-moderator: (get is-moderator current-stats)
      }
    )
  )
)

;; Public functions
(define-public (submit-content 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (content-hash (buff 32))
  (category uint)
  (stake-amount uint))
  (let
    ((content-id (var-get next-content-id))
     (current-block stacks-block-height))
    
    ;; Validation
    (asserts! (is-valid-category category) ERR-INVALID-CATEGORY)
    (asserts! (>= stake-amount (var-get min-stake-amount)) ERR-INVALID-AMOUNT)
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-string description) ERR-INVALID-INPUT)
    (asserts! (is-valid-content-hash content-hash) ERR-INVALID-INPUT)
    
    ;; Transfer stake from user
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    ;; Create content submission
    (map-set content-submissions
      { content-id: content-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        content-hash: content-hash,
        category: category,
        stake-amount: stake-amount,
        created-at: current-block,
        voting-end: (+ current-block (var-get voting-period)),
        status: STATUS-PENDING,
        total-votes: u0,
        approval-votes: u0,
        reward-claimed: false
      }
    )
    
    ;; Update next content ID
    (var-set next-content-id (+ content-id u1))
    
    ;; Update user stats
    (update-user-stats tx-sender false u0)
    
    (ok content-id)
  )
)

(define-public (vote-on-content (content-id uint) (approve bool) (voter-stake uint))
  (let
    ((content (unwrap! (get-content content-id) ERR-NOT-FOUND))
     (current-vote (get-vote content-id tx-sender)))
    
    ;; Validation
    (asserts! (is-valid-content-id content-id) ERR-INVALID-INPUT)
    (asserts! (is-none current-vote) ERR-ALREADY-VOTED)
    (asserts! (< stacks-block-height (get voting-end content)) ERR-VOTING-CLOSED)
    (asserts! (>= voter-stake (/ (var-get min-stake-amount) u10)) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get status content) STATUS-PENDING) ERR-CONTENT-LOCKED)
    
    ;; Transfer voter stake
    (try! (stx-transfer? voter-stake tx-sender (as-contract tx-sender)))
    
    ;; Record vote
    (map-set content-votes
      { content-id: content-id, voter: tx-sender }
      {
        vote: approve,
        stake: voter-stake,
        voted-at: stacks-block-height
      }
    )
    
    ;; Update content vote counts
    (map-set content-submissions
      { content-id: content-id }
      (merge content {
        total-votes: (+ (get total-votes content) u1),
        approval-votes: (if approve 
                          (+ (get approval-votes content) u1)
                          (get approval-votes content))
      })
    )
    
    (ok true)
  )
)

(define-public (finalize-content (content-id uint))
  (let
    ((content (unwrap! (get-content content-id) ERR-NOT-FOUND)))
    
    ;; Validation
    (asserts! (is-valid-content-id content-id) ERR-INVALID-INPUT)
    (asserts! (>= stacks-block-height (get voting-end content)) ERR-VOTING-STILL-ACTIVE)
    (asserts! (is-eq (get status content) STATUS-PENDING) ERR-ALREADY-EXISTS)
    
    ;; Determine if content is approved
    (let
      ((approval-rate (if (> (get total-votes content) u0)
                         (/ (* (get approval-votes content) u100) (get total-votes content))
                         u0))
       (is-approved (>= approval-rate (var-get quality-threshold)))
       (new-status (if is-approved STATUS-APPROVED STATUS-REJECTED)))
      
      ;; Update content status
      (map-set content-submissions
        { content-id: content-id }
        (merge content { status: new-status })
      )
      
      ;; Update creator stats
      (update-user-stats (get creator content) is-approved u0)
      
      ;; If approved, add to reward pool
      (if is-approved
        (var-set reward-pool (+ (var-get reward-pool) (get stake-amount content)))
        ;; If rejected, return partial stake to creator
        (try! (as-contract (stx-transfer? (/ (get stake-amount content) u2) 
                                         tx-sender (get creator content))))
      )
      
      (ok is-approved)
    )
  )
)

(define-public (claim-reward (content-id uint))
  (let
    ((content (unwrap! (get-content content-id) ERR-NOT-FOUND)))
    
    ;; Validation
    (asserts! (is-valid-content-id content-id) ERR-INVALID-INPUT)
    (asserts! (is-eq tx-sender (get creator content)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status content) STATUS-APPROVED) ERR-INVALID-STATUS)
    (asserts! (not (get reward-claimed content)) ERR-REWARD-ALREADY-CLAIMED)
    
    ;; Calculate reward
    (let
      ((reward-amount (calculate-reward content-id))
       (platform-fee-amount (/ (* reward-amount (var-get platform-fee)) u10000))
       (creator-reward (- reward-amount platform-fee-amount)))
      
      ;; Ensure sufficient funds
      (asserts! (>= (var-get reward-pool) reward-amount) ERR-INSUFFICIENT-FUNDS)
      
      ;; Transfer reward to creator
      (try! (as-contract (stx-transfer? creator-reward tx-sender (get creator content))))
      
      ;; Update reward pool
      (var-set reward-pool (- (var-get reward-pool) reward-amount))
      
      ;; Mark reward as claimed
      (map-set content-submissions
        { content-id: content-id }
        (merge content { reward-claimed: true })
      )
      
      ;; Update user stats with earnings
      (update-user-stats (get creator content) false creator-reward)
      
      (ok creator-reward)
    )
  )
)

(define-public (moderate-content (content-id uint) (action uint) (reason (string-ascii 200)))
  (let
    ((content (unwrap! (get-content content-id) ERR-NOT-FOUND)))
    
    ;; Validation
    (asserts! (is-valid-content-id content-id) ERR-INVALID-INPUT)
    (asserts! (is-moderator tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-valid-moderator-action action) ERR-INVALID-STATUS)
    (asserts! (is-valid-reason reason) ERR-INVALID-INPUT)
    
    ;; Record moderator action
    (map-set moderator-actions
      { content-id: content-id, moderator: tx-sender }
      {
        action: action,
        reason: reason,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update content status based on action
    (let
      ((new-status (if (is-eq action u1) 
                      STATUS-APPROVED
                      (if (is-eq action u2)
                          STATUS-REJECTED
                          (if (is-eq action u3)
                              STATUS-FLAGGED
                              (get status content))))))
      
      (map-set content-submissions
        { content-id: content-id }
        (merge content { status: new-status })
      )
      
      (ok true)
    )
  )
)

;; Admin functions
(define-public (add-moderator (user principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    ;; Additional validation: ensure user is not the contract owner
    (asserts! (not (is-eq user CONTRACT-OWNER)) ERR-INVALID-INPUT)
    
    (let
      ((current-stats (get-user-stats user)))
      (map-set user-stats
        { user: user }
        (merge current-stats { is-moderator: true })
      )
    )
    (ok true)
  )
)

(define-public (remove-moderator (user principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    ;; Additional validation: ensure user is not the contract owner
    (asserts! (not (is-eq user CONTRACT-OWNER)) ERR-INVALID-INPUT)
    
    (let
      ((current-stats (get-user-stats user)))
      (map-set user-stats
        { user: user }
        (merge current-stats { is-moderator: false })
      )
    )
    (ok true)
  )
)

(define-public (update-contract-params 
  (min-stake uint)
  (voting-period-blocks uint)
  (quality-threshold-percent uint)
  (platform-fee-bp uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> min-stake u0) ERR-INVALID-AMOUNT)
    (asserts! (and (>= quality-threshold-percent u1) (<= quality-threshold-percent u100)) ERR-INVALID-AMOUNT)
    (asserts! (<= platform-fee-bp u1000) ERR-INVALID-AMOUNT) ;; Max 10% fee
    (asserts! (> voting-period-blocks u0) ERR-INVALID-INPUT)
    (asserts! (<= voting-period-blocks u1000) ERR-INVALID-INPUT) ;; Max ~1 week
    
    (var-set min-stake-amount min-stake)
    (var-set voting-period voting-period-blocks)
    (var-set quality-threshold quality-threshold-percent)
    (var-set platform-fee platform-fee-bp)
    
    (ok true)
  )
)

(define-public (fund-reward-pool (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set reward-pool (+ (var-get reward-pool) amount))
    (ok true)
  )
)

(define-public (withdraw-platform-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER)))
    (ok true)
  )
)