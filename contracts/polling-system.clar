;; Town Hall Polling System
;; A decentralized, crypto-backed polling system for verified local community voting

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-poll-not-found (err u102))
(define-constant err-poll-not-active (err u103))
(define-constant err-already-voted (err u104))
(define-constant err-invalid-option (err u105))
(define-constant err-poll-not-ended (err u106))
(define-constant err-poll-already-finalized (err u107))
(define-constant err-invalid-time-range (err u108))
(define-constant err-invalid-options (err u109))
(define-constant err-not-registered (err u110))
(define-constant err-already-registered (err u111))
(define-constant err-poll-ended (err u112))

;; Data Variables
(define-data-var poll-counter uint u0)
(define-data-var system-active bool true)

;; Data Maps
(define-map administrators principal bool)
(define-map registered-voters principal bool)

(define-map polls
  uint
  {
    question: (string-ascii 500),
    option-count: uint,
    start-time: uint,
    end-time: uint,
    creator: principal,
    finalized: bool,
    total-votes: uint,
    status: (string-ascii 20)
  }
)

(define-map poll-options
  { poll-id: uint, option-id: uint }
  {
    option-text: (string-ascii 200),
    vote-count: uint
  }
)

(define-map votes
  { poll-id: uint, voter: principal }
  {
    option-id: uint,
    timestamp: uint,
    block-height: uint
  }
)

(define-map voter-participation
  principal
  { polls-voted: uint }
)

;; Private Functions

(define-private (is-administrator (address principal))
  (default-to false (map-get? administrators address))
)

(define-private (is-registered-voter (address principal))
  (default-to false (map-get? registered-voters address))
)

(define-private (get-current-time)
  stacks-block-height
)

(define-private (poll-is-active (poll-id uint))
  (match (map-get? polls poll-id)
    poll-data
      (let
        (
          (current-time (get-current-time))
          (start (get start-time poll-data))
          (end (get end-time poll-data))
          (finalized (get finalized poll-data))
        )
        (and
          (>= current-time start)
          (<= current-time end)
          (not finalized)
        )
      )
    false
  )
)

(define-private (poll-has-ended (poll-id uint))
  (match (map-get? polls poll-id)
    poll-data
      (let
        (
          (current-time (get-current-time))
          (end (get end-time poll-data))
        )
        (> current-time end)
      )
    false
  )
)

(define-private (has-voted (poll-id uint) (voter principal))
  (is-some (map-get? votes { poll-id: poll-id, voter: voter }))
)

(define-private (increment-option-votes (poll-id uint) (option-id uint))
  (match (map-get? poll-options { poll-id: poll-id, option-id: option-id })
    option-data
      (map-set poll-options
        { poll-id: poll-id, option-id: option-id }
        (merge option-data { vote-count: (+ (get vote-count option-data) u1) })
      )
    false
  )
)

(define-private (increment-poll-total-votes (poll-id uint))
  (match (map-get? polls poll-id)
    poll-data
      (map-set polls
        poll-id
        (merge poll-data { total-votes: (+ (get total-votes poll-data) u1) })
      )
    false
  )
)

(define-private (update-voter-participation (voter principal))
  (let
    (
      (current-participation (default-to { polls-voted: u0 }
        (map-get? voter-participation voter)))
    )
    (map-set voter-participation
      voter
      { polls-voted: (+ (get polls-voted current-participation) u1) }
    )
  )
)

;; Public Functions - Administrative

(define-public (add-administrator (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set administrators new-admin true))
  )
)

(define-public (remove-administrator (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete administrators admin))
  )
)

(define-public (register-voter (voter principal))
  (begin
    (asserts! (or (is-administrator tx-sender) (is-eq tx-sender contract-owner)) err-not-authorized)
    (asserts! (not (is-registered-voter voter)) err-already-registered)
    (ok (map-set registered-voters voter true))
  )
)

(define-public (unregister-voter (voter principal))
  (begin
    (asserts! (or (is-administrator tx-sender) (is-eq tx-sender contract-owner)) err-not-authorized)
    (ok (map-delete registered-voters voter))
  )
)

(define-public (toggle-system-status)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set system-active (not (var-get system-active))))
  )
)

;; Public Functions - Poll Management

