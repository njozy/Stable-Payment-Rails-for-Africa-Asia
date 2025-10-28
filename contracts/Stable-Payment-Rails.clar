(define-fungible-token stable-pay-token)

(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-FUNDS (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-PAYMENT-NOT-FOUND (err u103))
(define-constant ERR-PAYMENT-ALREADY-SETTLED (err u104))
(define-constant ERR-INVALID-RECIPIENT (err u105))
(define-constant ERR-RATE-UPDATE-TOO-FREQUENT (err u106))
(define-constant ERR-INVALID-COLLATERAL (err u107))
(define-constant ERR-SUBSCRIPTION-NOT-FOUND (err u108))
(define-constant ERR-SUBSCRIPTION-INACTIVE (err u109))
(define-constant ERR-PAYMENT-TOO-EARLY (err u110))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-COLLATERAL-RATIO u150)
(define-constant RATE-UPDATE-COOLDOWN u10)

(define-data-var btc-usd-rate uint u50000)
(define-data-var last-rate-update uint u0)
(define-data-var total-collateral uint u0)
(define-data-var total-supply uint u0)
(define-data-var payment-counter uint u0)
(define-data-var subscription-counter uint u0)

(define-map user-balances principal uint)
(define-map merchant-registry principal bool)
(define-map collateral-deposits principal uint)
(define-map payment-requests uint {
    from: principal,
    to: principal,
    amount: uint,
    settled: bool,
    created-at: uint,
    reference: (string-ascii 50)
})

(define-map cross-border-rails principal {
    country: (string-ascii 20),
    active: bool,
    fee-rate: uint
})

(define-map subscriptions uint {
    subscriber: principal,
    merchant: principal,
    amount: uint,
    interval-blocks: uint,
    last-payment-block: uint,
    active: bool,
    description: (string-ascii 50)
})

(define-read-only (get-balance (user principal))
    (default-to u0 (map-get? user-balances user))
)

(define-read-only (get-btc-rate)
    (var-get btc-usd-rate)
)

(define-read-only (get-total-supply)
    (var-get total-supply)
)

(define-read-only (get-collateral-ratio)
    (let ((collateral (var-get total-collateral))
          (supply (var-get total-supply)))
        (if (is-eq supply u0)
            u0
            (/ (* collateral u100) supply)
        )
    )
)

(define-read-only (is-merchant (user principal))
    (default-to false (map-get? merchant-registry user))
)

(define-read-only (get-payment-request (payment-id uint))
    (map-get? payment-requests payment-id)
)

(define-read-only (get-user-collateral (user principal))
    (default-to u0 (map-get? collateral-deposits user))
)

(define-read-only (calculate-stable-tokens (btc-amount uint))
    (let ((rate (var-get btc-usd-rate)))
        (/ (* btc-amount rate) u100000000)
    )
)

(define-read-only (get-rail-info (rail principal))
    (map-get? cross-border-rails rail)
)

(define-read-only (get-subscription (subscription-id uint))
    (map-get? subscriptions subscription-id)
)

(define-read-only (can-charge-subscription (subscription-id uint))
    (match (map-get? subscriptions subscription-id)
        sub-info (let ((blocks-since-last (- stacks-block-height (get last-payment-block sub-info))))
                    (and (get active sub-info) (>= blocks-since-last (get interval-blocks sub-info)))
                 )
        false
    )
)

(define-public (register-merchant)
    (ok (map-set merchant-registry tx-sender true))
)

