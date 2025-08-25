;; Efficiency Recommendations Contract
;; Manages improvement recommendations and implementations

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-RECOMMENDATION-NOT-FOUND (err u201))
(define-constant ERR-INVALID-STATUS (err u202))
(define-constant ERR-INVALID-DATA (err u203))

;; Status Constants
(define-constant STATUS-PENDING u1)
(define-constant STATUS-APPROVED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-IMPLEMENTED u4)

;; Data Variables
(define-data-var next-recommendation-id uint u1)
(define-data-var next-implementation-id uint u1)

;; Data Maps
(define-map recommendations uint {
  facility-id: uint,
  title: (string-ascii 100),
  description: (string-ascii 500),
  estimated-cost: uint,
  projected-annual-savings: uint,
  status: uint,
  submitted-by: principal,
  reviewed-by: (optional principal),
  created-at: (string-ascii 20)
})

(define-map implementations uint {
  recommendation-id: uint,
  actual-cost: uint,
  implementation-date: (string-ascii 20),
  actual-annual-savings: uint,
  notes: (string-ascii 500),
  implemented-by: principal,
  created-at: (string-ascii 20)
})

(define-map recommendation-implementations uint uint) ;; recommendation-id -> implementation-id

;; Authorization Maps
(define-map authorized-reviewers principal bool)

;; Public Functions

;; Submit efficiency recommendation
(define-public (submit-recommendation (facility-id uint) (title (string-ascii 100)) (description (string-ascii 500)) (estimated-cost uint) (projected-annual-savings uint))
  (let ((recommendation-id (var-get next-recommendation-id)))
    (asserts! (> (len title) u0) ERR-INVALID-DATA)
    (asserts! (> estimated-cost u0) ERR-INVALID-DATA)
    (asserts! (> projected-annual-savings u0) ERR-INVALID-DATA)
    (map-set recommendations recommendation-id {
      facility-id: facility-id,
      title: title,
      description: description,
      estimated-cost: estimated-cost,
      projected-annual-savings: projected-annual-savings,
      status: STATUS-PENDING,
      submitted-by: tx-sender,
      reviewed-by: none,
      created-at: "2024-01-01"
    })
    (var-set next-recommendation-id (+ recommendation-id u1))
    (ok recommendation-id)))

;; Review recommendation (reviewers only)
(define-public (review-recommendation (recommendation-id uint) (new-status uint))
  (let ((recommendation (map-get? recommendations recommendation-id)))
    (asserts! (default-to false (map-get? authorized-reviewers tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-some recommendation) ERR-RECOMMENDATION-NOT-FOUND)
    (asserts! (or (is-eq new-status STATUS-APPROVED) (is-eq new-status STATUS-REJECTED)) ERR-INVALID-STATUS)
    (map-set recommendations recommendation-id
      (merge (unwrap-panic recommendation) {
        status: new-status,
        reviewed-by: (some tx-sender)
      }))
    (ok true)))

;; Record implementation
(define-public (record-implementation (recommendation-id uint) (actual-cost uint) (implementation-date (string-ascii 20)) (actual-annual-savings uint) (notes (string-ascii 500)))
  (let ((implementation-id (var-get next-implementation-id))
        (recommendation (map-get? recommendations recommendation-id)))
    (asserts! (is-some recommendation) ERR-RECOMMENDATION-NOT-FOUND)
    (asserts! (is-eq (get status (unwrap-panic recommendation)) STATUS-APPROVED) ERR-INVALID-STATUS)
    (asserts! (> actual-cost u0) ERR-INVALID-DATA)
    (map-set implementations implementation-id {
      recommendation-id: recommendation-id,
      actual-cost: actual-cost,
      implementation-date: implementation-date,
      actual-annual-savings: actual-annual-savings,
      notes: notes,
      implemented-by: tx-sender,
      created-at: "2024-01-01"
    })
    (map-set recommendation-implementations recommendation-id implementation-id)
    (map-set recommendations recommendation-id
      (merge (unwrap-panic recommendation) {
        status: STATUS-IMPLEMENTED
      }))
    (var-set next-implementation-id (+ implementation-id u1))
    (ok implementation-id)))

;; Authorize reviewer (contract owner only)
(define-public (authorize-reviewer (reviewer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set authorized-reviewers reviewer true)
    (ok true)))

;; Read-only Functions

(define-read-only (get-recommendation (recommendation-id uint))
  (map-get? recommendations recommendation-id))

(define-read-only (get-implementation (implementation-id uint))
  (map-get? implementations implementation-id))

(define-read-only (get-recommendation-implementation (recommendation-id uint))
  (match (map-get? recommendation-implementations recommendation-id)
    implementation-id (map-get? implementations implementation-id)
    none))

(define-read-only (is-authorized-reviewer (reviewer principal))
  (default-to false (map-get? authorized-reviewers reviewer)))

(define-read-only (get-next-recommendation-id)
  (var-get next-recommendation-id))

(define-read-only (get-next-implementation-id)
  (var-get next-implementation-id))
