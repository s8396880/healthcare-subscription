;; Healthcare Subscription Smart Contract
;; Tokenized community healthcare subscription system for prepaid clinic services

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-SUBSCRIBED (err u101))
(define-constant ERR-NO-SUBSCRIPTION (err u102))
(define-constant ERR-SUBSCRIPTION-EXPIRED (err u103))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u104))
(define-constant ERR-INVALID-TIER (err u105))
(define-constant ERR-SERVICE-LIMIT-REACHED (err u106))
(define-constant ERR-PROVIDER-NOT-FOUND (err u107))
(define-constant ERR-PROVIDER-NOT-VERIFIED (err u108))
(define-constant ERR-ALREADY-REGISTERED (err u109))
(define-constant ERR-INVALID-AMOUNT (err u110))
(define-constant ERR-NO-REVENUE (err u111))
(define-constant ERR-CONTRACT-PAUSED (err u112))
(define-constant ERR-TRANSFER-FAILED (err u113))

;; Subscription tier identifiers
(define-constant TIER-BASIC u1)
(define-constant TIER-STANDARD u2)
(define-constant TIER-PREMIUM u3)
(define-constant TIER-FAMILY u4)

;; Subscription duration (blocks representing ~30 days)
(define-constant SUBSCRIPTION-DURATION u4320)

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var total-subscribers uint u0)
(define-data-var total-providers uint u0)
(define-data-var total-revenue uint u0)
(define-data-var service-claim-nonce uint u0)
(define-data-var platform-fee-percentage uint u5)

;; Data Maps

;; Member subscriptions tracking
(define-map subscriptions
  principal
  {
    tier-level: uint,
    start-block: uint,
    expiry-block: uint,
    services-used: uint,
    total-paid: uint,
    is-active: bool
  }
)

;; Subscription tier definitions
(define-map service-tiers
  uint
  {
    name: (string-ascii 20),
    price: uint,
    service-limit: uint,
    duration-blocks: uint,
    is-active: bool
  }
)

;; Registered clinic providers
(define-map clinic-providers
  principal
  {
    name: (string-ascii 50),
    registration-block: uint,
    is-verified: bool,
    service-price: uint,
    total-services: uint,
    revenue-earned: uint,
    rating-sum: uint,
    rating-count: uint
  }
)

;; Service redemption claims
(define-map service-claims
  uint
  {
    member: principal,
    provider: principal,
    service-cost: uint,
    claim-block: uint,
    tier-level: uint
  }
)

;; Provider revenue balances
(define-map provider-balances
  principal
  uint
)

;; Initialize default subscription tiers
(map-set service-tiers TIER-BASIC {
  name: "Basic Plan",
  price: u50000000,
  service-limit: u3,
  duration-blocks: SUBSCRIPTION-DURATION,
  is-active: true
})

(map-set service-tiers TIER-STANDARD {
  name: "Standard Plan",
  price: u100000000,
  service-limit: u8,
  duration-blocks: SUBSCRIPTION-DURATION,
  is-active: true
})

(map-set service-tiers TIER-PREMIUM {
  name: "Premium Plan",
  price: u200000000,
  service-limit: u20,
  duration-blocks: SUBSCRIPTION-DURATION,
  is-active: true
})

(map-set service-tiers TIER-FAMILY {
  name: "Family Plan",
  price: u300000000,
  service-limit: u50,
  duration-blocks: SUBSCRIPTION-DURATION,
  is-active: true
})

;; Read-only functions

(define-read-only (get-subscription (member principal))
  (map-get? subscriptions member)
)

(define-read-only (get-service-tier (tier-id uint))
  (map-get? service-tiers tier-id)
)

(define-read-only (get-clinic-provider (provider principal))
  (map-get? clinic-providers provider)
)

(define-read-only (get-service-claim (claim-id uint))
  (map-get? service-claims claim-id)
)

(define-read-only (get-provider-balance (provider principal))
  (default-to u0 (map-get? provider-balances provider))
)

(define-read-only (is-subscription-active (member principal))
  (match (map-get? subscriptions member)
    subscription (and 
      (get is-active subscription)
      (>= (get expiry-block subscription) stacks-block-height)
    )
    false
  )
)

(define-read-only (get-remaining-services (member principal))
  (match (map-get? subscriptions member)
    subscription
      (match (map-get? service-tiers (get tier-level subscription))
        tier (- (get service-limit tier) (get services-used subscription))
        u0
      )
    u0
  )
)

