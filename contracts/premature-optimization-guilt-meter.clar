;; title: premature-optimization-guilt-meter
;; version: 1.0.0
;; summary: Measures time spent bikeshedding folder structure vs. solving actual user problems
;; description: Track optimization sessions, calculate guilt coefficients, and monitor premature optimization patterns

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-input (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-session-locked (err u104))
(define-constant err-threshold-exceeded (err u105))

;; Thresholds and limits
(define-constant max-optimization-time u480) ;; 8 hours in minutes
(define-constant guilt-threshold u120) ;; 2 hours threshold
(define-constant high-guilt-multiplier u3)
(define-constant medium-guilt-multiplier u2)
(define-constant low-guilt-multiplier u1)

;; Data Variables
(define-data-var session-counter uint u0)
(define-data-var total-optimization-time uint u0)
(define-data-var total-productive-time uint u0)
(define-data-var global-guilt-coefficient uint u0)
(define-data-var contract-locked bool false)

;; Data Maps
(define-map optimization-sessions
  { session-id: uint }
  {
    developer: principal,
    description: (string-ascii 256),
    time-spent: uint,
    timestamp: uint,
    user-value-delivered: bool,
    locked: bool
  }
)

(define-map developer-stats
  { developer: principal }
  {
    total-sessions: uint,
    total-time-wasted: uint,
    total-productive-sessions: uint,
    guilt-coefficient: uint,
    last-session-id: uint,
    warning-count: uint
  }
)

(define-map session-index
  { developer: principal, index: uint }
  { session-id: uint }
)

;; Private Functions

(define-private (calculate-guilt-level (time-spent uint) (user-value bool))
  (if user-value
    low-guilt-multiplier
    (if (>= time-spent (* guilt-threshold u2))
      high-guilt-multiplier
      (if (>= time-spent guilt-threshold)
        medium-guilt-multiplier
        low-guilt-multiplier
      )
    )
  )
)

(define-private (update-global-stats (time-spent uint) (is-productive bool))
  (begin
    (var-set total-optimization-time 
      (+ (var-get total-optimization-time) time-spent))
    (if is-productive
      (var-set total-productive-time 
        (+ (var-get total-productive-time) time-spent))
      true
    )
    (ok true)
  )
)

(define-private (calculate-coefficient (total-time uint) (productive-sessions uint) (total-sessions uint))
  (if (is-eq total-sessions u0)
    u0
    (let (
      (wasted-ratio (/ (* total-time u100) (+ total-time u1)))
      (productivity-ratio (/ (* productive-sessions u100) total-sessions))
    )
      (/ (+ wasted-ratio (- u100 productivity-ratio)) u2)
    )
  )
)

;; Public Functions

(define-public (record-optimization-session (description (string-ascii 256)) (time-spent uint))
  (let (
    (session-id (+ (var-get session-counter) u1))
    (current-timestamp stacks-block-height)
    (developer tx-sender)
  )
    (asserts! (not (var-get contract-locked)) err-session-locked)
    (asserts! (> time-spent u0) err-invalid-input)
    (asserts! (<= time-spent max-optimization-time) err-threshold-exceeded)
    (asserts! (> (len description) u0) err-invalid-input)
    
    ;; Create optimization session
    (map-set optimization-sessions
      { session-id: session-id }
      {
        developer: developer,
        description: description,
        time-spent: time-spent,
        timestamp: current-timestamp,
        user-value-delivered: false,
        locked: false
      }
    )
    
    ;; Update developer stats
    (let (
      (current-stats (default-to 
        { total-sessions: u0, total-time-wasted: u0, total-productive-sessions: u0, 
          guilt-coefficient: u0, last-session-id: u0, warning-count: u0 }
        (map-get? developer-stats { developer: developer })
      ))
      (new-total-sessions (+ (get total-sessions current-stats) u1))
      (new-total-time (+ (get total-time-wasted current-stats) time-spent))
      (guilt-level (calculate-guilt-level time-spent false))
      (new-guilt (calculate-coefficient new-total-time 
        (get total-productive-sessions current-stats) new-total-sessions))
      (new-warnings (if (>= time-spent guilt-threshold)
        (+ (get warning-count current-stats) u1)
        (get warning-count current-stats)
      ))
    )
      (map-set developer-stats
        { developer: developer }
        {
          total-sessions: new-total-sessions,
          total-time-wasted: new-total-time,
          total-productive-sessions: (get total-productive-sessions current-stats),
          guilt-coefficient: new-guilt,
          last-session-id: session-id,
          warning-count: new-warnings
        }
      )
      
      ;; Update session index
      (map-set session-index
        { developer: developer, index: new-total-sessions }
        { session-id: session-id }
      )
    )
    
    ;; Update global stats
    (unwrap-panic (update-global-stats time-spent false))
    
    ;; Increment counter
    (var-set session-counter session-id)
    
    (ok session-id)
  )
)

