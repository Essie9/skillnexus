;; Sign Vault - Decentralized Digital Signature & Document Verification Platform
;; A secure, immutable platform for multi-party document signing and verification

;; Contract Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_DOCUMENT_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_SIGNED (err u102))
(define-constant ERR_DOCUMENT_FINALIZED (err u103))
(define-constant ERR_INVALID_SIGNER (err u104))
(define-constant ERR_DOCUMENT_EXPIRED (err u105))
(define-constant ERR_INSUFFICIENT_SIGNERS (err u106))
(define-constant ERR_INVALID_HASH (err u107))
(define-constant ERR_INVALID_AMOUNT (err u108))

;; Data Variables
(define-data-var document-nonce uint u0)
(define-data-var platform-fee uint u1000000) ;; 1 STX fee in microSTX
(define-data-var contract-paused bool false)

;; Data Maps
(define-map documents
  uint
  {
    creator: principal,
    document-hash: (buff 32),
    title: (string-ascii 100),
    description: (string-utf8 500),
    required-signers: (list 20 principal),
    signatures: (list 20 {signer: principal, timestamp: uint, signature-hash: (buff 32)}),
    expiry-block: uint,
    is-finalized: bool,
    creation-time: uint,
    reward-pool: uint
  }
)

(define-map user-signatures
  {user: principal, document-id: uint}
  {
    signature-hash: (buff 32),
    timestamp: uint,
    is-verified: bool
  }
)

(define-map signer-reputation
  principal
  {
    total-signed: uint,
    successful-completions: uint,
    reliability-score: uint
  }
)

(define-map document-templates
  uint
  {
    name: (string-ascii 50),
    template-hash: (buff 32),
    creator: principal,
    usage-count: uint,
    fee: uint
  }
)

;; Private Functions

;; Verify signature format and hash
(define-private (is-valid-signature-hash (sig-hash (buff 32)))
  (> (len sig-hash) u0)
)

;; Check if user is authorized signer for document
(define-private (is-authorized-signer (document-id uint) (signer principal))
  (match (map-get? documents document-id)
    doc-data 
      (is-some (index-of (get required-signers doc-data) signer))
    false
  )
)

;; Check if document has expired
(define-private (is-document-expired (document-id uint))
  (match (map-get? documents document-id)
    doc-data
      (>= stacks-block-height (get expiry-block doc-data))
    true
  )
)

;; Calculate completion percentage
(define-private (calculate-completion-percentage (signatures-count uint) (required-count uint))
  (if (is-eq required-count u0)
    u0
    (* (/ (* signatures-count u100) required-count) u1)
  )
)

;; Update signer reputation
(define-private (update-signer-reputation (signer principal) (completed bool))
  (let (
    (current-rep (default-to 
      {total-signed: u0, successful-completions: u0, reliability-score: u100}
      (map-get? signer-reputation signer)
    ))
  )
    (map-set signer-reputation signer
      {
        total-signed: (+ (get total-signed current-rep) u1),
        successful-completions: (if completed 
          (+ (get successful-completions current-rep) u1)
          (get successful-completions current-rep)
        ),
        reliability-score: (if (> (get total-signed current-rep) u0)
          (/ (* (get successful-completions current-rep) u100) (get total-signed current-rep))
          u100
        )
      }
    )
  )
)

;; Distribute rewards to signers
(define-private (distribute-rewards (document-id uint))
  (match (map-get? documents document-id)
    doc-data
      (let (
        (reward-per-signer (/ (get reward-pool doc-data) (len (get signatures doc-data))))
      )
        (if (> reward-per-signer u0)
          (fold distribute-reward-to-signer (get signatures doc-data) (ok true))
          (ok true)
        )
      )
    (ok false)
  )
)

(define-private (distribute-reward-to-signer 
  (signature {signer: principal, timestamp: uint, signature-hash: (buff 32)})
  (previous-result (response bool uint))
)
  (match previous-result
    success-val 
      (match (stx-transfer? (var-get platform-fee) tx-sender (get signer signature))
        transfer-success (ok true)
        transfer-error (ok false)
      )
    error-val (err error-val)
  )
)

;; Public Functions

;; Create a new document for signing
(define-public (create-document 
  (document-hash (buff 32))
  (title (string-ascii 100))
  (description (string-utf8 500))
  (required-signers (list 20 principal))
  (expiry-blocks uint)
  (reward-amount uint)
)
  (let (
    (document-id (+ (var-get document-nonce) u1))
    (total-fee (+ (var-get platform-fee) reward-amount))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (> (len document-hash) u0) ERR_INVALID_HASH)
    (asserts! (> (len required-signers) u0) ERR_INSUFFICIENT_SIGNERS)
    (asserts! (> expiry-blocks u0) ERR_DOCUMENT_EXPIRED)
    
    ;; Transfer fee and reward to contract
    (try! (stx-transfer? total-fee tx-sender (as-contract tx-sender)))
    
    ;; Create document entry
    (map-set documents document-id
      {
        creator: tx-sender,
        document-hash: document-hash,
        title: title,
        description: description,
        required-signers: required-signers,
        signatures: (list),
        expiry-block: (+ stacks-block-height expiry-blocks),
        is-finalized: false,
        creation-time: stacks-block-height,
        reward-pool: reward-amount
      }
    )
    
    (var-set document-nonce document-id)
    (print {
      event: "document-created",
      document-id: document-id,
      creator: tx-sender,
      required-signers: (len required-signers)
    })
    (ok document-id)
  )
)

