;; title: monolith-appreciation-hindsight-growth
;; version: 1.0.0
;; summary: Measures newfound respect for boring reliable single deployments
;; description: Tracks monolith appreciation milestones and developer enlightenment journey

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-appreciation (err u201))
(define-constant err-milestone-not-found (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-description (err u204))
(define-constant err-already-celebrated (err u205))
(define-constant err-wisdom-too-low (err u206))

;; Appreciation levels
(define-constant appreciation-minor u2)
(define-constant appreciation-moderate u5)
(define-constant appreciation-significant u10)
(define-constant appreciation-enlightenment u20)

;; Wisdom thresholds
(define-constant wisdom-novice u10)
(define-constant wisdom-intermediate u30)
(define-constant wisdom-advanced u60)
(define-constant wisdom-master u100)

;; Data Variables
(define-data-var milestone-counter uint u0)
(define-data-var total-appreciation-score uint u0)
(define-data-var total-milestones uint u0)
(define-data-var enlightened-developers uint u0)
(define-data-var contract-active bool true)

;; Data Maps
;; Stores individual appreciation milestones
(define-map milestones
  { milestone-id: uint }
  {
    developer: principal,
    appreciation-level: uint,
    description: (string-ascii 500),
    realization-type: (string-ascii 100),
    block-height: uint,
    celebrated: bool,
    celebration-notes: (optional (string-ascii 300))
  }
)

;; Tracks developer wisdom and growth
(define-map developer-wisdom
  { developer: principal }
  {
    total-milestones: uint,
    total-appreciation: uint,
    wisdom-score: uint,
    enlightenment-level: uint,
    first-milestone-block: uint,
    last-milestone-block: uint,
    is-enlightened: bool
  }
)

;; Tracks realization types and their frequency
(define-map realization-types
  { type-name: (string-ascii 100) }
  {
    count: uint,
    total-appreciation: uint,
    average-appreciation: uint
  }
)

;; Enlightenment achievements
(define-map enlightenment-achievements
  { developer: principal, achievement-type: (string-ascii 50) }
  {
    unlocked: bool,
    unlock-block: uint,
    description: (string-ascii 200)
  }
)

;; Deployment simplicity metrics
(define-map deployment-metrics
  { developer: principal }
  {
    single-deployments: uint,
    total-deployment-time-saved: uint,
    debugging-simplicity-score: uint
  }
)

;; Public Functions

;; Record a new appreciation milestone
(define-public (record-appreciation 
  (appreciation-level uint) 
  (description (string-ascii 500)) 
  (realization-type (string-ascii 100))
  (deployment-time-saved uint))
  (let
    (
      (milestone-id (+ (var-get milestone-counter) u1))
      (developer tx-sender)
      (current-wisdom (default-to
        {
          total-milestones: u0,
          total-appreciation: u0,
          wisdom-score: u0,
          enlightenment-level: u0,
          first-milestone-block: stacks-block-height,
          last-milestone-block: u0,
          is-enlightened: false
        }
        (map-get? developer-wisdom { developer: developer })
      ))
      (new-total-appreciation (+ (get total-appreciation current-wisdom) appreciation-level))
      (new-wisdom-score (calculate-wisdom-score new-total-appreciation (+ (get total-milestones current-wisdom) u1)))
    )
    ;; Validations
    (asserts! (var-get contract-active) (err u207))
    (asserts! (or (is-eq appreciation-level appreciation-minor)
                  (is-eq appreciation-level appreciation-moderate)
                  (is-eq appreciation-level appreciation-significant)
                  (is-eq appreciation-level appreciation-enlightenment))
              err-invalid-appreciation)
    (asserts! (> (len description) u0) err-invalid-description)
    (asserts! (> (len realization-type) u0) (err u208))
    
    ;; Store milestone
    (map-set milestones
      { milestone-id: milestone-id }
      {
        developer: developer,
        appreciation-level: appreciation-level,
        description: description,
        realization-type: realization-type,
        block-height: stacks-block-height,
        celebrated: false,
        celebration-notes: none
      }
    )
    
    ;; Update developer wisdom
    (map-set developer-wisdom
      { developer: developer }
      {
        total-milestones: (+ (get total-milestones current-wisdom) u1),
        total-appreciation: new-total-appreciation,
        wisdom-score: new-wisdom-score,
        enlightenment-level: (calculate-enlightenment-level new-wisdom-score),
        first-milestone-block: (if (is-eq (get total-milestones current-wisdom) u0)
                                  stacks-block-height
                                  (get first-milestone-block current-wisdom)),
        last-milestone-block: stacks-block-height,
        is-enlightened: (>= new-wisdom-score wisdom-master)
      }
    )
    
    ;; Update deployment metrics
    (update-deployment-metrics developer deployment-time-saved)
    
    ;; Update realization type statistics
    (update-realization-stats realization-type appreciation-level)
    
    ;; Check and award achievements
    (check-and-award-achievements developer new-wisdom-score)
    
    ;; Update global counters
    (var-set milestone-counter milestone-id)
    (var-set total-appreciation-score (+ (var-get total-appreciation-score) appreciation-level))
    (var-set total-milestones (+ (var-get total-milestones) u1))
    
    ;; Update enlightened developers count if newly enlightened
    (if (and (>= new-wisdom-score wisdom-master) 
             (not (get is-enlightened current-wisdom)))
      (var-set enlightened-developers (+ (var-get enlightened-developers) u1))
      true
    )
    
    (ok milestone-id)
  )
)

;; Celebrate a milestone
(define-public (celebrate-milestone (milestone-id uint) (celebration-notes (string-ascii 300)))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-milestone-not-found))
    )
    (asserts! (is-eq tx-sender (get developer milestone)) err-unauthorized)
    (asserts! (not (get celebrated milestone)) err-already-celebrated)
    
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone {
        celebrated: true,
        celebration-notes: (some celebration-notes)
      })
    )
    (ok true)
  )
)