(define-read-only (get-contract-stats)
  {
    total-subscribers: (var-get total-subscribers),
    total-providers: (var-get total-providers),
    total-revenue: (var-get total-revenue),
    contract-paused: (var-get contract-paused)
  }
)

(define-read-only (get-provider-rating (provider principal))
  (match (map-get? clinic-providers provider)
    clinic
      (if (> (get rating-count clinic) u0)
        (some (/ (get rating-sum clinic) (get rating-count clinic)))
        none
      )
    none
  )
)

;; Public functions

;; Member subscribes to a healthcare plan
(define-public (subscribe (tier-id uint))
  (let
    (
      (member tx-sender)
      (tier-info (unwrap! (map-get? service-tiers tier-id) ERR-INVALID-TIER))
      (tier-price (get price tier-info))
      (current-block stacks-block-height)
      (expiry (+ current-block (get duration-blocks tier-info)))
    )
    ;; Check if contract is paused
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    
    ;; Check if tier is active
    (asserts! (get is-active tier-info) ERR-INVALID-TIER)
    
    ;; Transfer subscription payment
    (unwrap! (stx-transfer? tier-price member (as-contract tx-sender)) ERR-TRANSFER-FAILED)
    
    ;; Update or create subscription
    (match (map-get? subscriptions member)
      existing-sub
        ;; Renew existing subscription
        (map-set subscriptions member {
          tier-level: tier-id,
          start-block: current-block,
          expiry-block: expiry,
          services-used: u0,
          total-paid: (+ (get total-paid existing-sub) tier-price),
          is-active: true
        })
      ;; Create new subscription
      (begin
        (map-set subscriptions member {
          tier-level: tier-id,
          start-block: current-block,
          expiry-block: expiry,
          services-used: u0,
          total-paid: tier-price,
          is-active: true
        })
        (var-set total-subscribers (+ (var-get total-subscribers) u1))
      )
    )
    
    ;; Update total revenue
    (var-set total-revenue (+ (var-get total-revenue) tier-price))
    
    (ok true)
  )
)

;; Member redeems a healthcare service
(define-public (redeem-service (service-cost uint) (provider principal))
  (let
    (
      (member tx-sender)
      (subscription (unwrap! (map-get? subscriptions member) ERR-NO-SUBSCRIPTION))
      (tier-info (unwrap! (map-get? service-tiers (get tier-level subscription)) ERR-INVALID-TIER))
      (provider-info (unwrap! (map-get? clinic-providers provider) ERR-PROVIDER-NOT-FOUND))
      (claim-id (var-get service-claim-nonce))
    )
    ;; Check if contract is paused
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    
    ;; Verify subscription is active
    (asserts! (get is-active subscription) ERR-NO-SUBSCRIPTION)
    (asserts! (>= (get expiry-block subscription) stacks-block-height) ERR-SUBSCRIPTION-EXPIRED)
    
    ;; Verify provider is verified
    (asserts! (get is-verified provider-info) ERR-PROVIDER-NOT-VERIFIED)
    
    ;; Check service limit
    (asserts! (< (get services-used subscription) (get service-limit tier-info)) ERR-SERVICE-LIMIT-REACHED)
    
    ;; Verify service cost
    (asserts! (> service-cost u0) ERR-INVALID-AMOUNT)
    
    ;; Update subscription service usage
    (map-set subscriptions member
      (merge subscription { services-used: (+ (get services-used subscription) u1) })
    )
    
    ;; Record service claim
    (map-set service-claims claim-id {
      member: member,
      provider: provider,
      service-cost: service-cost,
      claim-block: stacks-block-height,
      tier-level: (get tier-level subscription)
    })
    
    ;; Update provider stats and balance
    (map-set clinic-providers provider
      (merge provider-info {
        total-services: (+ (get total-services provider-info) u1),
        revenue-earned: (+ (get revenue-earned provider-info) service-cost)
      })
    )
    
    (map-set provider-balances provider
      (+ (get-provider-balance provider) service-cost)
    )
    
    ;; Increment claim nonce
    (var-set service-claim-nonce (+ claim-id u1))
    
    (ok claim-id)
  )
)

