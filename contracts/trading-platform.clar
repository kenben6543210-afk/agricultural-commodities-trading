;; Agricultural Commodities Trading Platform

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))

(define-map commodity-contracts
    uint
    {
        trader: principal,
        commodity-type: (string-ascii 50),
        quantity: uint,
        price-per-unit: uint,
        delivery-location: (string-ascii 100),
        contract-status: (string-ascii 20),
        settlement-complete: bool,
        created-at: uint
    }
)

(define-map market-analysis
    uint
    {
        commodity-type: (string-ascii 50),
        market-price: uint,
        trend-direction: (string-ascii 10),
        volume-traded: uint,
        analysis-timestamp: uint
    }
)

(define-map logistics-coordination
    {contract-id: uint}
    {
        carrier: (string-ascii 100),
        shipment-status: (string-ascii 20),
        estimated-delivery: uint,
        actual-delivery: uint
    }
)

(define-map traders principal bool)
(define-data-var contract-counter uint u0)
(define-data-var analysis-counter uint u0)

(define-read-only (get-commodity-contract (contract-id uint))
    (ok (map-get? commodity-contracts contract-id))
)

(define-read-only (get-market-analysis (analysis-id uint))
    (ok (map-get? market-analysis analysis-id))
)

(define-read-only (get-logistics (contract-id uint))
    (ok (map-get? logistics-coordination {contract-id: contract-id}))
)

(define-public (register-trader (trader principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set traders trader true))
    )
)

(define-public (create-commodity-contract
    (commodity-type (string-ascii 50))
    (quantity uint)
    (price-per-unit uint)
    (delivery-location (string-ascii 100)))
    (let
        (
            (contract-id (+ (var-get contract-counter) u1))
        )
        (asserts! (default-to false (map-get? traders tx-sender)) err-unauthorized)
        (map-set commodity-contracts contract-id {
            trader: tx-sender,
            commodity-type: commodity-type,
            quantity: quantity,
            price-per-unit: price-per-unit,
            delivery-location: delivery-location,
            contract-status: "pending",
            settlement-complete: false,
            created-at: stacks-block-height
        })
        (var-set contract-counter contract-id)
        (ok contract-id)
    )
)

(define-public (execute-contract (contract-id uint))
    (let
        (
            (contract (unwrap! (map-get? commodity-contracts contract-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get trader contract)) err-unauthorized)
        (asserts! (is-eq (get contract-status contract) "pending") err-invalid-status)
        (ok (map-set commodity-contracts contract-id (merge contract {contract-status: "executed"})))
    )
)

(define-public (publish-market-analysis
    (commodity-type (string-ascii 50))
    (market-price uint)
    (trend-direction (string-ascii 10))
    (volume-traded uint))
    (let
        (
            (analysis-id (+ (var-get analysis-counter) u1))
        )
        (asserts! (default-to false (map-get? traders tx-sender)) err-unauthorized)
        (map-set market-analysis analysis-id {
            commodity-type: commodity-type,
            market-price: market-price,
            trend-direction: trend-direction,
            volume-traded: volume-traded,
            analysis-timestamp: stacks-block-height
        })
        (var-set analysis-counter analysis-id)
        (ok analysis-id)
    )
)

(define-public (coordinate-logistics
    (contract-id uint)
    (carrier (string-ascii 100))
    (estimated-delivery uint))
    (let
        (
            (contract (unwrap! (map-get? commodity-contracts contract-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get trader contract)) err-unauthorized)
        (asserts! (is-eq (get contract-status contract) "executed") err-invalid-status)
        (map-set logistics-coordination {contract-id: contract-id} {
            carrier: carrier,
            shipment-status: "in-transit",
            estimated-delivery: estimated-delivery,
            actual-delivery: u0
        })
        (ok true)
    )
)

(define-public (complete-settlement (contract-id uint))
    (let
        (
            (contract (unwrap! (map-get? commodity-contracts contract-id) err-not-found))
            (logistics (unwrap! (map-get? logistics-coordination {contract-id: contract-id}) err-not-found))
        )
        (asserts! (is-eq tx-sender (get trader contract)) err-unauthorized)
        (asserts! (is-eq (get shipment-status logistics) "delivered") err-invalid-status)
        (ok (map-set commodity-contracts contract-id (merge contract {settlement-complete: true})))
    )
)

(define-public (update-shipment-status (contract-id uint) (new-status (string-ascii 20)))
    (let
        (
            (contract (unwrap! (map-get? commodity-contracts contract-id) err-not-found))
            (logistics (unwrap! (map-get? logistics-coordination {contract-id: contract-id}) err-not-found))
        )
        (asserts! (is-eq tx-sender (get trader contract)) err-unauthorized)
        (ok (map-set logistics-coordination {contract-id: contract-id} (merge logistics {shipment-status: new-status})))
    )
)