;; Manually award achievement (admin only)
(define-public (award-achievement 
  (developer principal) 
  (achievement-type (string-ascii 50)) 
  (description (string-ascii 200)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set enlightenment-achievements
      { developer: developer, achievement-type: achievement-type }
      {
        unlocked: true,
        unlock-block: stacks-block-height,
        description: description
      }
    )
    (ok true)
  )
)

;; Toggle contract active state
(define-public (toggle-active)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

;; Read-Only Functions

;; Get milestone details
(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones { milestone-id: milestone-id })
)

;; Get developer wisdom
(define-read-only (get-developer-wisdom (developer principal))
  (map-get? developer-wisdom { developer: developer })
)

;; Get realization type stats
(define-read-only (get-realization-stats (type-name (string-ascii 100)))
  (map-get? realization-types { type-name: type-name })
)

;; Get achievement status
(define-read-only (get-achievement (developer principal) (achievement-type (string-ascii 50)))
  (map-get? enlightenment-achievements { developer: developer, achievement-type: achievement-type })
)

;; Get deployment metrics
(define-read-only (get-deployment-metrics (developer principal))
  (map-get? deployment-metrics { developer: developer })
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-milestones: (var-get total-milestones),
    total-appreciation-score: (var-get total-appreciation-score),
    enlightened-developers: (var-get enlightened-developers),
    average-appreciation: (if (> (var-get total-milestones) u0)
                            (/ (var-get total-appreciation-score) (var-get total-milestones))
                            u0),
    contract-active: (var-get contract-active)
  }
)

;; Check if developer is enlightened
(define-read-only (is-enlightened (developer principal))
  (match (map-get? developer-wisdom { developer: developer })
    wisdom (get is-enlightened wisdom)
    false
  )
)