;; Register as a clinic provider
(define-public (register-clinic (service-price uint) (name (string-ascii 50)))
  (let
    (
      (provider tx-sender)
    )
    ;; Check if contract is paused
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    
    ;; Check if already registered
    (asserts! (is-none (map-get? clinic-providers provider)) ERR-ALREADY-REGISTERED)
    
    ;; Validate service price
    (asserts! (> service-price u0) ERR-INVALID-AMOUNT)
    
    ;; Register provider
    (map-set clinic-providers provider {
      name: name,
      registration-block: stacks-block-height,
      is-verified: false,
      service-price: service-price,
      total-services: u0,
      revenue-earned: u0,
      rating-sum: u0,
      rating-count: u0
    })
    
    (var-set total-providers (+ (var-get total-providers) u1))
    
    (ok true)
  )
)

;; Provider withdraws earned revenue
(define-public (withdraw-provider-revenue)
  (let
    (
      (provider tx-sender)
      (balance (get-provider-balance provider))
      (platform-fee (/ (* balance (var-get platform-fee-percentage)) u100))
      (provider-amount (- balance platform-fee))
    )
    ;; Check provider exists
    (asserts! (is-some (map-get? clinic-providers provider)) ERR-PROVIDER-NOT-FOUND)
    
    ;; Check balance
    (asserts! (> balance u0) ERR-NO-REVENUE)
    
    ;; Reset provider balance
    (map-set provider-balances provider u0)
    
    ;; Transfer funds
    (unwrap! (as-contract (stx-transfer? provider-amount tx-sender provider)) ERR-TRANSFER-FAILED)
    
    (ok provider-amount)
  )
)

;; Member cancels subscription
(define-public (cancel-subscription)
  (let
    (
      (member tx-sender)
      (subscription (unwrap! (map-get? subscriptions member) ERR-NO-SUBSCRIPTION))
    )
    ;; Update subscription status
    (map-set subscriptions member
      (merge subscription { is-active: false })
    )
    
    (ok true)
  )
)

;; Rate a healthcare provider
(define-public (rate-provider (provider principal) (rating uint))
  (let
    (
      (member tx-sender)
      (provider-info (unwrap! (map-get? clinic-providers provider) ERR-PROVIDER-NOT-FOUND))
    )
    ;; Verify member has active subscription
    (asserts! (is-subscription-active member) ERR-NO-SUBSCRIPTION)
    
    ;; Validate rating (1-5)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-AMOUNT)
    
    ;; Update provider rating
    (map-set clinic-providers provider
      (merge provider-info {
        rating-sum: (+ (get rating-sum provider-info) rating),
        rating-count: (+ (get rating-count provider-info) u1)
      })
    )
    
    (ok true)
  )
)

;; Admin functions

;; Verify a clinic provider
(define-public (verify-provider (provider principal))
  (let
    (
      (provider-info (unwrap! (map-get? clinic-providers provider) ERR-PROVIDER-NOT-FOUND))
    )
    ;; Only contract owner can verify
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    ;; Update verification status
    (map-set clinic-providers provider
      (merge provider-info { is-verified: true })
    )
    
    (ok true)
  )
)

;; Update service tier
(define-public (update-service-tier (tier-id uint) (price uint) (service-limit uint) (is-active bool))
  (let
    (
      (existing-tier (unwrap! (map-get? service-tiers tier-id) ERR-INVALID-TIER))
    )
    ;; Only contract owner can update
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    ;; Update tier
    (map-set service-tiers tier-id {
      name: (get name existing-tier),
      price: price,
      service-limit: service-limit,
      duration-blocks: SUBSCRIPTION-DURATION,
      is-active: is-active
    })
    
    (ok true)
  )
)

;; Pause or unpause contract
(define-public (set-contract-pause (paused bool))
  (begin
    ;; Only contract owner can pause
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    (var-set contract-paused paused)
    
    (ok true)
  )
)

;; Update platform fee percentage
(define-public (set-platform-fee (fee-percentage uint))
  (begin
    ;; Only contract owner can update
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    ;; Validate fee (max 20%)
    (asserts! (<= fee-percentage u20) ERR-INVALID-AMOUNT)
    
    (var-set platform-fee-percentage fee-percentage)
    
    (ok true)
  )
)

;; Withdraw platform fees
(define-public (withdraw-platform-fees (amount uint))
  (begin
    ;; Only contract owner can withdraw
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    ;; Transfer funds
    (unwrap! (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER)) ERR-TRANSFER-FAILED)
    
    (ok true)
  )
)

