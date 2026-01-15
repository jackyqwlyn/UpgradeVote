;; title: UpgradeVote
;; version: 1.0.0
;; summary: Decentralized voting platform for blockchain upgrade proposals
;; description: BIP-style governance system for network changes with community consensus validation

;; ============================================
;; Constants
;; ============================================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-ALREADY-EXISTS (err u102))
(define-constant ERR-VOTING-NOT-ACTIVE (err u103))
(define-constant ERR-VOTING-ENDED (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-INVALID-VOTE (err u106))
(define-constant ERR-PROPOSAL-NOT-FINALIZED (err u107))
(define-constant ERR-VOTING-STILL-ACTIVE (err u108))
(define-constant ERR-INVALID-TITLE (err u109))
(define-constant ERR-INVALID-DESCRIPTION (err u110))
(define-constant ERR-INVALID-DURATION (err u111))
(define-constant ERR-ZERO-VOTING-POWER (err u112))

;; Proposal status constants
(define-constant STATUS-DRAFT u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-PASSED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-EXECUTED u4)

;; Vote type constants
(define-constant VOTE-FOR u1)
(define-constant VOTE-AGAINST u2)
(define-constant VOTE-ABSTAIN u3)

;; Governance parameters
(define-constant MIN-VOTING-PERIOD u144)        ;; ~1 day in blocks
(define-constant MAX-VOTING-PERIOD u4320)       ;; ~30 days in blocks
(define-constant QUORUM-THRESHOLD u20)          ;; 20% minimum participation
(define-constant APPROVAL-THRESHOLD u51)        ;; 51% approval required

;; ============================================
;; Data Variables
;; ============================================

;; Total number of proposals created
(define-data-var proposal-count uint u0)

;; Total registered voters
(define-data-var total-registered-voters uint u0)

;; Total voting power in the system
(define-data-var total-voting-power uint u0)

;; Contract paused state
(define-data-var contract-paused bool false)

;; ============================================
;; Data Maps
;; ============================================

;; Proposal storage
(define-map proposals
    uint  ;; proposal-id
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        bip-number: (optional uint),
        category: (string-ascii 50),
        start-block: uint,
        end-block: uint,
        status: uint,
        votes-for: uint,
        votes-against: uint,
        votes-abstain: uint,
        total-votes: uint,
        executed: bool,
        created-at: uint
    }
)

;; Track votes per proposal per voter
(define-map voter-records
    { proposal-id: uint, voter: principal }
    {
        vote-type: uint,
        voting-power: uint,
        voted-at: uint
    }
)

;; Voter registration and voting power
(define-map registered-voters
    principal
    {
        voting-power: uint,
        registered-at: uint,
        total-proposals-voted: uint
    }
)

;; Authorized proposal creators (for BIP-style governance)
(define-map authorized-proposers
    principal
    bool
)

;; ============================================
;; Private Functions
;; ============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if principal is authorized proposer
(define-private (is-authorized-proposer (proposer principal))
    (or
        (is-eq proposer CONTRACT-OWNER)
        (default-to false (map-get? authorized-proposers proposer))
    )
)

;; Calculate if quorum is met
(define-private (quorum-met (total-votes uint))
    (let (
        (total-power (var-get total-voting-power))
    )
        (if (is-eq total-power u0)
            false
            (>= (* total-votes u100) (* total-power QUORUM-THRESHOLD))
        )
    )
)

;; Calculate if proposal passed
(define-private (proposal-passed (votes-for uint) (total-votes uint))
    (if (is-eq total-votes u0)
        false
        (>= (* votes-for u100) (* total-votes APPROVAL-THRESHOLD))
    )
)

;; ============================================
;; Public Functions - Admin
;; ============================================