(define-public (update-btc-rate (new-rate uint))
    (let ((current-block stacks-block-height)
          (last-update (var-get last-rate-update)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (asserts! (>= (- current-block last-update) RATE-UPDATE-COOLDOWN) ERR-RATE-UPDATE-TOO-FREQUENT)
        (asserts! (> new-rate u0) ERR-INVALID-AMOUNT)
        (var-set btc-usd-rate new-rate)
        (var-set last-rate-update current-block)
        (ok true)
    )
)

(define-public (deposit-collateral (btc-amount uint))
    (let ((stable-tokens (calculate-stable-tokens btc-amount))
          (current-collateral (get-user-collateral tx-sender)))
        (asserts! (> btc-amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? btc-amount tx-sender (as-contract tx-sender)))
        (map-set collateral-deposits tx-sender (+ current-collateral btc-amount))
        (var-set total-collateral (+ (var-get total-collateral) btc-amount))
        (try! (ft-mint? stable-pay-token stable-tokens tx-sender))
        (var-set total-supply (+ (var-get total-supply) stable-tokens))
        (ok stable-tokens)
    )
)

(define-public (mint-stable-tokens (btc-amount uint) (recipient principal))
    (let ((stable-amount (calculate-stable-tokens btc-amount))
          (current-ratio (get-collateral-ratio)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (asserts! (> btc-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= current-ratio MIN-COLLATERAL-RATIO) ERR-INVALID-COLLATERAL)
        (try! (ft-mint? stable-pay-token stable-amount recipient))
        (var-set total-supply (+ (var-get total-supply) stable-amount))
        (ok stable-amount)
    )
)

(define-public (burn-stable-tokens (token-amount uint))
    (let ((user-balance (get-balance tx-sender))
          (btc-equivalent (/ (* token-amount u100000000) (var-get btc-usd-rate))))
        (asserts! (> token-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= user-balance token-amount) ERR-INSUFFICIENT-FUNDS)
        (try! (ft-burn? stable-pay-token token-amount tx-sender))
        (var-set total-supply (- (var-get total-supply) token-amount))
        (try! (as-contract (stx-transfer? btc-equivalent tx-sender tx-sender)))
        (ok btc-equivalent)
    )
)

(define-public (create-payment-request (recipient principal) (amount uint) (reference (string-ascii 50)))
    (let ((payment-id (+ (var-get payment-counter) u1)))
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq recipient tx-sender)) ERR-INVALID-RECIPIENT)
        (map-set payment-requests payment-id {
            from: tx-sender,
            to: recipient,
            amount: amount,
            settled: false,
            created-at: stacks-block-height,
            reference: reference
        })
        (var-set payment-counter payment-id)
        (ok payment-id)
    )
)

(define-public (settle-payment (payment-id uint))
    (let ((payment-info (unwrap! (map-get? payment-requests payment-id) ERR-PAYMENT-NOT-FOUND))
          (sender-balance (get-balance (get from payment-info))))
        (asserts! (is-eq tx-sender (get from payment-info)) ERR-UNAUTHORIZED)
        (asserts! (not (get settled payment-info)) ERR-PAYMENT-ALREADY-SETTLED)
        (asserts! (>= sender-balance (get amount payment-info)) ERR-INSUFFICIENT-FUNDS)
        (try! (ft-transfer? stable-pay-token (get amount payment-info) tx-sender (get to payment-info)))
        (map-set payment-requests payment-id (merge payment-info { settled: true }))
        (ok true)
    )
)

(define-public (cross-border-transfer (recipient principal) (amount uint) (destination-country (string-ascii 20)))
    (let ((sender-balance (get-balance tx-sender))
          (rail-info (map-get? cross-border-rails recipient)))
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= sender-balance amount) ERR-INSUFFICIENT-FUNDS)
        (asserts! (is-some rail-info) ERR-INVALID-RECIPIENT)
        (let ((rail-data (unwrap-panic rail-info))
              (fee (/ (* amount (get fee-rate rail-data)) u10000)))
            (asserts! (get active rail-data) ERR-INVALID-RECIPIENT)
            (try! (ft-transfer? stable-pay-token (+ amount fee) tx-sender recipient))
            (ok true)
        )
    )
)

