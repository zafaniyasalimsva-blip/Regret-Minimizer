;; title: time-horizon-switch
;; version: 1.0.0
;; summary: Toggles short vs. long-term regret weighting
;; description: This contract manages temporal perspectives for regret analysis by allowing
;;              users to configure and switch between different time horizon weightings.
;;              It applies time-decay functions to calculate adjusted regret scores.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-weight (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-horizon (err u204))
(define-constant err-invalid-decay (err u205))

(define-constant short-term-horizon u1)
(define-constant medium-term-horizon u2)
(define-constant long-term-horizon u3)

(define-constant max-weight u10000)
(define-constant min-weight u0)
(define-constant default-short-weight u700)
(define-constant default-long-weight u300)
(define-constant max-decay-rate u1000)

;; Data Variables
(define-data-var total-users uint u0)
(define-data-var default-horizon uint medium-term-horizon)
(define-data-var global-decay-rate uint u100)

;; Data Maps

;; Stores user's time horizon preferences
(define-map user-horizons
  { user: principal }
  {
    current-horizon: uint,
    short-term-weight: uint,
    long-term-weight: uint,
    decay-rate: uint,
    last-updated: uint,
    switch-count: uint
  }
)

;; Stores horizon configurations
(define-map horizon-configs
  { horizon-id: uint }
  {
    name: (string-ascii 32),
    time-multiplier: uint,
    decay-function: uint,
    min-threshold: uint,
    max-threshold: uint
  }
)

;; Tracks weighted regret calculations per user
(define-map weighted-regrets
  { user: principal, calculation-id: uint }
  {
    raw-regret: uint,
    weighted-regret: uint,
    horizon-used: uint,
    timestamp: uint
  }
)

(define-map user-calculation-count
  { user: principal }
  { count: uint }
)

;; Stores historical horizon switches
(define-map horizon-history
  { user: principal, switch-id: uint }
  {
    from-horizon: uint,
    to-horizon: uint,
    timestamp: uint,
    reason: (string-ascii 64)
  }
)

;; Public Functions