;; Get wisdom rank
(define-read-only (get-wisdom-rank (developer principal))
  (match (map-get? developer-wisdom { developer: developer })
    wisdom
      (let ((score (get wisdom-score wisdom)))
        (if (>= score wisdom-master)
          "Master"
          (if (>= score wisdom-advanced)
            "Advanced"
            (if (>= score wisdom-intermediate)
              "Intermediate"
              "Novice"
            )
          )
        )
      )
    "Unranked"
  )
)

;; Private Functions

;; Calculate wisdom score
(define-private (calculate-wisdom-score (total-appreciation uint) (milestone-count uint))
  (let
    (
      (base-score (/ (* total-appreciation u10) (max u1 milestone-count)))
      (milestone-bonus (* milestone-count u2))
    )
    (+ base-score milestone-bonus)
  )
)

;; Calculate enlightenment level (0-100)
(define-private (calculate-enlightenment-level (wisdom-score uint))
  (if (>= wisdom-score wisdom-master)
    u100
    (if (>= wisdom-score wisdom-advanced)
      u75
      (if (>= wisdom-score wisdom-intermediate)
        u50
        (if (>= wisdom-score wisdom-novice)
          u25
          u10
        )
      )
    )
  )
)

;; Update deployment metrics
(define-private (update-deployment-metrics (developer principal) (time-saved uint))
  (let
    (
      (current-metrics (default-to
        { single-deployments: u0, total-deployment-time-saved: u0, debugging-simplicity-score: u0 }
        (map-get? deployment-metrics { developer: developer })
      ))
    )
    (map-set deployment-metrics
      { developer: developer }
      {
        single-deployments: (+ (get single-deployments current-metrics) u1),
        total-deployment-time-saved: (+ (get total-deployment-time-saved current-metrics) time-saved),
        debugging-simplicity-score: (+ (get debugging-simplicity-score current-metrics) u5)
      }
    )
  )
)

;; Update realization type statistics
(define-private (update-realization-stats (type-name (string-ascii 100)) (appreciation-level uint))
  (let
    (
      (current-stats (default-to
        { count: u0, total-appreciation: u0, average-appreciation: u0 }
        (map-get? realization-types { type-name: type-name })
      ))
      (new-count (+ (get count current-stats) u1))
      (new-total (+ (get total-appreciation current-stats) appreciation-level))
    )
    (map-set realization-types
      { type-name: type-name }
      {
        count: new-count,
        total-appreciation: new-total,
        average-appreciation: (/ new-total new-count)
      }
    )
  )
)

;; Check and award achievements based on wisdom score
(define-private (check-and-award-achievements (developer principal) (wisdom-score uint))
  (begin
    ;; Award "First Steps" achievement
    (if (>= wisdom-score wisdom-novice)
      (map-set enlightenment-achievements
        { developer: developer, achievement-type: "first-steps" }
        { unlocked: true, unlock-block: stacks-block-height, description: "Took first steps toward monolith enlightenment" }
      )
      false
    )
    
    ;; Award "Growing Wisdom" achievement
    (if (>= wisdom-score wisdom-intermediate)
      (map-set enlightenment-achievements
        { developer: developer, achievement-type: "growing-wisdom" }
        { unlocked: true, unlock-block: stacks-block-height, description: "Wisdom grows with each simplified deployment" }
      )
      false
    )
    
    ;; Award "Advanced Practitioner" achievement
    (if (>= wisdom-score wisdom-advanced)
      (map-set enlightenment-achievements
        { developer: developer, achievement-type: "advanced-practitioner" }
        { unlocked: true, unlock-block: stacks-block-height, description: "Mastered the art of boring technology" }
      )
      false
    )
    
    ;; Award "Enlightenment Master" achievement
    (if (>= wisdom-score wisdom-master)
      (map-set enlightenment-achievements
        { developer: developer, achievement-type: "enlightenment-master" }
        { unlocked: true, unlock-block: stacks-block-height, description: "Achieved complete monolith enlightenment" }
      )
      false
    )
    true
  )
)

;; Helper function to get max of two values
(define-private (max (a uint) (b uint))
  (if (> a b) a b)
)

