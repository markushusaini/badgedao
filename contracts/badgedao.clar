;; BadgeDAO - Learning DAO Credentialing System
;; Auto-issue badges for verified courses

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-admin (err u101))
(define-constant err-course-exists (err u102))
(define-constant err-course-not-found (err u103))
(define-constant err-badge-exists (err u104))
(define-constant err-badge-not-found (err u105))
(define-constant err-invalid-params (err u106))
(define-constant err-course-inactive (err u107))
(define-constant err-unauthorized (err u108))
(define-constant err-already-admin (err u109))
(define-constant err-not-badge-owner (err u110))

;; Data Variables
(define-data-var contract-initialized bool false)
(define-data-var next-course-id uint u1)
(define-data-var next-badge-id uint u1)
(define-data-var total-courses uint u0)
(define-data-var total-badges-issued uint u0)

;; Data Maps

;; Admin management
(define-map admins principal bool)

;; Course storage
(define-map courses
  uint
  {
    title: (string-utf8 256),
    description: (string-utf8 1024),
    creator: principal,
    created-at: uint,
    active: bool,
    completion-count: uint,
    required-score: uint,
    duration-blocks: uint
  }
)

;; Badge storage
(define-map badges
  uint
  {
    owner: principal,
    course-id: uint,
    issued-at: uint,
    verified: bool,
    issuer: principal,
    score: uint,
    revoked: bool
  }
)

;; Learner badge tracking (learner -> badge-id list)
(define-map learner-badges
  principal
  (list 200 uint)
)

;; Course badge tracking (course-id -> badge-id list)
(define-map course-badges
  uint
  (list 1000 uint)
)

;; Check if learner has badge for specific course
(define-map learner-course-badge
  { learner: principal, course-id: uint }
  uint
)

;; Badge verification status
(define-map badge-verification
  uint
  {
    verified-by: principal,
    verified-at: uint,
    verification-notes: (string-utf8 512)
  }
)

;; Course enrollment tracking
(define-map course-enrollments
  { course-id: uint, learner: principal }
  {
    enrolled-at: uint,
    completed: bool,
    completion-date: uint,
    progress: uint
  }
)

;; Private Functions

(define-private (is-admin (user principal))
  (or 
    (is-eq user contract-owner)
    (default-to false (map-get? admins user))
  )
)

(define-private (validate-string-length (str (string-utf8 256)) (min-len uint) (max-len uint))
  (let ((length (len str)))
    (and (>= length min-len) (<= length max-len))
  )
)

(define-private (add-badge-to-learner (learner principal) (badge-id uint))
  (let (
    (current-badges (default-to (list) (map-get? learner-badges learner)))
  )
    (map-set learner-badges learner (unwrap-panic (as-max-len? (append current-badges badge-id) u200)))
  )
)

(define-private (add-badge-to-course (course-id uint) (badge-id uint))
  (let (
    (current-badges (default-to (list) (map-get? course-badges course-id)))
  )
    (map-set course-badges course-id (unwrap-panic (as-max-len? (append current-badges badge-id) u1000)))
  )
)

(define-private (increment-course-completions (course-id uint))
  (match (map-get? courses course-id)
    course (map-set courses course-id (merge course { completion-count: (+ (get completion-count course) u1) }))
    false
  )
)

;; Public Functions

;; Initialize contract (can only be called once)
(define-public (initialize)
  (begin
    (asserts! (not (var-get contract-initialized)) err-unauthorized)
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set admins contract-owner true)
    (var-set contract-initialized true)
    (ok true)
  )
)

;; Admin Management

(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (is-admin tx-sender) err-not-admin)
    (asserts! (not (is-admin new-admin)) err-already-admin)
    (map-set admins new-admin true)
    (ok true)
  )
)

(define-public (remove-admin (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq admin contract-owner)) err-unauthorized)
    (map-delete admins admin)
    (ok true)
  )
)

;; Course Management

