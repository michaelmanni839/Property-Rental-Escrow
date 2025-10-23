(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_PROPERTY (err u101))
(define-constant ERR_PROPERTY_NOT_AVAILABLE (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_ALREADY_EXISTS (err u104))
(define-constant ERR_NOT_FOUND (err u105))
(define-constant ERR_INVALID_STATE (err u106))
(define-constant ERR_EXPIRED (err u107))
(define-constant ERR_DISPUTE_ACTIVE (err u108))
(define-constant ERR_MAINTENANCE_EXISTS (err u109))
(define-constant ERR_INVALID_AMOUNT (err u110))
(define-constant ERR_WORK_NOT_APPROVED (err u111))

(define-data-var next-property-id uint u1)
(define-data-var next-rental-id uint u1)
(define-data-var next-maintenance-id uint u1)
(define-data-var contract-fee uint u50)

(define-map properties
    { property-id: uint }
    {
        owner: principal,
        tenant: (optional principal),
        monthly-rent: uint,
        security-deposit: uint,
        property-address: (string-ascii 100),
        available: bool,
        created-at: uint,
    }
)

(define-map rental-agreements
    { rental-id: uint }
    {
        property-id: uint,
        tenant: principal,
        landlord: principal,
        monthly-rent: uint,
        security-deposit: uint,
        lease-start: uint,
        lease-end: uint,
        status: (string-ascii 20),
        created-at: uint,
    }
)

(define-map rent-payments
    {
        rental-id: uint,
        month: uint,
    }
    {
        amount: uint,
        paid-at: uint,
        status: (string-ascii 10),
    }
)

(define-map escrow-balances
    { rental-id: uint }
    {
        security-deposit: uint,
        pending-rent: uint,
        total-balance: uint,
    }
)

(define-map disputes
    { rental-id: uint }
    {
        initiated-by: principal,
        reason: (string-ascii 200),
        status: (string-ascii 20),
        created-at: uint,
        resolved-at: (optional uint),
    }
)

(define-map maintenance-requests
    { maintenance-id: uint }
    {
        rental-id: uint,
        tenant: principal,
        landlord: principal,
        description: (string-ascii 300),
        priority: (string-ascii 10),
        status: (string-ascii 20),
        estimated-cost: (optional uint),
        actual-cost: (optional uint),
        created-at: uint,
        completed-at: (optional uint),
    }
)

(define-map maintenance-escrow
    { maintenance-id: uint }
    {
        deposited-amount: uint,
        required-amount: uint,
        released: bool,
    }
)

(define-read-only (get-property (property-id uint))
    (map-get? properties { property-id: property-id })
)

(define-read-only (get-rental-agreement (rental-id uint))
    (map-get? rental-agreements { rental-id: rental-id })
)

(define-read-only (get-rent-payment
        (rental-id uint)
        (month uint)
    )
    (map-get? rent-payments {
        rental-id: rental-id,
        month: month,
    })
)

(define-read-only (get-escrow-balance (rental-id uint))
    (map-get? escrow-balances { rental-id: rental-id })
)

(define-read-only (get-dispute (rental-id uint))
    (map-get? disputes { rental-id: rental-id })
)

(define-read-only (get-contract-fee)
    (var-get contract-fee)
)

(define-read-only (get-maintenance-request (maintenance-id uint))
    (map-get? maintenance-requests { maintenance-id: maintenance-id })
)

(define-read-only (get-maintenance-escrow (maintenance-id uint))
    (map-get? maintenance-escrow { maintenance-id: maintenance-id })
)

(define-public (create-property
        (monthly-rent uint)
        (security-deposit uint)
        (property-address (string-ascii 100))
    )
    (let ((property-id (var-get next-property-id)))
        (asserts! (> monthly-rent u0) ERR_INVALID_PROPERTY)
        (asserts! (> security-deposit u0) ERR_INVALID_PROPERTY)
        (map-set properties { property-id: property-id } {
            owner: tx-sender,
            tenant: none,
            monthly-rent: monthly-rent,
            security-deposit: security-deposit,
            property-address: property-address,
            available: true,
            created-at: stacks-block-height,
        })
        (var-set next-property-id (+ property-id u1))
        (ok property-id)
    )
)

(define-public (create-rental-agreement
        (property-id uint)
        (lease-duration uint)
    )
    (let (
            (property (unwrap! (get-property property-id) ERR_NOT_FOUND))
            (rental-id (var-get next-rental-id))
            (lease-start stacks-block-height)
            (lease-end (+ stacks-block-height lease-duration))
        )
        (asserts! (get available property) ERR_PROPERTY_NOT_AVAILABLE)
        (asserts! (> lease-duration u0) ERR_INVALID_STATE)
        (try! (stx-transfer?
            (+ (get security-deposit property) (get monthly-rent property))
            tx-sender (as-contract tx-sender)
        ))
        (map-set rental-agreements { rental-id: rental-id } {
            property-id: property-id,
            tenant: tx-sender,
            landlord: (get owner property),
            monthly-rent: (get monthly-rent property),
            security-deposit: (get security-deposit property),
            lease-start: lease-start,
            lease-end: lease-end,
            status: "active",
            created-at: stacks-block-height,
        })
        (map-set properties { property-id: property-id }
            (merge property {
                tenant: (some tx-sender),
                available: false,
            })
        )
        (map-set escrow-balances { rental-id: rental-id } {
            security-deposit: (get security-deposit property),
            pending-rent: (get monthly-rent property),
            total-balance: (+ (get security-deposit property) (get monthly-rent property)),
        })
        (var-set next-rental-id (+ rental-id u1))
        (ok rental-id)
    )
)

(define-public (pay-rent
        (rental-id uint)
        (month uint)
    )
    (let (
            (rental (unwrap! (get-rental-agreement rental-id) ERR_NOT_FOUND))
            (existing-payment (get-rent-payment rental-id month))
        )
        (asserts! (is-eq tx-sender (get tenant rental)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status rental) "active") ERR_INVALID_STATE)
        (asserts! (is-none existing-payment) ERR_ALREADY_EXISTS)
        (try! (stx-transfer? (get monthly-rent rental) tx-sender
            (as-contract tx-sender)
        ))
        (map-set rent-payments {
            rental-id: rental-id,
            month: month,
        } {
            amount: (get monthly-rent rental),
            paid-at: stacks-block-height,
            status: "paid",
        })
        (let ((escrow (unwrap! (get-escrow-balance rental-id) ERR_NOT_FOUND)))
            (map-set escrow-balances { rental-id: rental-id } {
                security-deposit: (get security-deposit escrow),
                pending-rent: (+ (get pending-rent escrow) (get monthly-rent rental)),
                total-balance: (+ (get total-balance escrow) (get monthly-rent rental)),
            })
        )
        (ok true)
    )
)

