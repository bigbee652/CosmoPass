;;CosmoPass sleek and memorable.
;; Constants
(define-constant STATION_COMMANDER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u102))
(define-constant ERR_INVALID_INPUT (err u103))
(define-constant ERR_ALREADY_CLAIMED (err u104))
(define-constant ERR_INVALID_PRINCIPAL (err u105))
(define-constant ERR_INSUFFICIENT_FUNDS (err u106))

;; Data Variables
(define-data-var last-pass-id uint u0)
(define-data-var quantum-relay principal tx-sender)

;; Data Maps
(define-map access-passes
  uint
  {
    astronaut: principal,
    clearance-level: uint,
    expiration-cycle: uint
  }
)

(define-map clearance-levels
  uint
  {
    designation: (string-ascii 50),
    access-cost: uint,
    cycle-duration: uint
  }
)

(define-map interstellar-claims
  {galaxy: (string-ascii 20), vessel-id: (string-ascii 66)}
  bool
)

;; NFT Definition
(define-non-fungible-token station-pass uint)

;; Private Functions
(define-private (is-station-commander)
  (is-eq tx-sender STATION_COMMANDER)
)

(define-private (validate-clearance-setup (designation (string-ascii 50)) (access-cost uint) (cycle-duration uint))
  (and (> (len designation) u0) (< (len designation) u51) (> access-cost u0) (> cycle-duration u0))
)

(define-private (validate-clearance-request (clearance-level uint))
  (is-some (map-get? clearance-levels clearance-level))
)

(define-private (is-valid-astronaut (astronaut principal))
  (not (is-eq astronaut (as-contract tx-sender)))
)

(define-private (issue-access-pass (astronaut principal) (clearance-level uint) (expiration-cycle uint))
  (let
    ((pass-id (+ (var-get last-pass-id) u1)))
    (try! (nft-mint? station-pass pass-id astronaut))
    (map-set access-passes pass-id
      {astronaut: astronaut, clearance-level: clearance-level, expiration-cycle: expiration-cycle})
    (var-set last-pass-id pass-id)
    (ok pass-id)
  )
)

;; Public Functions
(define-public (establish-clearance-level (designation (string-ascii 50)) (access-cost uint) (cycle-duration uint))
  (let
    ((level-id (+ (var-get last-pass-id) u1)))
    (asserts! (is-station-commander) ERR_NOT_AUTHORIZED)
    (asserts! (validate-clearance-setup designation access-cost cycle-duration) ERR_INVALID_INPUT)
    (map-set clearance-levels level-id {designation: designation, access-cost: access-cost, cycle-duration: cycle-duration})
    (var-set last-pass-id level-id)
    (ok level-id)
  )
)

(define-public (request-station-access (clearance-level uint))
  (let
    (
      (level-data (unwrap! (map-get? clearance-levels clearance-level) ERR_NOT_FOUND))
      (expiration-cycle (+ stacks-block-height (get cycle-duration level-data)))
    )
    (asserts! (validate-clearance-request clearance-level) ERR_INVALID_INPUT)
    (try! (stx-transfer? (get access-cost level-data) tx-sender (as-contract tx-sender)))
    (issue-access-pass tx-sender clearance-level expiration-cycle)
  )
)

(define-public (activate-quantum-relay-access (clearance-level uint) (galaxy (string-ascii 20)) (vessel-id (string-ascii 66)))
  (let
    (
      (level-data (unwrap! (map-get? clearance-levels clearance-level) ERR_NOT_FOUND))
      (expiration-cycle (+ stacks-block-height (get cycle-duration level-data)))
      (claim-key {galaxy: galaxy, vessel-id: vessel-id})
    )
    (asserts! (is-eq tx-sender (var-get quantum-relay)) ERR_NOT_AUTHORIZED)
    (asserts! (validate-clearance-request clearance-level) ERR_INVALID_INPUT)
    (asserts! (is-none (map-get? interstellar-claims claim-key)) ERR_ALREADY_CLAIMED)
    (map-set interstellar-claims claim-key true)
    (issue-access-pass tx-sender clearance-level expiration-cycle)
  )
)

(define-public (configure-quantum-relay (new-relay principal))
  (begin
    (asserts! (is-station-commander) ERR_NOT_AUTHORIZED)
    (asserts! (is-valid-astronaut new-relay) ERR_INVALID_PRINCIPAL)
    (ok (var-set quantum-relay new-relay))
  )
)

(define-public (transfer-pass (pass-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) ERR_NOT_AUTHORIZED)
    (asserts! (is-some (nft-get-owner? station-pass pass-id)) ERR_NOT_FOUND)
    (asserts! (is-valid-astronaut recipient) ERR_INVALID_PRINCIPAL)
    (try! (nft-transfer? station-pass pass-id sender recipient))
    (let ((pass-data (unwrap! (map-get? access-passes pass-id) ERR_NOT_FOUND)))
      (ok (map-set access-passes pass-id 
        (merge pass-data {astronaut: recipient})))
    )
  )
)

;; New function for granting access passes
(define-public (grant-station-access (clearance-level uint) (recipient principal))
  (let
    (
      (level-data (unwrap! (map-get? clearance-levels clearance-level) ERR_NOT_FOUND))
      (expiration-cycle (+ stacks-block-height (get cycle-duration level-data)))
    )
    (asserts! (validate-clearance-request clearance-level) ERR_INVALID_INPUT)
    (asserts! (is-valid-astronaut recipient) ERR_INVALID_PRINCIPAL)
    (asserts! (>= (stx-get-balance tx-sender) (get access-cost level-data)) ERR_INSUFFICIENT_FUNDS)
    (try! (stx-transfer? (get access-cost level-data) tx-sender (as-contract tx-sender)))
    (issue-access-pass recipient clearance-level expiration-cycle)
  )
)

;; Read-only Functions
(define-read-only (get-pass-details (pass-id uint))
  (map-get? access-passes pass-id)
)

(define-read-only (get-clearance-info (clearance-level uint))
  (map-get? clearance-levels clearance-level)
)

(define-read-only (is-interstellar-vessel-claimed (galaxy (string-ascii 20)) (vessel-id (string-ascii 66)))
  (default-to false (map-get? interstellar-claims {galaxy: galaxy, vessel-id: vessel-id}))
)

(define-read-only (get-pass-holder (pass-id uint))
  (ok (nft-get-owner? station-pass pass-id))
)

(define-read-only (get-current-pass-id)
  (ok (var-get last-pass-id))
)

(define-read-only (get-pass-certificate (pass-id uint))
  (ok (some u"https://example.com/station-pass"))
)