(define-public (create-course 
  (title (string-utf8 256))
  (description (string-utf8 1024))
  (required-score uint)
  (duration-blocks uint)
)
  (let (
    (course-id (var-get next-course-id))
  )
    (asserts! (is-admin tx-sender) err-not-admin)
    (asserts! (> (len title) u0) err-invalid-params)
    (asserts! (> (len description) u0) err-invalid-params)
    (asserts! (is-none (map-get? courses course-id)) err-course-exists)
    
    (map-set courses course-id {
      title: title,
      description: description,
      creator: tx-sender,
      created-at: stacks-block-height,
      active: true,
      completion-count: u0,
      required-score: required-score,
      duration-blocks: duration-blocks
    })
    
    (var-set next-course-id (+ course-id u1))
    (var-set total-courses (+ (var-get total-courses) u1))
    (ok course-id)
  )
)

(define-public (update-course-status (course-id uint) (active bool))
  (let (
    (course (unwrap! (map-get? courses course-id) err-course-not-found))
  )
    (asserts! (is-admin tx-sender) err-not-admin)
    (map-set courses course-id (merge course { active: active }))
    (ok true)
  )
)

(define-public (update-course-details
  (course-id uint)
  (title (string-utf8 256))
  (description (string-utf8 1024))
  (required-score uint)
)
  (let (
    (course (unwrap! (map-get? courses course-id) err-course-not-found))
  )
    (asserts! (is-admin tx-sender) err-not-admin)
    (asserts! (> (len title) u0) err-invalid-params)
    (asserts! (> (len description) u0) err-invalid-params)
    
    (map-set courses course-id (merge course {
      title: title,
      description: description,
      required-score: required-score
    }))
    (ok true)
  )
)

;; Enrollment Functions

(define-public (enroll-in-course (course-id uint))
  (let (
    (course (unwrap! (map-get? courses course-id) err-course-not-found))
    (enrollment-key { course-id: course-id, learner: tx-sender })
  )
    (asserts! (get active course) err-course-inactive)
    (asserts! (is-none (map-get? course-enrollments enrollment-key)) err-invalid-params)
    
    (map-set course-enrollments enrollment-key {
      enrolled-at: stacks-block-height,
      completed: false,
      completion-date: u0,
      progress: u0
    })
    (ok true)
  )
)

(define-public (update-progress (course-id uint) (progress uint))
  (let (
    (enrollment-key { course-id: course-id, learner: tx-sender })
    (enrollment (unwrap! (map-get? course-enrollments enrollment-key) err-invalid-params))
  )
    (asserts! (<= progress u100) err-invalid-params)
    (map-set course-enrollments enrollment-key (merge enrollment { progress: progress }))
    (ok true)
  )
)

;; Badge Issuance

(define-public (issue-badge (learner principal) (course-id uint) (score uint))
  (let (
    (badge-id (var-get next-badge-id))
    (course (unwrap! (map-get? courses course-id) err-course-not-found))
    (badge-key { learner: learner, course-id: course-id })
  )
    (asserts! (is-admin tx-sender) err-not-admin)
    (asserts! (get active course) err-course-inactive)
    (asserts! (is-none (map-get? learner-course-badge badge-key)) err-badge-exists)
    (asserts! (>= score (get required-score course)) err-invalid-params)
    
    ;; Create badge
    (map-set badges badge-id {
      owner: learner,
      course-id: course-id,
      issued-at: stacks-block-height,
      verified: true,
      issuer: tx-sender,
      score: score,
      revoked: false
    })
    
    ;; Track badge relationships
    (map-set learner-course-badge badge-key badge-id)
    (add-badge-to-learner learner badge-id)
    (add-badge-to-course course-id badge-id)
    (increment-course-completions course-id)
    
    ;; Update enrollment
    (match (map-get? course-enrollments { course-id: course-id, learner: learner })
      enrollment (map-set course-enrollments { course-id: course-id, learner: learner }
                    (merge enrollment { completed: true, completion-date: stacks-block-height }))
      true
    )
    
    (var-set next-badge-id (+ badge-id u1))
    (var-set total-badges-issued (+ (var-get total-badges-issued) u1))
    (ok badge-id)
  )
)

