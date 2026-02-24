;; title: inter-service-communication-nightmare-complexity
;; version: 1.0.0
;; summary: Tracks the complexity nightmares of microservices debugging
;; description: Chronicles debugging sessions requiring 12+ terminals and prayer

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-severity (err u101))
(define-constant err-incident-not-found (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-description (err u104))
(define-constant err-incident-already-resolved (err u105))

;; Severity levels
(define-constant severity-low u1)
(define-constant severity-medium u5)
(define-constant severity-high u10)
(define-constant severity-critical u20)

;; Data Variables
(define-data-var incident-counter uint u0)
(define-data-var total-complexity-score uint u0)
(define-data-var total-incidents uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
;; Stores individual incident details
(define-map incidents
  { incident-id: uint }
  {
    reporter: principal,
    severity: uint,
    description: (string-ascii 500),
    terminal-count: uint,
    block-height: uint,
    resolved: bool,
    resolution-notes: (optional (string-ascii 500))
  }
)

;; Tracks developer complexity scores
(define-map developer-scores
  { developer: principal }
  {
    total-incidents: uint,
    total-severity: uint,
    last-incident-block: uint,
    nightmare-level: uint
  }
)

;; Tracks terminal count statistics
(define-map terminal-statistics
  { developer: principal }
  {
    max-terminals: uint,
    avg-terminals: uint,
    total-terminal-sessions: uint
  }
)

;; Incident type categorization
(define-map incident-categories
  { category-name: (string-ascii 50) }
  {
    count: uint,
    total-severity: uint
  }
)

;; Public Functions

;; Record a new complexity incident
(define-public (record-incident (severity uint) (description (string-ascii 500)) (terminal-count uint) (category (string-ascii 50)))
  (let
    (
      (incident-id (+ (var-get incident-counter) u1))
      (reporter tx-sender)
      (current-score (default-to 
        { total-incidents: u0, total-severity: u0, last-incident-block: u0, nightmare-level: u0 }
        (map-get? developer-scores { developer: reporter })
      ))
    )
    ;; Validations
    (asserts! (not (var-get contract-paused)) (err u106))
    (asserts! (or (is-eq severity severity-low) 
                  (is-eq severity severity-medium) 
                  (is-eq severity severity-high) 
                  (is-eq severity severity-critical)) 
              err-invalid-severity)
    (asserts! (> (len description) u0) err-invalid-description)
    (asserts! (>= terminal-count u1) (err u107))
    
    ;; Store incident
    (map-set incidents
      { incident-id: incident-id }
      {
        reporter: reporter,
        severity: severity,
        description: description,
        terminal-count: terminal-count,
        block-height: stacks-block-height,
        resolved: false,
        resolution-notes: none
      }
    )
    
    ;; Update developer score
    (map-set developer-scores
      { developer: reporter }
      {
        total-incidents: (+ (get total-incidents current-score) u1),
        total-severity: (+ (get total-severity current-score) severity),
        last-incident-block: stacks-block-height,
        nightmare-level: (calculate-nightmare-level (+ (get total-severity current-score) severity))
      }
    )
    
    ;; Update terminal statistics
    (update-terminal-stats reporter terminal-count)
    
    ;; Update category statistics
    (update-category-stats category severity)
    
    ;; Update global counters
    (var-set incident-counter incident-id)
    (var-set total-complexity-score (+ (var-get total-complexity-score) severity))
    (var-set total-incidents (+ (var-get total-incidents) u1))
    
    (ok incident-id)
  )
)

;; Resolve an incident
(define-public (resolve-incident (incident-id uint) (resolution-notes (string-ascii 500)))
  (let
    (
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) err-incident-not-found))
    )
    (asserts! (is-eq tx-sender (get reporter incident)) err-unauthorized)
    (asserts! (not (get resolved incident)) err-incident-already-resolved)
    
    (map-set incidents
      { incident-id: incident-id }
      (merge incident { 
        resolved: true, 
        resolution-notes: (some resolution-notes) 
      })
    )
    (ok true)
  )
)

;; Update developer nightmare level manually (for admin adjustments)
(define-public (update-nightmare-level (developer principal) (new-level uint))
  (let
    (
      (current-score (unwrap! (map-get? developer-scores { developer: developer }) (err u108)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set developer-scores
      { developer: developer }
      (merge current-score { nightmare-level: new-level })
    )
    (ok true)
  )
)

;; Toggle contract pause state
(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Read-Only Functions

;; Get incident details
(define-read-only (get-incident (incident-id uint))
  (map-get? incidents { incident-id: incident-id })
)

;; Get developer score
(define-read-only (get-developer-score (developer principal))
  (map-get? developer-scores { developer: developer })
)

;; Get terminal statistics
(define-read-only (get-terminal-stats (developer principal))
  (map-get? terminal-statistics { developer: developer })
)

;; Get category statistics
(define-read-only (get-category-stats (category (string-ascii 50)))
  (map-get? incident-categories { category-name: category })
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-incidents: (var-get total-incidents),
    total-complexity-score: (var-get total-complexity-score),
    average-severity: (if (> (var-get total-incidents) u0)
                        (/ (var-get total-complexity-score) (var-get total-incidents))
                        u0),
    contract-paused: (var-get contract-paused)
  }
)

;; Get current incident counter
(define-read-only (get-incident-counter)
  (var-get incident-counter)
)

;; Check if developer is in nightmare territory
(define-read-only (is-nightmare-territory (developer principal))
  (match (map-get? developer-scores { developer: developer })
    score (>= (get nightmare-level score) u50)
    false
  )
)

;; Private Functions

;; Calculate nightmare level based on total severity
(define-private (calculate-nightmare-level (total-severity uint))
  (if (>= total-severity u100)
    u100  ;; Maximum nightmare
    (if (>= total-severity u50)
      u75
      (if (>= total-severity u20)
        u50
        (if (>= total-severity u10)
          u25
          u10
        )
      )
    )
  )
)

;; Update terminal statistics for developer
(define-private (update-terminal-stats (developer principal) (terminal-count uint))
  (let
    (
      (current-stats (default-to
        { max-terminals: u0, avg-terminals: u0, total-terminal-sessions: u0 }
        (map-get? terminal-statistics { developer: developer })
      ))
      (new-total-sessions (+ (get total-terminal-sessions current-stats) terminal-count))
      (new-session-count (+ u1 (if (> (get max-terminals current-stats) u0) u1 u0)))
    )
    (map-set terminal-statistics
      { developer: developer }
      {
        max-terminals: (if (> terminal-count (get max-terminals current-stats)) 
                         terminal-count 
                         (get max-terminals current-stats)),
        avg-terminals: (/ new-total-sessions new-session-count),
        total-terminal-sessions: new-total-sessions
      }
    )
  )
)

;; Update category statistics
(define-private (update-category-stats (category (string-ascii 50)) (severity uint))
  (let
    (
      (current-stats (default-to
        { count: u0, total-severity: u0 }
        (map-get? incident-categories { category-name: category })
      ))
    )
    (map-set incident-categories
      { category-name: category }
      {
        count: (+ (get count current-stats) u1),
        total-severity: (+ (get total-severity current-stats) severity)
      }
    )
  )
)

