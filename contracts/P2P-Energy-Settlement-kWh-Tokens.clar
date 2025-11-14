(define-fungible-token kwh-token)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-registered (err u104))
(define-constant err-not-registered (err u105))
(define-constant err-trade-not-found (err u106))
(define-constant err-invalid-trade (err u107))

(define-constant err-invalid-period (err u108))

(define-map households principal {
    is-producer: bool,
    is-consumer: bool,
    kwh-generated: uint,
    kwh-consumed: uint,
    reputation: uint,
    neighbors: (list 10 principal)
})

(define-map energy-trades uint {
    seller: principal,
    buyer: principal,
    kwh-amount: uint,
    price-per-kwh: uint,
    total-price: uint,
    status: (string-ascii 10),
    created-at: uint,
    settled-at: (optional uint)
})

(define-data-var next-trade-id uint u1)
(define-data-var total-kwh-traded uint u0)

(define-read-only (get-household (user principal))
    (map-get? households user)
)

(define-read-only (get-trade (trade-id uint))
    (map-get? energy-trades trade-id)
)

(define-read-only (get-kwh-balance (user principal))
    (ft-get-balance kwh-token user)
)

(define-read-only (get-total-supply)
    (ft-get-supply kwh-token)
)

(define-read-only (get-total-traded)
    (var-get total-kwh-traded)
)

(define-public (register-household (is-producer bool) (is-consumer bool))
    (begin
        (asserts! (is-none (map-get? households tx-sender)) err-already-registered)
        (map-set households tx-sender {
            is-producer: is-producer,
            is-consumer: is-consumer,
            kwh-generated: u0,
            kwh-consumed: u0,
            reputation: u100,
            neighbors: (list)
        })
        (ok true)
    )
)

(define-public (add-neighbor (neighbor principal))
    (let (
        (household-data (unwrap! (map-get? households tx-sender) err-not-registered))
        (current-neighbors (get neighbors household-data))
    )
        (asserts! (< (len current-neighbors) u10) err-invalid-amount)
        (map-set households tx-sender (merge household-data {
            neighbors: (unwrap-panic (as-max-len? (append current-neighbors neighbor) u10))
        }))
        (ok true)
    )
)

(define-public (record-energy-generation (kwh-amount uint))
    (let (
        (household-data (unwrap! (map-get? households tx-sender) err-not-registered))
    )
        (asserts! (> kwh-amount u0) err-invalid-amount)
        (asserts! (get is-producer household-data) err-not-authorized)
        (try! (ft-mint? kwh-token kwh-amount tx-sender))
        (map-set households tx-sender (merge household-data {
            kwh-generated: (+ (get kwh-generated household-data) kwh-amount)
        }))
        (ok kwh-amount)
    )
)

(define-public (create-trade-offer (kwh-amount uint) (price-per-kwh uint))
    (let (
        (trade-id (var-get next-trade-id))
        (total-price (* kwh-amount price-per-kwh))
    )
        (asserts! (> kwh-amount u0) err-invalid-amount)
        (asserts! (> price-per-kwh u0) err-invalid-amount)
        (asserts! (>= (ft-get-balance kwh-token tx-sender) kwh-amount) err-insufficient-balance)
        (map-set energy-trades trade-id {
            seller: tx-sender,
            buyer: tx-sender,
            kwh-amount: kwh-amount,
            price-per-kwh: price-per-kwh,
            total-price: total-price,
            status: "active",
            created-at: stacks-block-height,
            settled-at: none
        })
        (var-set next-trade-id (+ trade-id u1))
        (ok trade-id)
    )
)