(define-public (mark-session-productive (session-id uint))
  (let (
    (session (unwrap! (map-get? optimization-sessions { session-id: session-id }) err-not-found))
    (developer tx-sender)
  )
    (asserts! (is-eq (get developer session) developer) err-unauthorized)
    (asserts! (not (get locked session)) err-session-locked)
    (asserts! (not (get user-value-delivered session)) err-invalid-input)
    
    ;; Update session
    (map-set optimization-sessions
      { session-id: session-id }
      (merge session { user-value-delivered: true })
    )
    
    ;; Update developer stats
    (let (
      (current-stats (unwrap! (map-get? developer-stats { developer: developer }) err-not-found))
      (new-productive (+ (get total-productive-sessions current-stats) u1))
      (new-guilt (calculate-coefficient 
        (get total-time-wasted current-stats)
        new-productive
        (get total-sessions current-stats)
      ))
    )
      (map-set developer-stats
        { developer: developer }
        (merge current-stats {
          total-productive-sessions: new-productive,
          guilt-coefficient: new-guilt
        })
      )
    )
    
    (ok true)
  )
)

(define-public (lock-session (session-id uint))
  (let (
    (session (unwrap! (map-get? optimization-sessions { session-id: session-id }) err-not-found))
  )
    (asserts! (is-eq (get developer session) tx-sender) err-unauthorized)
    (asserts! (not (get locked session)) err-session-locked)
    
    (map-set optimization-sessions
      { session-id: session-id }
      (merge session { locked: true })
    )
    
    (ok true)
  )
)

(define-public (set-contract-lock (locked bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-locked locked)
    (ok true)
  )
)

(define-public (reset-developer-stats (developer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set developer-stats
      { developer: developer }
      {
        total-sessions: u0,
        total-time-wasted: u0,
        total-productive-sessions: u0,
        guilt-coefficient: u0,
        last-session-id: u0,
        warning-count: u0
      }
    )
    
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-session (session-id uint))
  (map-get? optimization-sessions { session-id: session-id })
)

(define-read-only (get-developer-stats (developer principal))
  (map-get? developer-stats { developer: developer })
)

(define-read-only (get-guilt-coefficient (developer principal))
  (ok (get guilt-coefficient 
    (default-to { total-sessions: u0, total-time-wasted: u0, total-productive-sessions: u0,
                  guilt-coefficient: u0, last-session-id: u0, warning-count: u0 }
      (map-get? developer-stats { developer: developer })
    )
  ))
)

(define-read-only (get-session-by-index (developer principal) (index uint))
  (match (map-get? session-index { developer: developer, index: index })
    session-ref (map-get? optimization-sessions { session-id: (get session-id session-ref) })
    none
  )
)

(define-read-only (get-total-sessions)
  (ok (var-get session-counter))
)

(define-read-only (get-global-stats)
  (ok {
    total-optimization-time: (var-get total-optimization-time),
    total-productive-time: (var-get total-productive-time),
    global-guilt-coefficient: (var-get global-guilt-coefficient),
    total-sessions: (var-get session-counter)
  })
)

(define-read-only (is-contract-locked)
  (ok (var-get contract-locked))
)

(define-read-only (generate-report (developer principal))
  (let (
    (stats (default-to 
      { total-sessions: u0, total-time-wasted: u0, total-productive-sessions: u0,
        guilt-coefficient: u0, last-session-id: u0, warning-count: u0 }
      (map-get? developer-stats { developer: developer })
    ))
  )
    (ok {
      developer: developer,
      total-sessions: (get total-sessions stats),
      total-time-wasted: (get total-time-wasted stats),
      productive-sessions: (get total-productive-sessions stats),
      guilt-coefficient: (get guilt-coefficient stats),
      warning-count: (get warning-count stats),
      last-session: (get last-session-id stats),
      risk-level: (if (>= (get guilt-coefficient stats) u75)
        "high"
        (if (>= (get guilt-coefficient stats) u50)
          "medium"
          "low"
        )
      )
    })
  )
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