(define-public (setup-cross-border-rail (country (string-ascii 20)) (fee-rate uint))
    (begin
        (map-set cross-border-rails tx-sender {
            country: country,
            active: true,
            fee-rate: fee-rate
        })
        (ok true)
    )
)

(define-public (merchant-settle-batch (payment-ids (list 10 uint)))
    (let ((merchant-check (is-merchant tx-sender)))
        (asserts! merchant-check ERR-UNAUTHORIZED)
        (ok (map settle-single-payment payment-ids))
    )
)

(define-public (emergency-pause-rail (rail-principal principal))
    (let ((rail-info (unwrap! (map-get? cross-border-rails rail-principal) ERR-INVALID-RECIPIENT)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (map-set cross-border-rails rail-principal (merge rail-info { active: false }))
        (ok true)
    )
)

(define-public (withdraw-collateral (amount uint))
    (let ((user-collateral (get-user-collateral tx-sender))
          (current-ratio (get-collateral-ratio)))
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= user-collateral amount) ERR-INSUFFICIENT-FUNDS)
        (asserts! (>= current-ratio MIN-COLLATERAL-RATIO) ERR-INVALID-COLLATERAL)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (map-set collateral-deposits tx-sender (- user-collateral amount))
        (var-set total-collateral (- (var-get total-collateral) amount))
        (ok true)
    )
)

(define-private (settle-single-payment (payment-id uint))
    (match (map-get? payment-requests payment-id)
        payment-info (if (and (is-eq (get to payment-info) tx-sender) (not (get settled payment-info)))
                        (begin
                            (map-set payment-requests payment-id (merge payment-info { settled: true }))
                            true
                        )
                        false
                     )
        false
    )
)

(define-private (calculate-fee (amount uint) (fee-rate uint))
    (/ (* amount fee-rate) u10000)
)

(define-private (validate-collateral-ratio)
    (>= (get-collateral-ratio) MIN-COLLATERAL-RATIO)
)

(define-public (create-subscription (merchant principal) (amount uint) (interval-blocks uint) (description (string-ascii 50)))
    (let ((subscription-id (+ (var-get subscription-counter) u1))
          (subscriber-balance (get-balance tx-sender)))
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> interval-blocks u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq merchant tx-sender)) ERR-INVALID-RECIPIENT)
        (asserts! (>= subscriber-balance amount) ERR-INSUFFICIENT-FUNDS)
        (map-set subscriptions subscription-id {
            subscriber: tx-sender,
            merchant: merchant,
            amount: amount,
            interval-blocks: interval-blocks,
            last-payment-block: stacks-block-height,
            active: true,
            description: description
        })
        (var-set subscription-counter subscription-id)
        (ok subscription-id)
    )
)

(define-public (cancel-subscription (subscription-id uint))
    (let ((sub-info (unwrap! (map-get? subscriptions subscription-id) ERR-SUBSCRIPTION-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get subscriber sub-info)) ERR-UNAUTHORIZED)
        (map-set subscriptions subscription-id (merge sub-info { active: false }))
        (ok true)
    )
)

(define-public (charge-subscription (subscription-id uint))
    (let ((sub-info (unwrap! (map-get? subscriptions subscription-id) ERR-SUBSCRIPTION-NOT-FOUND))
          (blocks-since-last (- stacks-block-height (get last-payment-block sub-info)))
          (subscriber-balance (get-balance (get subscriber sub-info))))
        (asserts! (get active sub-info) ERR-SUBSCRIPTION-INACTIVE)
        (asserts! (>= blocks-since-last (get interval-blocks sub-info)) ERR-PAYMENT-TOO-EARLY)
        (asserts! (>= subscriber-balance (get amount sub-info)) ERR-INSUFFICIENT-FUNDS)
        (try! (ft-transfer? stable-pay-token (get amount sub-info) (get subscriber sub-info) (get merchant sub-info)))
        (map-set subscriptions subscription-id (merge sub-info { last-payment-block: stacks-block-height }))
        (ok true)
    )
)