;; Register a voter with voting power
(define-public (register-voter (voter principal) (voting-power uint))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> voting-power u0) ERR-ZERO-VOTING-POWER)
        (let (
            (existing-voter (map-get? registered-voters voter))
            (current-total (var-get total-voting-power))
        )
            (match existing-voter
                prev-data
                    ;; Update existing voter
                    (begin
                        (var-set total-voting-power (+ (- current-total (get voting-power prev-data)) voting-power))
                        (map-set registered-voters voter {
                            voting-power: voting-power,
                            registered-at: (get registered-at prev-data),
                            total-proposals-voted: (get total-proposals-voted prev-data)
                        })
                    )
                ;; New voter registration
                (begin
                    (var-set total-registered-voters (+ (var-get total-registered-voters) u1))
                    (var-set total-voting-power (+ current-total voting-power))
                    (map-set registered-voters voter {
                        voting-power: voting-power,
                        registered-at: stacks-block-height,
                        total-proposals-voted: u0
                    })
                )
            )
            (ok true)
        )
    )
)

;; Authorize a proposer
(define-public (authorize-proposer (proposer principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-set authorized-proposers proposer true)
        (ok true)
    )
)

;; Revoke proposer authorization
(define-public (revoke-proposer (proposer principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-delete authorized-proposers proposer)
        (ok true)
    )
)

;; Pause/unpause contract
(define-public (set-contract-paused (paused bool))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-paused paused)
        (ok true)
    )
)

;; ============================================
;; Public Functions - Proposals
;; ============================================

;; Create a new upgrade proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-utf8 500))
    (bip-number (optional uint))
    (category (string-ascii 50))
    (voting-duration uint)
)
    (let (
        (proposal-id (+ (var-get proposal-count) u1))
        (start-block (+ stacks-block-height u1))
        (end-block (+ stacks-block-height voting-duration u1))
    )
        ;; Validations
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-authorized-proposer tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> (len title) u0) ERR-INVALID-TITLE)
        (asserts! (> (len description) u0) ERR-INVALID-DESCRIPTION)
        (asserts! (and (>= voting-duration MIN-VOTING-PERIOD) (<= voting-duration MAX-VOTING-PERIOD)) ERR-INVALID-DURATION)

        ;; Create proposal
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            bip-number: bip-number,
            category: category,
            start-block: start-block,
            end-block: end-block,
            status: STATUS-ACTIVE,
            votes-for: u0,
            votes-against: u0,
            votes-abstain: u0,
            total-votes: u0,
            executed: false,
            created-at: stacks-block-height
        })

        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; Cast a vote on a proposal
(define-public (cast-vote (proposal-id uint) (vote-type uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-info (unwrap! (map-get? registered-voters tx-sender) ERR-NOT-AUTHORIZED))
        (voting-power (get voting-power voter-info))
    )
        ;; Validations
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-VOTING-NOT-ACTIVE)
        (asserts! (>= stacks-block-height (get start-block proposal)) ERR-VOTING-NOT-ACTIVE)
        (asserts! (<= stacks-block-height (get end-block proposal)) ERR-VOTING-ENDED)
        (asserts! (is-none (map-get? voter-records { proposal-id: proposal-id, voter: tx-sender })) ERR-ALREADY-VOTED)
        (asserts! (or (is-eq vote-type VOTE-FOR) (is-eq vote-type VOTE-AGAINST) (is-eq vote-type VOTE-ABSTAIN)) ERR-INVALID-VOTE)
        (asserts! (> voting-power u0) ERR-ZERO-VOTING-POWER)

        ;; Record vote
        (map-set voter-records
            { proposal-id: proposal-id, voter: tx-sender }
            {
                vote-type: vote-type,
                voting-power: voting-power,
                voted-at: stacks-block-height
            }
        )

        ;; Update proposal vote counts
        (map-set proposals proposal-id (merge proposal {
            votes-for: (if (is-eq vote-type VOTE-FOR) (+ (get votes-for proposal) voting-power) (get votes-for proposal)),
            votes-against: (if (is-eq vote-type VOTE-AGAINST) (+ (get votes-against proposal) voting-power) (get votes-against proposal)),
            votes-abstain: (if (is-eq vote-type VOTE-ABSTAIN) (+ (get votes-abstain proposal) voting-power) (get votes-abstain proposal)),
            total-votes: (+ (get total-votes proposal) voting-power)
        }))

        ;; Update voter stats
        (map-set registered-voters tx-sender (merge voter-info {
            total-proposals-voted: (+ (get total-proposals-voted voter-info) u1)
        }))

        (ok true)
    )
)

