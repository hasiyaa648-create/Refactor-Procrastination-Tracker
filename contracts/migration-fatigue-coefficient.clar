;; title: migration-fatigue-coefficient
;; version: 1.0.0
;; summary: Tracks JavaScript framework rewrites: jQuery -> Angular -> React -> Vue -> Svelte -> ...
;; description: Monitor framework migrations, calculate fatigue scores, and track team burnout indicators

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-migration-locked (err u204))
(define-constant err-already-completed (err u205))
(define-constant err-high-fatigue (err u206))

;; Fatigue thresholds
(define-constant low-fatigue-threshold u30)
(define-constant medium-fatigue-threshold u60)
(define-constant high-fatigue-threshold u80)
(define-constant critical-fatigue-threshold u95)
(define-constant max-migrations-per-year u10)

;; Time windows (in blocks, approximately)
(define-constant blocks-per-day u144)  ;; ~10 min per block
(define-constant blocks-per-month u4320) ;; ~30 days
(define-constant blocks-per-year u52560) ;; ~365 days

;; Data Variables
(define-data-var migration-counter uint u0)
(define-data-var total-migrations uint u0)
(define-data-var completed-migrations uint u0)
(define-data-var abandoned-migrations uint u0)
(define-data-var global-fatigue-score uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map migration-records
  { migration-id: uint }
  {
    developer: principal,
    from-framework: (string-ascii 64),
    to-framework: (string-ascii 64),
    reason: (string-ascii 256),
    timestamp: uint,
    completed: bool,
    abandoned: bool,
    completion-time: (optional uint),
    locked: bool
  }
)

(define-map developer-migration-stats
  { developer: principal }
  {
    total-migrations: uint,
    completed-migrations: uint,
    abandoned-migrations: uint,
    fatigue-score: uint,
    last-migration-id: uint,
    last-migration-timestamp: uint,
    burnout-level: uint,
    frameworks-tried: uint
  }
)

(define-map migration-index
  { developer: principal, index: uint }
  { migration-id: uint }
)

(define-map framework-usage
  { framework: (string-ascii 64) }
  {
    adoption-count: uint,
    abandonment-count: uint,
    current-users: uint
  }
)

(define-map developer-frameworks
  { developer: principal, framework: (string-ascii 64) }
  { used: bool, active: bool, timestamp: uint }
)

;; Private Functions

(define-private (calculate-fatigue-score 
  (total-migs uint) 
  (completed uint) 
  (abandoned uint) 
  (time-since-last uint))
  (let (
    (completion-ratio (if (is-eq total-migs u0) 
      u100 
      (/ (* completed u100) total-migs)))
    (abandonment-penalty (if (is-eq total-migs u0) 
      u0 
      (* (/ (* abandoned u100) total-migs) u2)))
    (frequency-penalty (if (< time-since-last blocks-per-month)
      u20
      (if (< time-since-last (* blocks-per-month u3))
        u10
        u0
      )
    ))
    (base-fatigue (* total-migs u5))
  )
    (let (
      (raw-score (+ (+ base-fatigue abandonment-penalty) frequency-penalty))
      (adjusted-score (if (> completion-ratio u50)
        (- raw-score (/ completion-ratio u5))
        raw-score
      ))
    )
      (if (> adjusted-score u100) u100 adjusted-score)
    )
  )
)

(define-private (calculate-burnout-level (fatigue uint) (migrations uint) (abandoned uint))
  (let (
    (fatigue-component (/ fatigue u10))
    (migration-component (if (> migrations u15) u5 (/ migrations u3)))
    (abandonment-component (if (> abandoned u5) u5 (/ (* abandoned u10) u10)))
  )
    (let ((total (+ (+ fatigue-component migration-component) abandonment-component)))
      (if (> total u10) u10 total)
    )
  )
)

(define-private (update-framework-stats 
  (from-fw (string-ascii 64)) 
  (to-fw (string-ascii 64)) 
  (is-complete bool))
  (begin
    ;; Update source framework (abandonment)
    (let (
      (from-stats (default-to 
        { adoption-count: u0, abandonment-count: u0, current-users: u0 }
        (map-get? framework-usage { framework: from-fw })
      ))
    )
      (map-set framework-usage
        { framework: from-fw }
        (merge from-stats {
          abandonment-count: (+ (get abandonment-count from-stats) u1),
          current-users: (if (> (get current-users from-stats) u0)
            (- (get current-users from-stats) u1)
            u0)
        })
      )
    )
    
    ;; Update target framework (adoption)
    (let (
      (to-stats (default-to 
        { adoption-count: u0, abandonment-count: u0, current-users: u0 }
        (map-get? framework-usage { framework: to-fw })
      ))
    )
      (map-set framework-usage
        { framework: to-fw }
        (merge to-stats {
          adoption-count: (+ (get adoption-count to-stats) u1),
          current-users: (if is-complete 
            (+ (get current-users to-stats) u1)
            (get current-users to-stats))
        })
      )
    )
    (ok true)
  )
)

