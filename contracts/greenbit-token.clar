;; title: Greenbit Token - Renewable Energy Credit Token
;; version: 1.0.0
;; summary: SIP-010 compliant fungible token for renewable energy credits
;; description: GBIT token backed by verified solar/wind energy contributions with DAO governance integration

;; SIP-010 Fungible Token Trait (we'll implement the interface manually)

;; Token definitions
(define-fungible-token greenbit-token)

;; Constants
(define-constant contract-owner tx-sender)
(define-constant token-name "Greenbit Token")
(define-constant token-symbol "GBIT")
(define-constant token-decimals u6)
(define-constant token-uri u"https://greenbit-dao.org/token-metadata")

;; Error constants
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-recipient (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-dao-not-set (err u105))
(define-constant err-token-paused (err u106))
(define-constant err-not-dao-contract (err u107))
(define-constant err-burn-exceeds-balance (err u108))

;; Data variables
(define-data-var token-supply uint u0)
(define-data-var dao-contract (optional principal) none)
(define-data-var contract-paused bool false)
(define-data-var total-burned uint u0)
(define-data-var mint-enabled bool true)

;; Token metadata
(define-data-var token-metadata
  {
    name: (string-ascii 32),
    symbol: (string-ascii 10),
    decimals: uint,
    description: (string-ascii 256)
  }
  {
    name: token-name,
    symbol: token-symbol,
    decimals: token-decimals,
    description: "Renewable energy credit token backed by verified solar and wind generation"
  }
)

;; Energy source tracking for tokens
(define-map token-energy-sources
  principal
  {
    solar-credits: uint,
    wind-credits: uint,
    total-credits: uint,
    last-contribution: uint
  }
)

;; Token holder registry
(define-map token-holders principal bool)
(define-data-var total-holders uint u0)

;; Contribution events tracking
(define-map contribution-events
  { member: principal, event-id: uint }
  {
    amount: uint,
    energy-type: (string-ascii 20),
    timestamp: uint,
    verification-status: bool
  }
)

(define-map member-event-count principal uint)

;; Token lock mechanism for governance
(define-map locked-tokens principal uint)
(define-data-var governance-lock-period uint u1440) ;; 144 blocks (~24 hours)

;; Public functions

;; Set DAO contract (owner only)
(define-public (set-dao-contract (dao principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set dao-contract (some dao))
    (ok true)
  )
)

;; Mint tokens (DAO contract only)
(define-public (mint (amount uint) (recipient principal) (energy-type (string-ascii 20)))
  (let
    (
      (dao (unwrap! (var-get dao-contract) err-dao-not-set))
      (current-balance (ft-get-balance greenbit-token recipient))
    )
    (asserts! (is-eq tx-sender dao) err-not-dao-contract)
    (asserts! (var-get mint-enabled) (err u109))
    (asserts! (not (var-get contract-paused)) err-token-paused)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Mint tokens
    (try! (ft-mint? greenbit-token amount recipient))
    
    ;; Update token supply
    (var-set token-supply (+ (var-get token-supply) amount))
    
    ;; Track new holder
    (if (is-eq current-balance u0)
      (begin
        (map-set token-holders recipient true)
        (var-set total-holders (+ (var-get total-holders) u1))
      )
      true
    )
    
    ;; Update energy source tracking
    (let
      (
        (current-sources (default-to { solar-credits: u0, wind-credits: u0, total-credits: u0, last-contribution: u0 }
                                    (map-get? token-energy-sources recipient)))
      )
      (map-set token-energy-sources recipient
        {
          solar-credits: (if (is-eq energy-type "solar") 
                           (+ (get solar-credits current-sources) amount) 
                           (get solar-credits current-sources)),
          wind-credits: (if (is-eq energy-type "wind") 
                          (+ (get wind-credits current-sources) amount) 
                          (get wind-credits current-sources)),
          total-credits: (+ (get total-credits current-sources) amount),
          last-contribution: stacks-block-height
        }
      )
    )
    
    ;; Record contribution event
    (let
      (
        (event-id (+ (default-to u0 (map-get? member-event-count recipient)) u1))
      )
      (map-set contribution-events
        { member: recipient, event-id: event-id }
        {
          amount: amount,
          energy-type: energy-type,
          timestamp: stacks-block-height,
          verification-status: true
        }
      )
      (map-set member-event-count recipient event-id)
    )
    
    (ok amount)
  )
)

;; Transfer tokens
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (not (var-get contract-paused)) err-token-paused)
    (asserts! (is-eq tx-sender sender) err-not-authorized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (not (is-eq sender recipient)) err-invalid-recipient)
    
    ;; Check if sender has enough unlocked tokens
    (let
      (
        (sender-balance (ft-get-balance greenbit-token sender))
        (locked-amount (default-to u0 (map-get? locked-tokens sender)))
        (available-balance (- sender-balance locked-amount))
      )
      (asserts! (>= available-balance amount) err-insufficient-balance)
      
      ;; Execute transfer
      (try! (ft-transfer? greenbit-token amount sender recipient))
      
      ;; Track new holder
      (let
        (
          (recipient-balance (ft-get-balance greenbit-token recipient))
        )
        (if (is-eq (- recipient-balance amount) u0)
          (begin
            (map-set token-holders recipient true)
            (var-set total-holders (+ (var-get total-holders) u1))
          )
          true
        )
      )
      
      ;; Remove holder if balance is zero
      (if (is-eq (ft-get-balance greenbit-token sender) u0)
        (begin
          (map-delete token-holders sender)
          (var-set total-holders (- (var-get total-holders) u1))
        )
        true
      )
      
      (ok true)
    )
  )
)