(define-public (accept-trade (trade-id uint))
    (let (
        (trade-data (unwrap! (map-get? energy-trades trade-id) err-trade-not-found))
        (seller (get seller trade-data))
        (kwh-amount (get kwh-amount trade-data))
        (total-price (get total-price trade-data))
    )
        (asserts! (not (is-eq tx-sender seller)) err-invalid-trade)
        (asserts! (is-eq (get status trade-data) "active") err-invalid-trade)
        (asserts! (>= (stx-get-balance tx-sender) total-price) err-insufficient-balance)
        (try! (stx-transfer? total-price tx-sender seller))
        (try! (ft-transfer? kwh-token kwh-amount seller tx-sender))
        (map-set energy-trades trade-id (merge trade-data {
            buyer: tx-sender,
            status: "completed",
            settled-at: (some stacks-block-height)
        }))
        (let (
            (seller-data (unwrap! (map-get? households seller) err-not-registered))
            (buyer-data (unwrap! (map-get? households tx-sender) err-not-registered))
        )
            (map-set households seller (merge seller-data {
                reputation: (+ (get reputation seller-data) u1)
            }))
            (map-set households tx-sender (merge buyer-data {
                kwh-consumed: (+ (get kwh-consumed buyer-data) kwh-amount),
                reputation: (+ (get reputation buyer-data) u1)
            }))
        )
        (var-set total-kwh-traded (+ (var-get total-kwh-traded) kwh-amount))
        (ok true)
    )
)

(define-public (cancel-trade (trade-id uint))
    (let (
        (trade-data (unwrap! (map-get? energy-trades trade-id) err-trade-not-found))
    )
        (asserts! (is-eq tx-sender (get seller trade-data)) err-not-authorized)
        (asserts! (is-eq (get status trade-data) "active") err-invalid-trade)
        (map-set energy-trades trade-id (merge trade-data {
            status: "cancelled"
        }))
        (ok true)
    )
)

(define-public (direct-transfer (recipient principal) (kwh-amount uint))
    (let (
        (sender-data (unwrap! (map-get? households tx-sender) err-not-registered))
        (recipient-data (unwrap! (map-get? households recipient) err-not-registered))
        (sender-neighbors (get neighbors sender-data))
    )
        (asserts! (> kwh-amount u0) err-invalid-amount)
        (asserts! (is-some (index-of sender-neighbors recipient)) err-not-authorized)
        (try! (ft-transfer? kwh-token kwh-amount tx-sender recipient))
        (map-set households recipient (merge recipient-data {
            kwh-consumed: (+ (get kwh-consumed recipient-data) kwh-amount)
        }))
        (ok true)
    )
)



(define-map hourly-demand uint { 
    hour-key: uint,
    total-kwh-requested: uint,
    trade-count: uint,
    average-price: uint
})

(define-data-var baseline-price uint u10)
(define-data-var current-demand-multiplier uint u100)
(define-data-var demand-tracking-window uint u24)

;; Add after line 54 (read-only functions)
(define-read-only (get-demand-level (hour-key uint))
    (default-to 
        { hour-key: hour-key, total-kwh-requested: u0, trade-count: u0, average-price: u10 }
        (map-get? hourly-demand hour-key)
    )
)

(define-read-only (get-suggested-price)
    (let (
        (base-price (var-get baseline-price))
        (multiplier (var-get current-demand-multiplier))
    )
        (/ (* base-price multiplier) u100)
    )
)

(define-read-only (calculate-price-for-demand (kwh-requested uint))
    (let (
        (current-hour (mod stacks-block-height u24))
        (demand-data (get-demand-level current-hour))
        (total-demand (+ (get total-kwh-requested demand-data) kwh-requested))
        (base-price (var-get baseline-price))
    )
        (if (> total-demand u1000)
            (/ (* base-price u150) u100)
            (if (> total-demand u500)
                (/ (* base-price u125) u100)
                base-price
            )
        )
    )
)

;; Add after line 95 (public functions)
(define-public (record-demand (kwh-amount uint) (price-offered uint))
    (let (
        (current-hour (mod stacks-block-height u24))
        (existing-demand (get-demand-level current-hour))
        (new-total-kwh (+ (get total-kwh-requested existing-demand) kwh-amount))
        (new-trade-count (+ (get trade-count existing-demand) u1))
        (new-avg-price (/ (+ (* (get average-price existing-demand) (get trade-count existing-demand)) price-offered) new-trade-count))
    )
        (map-set hourly-demand current-hour {
            hour-key: current-hour,
            total-kwh-requested: new-total-kwh,
            trade-count: new-trade-count,
            average-price: new-avg-price
        })
        (var-set current-demand-multiplier 
            (if (> new-total-kwh u1000) u150
                (if (> new-total-kwh u500) u125 u100)
            )
        )
        (ok true)
    )
)

