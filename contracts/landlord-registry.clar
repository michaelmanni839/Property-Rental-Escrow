(define-data-var registry-admin (optional principal) none)

(define-map landlords
    { who: principal }
    { verified: bool }
)

(define-read-only (get-registry-admin)
    (var-get registry-admin)
)

(define-read-only (is-landlord-verified (who principal))
    (match (map-get? landlords { who: who })
        entry (get verified entry)
        false
    )
)

(define-public (init-registry-admin (who principal))
    (match (var-get registry-admin)
        current
            (err u409)
        (begin
            (var-set registry-admin (some who))
            (ok true)
        )
    )
)

(define-public (set-registry-admin (who principal))
    (match (var-get registry-admin)
        current
            (if (is-eq tx-sender current)
                (begin
                    (var-set registry-admin (some who))
                    (ok true)
                )
                (err u403)
            )
        (err u401)
    )
)

(define-public (verify-landlord (who principal))
    (match (var-get registry-admin)
        current
            (if (is-eq tx-sender current)
                (begin
                    (map-set landlords { who: who } { verified: true })
                    (ok true)
                )
                (err u403)
            )
        (err u401)
    )
)

(define-public (revoke-landlord (who principal))
    (match (var-get registry-admin)
        current
            (if (is-eq tx-sender current)
                (begin
                    (map-set landlords { who: who } { verified: false })
                    (ok true)
                )
                (err u403)
            )
        (err u401)
    )
)
