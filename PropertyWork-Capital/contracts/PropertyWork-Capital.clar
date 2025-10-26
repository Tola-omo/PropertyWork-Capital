;; PropertyWorkCapital - Advanced Tokenized Maintenance Invoice System
;; A comprehensive smart contract for property management services to tokenize and manage maintenance invoices

;; Constants
(define-constant contract-owner tx-sender)

;; Error codes
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-paid (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-approved (err u105))
(define-constant err-not-approved (err u106))
(define-constant err-already-rejected (err u107))
(define-constant err-cannot-cancel (err u108))
(define-constant err-invalid-status (err u109))
(define-constant err-provider-exists (err u110))
(define-constant err-provider-not-found (err u111))

;; Invoice status constants
(define-constant status-pending u0)
(define-constant status-approved u1)
(define-constant status-rejected u2)
(define-constant status-paid u3)
(define-constant status-cancelled u4)

;; Data Variables
(define-data-var invoice-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% represented as basis points (250/10000)

;; Data Maps
(define-map invoices
    uint
    {
        property-id: (string-ascii 50),
        service-provider: principal,
        property-owner: principal,
        amount: uint,
        description: (string-ascii 256),
        category: (string-ascii 50),
        created-at: uint,
        status: uint,
        approved-at: (optional uint),
        paid-at: (optional uint),
        cancelled-at: (optional uint),
        payment-tx: (optional (buff 32))
    }
)

(define-map service-providers 
    principal 
    {
        registered: bool,
        company-name: (string-ascii 100),
        registration-date: uint,
        total-invoices: uint,
        total-earned: uint,
        rating: uint ;; out of 100
    }
)

(define-map property-owners
    principal
    {
        total-invoices: uint,
        total-paid: uint,
        registration-date: uint
    }
)

(define-map invoice-disputes
    uint
    {
        disputed-by: principal,
        reason: (string-ascii 256),
        disputed-at: uint,
        resolved: bool,
        resolution: (optional (string-ascii 256))
    }
)

;; Track invoices by property
(define-map property-invoices
    {property-id: (string-ascii 50), index: uint}
    uint
)

(define-map property-invoice-count
    (string-ascii 50)
    uint
)

;; Platform earnings tracker
(define-data-var total-platform-fees uint u0)

;; Read-only functions

(define-read-only (get-invoice (invoice-id uint))
    (map-get? invoices invoice-id)
)

(define-read-only (get-service-provider-info (provider principal))
    (map-get? service-providers provider)
)

(define-read-only (get-property-owner-info (owner principal))
    (map-get? property-owners owner)
)

(define-read-only (is-service-provider (provider principal))
    (match (map-get? service-providers provider)
        provider-info (get registered provider-info)
        false
    )
)

(define-read-only (get-invoice-count)
    (var-get invoice-nonce)
)

(define-read-only (get-platform-fee-percentage)
    (var-get platform-fee-percentage)
)

(define-read-only (get-total-platform-fees)
    (var-get total-platform-fees)
)

(define-read-only (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-read-only (get-invoice-dispute (invoice-id uint))
    (map-get? invoice-disputes invoice-id)
)

(define-read-only (get-property-invoice-count (property-id (string-ascii 50)))
    (default-to u0 (map-get? property-invoice-count property-id))
)

(define-read-only (get-property-invoice-at-index (property-id (string-ascii 50)) (index uint))
    (map-get? property-invoices {property-id: property-id, index: index})
)

;; Private functions

(define-private (register-property-owner (owner principal))
    (match (map-get? property-owners owner)
        existing-owner true
        (map-set property-owners owner
            {
                total-invoices: u0,
                total-paid: u0,
                registration-date: stacks-block-height
            }
        )
    )
)

(define-private (update-provider-stats (provider principal) (amount uint))
    (match (map-get? service-providers provider)
        provider-info
            (map-set service-providers provider
                (merge provider-info {
                    total-invoices: (+ (get total-invoices provider-info) u1),
                    total-earned: (+ (get total-earned provider-info) amount)
                })
            )
        false
    )
)

(define-private (update-owner-stats (owner principal) (amount uint))
    (match (map-get? property-owners owner)
        owner-info
            (map-set property-owners owner
                (merge owner-info {
                    total-invoices: (+ (get total-invoices owner-info) u1),
                    total-paid: (+ (get total-paid owner-info) amount)
                })
            )
        false
    )
)

;; Public functions

;; Register as a service provider with company details
(define-public (register-service-provider 
    (provider principal) 
    (company-name (string-ascii 100)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-none (map-get? service-providers provider)) err-provider-exists)
        (ok (map-set service-providers provider
            {
                registered: true,
                company-name: company-name,
                registration-date: stacks-block-height,
                total-invoices: u0,
                total-earned: u0,
                rating: u80 ;; Start with 80/100 rating
            }
        ))
    )
)

;; Deactivate a service provider
(define-public (deactivate-service-provider (provider principal))
    (let
        (
            (provider-info (unwrap! (map-get? service-providers provider) err-provider-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set service-providers provider
            (merge provider-info {registered: false})
        ))
    )
)

;; Create a new maintenance invoice with category
(define-public (create-invoice 
    (property-id (string-ascii 50))
    (property-owner principal)
    (amount uint)
    (description (string-ascii 256))
    (category (string-ascii 50)))
    (let
        (
            (invoice-id (+ (var-get invoice-nonce) u1))
            (prop-invoice-count (get-property-invoice-count property-id))
        )
        (asserts! (is-service-provider tx-sender) err-unauthorized)
        (asserts! (> amount u0) err-invalid-amount)
        
        ;; Register property owner if new
        (register-property-owner property-owner)
        
        ;; Create invoice
        (map-set invoices invoice-id
            {
                property-id: property-id,
                service-provider: tx-sender,
                property-owner: property-owner,
                amount: amount,
                description: description,
                category: category,
                created-at: stacks-block-height,
                status: status-pending,
                approved-at: none,
                paid-at: none,
                cancelled-at: none,
                payment-tx: none
            }
        )
        
        ;; Track invoice for property
        (map-set property-invoices 
            {property-id: property-id, index: prop-invoice-count}
            invoice-id
        )
        (map-set property-invoice-count property-id (+ prop-invoice-count u1))
        
        (var-set invoice-nonce invoice-id)
        (ok invoice-id)
    )
)

;; Property owner approves invoice
(define-public (approve-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get property-owner invoice)) err-unauthorized)
        (asserts! (is-eq (get status invoice) status-pending) err-invalid-status)
        
        (map-set invoices invoice-id
            (merge invoice {
                status: status-approved,
                approved-at: (some stacks-block-height)
            })
        )
        (ok true)
    )
)