(define-public (update-baseline-price (new-price uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-price u0) err-invalid-amount)
        (var-set baseline-price new-price)
        (ok true)
    )
)

(define-map scheduled-contracts uint {
    seller: principal,
    buyer: principal,
    kwh-amount: uint,
    locked-price: uint,
    delivery-block: uint,
    created-at: uint,
    status: (string-ascii 10),
    escrow-held: bool
})

(define-data-var next-contract-id uint u1)
(define-constant err-too-early (err u109))
(define-constant err-delivery-passed (err u110))
(define-constant err-contract-not-found (err u111))
(define-constant err-invalid-status (err u112))

(define-read-only (get-scheduled-contract (contract-id uint))
    (map-get? scheduled-contracts contract-id)
)

(define-read-only (can-claim-delivery (contract-id uint))
    (match (map-get? scheduled-contracts contract-id)
        contract-data 
            (and 
                (>= stacks-block-height (get delivery-block contract-data))
                (is-eq (get status contract-data) "active")
            )
        false
    )
)

(define-public (create-scheduled-contract (buyer principal) (kwh-amount uint) (price-per-kwh uint) (blocks-until-delivery uint))
    (let (
        (contract-id (var-get next-contract-id))
        (delivery-block (+ stacks-block-height blocks-until-delivery))
        (total-price (* kwh-amount price-per-kwh))
    )
        (asserts! (> kwh-amount u0) err-invalid-amount)
        (asserts! (> price-per-kwh u0) err-invalid-amount)
        (asserts! (> blocks-until-delivery u0) err-too-early)
        (asserts! (>= (ft-get-balance kwh-token tx-sender) kwh-amount) err-insufficient-balance)
        (try! (ft-transfer? kwh-token kwh-amount tx-sender (as-contract tx-sender)))
        (map-set scheduled-contracts contract-id {
            seller: tx-sender,
            buyer: buyer,
            kwh-amount: kwh-amount,
            locked-price: price-per-kwh,
            delivery-block: delivery-block,
            created-at: stacks-block-height,
            status: "active",
            escrow-held: true
        })
        (var-set next-contract-id (+ contract-id u1))
        (ok contract-id)
    )
)

(define-public (claim-scheduled-delivery (contract-id uint))
    (let (
        (contract-data (unwrap! (map-get? scheduled-contracts contract-id) err-contract-not-found))
        (seller (get seller contract-data))
        (kwh-amount (get kwh-amount contract-data))
        (total-price (* kwh-amount (get locked-price contract-data)))
    )
        (asserts! (is-eq tx-sender (get buyer contract-data)) err-not-authorized)
        (asserts! (is-eq (get status contract-data) "active") err-invalid-status)
        (asserts! (>= stacks-block-height (get delivery-block contract-data)) err-too-early)
        (asserts! (>= (stx-get-balance tx-sender) total-price) err-insufficient-balance)
        (try! (stx-transfer? total-price tx-sender seller))
        (try! (as-contract (ft-transfer? kwh-token kwh-amount tx-sender (get buyer contract-data))))
        (map-set scheduled-contracts contract-id (merge contract-data {
            status: "delivered",
            escrow-held: false
        }))
        (ok true)
    )
)

(define-public (cancel-scheduled-contract (contract-id uint))
    (let (
        (contract-data (unwrap! (map-get? scheduled-contracts contract-id) err-contract-not-found))
        (kwh-amount (get kwh-amount contract-data))
    )
        (asserts! (is-eq tx-sender (get seller contract-data)) err-not-authorized)
        (asserts! (is-eq (get status contract-data) "active") err-invalid-status)
        (asserts! (< stacks-block-height (get delivery-block contract-data)) err-delivery-passed)
        (try! (as-contract (ft-transfer? kwh-token kwh-amount tx-sender (get seller contract-data))))
        (map-set scheduled-contracts contract-id (merge contract-data {
            status: "cancelled",
            escrow-held: false
        }))
        (ok true)
    )
)