(define-public (release-rent
        (rental-id uint)
        (month uint)
    )
    (let (
            (rental (unwrap! (get-rental-agreement rental-id) ERR_NOT_FOUND))
            (payment (unwrap! (get-rent-payment rental-id month) ERR_NOT_FOUND))
            (escrow (unwrap! (get-escrow-balance rental-id) ERR_NOT_FOUND))
            (fee (/ (* (get amount payment) (var-get contract-fee)) u10000))
            (release-amount (- (get amount payment) fee))
        )
        (asserts! (is-eq tx-sender (get landlord rental)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status payment) "paid") ERR_INVALID_STATE)
        (asserts! (is-none (get-dispute rental-id)) ERR_DISPUTE_ACTIVE)
        (try! (as-contract (stx-transfer? release-amount tx-sender (get landlord rental))))
        (try! (as-contract (stx-transfer? fee tx-sender CONTRACT_OWNER)))
        (map-set rent-payments {
            rental-id: rental-id,
            month: month,
        }
            (merge payment { status: "released" })
        )
        (map-set escrow-balances { rental-id: rental-id } {
            security-deposit: (get security-deposit escrow),
            pending-rent: (- (get pending-rent escrow) (get amount payment)),
            total-balance: (- (get total-balance escrow) (get amount payment)),
        })
        (ok true)
    )
)

(define-public (terminate-lease (rental-id uint))
    (let ((rental (unwrap! (get-rental-agreement rental-id) ERR_NOT_FOUND)))
        (asserts!
            (or (is-eq tx-sender (get tenant rental)) (is-eq tx-sender (get landlord rental)))
            ERR_UNAUTHORIZED
        )
        (asserts! (is-eq (get status rental) "active") ERR_INVALID_STATE)
        (map-set rental-agreements { rental-id: rental-id }
            (merge rental { status: "terminated" })
        )
        (map-set properties { property-id: (get property-id rental) }
            (merge (unwrap-panic (get-property (get property-id rental))) {
                tenant: none,
                available: true,
            })
        )
        (ok true)
    )
)