;; Public Functions

(define-public (log-migration 
  (from-framework (string-ascii 64))
  (to-framework (string-ascii 64))
  (reason (string-ascii 256)))
  (let (
    (migration-id (+ (var-get migration-counter) u1))
    (developer tx-sender)
    (current-time stacks-block-height)
  )
    (asserts! (not (var-get contract-paused)) err-migration-locked)
    (asserts! (> (len from-framework) u0) err-invalid-input)
    (asserts! (> (len to-framework) u0) err-invalid-input)
    (asserts! (> (len reason) u0) err-invalid-input)
    
    ;; Create migration record
    (map-set migration-records
      { migration-id: migration-id }
      {
        developer: developer,
        from-framework: from-framework,
        to-framework: to-framework,
        reason: reason,
        timestamp: current-time,
        completed: false,
        abandoned: false,
        completion-time: none,
        locked: false
      }
    )
    
    ;; Update developer stats
    (let (
      (current-stats (default-to
        { total-migrations: u0, completed-migrations: u0, abandoned-migrations: u0,
          fatigue-score: u0, last-migration-id: u0, last-migration-timestamp: u0,
          burnout-level: u0, frameworks-tried: u0 }
        (map-get? developer-migration-stats { developer: developer })
      ))
      (new-total (+ (get total-migrations current-stats) u1))
      (time-since-last (if (is-eq (get last-migration-timestamp current-stats) u0)
        blocks-per-year
        (- current-time (get last-migration-timestamp current-stats))))
      (new-fatigue (calculate-fatigue-score
        new-total
        (get completed-migrations current-stats)
        (get abandoned-migrations current-stats)
        time-since-last
      ))
      (new-burnout (calculate-burnout-level
        new-fatigue
        new-total
        (get abandoned-migrations current-stats)
      ))
    )
      (asserts! (< new-fatigue critical-fatigue-threshold) err-high-fatigue)
      
      (map-set developer-migration-stats
        { developer: developer }
        {
          total-migrations: new-total,
          completed-migrations: (get completed-migrations current-stats),
          abandoned-migrations: (get abandoned-migrations current-stats),
          fatigue-score: new-fatigue,
          last-migration-id: migration-id,
          last-migration-timestamp: current-time,
          burnout-level: new-burnout,
          frameworks-tried: (+ (get frameworks-tried current-stats) u1)
        }
      )
      
      ;; Update migration index
      (map-set migration-index
        { developer: developer, index: new-total }
        { migration-id: migration-id }
      )
    )
    
    ;; Track framework usage
    (map-set developer-frameworks
      { developer: developer, framework: from-framework }
      { used: true, active: false, timestamp: current-time }
    )
    
    (map-set developer-frameworks
      { developer: developer, framework: to-framework }
      { used: true, active: true, timestamp: current-time }
    )
    
    ;; Update global stats
    (var-set migration-counter migration-id)
    (var-set total-migrations (+ (var-get total-migrations) u1))
    
    (ok migration-id)
  )
)

(define-public (complete-migration (migration-id uint))
  (let (
    (migration (unwrap! (map-get? migration-records { migration-id: migration-id }) err-not-found))
    (developer tx-sender)
    (current-time stacks-block-height)
  )
    (asserts! (is-eq (get developer migration) developer) err-unauthorized)
    (asserts! (not (get completed migration)) err-already-completed)
    (asserts! (not (get abandoned migration)) err-invalid-input)
    (asserts! (not (get locked migration)) err-migration-locked)
    
    ;; Update migration record
    (map-set migration-records
      { migration-id: migration-id }
      (merge migration {
        completed: true,
        completion-time: (some current-time)
      })
    )
    
    ;; Update developer stats
    (let (
      (stats (unwrap! (map-get? developer-migration-stats { developer: developer }) err-not-found))
      (new-completed (+ (get completed-migrations stats) u1))
      (time-since-last (- current-time (get last-migration-timestamp stats)))
      (new-fatigue (calculate-fatigue-score
        (get total-migrations stats)
        new-completed
        (get abandoned-migrations stats)
        time-since-last
      ))
    )
      (map-set developer-migration-stats
        { developer: developer }
        (merge stats {
          completed-migrations: new-completed,
          fatigue-score: new-fatigue
        })
      )
    )
    
    ;; Update framework stats
    (unwrap-panic (update-framework-stats 
      (get from-framework migration)
      (get to-framework migration)
      true
    ))
    
    ;; Update global counter
    (var-set completed-migrations (+ (var-get completed-migrations) u1))
    
    (ok true)
  )
)

