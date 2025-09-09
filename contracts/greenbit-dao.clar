;; title: Greenbit DAO - Renewable Energy Credit Governance
;; version: 1.0.0
;; summary: DAO governance for tokenized solar/wind energy contributions
;; description: Manages member registry, proposals, voting, credit issuance, and marketplace for renewable energy credits

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-proposal-not-found (err u102))
(define-constant err-voting-ended (err u103))
(define-constant err-already-voted (err u104))
(define-constant err-insufficient-quorum (err u105))
(define-constant err-invalid-energy-type (err u106))
(define-constant err-listing-not-found (err u107))
(define-constant err-insufficient-credits (err u108))
(define-constant err-self-purchase (err u109))
(define-constant err-already-member (err u110))

;; Energy type constants
(define-constant energy-solar "solar")
(define-constant energy-wind "wind")
(define-constant energy-hybrid "hybrid")

;; Voting constants
(define-constant voting-period u1440) ;; 144 blocks (~24 hours)
(define-constant quorum-percentage u30) ;; 30% of members required

;; Data variables
(define-data-var total-members uint u0)
(define-data-var proposal-nonce uint u0)
(define-data-var listing-nonce uint u0)
(define-data-var dao-treasury uint u0)

;; Member registry
(define-map members
  principal
  {
    energy-type: (string-ascii 20),
    capacity-kw: uint,
    location: (string-ascii 100),
    verified: bool,
    join-date: uint,
    total-contributions: uint,
    credits-earned: uint
  }
)

;; Energy contributions tracking
(define-map energy-contributions
  { member: principal, contribution-id: uint }
  {
    energy-kwh: uint,
    timestamp: uint,
    energy-type: (string-ascii 20),
    verification-hash: (string-ascii 64),
    credits-issued: uint,
    verified: bool
  }
)

(define-map member-contribution-count principal uint)

;; Governance proposals
(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposal-type: (string-ascii 20),
    target: (optional principal),
    amount: uint,
    start-block: uint,
    end-block: uint,
    yes-votes: uint,
    no-votes: uint,
    total-voters: uint,
    executed: bool
  }
)

;; Voting records
(define-map votes { proposal-id: uint, voter: principal } bool)
(define-map voter-weights principal uint)

;; Credit marketplace
(define-map credit-listings
  uint
  {
    seller: principal,
    credit-amount: uint,
    price-per-credit: uint,
    energy-type: (string-ascii 20),
    vintage: uint,
    active: bool
  }
)

;; Public functions

;; Member registration
(define-public (register-member
  (energy-type (string-ascii 20))
  (capacity-kw uint)
  (location (string-ascii 100))
)
  (let
    (
      (caller tx-sender)
      (is-valid-type (or (is-eq energy-type energy-solar) (or (is-eq energy-type energy-wind) (is-eq energy-type energy-hybrid))))
    )
    (asserts! is-valid-type err-invalid-energy-type)
    (asserts! (is-none (map-get? members caller)) err-already-member)
    (asserts! (> capacity-kw u0) (err u111))
    
    (map-set members caller
      {
        energy-type: energy-type,
        capacity-kw: capacity-kw,
        location: location,
        verified: false,
        join-date: stacks-block-height,
        total-contributions: u0,
        credits-earned: u0
      }
    )
    
    (var-set total-members (+ (var-get total-members) u1))
    (map-set member-contribution-count caller u0)
    (ok true)
  )
)

;; Verify member (owner only)
(define-public (verify-member (member principal))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-member))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set members member
      (merge member-data { verified: true })
    )
    (ok true)
  )
)

;; Submit energy contribution
(define-public (submit-contribution
  (energy-kwh uint)
  (energy-type (string-ascii 20))
  (verification-hash (string-ascii 64))
)
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) err-not-member))
      (contribution-id (+ (default-to u0 (map-get? member-contribution-count caller)) u1))
      (credits-to-issue (calculate-credits energy-kwh energy-type))
    )
    (asserts! (get verified member-data) (err u112))
    (asserts! (> energy-kwh u0) (err u113))
    
    ;; Record contribution
    (map-set energy-contributions
      { member: caller, contribution-id: contribution-id }
      {
        energy-kwh: energy-kwh,
        timestamp: stacks-block-height,
        energy-type: energy-type,
        verification-hash: verification-hash,
        credits-issued: credits-to-issue,
        verified: false
      }
    )
    
    (map-set member-contribution-count caller contribution-id)
    (ok contribution-id)
  )
)

