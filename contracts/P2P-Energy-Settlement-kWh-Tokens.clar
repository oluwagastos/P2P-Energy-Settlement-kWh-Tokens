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