(define-public (create-poll
  (question (string-ascii 500))
  (option-1 (string-ascii 200))
  (option-2 (string-ascii 200))
  (option-3 (optional (string-ascii 200)))
  (option-4 (optional (string-ascii 200)))
  (option-5 (optional (string-ascii 200)))
  (option-6 (optional (string-ascii 200)))
  (option-7 (optional (string-ascii 200)))
  (option-8 (optional (string-ascii 200)))
  (option-9 (optional (string-ascii 200)))
  (option-10 (optional (string-ascii 200)))
  (start-time uint)
  (end-time uint)
)
  (let
    (
      (poll-id (+ (var-get poll-counter) u1))
      (option-count (+ u2
        (if (is-some option-3) u1 u0)
        (if (is-some option-4) u1 u0)
        (if (is-some option-5) u1 u0)
        (if (is-some option-6) u1 u0)
        (if (is-some option-7) u1 u0)
        (if (is-some option-8) u1 u0)
        (if (is-some option-9) u1 u0)
        (if (is-some option-10) u1 u0)
      ))
    )
    (asserts! (or (is-administrator tx-sender) (is-eq tx-sender contract-owner)) err-not-authorized)
    (asserts! (< start-time end-time) err-invalid-time-range)
    (asserts! (and (>= option-count u2) (<= option-count u10)) err-invalid-options)
    
    (map-set polls poll-id
      {
        question: question,
        option-count: option-count,
        start-time: start-time,
        end-time: end-time,
        creator: tx-sender,
        finalized: false,
        total-votes: u0,
        status: "pending"
      }
    )
    
    (map-set poll-options { poll-id: poll-id, option-id: u1 }
      { option-text: option-1, vote-count: u0 })
    (map-set poll-options { poll-id: poll-id, option-id: u2 }
      { option-text: option-2, vote-count: u0 })
    
    (if (is-some option-3)
      (map-set poll-options { poll-id: poll-id, option-id: u3 }
        { option-text: (unwrap-panic option-3), vote-count: u0 })
      true
    )
    (if (is-some option-4)
      (map-set poll-options { poll-id: poll-id, option-id: u4 }
        { option-text: (unwrap-panic option-4), vote-count: u0 })
      true
    )
    (if (is-some option-5)
      (map-set poll-options { poll-id: poll-id, option-id: u5 }
        { option-text: (unwrap-panic option-5), vote-count: u0 })
      true
    )
    (if (is-some option-6)
      (map-set poll-options { poll-id: poll-id, option-id: u6 }
        { option-text: (unwrap-panic option-6), vote-count: u0 })
      true
    )
    (if (is-some option-7)
      (map-set poll-options { poll-id: poll-id, option-id: u7 }
        { option-text: (unwrap-panic option-7), vote-count: u0 })
      true
    )
    (if (is-some option-8)
      (map-set poll-options { poll-id: poll-id, option-id: u8 }
        { option-text: (unwrap-panic option-8), vote-count: u0 })
      true
    )
    (if (is-some option-9)
      (map-set poll-options { poll-id: poll-id, option-id: u9 }
        { option-text: (unwrap-panic option-9), vote-count: u0 })
      true
    )
    (if (is-some option-10)
      (map-set poll-options { poll-id: poll-id, option-id: u10 }
        { option-text: (unwrap-panic option-10), vote-count: u0 })
      true
    )
    
    (var-set poll-counter poll-id)
    (ok poll-id)
  )
)

;; Public Functions - Voting

(define-public (cast-vote (poll-id uint) (option-id uint))
  (let
    (
      (voter tx-sender)
      (current-time (get-current-time))
    )
    (asserts! (var-get system-active) err-not-authorized)
    (asserts! (is-registered-voter voter) err-not-registered)
    (asserts! (is-some (map-get? polls poll-id)) err-poll-not-found)
    (asserts! (poll-is-active poll-id) err-poll-not-active)
    (asserts! (not (has-voted poll-id voter)) err-already-voted)
    
    (let
      (
        (poll-data (unwrap! (map-get? polls poll-id) err-poll-not-found))
      )
      (asserts! (<= option-id (get option-count poll-data)) err-invalid-option)
      (asserts! (is-some (map-get? poll-options { poll-id: poll-id, option-id: option-id }))
        err-invalid-option)
      
      (map-set votes
        { poll-id: poll-id, voter: voter }
        {
          option-id: option-id,
          timestamp: current-time,
          block-height: stacks-block-height
        }
      )
      
      (increment-option-votes poll-id option-id)
      (increment-poll-total-votes poll-id)
      (update-voter-participation voter)
      
      (ok true)
    )
  )
)

;; Public Functions - Finalization