(define-public (abandon-migration (migration-id uint) (reason (string-ascii 256)))
  (let (
    (migration (unwrap! (map-get? migration-records { migration-id: migration-id }) err-not-found))
    (developer tx-sender)
  )
    (asserts! (is-eq (get developer migration) developer) err-unauthorized)
    (asserts! (not (get completed migration)) err-already-completed)
    (asserts! (not (get abandoned migration)) err-invalid-input)
    (asserts! (not (get locked migration)) err-migration-locked)
    
    ;; Update migration record
    (map-set migration-records
      { migration-id: migration-id }
      (merge migration { abandoned: true })
    )
    
    ;; Update developer stats
    (let (
      (stats (unwrap! (map-get? developer-migration-stats { developer: developer }) err-not-found))
      (new-abandoned (+ (get abandoned-migrations stats) u1))
      (time-since-last (- stacks-block-height (get last-migration-timestamp stats)))
      (new-fatigue (calculate-fatigue-score
        (get total-migrations stats)
        (get completed-migrations stats)
        new-abandoned
        time-since-last
      ))
      (new-burnout (calculate-burnout-level
        new-fatigue
        (get total-migrations stats)
        new-abandoned
      ))
    )
      (map-set developer-migration-stats
        { developer: developer }
        (merge stats {
          abandoned-migrations: new-abandoned,
          fatigue-score: new-fatigue,
          burnout-level: new-burnout
        })
      )
    )
    
    ;; Update global counter
    (var-set abandoned-migrations (+ (var-get abandoned-migrations) u1))
    
    (ok true)
  )
)

(define-public (lock-migration (migration-id uint))
  (let (
    (migration (unwrap! (map-get? migration-records { migration-id: migration-id }) err-not-found))
  )
    (asserts! (is-eq (get developer migration) tx-sender) err-unauthorized)
    
    (map-set migration-records
      { migration-id: migration-id }
      (merge migration { locked: true })
    )
    
    (ok true)
  )
)

(define-public (set-contract-pause (paused bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused paused)
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-migration (migration-id uint))
  (map-get? migration-records { migration-id: migration-id })
)

(define-read-only (get-developer-stats (developer principal))
  (map-get? developer-migration-stats { developer: developer })
)

(define-read-only (get-fatigue-score (developer principal))
  (let (
    (stats (default-to
      { total-migrations: u0, completed-migrations: u0, abandoned-migrations: u0,
        fatigue-score: u0, last-migration-id: u0, last-migration-timestamp: u0,
        burnout-level: u0, frameworks-tried: u0 }
      (map-get? developer-migration-stats { developer: developer })
    ))
  )
    (ok (get fatigue-score stats))
  )
)

(define-read-only (get-migration-by-index (developer principal) (index uint))
  (match (map-get? migration-index { developer: developer, index: index })
    idx-record (map-get? migration-records { migration-id: (get migration-id idx-record) })
    none
  )
)

(define-read-only (get-framework-stats (framework (string-ascii 64)))
  (map-get? framework-usage { framework: framework })
)

(define-read-only (get-developer-framework-status 
  (developer principal) 
  (framework (string-ascii 64)))
  (map-get? developer-frameworks { developer: developer, framework: framework })
)

(define-read-only (get-global-stats)
  (ok {
    total-migrations: (var-get total-migrations),
    completed-migrations: (var-get completed-migrations),
    abandoned-migrations: (var-get abandoned-migrations),
    global-fatigue-score: (var-get global-fatigue-score),
    migration-counter: (var-get migration-counter)
  })
)

(define-read-only (get-migration-history (developer principal))
  (ok (map-get? developer-migration-stats { developer: developer }))
)

(define-read-only (is-high-fatigue (developer principal))
  (let (
    (stats (default-to
      { total-migrations: u0, completed-migrations: u0, abandoned-migrations: u0,
        fatigue-score: u0, last-migration-id: u0, last-migration-timestamp: u0,
        burnout-level: u0, frameworks-tried: u0 }
      (map-get? developer-migration-stats { developer: developer })
    ))
  )
    (ok (>= (get fatigue-score stats) high-fatigue-threshold))
  )
)

(define-read-only (generate-fatigue-report (developer principal))
  (let (
    (stats (default-to
      { total-migrations: u0, completed-migrations: u0, abandoned-migrations: u0,
        fatigue-score: u0, last-migration-id: u0, last-migration-timestamp: u0,
        burnout-level: u0, frameworks-tried: u0 }
      (map-get? developer-migration-stats { developer: developer })
    ))
  )
    (ok {
      developer: developer,
      total-migrations: (get total-migrations stats),
      completed: (get completed-migrations stats),
      abandoned: (get abandoned-migrations stats),
      fatigue-score: (get fatigue-score stats),
      burnout-level: (get burnout-level stats),
      frameworks-tried: (get frameworks-tried stats),
      risk-assessment: (if (>= (get fatigue-score stats) high-fatigue-threshold)
        "critical"
        (if (>= (get fatigue-score stats) medium-fatigue-threshold)
          "high"
          (if (>= (get fatigue-score stats) low-fatigue-threshold)
            "moderate"
            "low"
          )
        )
      ),
      recommendation: (if (>= (get fatigue-score stats) high-fatigue-threshold)
        "Take a break from migrations"
        (if (>= (get fatigue-score stats) medium-fatigue-threshold)
          "Consider completing current projects"
          "Healthy migration pattern"
        )
      )
    })
  )
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