;; Initialize user horizon preferences
(define-public (initialize-user-horizon)
  (let
    (
      (existing (map-get? user-horizons { user: tx-sender }))
    )
    (asserts! (is-none existing) err-unauthorized)
    
    (map-set user-horizons
      { user: tx-sender }
      {
        current-horizon: (var-get default-horizon),
        short-term-weight: default-short-weight,
        long-term-weight: default-long-weight,
        decay-rate: (var-get global-decay-rate),
        last-updated: stacks-block-height,
        switch-count: u0
      }
    )
    
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

;; Switch to a different time horizon
(define-public (switch-horizon (new-horizon uint) (reason (string-ascii 64)))
  (let
    (
      (user-config (unwrap! (map-get? user-horizons { user: tx-sender }) err-not-found))
      (current-horizon (get current-horizon user-config))
      (switch-count (get switch-count user-config))
    )
    (asserts! (or 
      (is-eq new-horizon short-term-horizon)
      (is-eq new-horizon medium-term-horizon)
      (is-eq new-horizon long-term-horizon)
    ) err-invalid-horizon)
    
    (map-set horizon-history
      { user: tx-sender, switch-id: switch-count }
      {
        from-horizon: current-horizon,
        to-horizon: new-horizon,
        timestamp: stacks-block-height,
        reason: reason
      }
    )
    
    (map-set user-horizons
      { user: tx-sender }
      (merge user-config {
        current-horizon: new-horizon,
        last-updated: stacks-block-height,
        switch-count: (+ switch-count u1)
      })
    )
    
    (ok true)
  )
)

;; Update time weights for short and long term
(define-public (update-weights (short-weight uint) (long-weight uint))
  (let
    (
      (user-config (unwrap! (map-get? user-horizons { user: tx-sender }) err-not-found))
      (total-weight (+ short-weight long-weight))
    )
    (asserts! (and (<= short-weight max-weight) (<= long-weight max-weight)) err-invalid-weight)
    (asserts! (is-eq total-weight u1000) err-invalid-weight)
    
    (map-set user-horizons
      { user: tx-sender }
      (merge user-config {
        short-term-weight: short-weight,
        long-term-weight: long-weight,
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Set custom decay rate
(define-public (set-decay-rate (decay-rate uint))
  (let
    (
      (user-config (unwrap! (map-get? user-horizons { user: tx-sender }) err-not-found))
    )
    (asserts! (and (> decay-rate u0) (<= decay-rate max-decay-rate)) err-invalid-decay)
    
    (map-set user-horizons
      { user: tx-sender }
      (merge user-config {
        decay-rate: decay-rate,
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Calculate weighted regret with time horizon
(define-public (calculate-weighted-regret (raw-regret uint) (time-elapsed uint))
  (let
    (
      (user-config (unwrap! (map-get? user-horizons { user: tx-sender }) err-not-found))
      (calc-count (default-to u0 (get count (map-get? user-calculation-count { user: tx-sender }))))
      (current-horizon (get current-horizon user-config))
    )
    (let
      (
        (weighted-value (apply-time-decay raw-regret time-elapsed user-config))
      )
      (map-set weighted-regrets
        { user: tx-sender, calculation-id: calc-count }
        {
          raw-regret: raw-regret,
          weighted-regret: weighted-value,
          horizon-used: current-horizon,
          timestamp: stacks-block-height
        }
      )
      
      (map-set user-calculation-count
        { user: tx-sender }
        { count: (+ calc-count u1) }
      )
      
      (ok weighted-value)
    )
  )
)

;; Register a horizon configuration (owner only)
(define-public (register-horizon-config 
    (horizon-id uint)
    (name (string-ascii 32))
    (time-multiplier uint)
    (decay-function uint)
    (min-threshold uint)
    (max-threshold uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set horizon-configs
      { horizon-id: horizon-id }
      {
        name: name,
        time-multiplier: time-multiplier,
        decay-function: decay-function,
        min-threshold: min-threshold,
        max-threshold: max-threshold
      }
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get user's current horizon configuration
(define-read-only (get-user-horizon (user principal))
  (ok (map-get? user-horizons { user: user }))
)

;; Get horizon configuration details
(define-read-only (get-horizon-config (horizon-id uint))
  (ok (map-get? horizon-configs { horizon-id: horizon-id }))
)

;; Get weighted regret calculation
(define-read-only (get-weighted-regret (user principal) (calculation-id uint))
  (ok (map-get? weighted-regrets { user: user, calculation-id: calculation-id }))
)

;; Get horizon switch history
(define-read-only (get-horizon-history (user principal) (switch-id uint))
  (ok (map-get? horizon-history { user: user, switch-id: switch-id }))
)

;; Get user's calculation count
(define-read-only (get-calculation-count (user principal))
  (ok (default-to u0 (get count (map-get? user-calculation-count { user: user }))))
)

;; Get total registered users
(define-read-only (get-total-users)
  (ok (var-get total-users))
)

;; Get default horizon
(define-read-only (get-default-horizon)
  (ok (var-get default-horizon))
)

;; Get global decay rate
(define-read-only (get-global-decay-rate)
  (ok (var-get global-decay-rate))
)

;; Private Functions

;; Apply time decay to regret calculation
(define-private (apply-time-decay (raw-regret uint) (time-elapsed uint) (user-config (tuple (current-horizon uint) (short-term-weight uint) (long-term-weight uint) (decay-rate uint) (last-updated uint) (switch-count uint))))
  (let
    (
      (horizon (get current-horizon user-config))
      (decay-rate (get decay-rate user-config))
      (short-weight (get short-term-weight user-config))
      (long-weight (get long-term-weight user-config))
    )
    (if (is-eq horizon short-term-horizon)
      ;; Short-term: higher immediate weight, faster decay
      (calculate-short-term-weight raw-regret time-elapsed short-weight decay-rate)
      (if (is-eq horizon long-term-horizon)
        ;; Long-term: lower immediate weight, slower decay
        (calculate-long-term-weight raw-regret time-elapsed long-weight decay-rate)
        ;; Medium-term: balanced approach
        (calculate-medium-term-weight raw-regret time-elapsed short-weight long-weight decay-rate)
      )
    )
  )
)

;; Calculate short-term weighted regret
(define-private (calculate-short-term-weight (raw-regret uint) (time-elapsed uint) (weight uint) (decay-rate uint))
  (let
    (
      (decay-factor (if (> time-elapsed u0)
        (/ u1000 (+ u1000 (* time-elapsed decay-rate)))
        u1000
      ))
      (weighted (/ (* raw-regret weight decay-factor) u1000000))
    )
    weighted
  )
)

;; Calculate long-term weighted regret
(define-private (calculate-long-term-weight (raw-regret uint) (time-elapsed uint) (weight uint) (decay-rate uint))
  (let
    (
      (decay-factor (if (> time-elapsed u0)
        (/ u2000 (+ u1000 (* time-elapsed (/ decay-rate u2))))
        u1000
      ))
      (weighted (/ (* raw-regret weight decay-factor) u1000000))
    )
    weighted
  )
)

;; Calculate medium-term weighted regret
(define-private (calculate-medium-term-weight (raw-regret uint) (time-elapsed uint) (short-weight uint) (long-weight uint) (decay-rate uint))
  (let
    (
      (short-component (calculate-short-term-weight raw-regret time-elapsed short-weight decay-rate))
      (long-component (calculate-long-term-weight raw-regret time-elapsed long-weight decay-rate))
    )
    (/ (+ short-component long-component) u2)
  )
)