(define-public (release-security-deposit
        (rental-id uint)
        (amount uint)
    )
    (let (
            (rental (unwrap! (get-rental-agreement rental-id) ERR_NOT_FOUND))
            (escrow (unwrap! (get-escrow-balance rental-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get landlord rental)) ERR_UNAUTHORIZED)
        (asserts!
            (or (is-eq (get status rental) "terminated") (> stacks-block-height (get lease-end rental)))
            ERR_INVALID_STATE
        )
        (asserts! (<= amount (get security-deposit escrow))
            ERR_INSUFFICIENT_FUNDS
        )
        (asserts! (is-none (get-dispute rental-id)) ERR_DISPUTE_ACTIVE)
        (try! (as-contract (stx-transfer? amount tx-sender (get tenant rental))))
        (map-set escrow-balances { rental-id: rental-id } {
            security-deposit: (- (get security-deposit escrow) amount),
            pending-rent: (get pending-rent escrow),
            total-balance: (- (get total-balance escrow) amount),
        })
        (ok true)
    )
)

(define-public (initiate-dispute
        (rental-id uint)
        (reason (string-ascii 200))
    )
    (let ((rental (unwrap! (get-rental-agreement rental-id) ERR_NOT_FOUND)))
        (asserts!
            (or (is-eq tx-sender (get tenant rental)) (is-eq tx-sender (get landlord rental)))
            ERR_UNAUTHORIZED
        )
        (asserts! (is-eq (get status rental) "active") ERR_INVALID_STATE)
        (asserts! (is-none (get-dispute rental-id)) ERR_ALREADY_EXISTS)
        (map-set disputes { rental-id: rental-id } {
            initiated-by: tx-sender,
            reason: reason,
            status: "open",
            created-at: stacks-block-height,
            resolved-at: none,
        })
        (ok true)
    )
)

(define-public (resolve-dispute
        (rental-id uint)
        (tenant-gets uint)
        (landlord-gets uint)
    )
    (let (
            (rental (unwrap! (get-rental-agreement rental-id) ERR_NOT_FOUND))
            (dispute (unwrap! (get-dispute rental-id) ERR_NOT_FOUND))
            (escrow (unwrap! (get-escrow-balance rental-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status dispute) "open") ERR_INVALID_STATE)
        (asserts!
            (is-eq (+ tenant-gets landlord-gets) (get total-balance escrow))
            ERR_INVALID_STATE
        )
        (if (> tenant-gets u0)
            (try! (as-contract (stx-transfer? tenant-gets tx-sender (get tenant rental))))
            true
        )
        (if (> landlord-gets u0)
            (try! (as-contract (stx-transfer? landlord-gets tx-sender (get landlord rental))))
            true
        )
        (map-set disputes { rental-id: rental-id }
            (merge dispute {
                status: "resolved",
                resolved-at: (some stacks-block-height),
            })
        )
        (map-set escrow-balances { rental-id: rental-id } {
            security-deposit: u0,
            pending-rent: u0,
            total-balance: u0,
        })
        (ok true)
    )
)

(define-public (update-contract-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-fee u1000) ERR_INVALID_STATE)
        (var-set contract-fee new-fee)
        (ok true)
    )
)

(define-read-only (get-property-count)
    (- (var-get next-property-id) u1)
)

(define-read-only (get-rental-count)
    (- (var-get next-rental-id) u1)
)

(define-read-only (get-maintenance-count)
    (- (var-get next-maintenance-id) u1)
)

(define-public (submit-maintenance-request
        (rental-id uint)
        (description (string-ascii 300))
        (priority (string-ascii 10))
    )
    (let (
            (rental (unwrap! (get-rental-agreement rental-id) ERR_NOT_FOUND))
            (maintenance-id (var-get next-maintenance-id))
        )
        (asserts! (is-eq tx-sender (get tenant rental)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status rental) "active") ERR_INVALID_STATE)
        (asserts! (> (len description) u0) ERR_INVALID_PROPERTY)
        (map-set maintenance-requests { maintenance-id: maintenance-id } {
            rental-id: rental-id,
            tenant: tx-sender,
            landlord: (get landlord rental),
            description: description,
            priority: priority,
            status: "pending",
            estimated-cost: none,
            actual-cost: none,
            created-at: stacks-block-height,
            completed-at: none,
        })
        (var-set next-maintenance-id (+ maintenance-id u1))
        (ok maintenance-id)
    )
)

(define-public (provide-maintenance-estimate
        (maintenance-id uint)
        (estimated-cost uint)
    )
    (let ((request (unwrap! (get-maintenance-request maintenance-id) ERR_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get landlord request)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status request) "pending") ERR_INVALID_STATE)
        (asserts! (> estimated-cost u0) ERR_INVALID_AMOUNT)
        (map-set maintenance-requests { maintenance-id: maintenance-id }
            (merge request {
                estimated-cost: (some estimated-cost),
                status: "estimated",
            })
        )
        (ok true)
    )
)

(define-public (approve-maintenance-work (maintenance-id uint))
    (let (
            (request (unwrap! (get-maintenance-request maintenance-id) ERR_NOT_FOUND))
            (estimated-cost (unwrap! (get estimated-cost request) ERR_INVALID_STATE))
        )
        (asserts! (is-eq tx-sender (get tenant request)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status request) "estimated") ERR_INVALID_STATE)
        (try! (stx-transfer? estimated-cost tx-sender (as-contract tx-sender)))
        (map-set maintenance-requests { maintenance-id: maintenance-id }
            (merge request { status: "approved" })
        )
        (map-set maintenance-escrow { maintenance-id: maintenance-id } {
            deposited-amount: estimated-cost,
            required-amount: estimated-cost,
            released: false,
        })
        (ok true)
    )
)