;; Sign a document
(define-public (sign-document (document-id uint) (signature-hash (buff 32)))
  (let (
    (doc-data (unwrap! (map-get? documents document-id) ERR_DOCUMENT_NOT_FOUND))
    (existing-sig (map-get? user-signatures {user: tx-sender, document-id: document-id}))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-authorized-signer document-id tx-sender) ERR_INVALID_SIGNER)
    (asserts! (not (get is-finalized doc-data)) ERR_DOCUMENT_FINALIZED)
    (asserts! (not (is-document-expired document-id)) ERR_DOCUMENT_EXPIRED)
    (asserts! (is-none existing-sig) ERR_ALREADY_SIGNED)
    (asserts! (is-valid-signature-hash signature-hash) ERR_INVALID_HASH)
    
    ;; Add signature to user-signatures map
    (map-set user-signatures 
      {user: tx-sender, document-id: document-id}
      {
        signature-hash: signature-hash,
        timestamp: stacks-block-height,
        is-verified: true
      }
    )
    
    ;; Update document with new signature
    (let (
      (new-signature {signer: tx-sender, timestamp: stacks-block-height, signature-hash: signature-hash})
      (updated-signatures (unwrap! (as-max-len? (append (get signatures doc-data) new-signature) u20) ERR_UNAUTHORIZED))
    )
      (map-set documents document-id
        (merge doc-data {signatures: updated-signatures})
      )
    )
    
    ;; Update signer reputation
    (update-signer-reputation tx-sender false)
    
    (print {
      event: "document-signed",
      document-id: document-id,
      signer: tx-sender,
      timestamp: stacks-block-height
    })
    (ok true)
  )
)

;; Finalize document when all required signatures are collected
(define-public (finalize-document (document-id uint))
  (let (
    (doc-data (unwrap! (map-get? documents document-id) ERR_DOCUMENT_NOT_FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (not (get is-finalized doc-data)) ERR_DOCUMENT_FINALIZED)
    (asserts! 
      (is-eq (len (get signatures doc-data)) (len (get required-signers doc-data))) 
      ERR_INSUFFICIENT_SIGNERS
    )
    
    ;; Mark document as finalized
    (map-set documents document-id
      (merge doc-data {is-finalized: true})
    )
    
    ;; Distribute rewards to all signers
    (try! (distribute-rewards document-id))
    
    ;; Update all signers' reputation for successful completion
    (map update-signer-success (get signatures doc-data))
    
    (print {
      event: "document-finalized",
      document-id: document-id,
      total-signers: (len (get signatures doc-data))
    })
    (ok true)
  )
)

(define-private (update-signer-success (signature {signer: principal, timestamp: uint, signature-hash: (buff 32)}))
  (update-signer-reputation (get signer signature) true)
)

;; Verify a signature for a document
(define-public (verify-signature (document-id uint) (signer principal))
  (let (
    (doc-data (unwrap! (map-get? documents document-id) ERR_DOCUMENT_NOT_FOUND))
    (user-sig (map-get? user-signatures {user: signer, document-id: document-id}))
  )
    (match user-sig
      sig-data (ok {
        is-verified: (get is-verified sig-data),
        signature-hash: (get signature-hash sig-data),
        timestamp: (get timestamp sig-data),
        document-finalized: (get is-finalized doc-data)
      })
      ERR_DOCUMENT_NOT_FOUND
    )
  )
)

;; Create a reusable document template
(define-public (create-template 
  (name (string-ascii 50))
  (template-hash (buff 32))
  (usage-fee uint)
)
  (let (
    (template-id (+ (var-get document-nonce) u1))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (> (len template-hash) u0) ERR_INVALID_HASH)
    
    (map-set document-templates template-id
      {
        name: name,
        template-hash: template-hash,
        creator: tx-sender,
        usage-count: u0,
        fee: usage-fee
      }
    )
    
    (print {
      event: "template-created",
      template-id: template-id,
      creator: tx-sender
    })
    (ok template-id)
  )
)

;; Admin Functions

;; Update platform fee (only contract owner)
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set platform-fee new-fee)
    (print {event: "platform-fee-updated", new-fee: new-fee})
    (ok true)
  )
)

;; Emergency pause (only contract owner)
(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (print {event: "contract-pause-toggled", paused: (var-get contract-paused)})
    (ok true)
  )
)

;; Read-only Functions

;; Get document details
(define-read-only (get-document (document-id uint))
  (map-get? documents document-id)
)

;; Get signer reputation
(define-read-only (get-signer-reputation (signer principal))
  (default-to 
    {total-signed: u0, successful-completions: u0, reliability-score: u100}
    (map-get? signer-reputation signer)
  )
)

;; Get document completion status
(define-read-only (get-document-status (document-id uint))
  (match (map-get? documents document-id)
    doc-data (ok {
      signatures-count: (len (get signatures doc-data)),
      required-count: (len (get required-signers doc-data)),
      completion-percentage: (calculate-completion-percentage 
        (len (get signatures doc-data)) 
        (len (get required-signers doc-data))
      ),
      is-finalized: (get is-finalized doc-data),
      is-expired: (is-document-expired document-id)
    })
    ERR_DOCUMENT_NOT_FOUND
  )
)

;; Get template details
(define-read-only (get-template (template-id uint))
  (map-get? document-templates template-id)
)

;; Get platform configuration
(define-read-only (get-platform-info)
  {
    platform-fee: (var-get platform-fee),
    contract-paused: (var-get contract-paused),
    total-documents: (var-get document-nonce),
    contract-owner: CONTRACT_OWNER
  }
)

;; Check if user has signed a document
(define-read-only (has-user-signed (document-id uint) (user principal))
  (is-some (map-get? user-signatures {user: user, document-id: document-id}))
)