(define-public (issue-badge-batch (recipients (list 50 { learner: principal, course-id: uint, score: uint })))
  (begin
    (asserts! (is-admin tx-sender) err-not-admin)
    (ok (map issue-badge-helper recipients))
  )
)

(define-private (issue-badge-helper (recipient { learner: principal, course-id: uint, score: uint }))
  (unwrap-panic (issue-badge (get learner recipient) (get course-id recipient) (get score recipient)))
)

;; Badge Verification and Management

(define-public (verify-badge-with-notes (badge-id uint) (notes (string-utf8 512)))
  (let (
    (badge (unwrap! (map-get? badges badge-id) err-badge-not-found))
  )
    (asserts! (is-admin tx-sender) err-not-admin)
    (map-set badge-verification badge-id {
      verified-by: tx-sender,
      verified-at: stacks-block-height,
      verification-notes: notes
    })
    (map-set badges badge-id (merge badge { verified: true }))
    (ok true)
  )
)

(define-public (revoke-badge (badge-id uint))
  (let (
    (badge (unwrap! (map-get? badges badge-id) err-badge-not-found))
  )
    (asserts! (is-admin tx-sender) err-not-admin)
    (map-set badges badge-id (merge badge { revoked: true, verified: false }))
    (ok true)
  )
)

(define-public (restore-badge (badge-id uint))
  (let (
    (badge (unwrap! (map-get? badges badge-id) err-badge-not-found))
  )
    (asserts! (is-admin tx-sender) err-not-admin)
    (asserts! (get revoked badge) err-invalid-params)
    (map-set badges badge-id (merge badge { revoked: false, verified: true }))
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-course (course-id uint))
  (map-get? courses course-id)
)

(define-read-only (get-badge (badge-id uint))
  (map-get? badges badge-id)
)

(define-read-only (get-learner-badges (learner principal))
  (default-to (list) (map-get? learner-badges learner))
)

(define-read-only (get-course-badges (course-id uint))
  (default-to (list) (map-get? course-badges course-id))
)

(define-read-only (has-badge (learner principal) (course-id uint))
  (is-some (map-get? learner-course-badge { learner: learner, course-id: course-id }))
)

(define-read-only (verify-badge (badge-id uint))
  (match (map-get? badges badge-id)
    badge (ok (and (get verified badge) (not (get revoked badge))))
    err-badge-not-found
  )
)

(define-read-only (get-badge-verification (badge-id uint))
  (map-get? badge-verification badge-id)
)

(define-read-only (check-admin (user principal))
  (is-admin user)
)

(define-read-only (get-enrollment (course-id uint) (learner principal))
  (map-get? course-enrollments { course-id: course-id, learner: learner })
)

(define-read-only (get-course-badge-count (course-id uint))
  (match (map-get? courses course-id)
    course (ok (get completion-count course))
    err-course-not-found
  )
)

(define-read-only (get-total-courses)
  (ok (var-get total-courses))
)

(define-read-only (get-total-badges)
  (ok (var-get total-badges-issued))
)

(define-read-only (get-learner-badge-for-course (learner principal) (course-id uint))
  (map-get? learner-course-badge { learner: learner, course-id: course-id })
)

(define-read-only (is-course-active (course-id uint))
  (match (map-get? courses course-id)
    course (ok (get active course))
    err-course-not-found
  )
)

(define-read-only (get-badge-details (badge-id uint))
  (let (
    (badge (unwrap! (map-get? badges badge-id) err-badge-not-found))
    (course (unwrap! (map-get? courses (get course-id badge)) err-course-not-found))
  )
    (ok {
      badge: badge,
      course: course,
      verification: (map-get? badge-verification badge-id)
    })
  )
)

(define-read-only (get-contract-info)
  (ok {
    initialized: (var-get contract-initialized),
    total-courses: (var-get total-courses),
    total-badges: (var-get total-badges-issued),
    next-course-id: (var-get next-course-id),
    next-badge-id: (var-get next-badge-id),
    contract-owner: contract-owner
  })
)

;; title: badgedao
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