;; Finalize a proposal after voting ends
(define-public (finalize-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    )
        ;; Validations
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-VOTING-NOT-ACTIVE)
        (asserts! (> stacks-block-height (get end-block proposal)) ERR-VOTING-STILL-ACTIVE)

        ;; Determine final status
        (let (
            (votes-for (get votes-for proposal))
            (total-votes (get total-votes proposal))
            (quorum-reached (quorum-met total-votes))
            (approval-reached (proposal-passed votes-for total-votes))
            (new-status (if (and quorum-reached approval-reached) STATUS-PASSED STATUS-REJECTED))
        )
            (map-set proposals proposal-id (merge proposal {
                status: new-status
            }))
            (ok new-status)
        )
    )
)

;; Mark a passed proposal as executed
(define-public (mark-executed (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    )
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status proposal) STATUS-PASSED) ERR-PROPOSAL-NOT-FINALIZED)
        (asserts! (not (get executed proposal)) ERR-PROPOSAL-NOT-FINALIZED)

        (map-set proposals proposal-id (merge proposal {
            status: STATUS-EXECUTED,
            executed: true
        }))
        (ok true)
    )
)

;; ============================================
;; Read-Only Functions
;; ============================================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get voter registration info
(define-read-only (get-voter-info (voter principal))
    (map-get? registered-voters voter)
)

;; Get vote record for a specific proposal and voter
(define-read-only (get-vote-record (proposal-id uint) (voter principal))
    (map-get? voter-records { proposal-id: proposal-id, voter: voter })
)

;; Get total proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-count)
)

;; Get total registered voters
(define-read-only (get-total-registered-voters)
    (var-get total-registered-voters)
)

;; Get total voting power
(define-read-only (get-total-voting-power)
    (var-get total-voting-power)
)

;; Check if voting is currently active for a proposal
(define-read-only (is-voting-active (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
            (and
                (is-eq (get status proposal) STATUS-ACTIVE)
                (>= stacks-block-height (get start-block proposal))
                (<= stacks-block-height (get end-block proposal))
            )
        false
    )
)

;; Check if an address has voted on a proposal
(define-read-only (has-voted (proposal-id uint) (voter principal))
    (is-some (map-get? voter-records { proposal-id: proposal-id, voter: voter }))
)

;; Check if proposer is authorized
(define-read-only (is-proposer-authorized (proposer principal))
    (is-authorized-proposer proposer)
)

;; Get contract status
(define-read-only (is-paused)
    (var-get contract-paused)
)

;; Get governance parameters
(define-read-only (get-governance-params)
    {
        min-voting-period: MIN-VOTING-PERIOD,
        max-voting-period: MAX-VOTING-PERIOD,
        quorum-threshold: QUORUM-THRESHOLD,
        approval-threshold: APPROVAL-THRESHOLD
    }
)

;; Calculate current vote percentages for a proposal
(define-read-only (get-vote-percentages (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
            (let (
                (total (get total-votes proposal))
            )
                (if (is-eq total u0)
                    (some { for-pct: u0, against-pct: u0, abstain-pct: u0 })
                    (some {
                        for-pct: (/ (* (get votes-for proposal) u100) total),
                        against-pct: (/ (* (get votes-against proposal) u100) total),
                        abstain-pct: (/ (* (get votes-abstain proposal) u100) total)
                    })
                )
            )
        none
    )
)

;; Check if quorum would be met with current votes
(define-read-only (check-quorum-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
            (some (quorum-met (get total-votes proposal)))
        none
    )
)