;; Create governance proposal
(define-public (create-proposal
  (title (string-ascii 100))
  (description (string-ascii 500))
  (proposal-type (string-ascii 20))
  (target (optional principal))
  (amount uint)
)
  (let
    (
      (caller tx-sender)
      (proposal-id (+ (var-get proposal-nonce) u1))
      (member-data (unwrap! (map-get? members caller) err-not-member))
    )
    (asserts! (get verified member-data) (err u114))
    
    (map-set proposals proposal-id
      {
        proposer: caller,
        title: title,
        description: description,
        proposal-type: proposal-type,
        target: target,
        amount: amount,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height voting-period),
        yes-votes: u0,
        no-votes: u0,
        total-voters: u0,
        executed: false
      }
    )
    
    (var-set proposal-nonce proposal-id)
    (ok proposal-id)
  )
)

;; Vote on proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-yes bool))
  (let
    (
      (caller tx-sender)
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (member-data (unwrap! (map-get? members caller) err-not-member))
      (vote-weight (+ (get credits-earned member-data) u1))
    )
    (asserts! (get verified member-data) (err u115))
    (asserts! (< stacks-block-height (get end-block proposal)) err-voting-ended)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: caller })) err-already-voted)
    
    ;; Record vote
    (map-set votes { proposal-id: proposal-id, voter: caller } vote-yes)
    (map-set voter-weights caller vote-weight)
    
    ;; Update proposal vote counts
    (map-set proposals proposal-id
      (merge proposal
        {
          yes-votes: (if vote-yes (+ (get yes-votes proposal) vote-weight) (get yes-votes proposal)),
          no-votes: (if vote-yes (get no-votes proposal) (+ (get no-votes proposal) vote-weight)),
          total-voters: (+ (get total-voters proposal) u1)
        }
      )
    )
    
    (ok true)
  )
)

;; List credits for sale
(define-public (list-credits
  (credit-amount uint)
  (price-per-credit uint)
  (energy-type (string-ascii 20))
)
  (let
    (
      (caller tx-sender)
      (listing-id (+ (var-get listing-nonce) u1))
      (member-data (unwrap! (map-get? members caller) err-not-member))
    )
    (asserts! (get verified member-data) (err u116))
    (asserts! (>= (get credits-earned member-data) credit-amount) err-insufficient-credits)
    (asserts! (> price-per-credit u0) (err u117))
    
    (map-set credit-listings listing-id
      {
        seller: caller,
        credit-amount: credit-amount,
        price-per-credit: price-per-credit,
        energy-type: energy-type,
        vintage: stacks-block-height,
        active: true
      }
    )
    
    (var-set listing-nonce listing-id)
    (ok listing-id)
  )
)

;; Purchase credits from marketplace
(define-public (purchase-credits (listing-id uint) (credit-amount uint))
  (let
    (
      (caller tx-sender)
      (listing (unwrap! (map-get? credit-listings listing-id) err-listing-not-found))
      (seller (get seller listing))
      (total-cost (* credit-amount (get price-per-credit listing)))
    )
    (asserts! (get active listing) (err u118))
    (asserts! (not (is-eq caller seller)) err-self-purchase)
    (asserts! (<= credit-amount (get credit-amount listing)) err-insufficient-credits)
    
    ;; Update listing
    (if (is-eq credit-amount (get credit-amount listing))
      (map-set credit-listings listing-id (merge listing { active: false }))
      (map-set credit-listings listing-id 
        (merge listing { credit-amount: (- (get credit-amount listing) credit-amount) })
      )
    )
    
    (ok { credits-purchased: credit-amount, total-cost: total-cost })
  )
)

;; Read-only functions

;; Get member information
(define-read-only (get-member-info (member principal))
  (map-get? members member)
)

;; Get proposal information
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get contribution information
(define-read-only (get-contribution (member principal) (contribution-id uint))
  (map-get? energy-contributions { member: member, contribution-id: contribution-id })
)

;; Get listing information
(define-read-only (get-listing (listing-id uint))
  (map-get? credit-listings listing-id)
)

;; Check if user voted on proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get DAO statistics
(define-read-only (get-dao-stats)
  {
    total-members: (var-get total-members),
    total-proposals: (var-get proposal-nonce),
    active-listings: (var-get listing-nonce),
    treasury-balance: (var-get dao-treasury)
  }
)

;; Private functions

;; Calculate credits based on energy generated
(define-private (calculate-credits (energy-kwh uint) (energy-type (string-ascii 20)))
  (let
    (
      (base-credits energy-kwh)
      (multiplier (if (is-eq energy-type energy-wind) u110 u100)) ;; 1.1x for wind, 1.0x for solar
    )
    (/ (* base-credits multiplier) u100)
  )
)

;; Check if proposal has quorum
(define-private (has-quorum (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) false))
      (required-votes (/ (* (var-get total-members) quorum-percentage) u100))
    )
    (>= (get total-voters proposal) required-votes)
  )
)