;; Burn tokens (retire credits)
(define-public (burn (amount uint) (owner principal))
  (let
    (
      (caller-balance (ft-get-balance greenbit-token tx-sender))
    )
    (asserts! (not (var-get contract-paused)) err-token-paused)
    (asserts! (is-eq tx-sender owner) err-not-authorized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= caller-balance amount) err-burn-exceeds-balance)
    
    ;; Burn tokens
    (try! (ft-burn? greenbit-token amount owner))
    
    ;; Update supply and burned tracking
    (var-set token-supply (- (var-get token-supply) amount))
    (var-set total-burned (+ (var-get total-burned) amount))
    
    ;; Remove holder if balance is zero
    (if (is-eq (ft-get-balance greenbit-token owner) u0)
      (begin
        (map-delete token-holders owner)
        (var-set total-holders (- (var-get total-holders) u1))
      )
      true
    )
    
    (ok amount)
  )
)

;; Lock tokens for governance (self-lockable)
(define-public (lock-tokens-for-governance (amount uint))
  (let
    (
      (caller tx-sender)
      (current-balance (ft-get-balance greenbit-token caller))
      (current-locked (default-to u0 (map-get? locked-tokens caller)))
    )
    (asserts! (not (var-get contract-paused)) err-token-paused)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (- current-balance current-locked) amount) err-insufficient-balance)
    
    (map-set locked-tokens caller (+ current-locked amount))
    (ok amount)
  )
)

;; Unlock tokens after governance period
(define-public (unlock-governance-tokens (amount uint))
  (let
    (
      (caller tx-sender)
      (current-locked (default-to u0 (map-get? locked-tokens caller)))
    )
    (asserts! (not (var-get contract-paused)) err-token-paused)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= current-locked amount) err-insufficient-balance)
    
    (map-set locked-tokens caller (- current-locked amount))
    (ok amount)
  )
)

;; Admin functions

;; Pause/unpause contract (owner only)
(define-public (pause-contract (paused bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused paused)
    (ok paused)
  )
)

;; Enable/disable minting (owner only)
(define-public (set-mint-enabled (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set mint-enabled enabled)
    (ok enabled)
  )
)

;; Read-only functions

;; SIP-010 standard functions
(define-read-only (get-name)
  (ok token-name)
)

(define-read-only (get-symbol)
  (ok token-symbol)
)

(define-read-only (get-decimals)
  (ok token-decimals)
)

(define-read-only (get-balance (who principal))
  (ok (ft-get-balance greenbit-token who))
)

(define-read-only (get-total-supply)
  (ok (var-get token-supply))
)

(define-read-only (get-token-uri)
  (ok (some token-uri))
)

;; Additional read-only functions

;; Get energy source breakdown for a holder
(define-read-only (get-energy-sources (holder principal))
  (map-get? token-energy-sources holder)
)

;; Get locked token amount
(define-read-only (get-locked-balance (holder principal))
  (ok (default-to u0 (map-get? locked-tokens holder)))
)

;; Get available (unlocked) balance
(define-read-only (get-available-balance (holder principal))
  (let
    (
      (total-balance (ft-get-balance greenbit-token holder))
      (locked-balance (default-to u0 (map-get? locked-tokens holder)))
    )
    (ok (- total-balance locked-balance))
  )
)

;; Get token statistics
(define-read-only (get-token-stats)
  {
    total-supply: (var-get token-supply),
    total-burned: (var-get total-burned),
    total-holders: (var-get total-holders),
    contract-paused: (var-get contract-paused),
    mint-enabled: (var-get mint-enabled)
  }
)

;; Get contribution event
(define-read-only (get-contribution-event (member principal) (event-id uint))
  (map-get? contribution-events { member: member, event-id: event-id })
)

;; Check if address is token holder
(define-read-only (is-token-holder (address principal))
  (default-to false (map-get? token-holders address))
)

;; Get DAO contract address
(define-read-only (get-dao-contract)
  (var-get dao-contract)
)