;; Property owner rejects invoice
(define-public (reject-invoice (invoice-id uint) (reason (string-ascii 256)))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get property-owner invoice)) err-unauthorized)
        (asserts! (is-eq (get status invoice) status-pending) err-invalid-status)
        
        (map-set invoices invoice-id
            (merge invoice {
                status: status-rejected,
                cancelled-at: (some stacks-block-height)
            })
        )
        
        ;; Record dispute
        (map-set invoice-disputes invoice-id
            {
                disputed-by: tx-sender,
                reason: reason,
                disputed-at: stacks-block-height,
                resolved: false,
                resolution: none
            }
        )
        (ok true)
    )
)

;; Pay an approved invoice
(define-public (pay-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (platform-fee (calculate-platform-fee (get amount invoice)))
            (provider-amount (- (get amount invoice) platform-fee))
        )
        (asserts! (is-eq tx-sender (get property-owner invoice)) err-unauthorized)
        (asserts! (is-eq (get status invoice) status-approved) err-not-approved)
        
        ;; Transfer platform fee to contract
        (try! (stx-transfer? platform-fee tx-sender contract-owner))
        
        ;; Transfer payment to service provider
        (try! (stx-transfer? provider-amount tx-sender (get service-provider invoice)))
        
        ;; Update invoice status
        (map-set invoices invoice-id
            (merge invoice {
                status: status-paid,
                paid-at: (some stacks-block-height)
            })
        )
        
        ;; Update statistics
        (update-provider-stats (get service-provider invoice) provider-amount)
        (update-owner-stats tx-sender (get amount invoice))
        (var-set total-platform-fees (+ (var-get total-platform-fees) platform-fee))
        
        (ok true)
    )
)

;; Service provider cancels their own pending invoice
(define-public (cancel-invoice (invoice-id uint))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get service-provider invoice)) err-unauthorized)
        (asserts! (is-eq (get status invoice) status-pending) err-cannot-cancel)
        
        (map-set invoices invoice-id
            (merge invoice {
                status: status-cancelled,
                cancelled-at: (some stacks-block-height)
            })
        )
        (ok true)
    )
)

;; File a dispute for an invoice
(define-public (file-dispute (invoice-id uint) (reason (string-ascii 256)))
    (let
        (
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        (asserts! 
            (or 
                (is-eq tx-sender (get property-owner invoice))
                (is-eq tx-sender (get service-provider invoice))
            ) 
            err-unauthorized
        )
        
        (ok (map-set invoice-disputes invoice-id
            {
                disputed-by: tx-sender,
                reason: reason,
                disputed-at: stacks-block-height,
                resolved: false,
                resolution: none
            }
        ))
    )
)

;; Resolve a dispute (contract owner only)
(define-public (resolve-dispute (invoice-id uint) (resolution (string-ascii 256)))
    (let
        (
            (dispute (unwrap! (map-get? invoice-disputes invoice-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (ok (map-set invoice-disputes invoice-id
            (merge dispute {
                resolved: true,
                resolution: (some resolution)
            })
        ))
    )
)

;; Update service provider rating (contract owner only)
(define-public (update-provider-rating (provider principal) (new-rating uint))
    (let
        (
            (provider-info (unwrap! (map-get? service-providers provider) err-provider-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-rating u100) err-invalid-amount)
        
        (ok (map-set service-providers provider
            (merge provider-info {rating: new-rating})
        ))
    )
)

;; Update platform fee (contract owner only)
(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u1000) err-invalid-amount) ;; Max 10%
        (ok (var-set platform-fee-percentage new-fee))
    )
)

;; Initialize contract
(begin
    (map-set service-providers contract-owner
        {
            registered: true,
            company-name: "Platform Admin",
            registration-date: stacks-block-height,
            total-invoices: u0,
            total-earned: u0,
            rating: u100
        }
    )
)