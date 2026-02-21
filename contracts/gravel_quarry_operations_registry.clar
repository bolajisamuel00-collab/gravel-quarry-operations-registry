;; title: gravel_quarry_operations_registry
;; version: 1.0.0
;; summary: Smart contract for Gravel Quarry Operations Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-OPERATION u400)
(define-constant ERR-QUARRY-CLOSED u403)
(define-constant ERR-DUPLICATE-ENTRY u409)

(define-data-var total-quarries uint u0)
(define-data-var contract-owner principal tx-sender)

(define-map quarries
  { quarry-id: uint }
  {
    owner: principal,
    location: (string-ascii 100),
    material-type: (string-ascii 50),
    status: (string-ascii 20),
    production-tons: uint,
    created-at: uint,
    last-updated: uint
  }
)

(define-map quarry-operations
  { operation-id: uint, quarry-id: uint }
  {
    operator: principal,
    operation-type: (string-ascii 30),
    quantity-extracted: uint,
    timestamp: uint,
    notes: (string-ascii 200)
  }
)

(define-map quarry-permits
  { quarry-id: uint }
  {
    permit-number: (string-ascii 50),
    issued-by: principal,
    expiration: uint,
    is-valid: bool
  }
)

(define-data-var operation-counter uint u0)

(define-public (register-quarry (location (string-ascii 100)) (material-type (string-ascii 50)))
  (let
    ((new-id (+ (var-get total-quarries) u1)))
    (map-set quarries
      { quarry-id: new-id }
      {
        owner: tx-sender,
        location: location,
        material-type: material-type,
        status: "active",
        production-tons: u0,
        created-at: burn-block-height,
        last-updated: burn-block-height
      }
    )
    (var-set total-quarries new-id)
    (ok new-id)
  )
)

(define-public (record-extraction (quarry-id uint) (quantity uint) (notes (string-ascii 200)))
  (let
    ((quarry (map-get? quarries { quarry-id: quarry-id }))
     (op-id (+ (var-get operation-counter) u1)))
    (if (is-none quarry)
      (err ERR-NOT-FOUND)
      (begin
        (if (not (is-eq (get owner (unwrap! quarry (err ERR-NOT-FOUND))) tx-sender))
          (err ERR-UNAUTHORIZED)
          (begin
            (map-set quarry-operations
              { operation-id: op-id, quarry-id: quarry-id }
              {
                operator: tx-sender,
                operation-type: "extraction",
                quantity-extracted: quantity,
                timestamp: burn-block-height,
                notes: notes
              }
            )
            (map-set quarries
              { quarry-id: quarry-id }
              (merge (unwrap! quarry (err ERR-NOT-FOUND)) { 
                production-tons: (+ (get production-tons (unwrap! quarry (err ERR-NOT-FOUND))) quantity),
                last-updated: burn-block-height
              })
            )
            (var-set operation-counter op-id)
            (ok op-id)
          )
        )
      )
    )
  )
)

(define-public (issue-permit (quarry-id uint) (permit-number (string-ascii 50)) (expiration uint))
  (if (not (is-eq tx-sender (var-get contract-owner)))
    (err ERR-UNAUTHORIZED)
    (if (is-none (map-get? quarries { quarry-id: quarry-id }))
      (err ERR-NOT-FOUND)
      (begin
        (map-set quarry-permits
          { quarry-id: quarry-id }
          {
            permit-number: permit-number,
            issued-by: tx-sender,
            expiration: expiration,
            is-valid: true
          }
        )
        (ok true)
      )
    )
  )
)

(define-public (close-quarry (quarry-id uint))
  (let
    ((quarry (map-get? quarries { quarry-id: quarry-id })))
    (if (is-none quarry)
      (err ERR-NOT-FOUND)
      (if (not (is-eq (get owner (unwrap! quarry (err ERR-NOT-FOUND))) tx-sender))
        (err ERR-UNAUTHORIZED)
        (begin
          (map-set quarries
            { quarry-id: quarry-id }
            (merge (unwrap! quarry (err ERR-NOT-FOUND)) { 
              status: "closed",
              last-updated: burn-block-height
            })
          )
          (ok true)
        )
      )
    )
  )
)

(define-read-only (get-quarry-details (quarry-id uint))
  (map-get? quarries { quarry-id: quarry-id })
)

(define-read-only (get-quarry-production (quarry-id uint))
  (let
    ((quarry (map-get? quarries { quarry-id: quarry-id })))
    (if (is-none quarry)
      (err ERR-NOT-FOUND)
      (ok (get production-tons (unwrap! quarry (err ERR-NOT-FOUND))))
    )
  )
)

(define-read-only (get-permit-status (quarry-id uint))
  (map-get? quarry-permits { quarry-id: quarry-id })
)