(define-public (finalize-poll (poll-id uint))
  (let
    (
      (poll-data (unwrap! (map-get? polls poll-id) err-poll-not-found))
    )
    (asserts! (or (is-administrator tx-sender) (is-eq tx-sender contract-owner)) err-not-authorized)
    (asserts! (poll-has-ended poll-id) err-poll-not-ended)
    (asserts! (not (get finalized poll-data)) err-poll-already-finalized)
    
    (map-set polls poll-id
      (merge poll-data { finalized: true, status: "finalized" })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-poll-info (poll-id uint))
  (map-get? polls poll-id)
)

(define-read-only (get-poll-option (poll-id uint) (option-id uint))
  (map-get? poll-options { poll-id: poll-id, option-id: option-id })
)

(define-read-only (get-vote-record (poll-id uint) (voter principal))
  (map-get? votes { poll-id: poll-id, voter: voter })
)

(define-read-only (get-poll-results (poll-id uint))
  (let
    (
      (poll-data (unwrap! (map-get? polls poll-id) err-poll-not-found))
      (option-count (get option-count poll-data))
    )
    (ok {
      poll-id: poll-id,
      question: (get question poll-data),
      total-votes: (get total-votes poll-data),
      finalized: (get finalized poll-data),
      status: (get status poll-data),
      option-1: (map-get? poll-options { poll-id: poll-id, option-id: u1 }),
      option-2: (map-get? poll-options { poll-id: poll-id, option-id: u2 }),
      option-3: (if (>= option-count u3) 
        (map-get? poll-options { poll-id: poll-id, option-id: u3 }) none),
      option-4: (if (>= option-count u4) 
        (map-get? poll-options { poll-id: poll-id, option-id: u4 }) none),
      option-5: (if (>= option-count u5) 
        (map-get? poll-options { poll-id: poll-id, option-id: u5 }) none),
      option-6: (if (>= option-count u6) 
        (map-get? poll-options { poll-id: poll-id, option-id: u6 }) none),
      option-7: (if (>= option-count u7) 
        (map-get? poll-options { poll-id: poll-id, option-id: u7 }) none),
      option-8: (if (>= option-count u8) 
        (map-get? poll-options { poll-id: poll-id, option-id: u8 }) none),
      option-9: (if (>= option-count u9) 
        (map-get? poll-options { poll-id: poll-id, option-id: u9 }) none),
      option-10: (if (>= option-count u10) 
        (map-get? poll-options { poll-id: poll-id, option-id: u10 }) none)
    })
  )
)

(define-read-only (get-winning-option (poll-id uint))
  (let
    (
      (poll-data (unwrap! (map-get? polls poll-id) err-poll-not-found))
      (option-count (get option-count poll-data))
    )
    (asserts! (get finalized poll-data) err-poll-not-ended)
    
    (let
      (
        (opt-1 (default-to u0 (get vote-count (map-get? poll-options { poll-id: poll-id, option-id: u1 }))))
        (opt-2 (default-to u0 (get vote-count (map-get? poll-options { poll-id: poll-id, option-id: u2 }))))
        (opt-3 (if (>= option-count u3) (default-to u0 (get vote-count (map-get? poll-options { poll-id: poll-id, option-id: u3 }))) u0))
        (opt-4 (if (>= option-count u4) (default-to u0 (get vote-count (map-get? poll-options { poll-id: poll-id, option-id: u4 }))) u0))
        (opt-5 (if (>= option-count u5) (default-to u0 (get vote-count (map-get? poll-options { poll-id: poll-id, option-id: u5 }))) u0))
        (max-votes (fold max-of-two (list opt-1 opt-2 opt-3 opt-4 opt-5) u0))
      )
      (ok {
        winning-votes: max-votes,
        winner-id: (if (is-eq opt-1 max-votes) u1
          (if (is-eq opt-2 max-votes) u2
            (if (is-eq opt-3 max-votes) u3
              (if (is-eq opt-4 max-votes) u4 u5))))
      })
    )
  )
)

(define-read-only (check-voter-status (voter principal))
  (ok {
    is-registered: (is-registered-voter voter),
    participation: (default-to { polls-voted: u0 } (map-get? voter-participation voter))
  })
)

(define-read-only (is-administrator-check (address principal))
  (ok (is-administrator address))
)

(define-read-only (get-poll-count)
  (ok (var-get poll-counter))
)

(define-read-only (has-voter-voted (poll-id uint) (voter principal))
  (ok (has-voted poll-id voter))
)

(define-read-only (get-system-status)
  (ok (var-get system-active))
)

;; Helper function for finding maximum
(define-private (max-of-two (a uint) (b uint))
  (if (> a b) a b)
)

;; title: polling-system
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

