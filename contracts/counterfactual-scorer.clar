;; title: counterfactual-scorer
;; version: 1.0.0
;; summary: Scores decision options via counterfactual regret analysis
;; description: This contract enables users to register decision options and calculate
;;              regret scores based on counterfactual scenarios. Each decision is evaluated
;;              against potential alternative outcomes to minimize future regret.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-score (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-weight (err u105))
(define-constant err-no-options (err u106))

(define-constant max-score u10000)
(define-constant min-score u0)
(define-constant default-weight u100)

;; Data Variables
(define-data-var decision-counter uint u0)
(define-data-var total-decisions uint u0)
(define-data-var global-baseline-score uint u5000)

;; Data Maps
;; Stores decision options with their associated regret scores
(define-map decisions
  { decision-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    regret-score: uint,
    confidence: uint,
    timestamp: uint,
    scenario-count: uint,
    active: bool
  }
)

;; Stores counterfactual scenarios for each decision
(define-map scenarios
  { decision-id: uint, scenario-id: uint }
  {
    description: (string-ascii 128),
    outcome-score: uint,
    probability: uint,
    impact-weight: uint
  }
)

;; Tracks user's decision history
(define-map user-decisions
  { user: principal, index: uint }
  { decision-id: uint }
)

(define-map user-decision-count
  { user: principal }
  { count: uint }
)

;; Stores comparative analysis between decisions
(define-map decision-comparisons
  { decision-a: uint, decision-b: uint }
  { regret-differential: int, last-updated: uint }
)

;; Public Functions

;; Register a new decision option
(define-public (register-decision (name (string-ascii 64)) (initial-score uint))
  (let
    (
      (decision-id (+ (var-get decision-counter) u1))
      (user-count (default-to u0 (get count (map-get? user-decision-count { user: tx-sender }))))
    )
    (asserts! (and (>= initial-score min-score) (<= initial-score max-score)) err-invalid-score)
    
    (map-set decisions
      { decision-id: decision-id }
      {
        owner: tx-sender,
        name: name,
        regret-score: initial-score,
        confidence: default-weight,
        timestamp: stacks-block-height,
        scenario-count: u0,
        active: true
      }
    )
    
    (map-set user-decisions
      { user: tx-sender, index: user-count }
      { decision-id: decision-id }
    )
    
    (map-set user-decision-count
      { user: tx-sender }
      { count: (+ user-count u1) }
    )
    
    (var-set decision-counter decision-id)
    (var-set total-decisions (+ (var-get total-decisions) u1))
    (ok decision-id)
  )
)

;; Add a counterfactual scenario to a decision
(define-public (add-scenario 
    (decision-id uint) 
    (description (string-ascii 128))
    (outcome-score uint)
    (probability uint)
    (impact-weight uint)
  )
  (let
    (
      (decision (unwrap! (map-get? decisions { decision-id: decision-id }) err-not-found))
      (scenario-id (get scenario-count decision))
    )
    (asserts! (is-eq (get owner decision) tx-sender) err-unauthorized)
    (asserts! (and (>= outcome-score min-score) (<= outcome-score max-score)) err-invalid-score)
    (asserts! (<= probability u100) err-invalid-weight)
    (asserts! (and (> impact-weight u0) (<= impact-weight u1000)) err-invalid-weight)
    
    (map-set scenarios
      { decision-id: decision-id, scenario-id: scenario-id }
      {
        description: description,
        outcome-score: outcome-score,
        probability: probability,
        impact-weight: impact-weight
      }
    )
    
    (map-set decisions
      { decision-id: decision-id }
      (merge decision { scenario-count: (+ scenario-id u1) })
    )
    
    (ok scenario-id)
  )
)

;; Calculate and update regret score for a single scenario
(define-public (update-regret-from-scenario (decision-id uint) (scenario-id uint))
  (let
    (
      (decision (unwrap! (map-get? decisions { decision-id: decision-id }) err-not-found))
      (scenario (unwrap! (map-get? scenarios { decision-id: decision-id, scenario-id: scenario-id }) err-not-found))
    )
    (asserts! (is-eq (get owner decision) tx-sender) err-unauthorized)
    
    (let
      (
        (current-score (get regret-score decision))
        (scenario-score (get outcome-score scenario))
        (impact (get impact-weight scenario))
        (weighted-score (/ (* scenario-score impact) u100))
        (new-score (/ (+ current-score weighted-score) u2))
      )
      (map-set decisions
        { decision-id: decision-id }
        (merge decision { regret-score: new-score, timestamp: stacks-block-height })
      )
      (ok new-score)
    )
  )
)

;; Update the confidence level for a decision
(define-public (update-confidence (decision-id uint) (new-confidence uint))
  (let
    (
      (decision (unwrap! (map-get? decisions { decision-id: decision-id }) err-not-found))
    )
    (asserts! (is-eq (get owner decision) tx-sender) err-unauthorized)
    (asserts! (<= new-confidence u1000) err-invalid-weight)
    
    (map-set decisions
      { decision-id: decision-id }
      (merge decision { confidence: new-confidence })
    )
    (ok true)
  )
)

;; Compare two decisions and store the differential
(define-public (compare-decisions (decision-a uint) (decision-b uint))
  (let
    (
      (dec-a (unwrap! (map-get? decisions { decision-id: decision-a }) err-not-found))
      (dec-b (unwrap! (map-get? decisions { decision-id: decision-b }) err-not-found))
      (score-a (get regret-score dec-a))
      (score-b (get regret-score dec-b))
      (differential (- (to-int score-a) (to-int score-b)))
    )
    (asserts! (or (is-eq (get owner dec-a) tx-sender) (is-eq (get owner dec-b) tx-sender)) err-unauthorized)
    
    (map-set decision-comparisons
      { decision-a: decision-a, decision-b: decision-b }
      { regret-differential: differential, last-updated: stacks-block-height }
    )
    (ok differential)
  )
)

;; Deactivate a decision
(define-public (deactivate-decision (decision-id uint))
  (let
    (
      (decision (unwrap! (map-get? decisions { decision-id: decision-id }) err-not-found))
    )
    (asserts! (is-eq (get owner decision) tx-sender) err-unauthorized)
    
    (map-set decisions
      { decision-id: decision-id }
      (merge decision { active: false })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get decision details
(define-read-only (get-decision (decision-id uint))
  (ok (map-get? decisions { decision-id: decision-id }))
)

;; Get scenario details
(define-read-only (get-scenario (decision-id uint) (scenario-id uint))
  (ok (map-get? scenarios { decision-id: decision-id, scenario-id: scenario-id }))
)

;; Get user's decision count
(define-read-only (get-user-decision-count (user principal))
  (ok (default-to u0 (get count (map-get? user-decision-count { user: user }))))
)

;; Get user's decision at index
(define-read-only (get-user-decision-at-index (user principal) (index uint))
  (ok (map-get? user-decisions { user: user, index: index }))
)

;; Get comparison between two decisions
(define-read-only (get-comparison (decision-a uint) (decision-b uint))
  (ok (map-get? decision-comparisons { decision-a: decision-a, decision-b: decision-b }))
)

;; Get total decision count
(define-read-only (get-total-decisions)
  (ok (var-get total-decisions))
)

;; Get global baseline score
(define-read-only (get-baseline-score)
  (ok (var-get global-baseline-score))
)

;; Private Functions

;; Calculate weighted score from a scenario
(define-private (calculate-scenario-weight (outcome-score uint) (impact-weight uint))
  (/ (* outcome-score impact-weight) u100)
)