(define-public (complete-maintenance-work
        (maintenance-id uint)
        (actual-cost uint)
    )
    (let (
            (request (unwrap! (get-maintenance-request maintenance-id) ERR_NOT_FOUND))
            (escrow (unwrap! (get-maintenance-escrow maintenance-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get landlord request)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status request) "approved") ERR_INVALID_STATE)
        (asserts! (> actual-cost u0) ERR_INVALID_AMOUNT)
        (asserts! (<= actual-cost (get deposited-amount escrow))
            ERR_INSUFFICIENT_FUNDS
        )
        (let ((refund-amount (- (get deposited-amount escrow) actual-cost)))
            (try! (as-contract (stx-transfer? actual-cost tx-sender (get landlord request))))
            (if (> refund-amount u0)
                (try! (as-contract (stx-transfer? refund-amount tx-sender (get tenant request))))
                true
            )
            (map-set maintenance-requests { maintenance-id: maintenance-id }
                (merge request {
                    actual-cost: (some actual-cost),
                    status: "completed",
                    completed-at: (some stacks-block-height),
                })
            )
            (map-set maintenance-escrow { maintenance-id: maintenance-id }
                (merge escrow { released: true })
            )
            (ok true)
        )
    )
)

(define-public (reject-maintenance-estimate (maintenance-id uint))
    (let ((request (unwrap! (get-maintenance-request maintenance-id) ERR_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get tenant request)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status request) "estimated") ERR_INVALID_STATE)
        (map-set maintenance-requests { maintenance-id: maintenance-id }
            (merge request { status: "rejected" })
        )
        (ok true)
    )
)

(define-map approved-arbiters
    { arbiter: principal }
    { approved: bool }
)

(define-map dispute-arbiters
    { rental-id: uint }
    { arbiter: principal }
)

(define-read-only (is-approved-arbiter (arbiter principal))
    (match (map-get? approved-arbiters { arbiter: arbiter })
        a (get approved a)
        false
    )
)

(define-read-only (get-assigned-arbiter (rental-id uint))
    (map-get? dispute-arbiters { rental-id: rental-id })
)

(define-public (register-arbiter (arbiter principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set approved-arbiters { arbiter: arbiter } { approved: true })
        (ok true)
    )
)

(define-public (unregister-arbiter (arbiter principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set approved-arbiters { arbiter: arbiter } { approved: false })
        (ok true)
    )
)

(define-public (assign-arbiter
        (rental-id uint)
        (arbiter principal)
    )
    (let (
            (dispute (unwrap! (get-dispute rental-id) ERR_NOT_FOUND))
            (arb-approved (is-approved-arbiter arbiter))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status dispute) "open") ERR_INVALID_STATE)
        (asserts! arb-approved ERR_UNAUTHORIZED)
        (map-set dispute-arbiters { rental-id: rental-id } { arbiter: arbiter })
        (ok true)
    )
)

(define-public (arbiter-resolve-dispute
        (rental-id uint)
        (tenant-gets uint)
        (landlord-gets uint)
    )
    (let (
            (assignment (unwrap! (map-get? dispute-arbiters { rental-id: rental-id })
                ERR_NOT_FOUND
            ))
            (rental (unwrap! (get-rental-agreement rental-id) ERR_NOT_FOUND))
            (dispute (unwrap! (get-dispute rental-id) ERR_NOT_FOUND))
            (escrow (unwrap! (get-escrow-balance rental-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get arbiter assignment)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status dispute) "open") ERR_INVALID_STATE)
        (asserts! (is-approved-arbiter tx-sender) ERR_UNAUTHORIZED)
        (asserts!
            (is-eq (+ tenant-gets landlord-gets) (get total-balance escrow))
            ERR_INVALID_STATE
        )
        (if (> tenant-gets u0)
            (try! (as-contract (stx-transfer? tenant-gets tx-sender (get tenant rental))))
            true
        )
        (if (> landlord-gets u0)
            (try! (as-contract (stx-transfer? landlord-gets tx-sender (get landlord rental))))
            true
        )
        (map-set disputes { rental-id: rental-id }
            (merge dispute {
                status: "resolved",
                resolved-at: (some stacks-block-height),
            })
        )
        (map-set escrow-balances { rental-id: rental-id } {
            security-deposit: u0,
            pending-rent: u0,
            total-balance: u0,
        })
        (ok true)
    )
)
