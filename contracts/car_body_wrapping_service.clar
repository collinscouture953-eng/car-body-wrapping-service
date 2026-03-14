;; title: car_body_wrapping_service
;; version: 1.0.0
;; summary: Smart contract for Car Body Wrapping Service

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED u100)
(define-constant ERR-NOT-FOUND u101)
(define-constant ERR-INVALID-PRICE u102)
(define-constant ERR-ALREADY-EXISTS u103)
(define-constant ERR-INVALID-STATUS u104)

(define-data-var total-orders uint u0)
(define-data-var service-fee uint u500)

(define-map services
  { service-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 100),
    price: uint,
    duration-days: uint,
    active: bool
  }
)

(define-map orders
  { order-id: uint }
  {
    customer: principal,
    service-id: uint,
    vehicle-details: (string-ascii 80),
    status: (string-ascii 20),
    total-amount: uint,
    created-at: uint,
    completed-at: uint
  }
)

(define-map customer-history
  { customer: principal }
  { order-count: uint, total-spent: uint }
)

(define-public (create-service (service-id uint) (name (string-ascii 50)) (description (string-ascii 100)) (price uint) (duration uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (asserts! (> price u0) (err ERR-INVALID-PRICE))
    (asserts! (is-none (map-get? services { service-id: service-id })) (err ERR-ALREADY-EXISTS))
    (map-set services
      { service-id: service-id }
      { name: name, description: description, price: price, duration-days: duration, active: true }
    )
    (ok true)
  )
)

(define-public (place-order (service-id uint) (vehicle-details (string-ascii 80)))
  (let ((service (map-get? services { service-id: service-id })) (order-id (+ (var-get total-orders) u1)))
    (match service
      service-data
      (begin
        (asserts! (get active service-data) (err ERR-INVALID-STATUS))
        (let ((total (+ (get price service-data) (var-get service-fee))))
          (map-set orders
            { order-id: order-id }
            {
              customer: tx-sender,
              service-id: service-id,
              vehicle-details: vehicle-details,
              status: "pending",
              total-amount: total,
              created-at: burn-block-height,
              completed-at: u0
            }
          )
          (var-set total-orders order-id)
          (ok order-id)
        )
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (complete-order (order-id uint))
  (let ((order (map-get? orders { order-id: order-id })))
    (match order
      order-data
      (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
        (asserts! (is-eq (get status order-data) "pending") (err ERR-INVALID-STATUS))
        (map-set orders
          { order-id: order-id }
          (merge order-data { status: "completed", completed-at: burn-block-height })
        )
        (ok true)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (cancel-order (order-id uint))
  (let ((order (map-get? orders { order-id: order-id })))
    (match order
      order-data
      (begin
        (asserts! (is-eq tx-sender (get customer order-data)) (err ERR-UNAUTHORIZED))
        (asserts! (is-eq (get status order-data) "pending") (err ERR-INVALID-STATUS))
        (map-set orders
          { order-id: order-id }
          (merge order-data { status: "cancelled" })
        )
        (ok true)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (set-service-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) (err ERR-UNAUTHORIZED))
    (var-set service-fee new-fee)
    (ok true)
  )
)

(define-read-only (get-service (service-id uint))
  (map-get? services { service-id: service-id })
)

(define-read-only (get-order (order-id uint))
  (map-get? orders { order-id: order-id })
)

(define-read-only (get-customer-stats (customer principal))
  (map-get? customer-history { customer: customer })
)
