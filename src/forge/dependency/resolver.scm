(define-module (forge dependency resolver)
  #:use-module (forge dependency types)
  #:use-module (forge package)
  #:use-module (forge version)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-9)
  #:export (resolve-dependencies
             build-plan?
             build-plan-packages
             build-plan-edges
             dependency-edge?
             dependency-edge-source
             dependency-edge-target
             dependency-edge-kind))

(define-record-type <build-plan>
  (make-build-plan packages edges)
  build-plan?
  (packages build-plan-packages)
  (edges build-plan-edges))

(define-record-type <dependency-edge>
  (make-dependency-edge source target kind)
  dependency-edge?
  (source dependency-edge-source)
  (target dependency-edge-target)
  (kind dependency-edge-kind))

(define (newer-package? left right)
  (> (version-compare (package-version left)
                      (package-version right))
     0))

(define (build-edges packages selected)
  (append-map
    (lambda (package)
      (map
        (lambda (dependency)
          (make-dependency-edge
            package
            (assoc-ref selected (dependency-name dependency))
            (dependency-kind dependency)))
        (package-dependencies package)))
    packages))

;; The goal includes the remaining branches of the graph, so a failure
;; there can also trigger another candidate for this dependency.
(define (try-candidates candidates goal)
  (let loop ((remaining candidates) (first-failure #f))
    (catch 'dependency-resolution-error
           (lambda () (goal (car remaining)))
           (lambda (key . details)
             (let ((failure (or first-failure details)))
               (if (null? (cdr remaining))
                 (apply throw key failure)
                 (loop (cdr remaining) failure)))))))

(define (resolve-dependencies catalog root)
  (define (visit-package package ancestors selected order continue)
    (let ((name (package-name package)))
      (visit-dependencies
        (package-dependencies package)
        (cons name ancestors)
        (acons name package selected)
        order
        (lambda (selected order)
          (continue selected (cons package order))))))

  (define (visit-dependencies dependencies ancestors selected order continue)
    (if (null? dependencies)
      (continue selected order)
      (let* ((dependency (car dependencies))
             (name (dependency-name dependency))
             (constraint (dependency-constraint dependency))
             (chosen (assoc-ref selected name)))
        (define (visit-rest selected order)
          (visit-dependencies (cdr dependencies)
                              ancestors selected order continue))
        (define (matches? package)
          (version-satisfies? (package-version package) constraint))
        (define (fail reason . details)
          (apply throw 'dependency-resolution-error
                 reason (reverse (cons name ancestors)) details))

        (cond
          ((and chosen (not (matches? chosen)))
           (fail 'version-conflict (package-version chosen) constraint))

          ((member name ancestors)
           (fail 'dependency-cycle))

          (chosen
            (visit-rest selected order))

          (else
            (let* ((available (package-catalog-find catalog name))
                   (matching (filter matches? available)))
              (when (null? available)
                (fail 'missing-package))
              (when (null? matching)
                (fail 'version-conflict (map package-version available) constraint))
              (try-candidates
                (sort matching newer-package?)
                (lambda (candidate)
                  (visit-package candidate ancestors selected order visit-rest)))))))))

  (unless (package-catalog? catalog)
    (error "expected a package catalog" catalog))

  (unless (package? root)
    (error "expected a root package" root))

  (visit-package root '() '() '()
                 (lambda (selected order)
                   (let ((packages (reverse order)))
                     (make-build-plan packages (build-edges packages selected))))))
