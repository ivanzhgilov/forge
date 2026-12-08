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
             dependency-edge-kind
             dependency-edge-representation))

(define-record-type <build-plan>
  (make-build-plan packages edges)
  build-plan?
  (packages build-plan-packages)
  (edges build-plan-edges))

(define-record-type <dependency-edge>
  (make-dependency-edge source target kind representation)
  dependency-edge?
  (source dependency-edge-source)
  (target dependency-edge-target)
  (kind dependency-edge-kind)
  (representation dependency-edge-representation))

(define (newer-package? left right)
  (> (version-compare (package-version left)
                      (package-version right))
     0))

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
  (define (available-versions name)
    (let ((packages (package-catalog-find catalog name)))
      (if (string=? name (package-name root))
        (cons root
              (remove
                (lambda (package)
                  (zero? (version-compare (package-version package)
                                          (package-version root))))
                packages))
        packages)))

  (define (search version-budget on-limit)
    (define (visit-package package ancestors selected order remaining continue)
      (let ((ancestors (cons package ancestors)))
        (define (visit-dependencies dependencies selected order remaining edges)
          (if (null? dependencies)
            (continue selected
              (cons (cons package (reverse edges)) order)
              remaining)
            (let* ((dependency (car dependencies))
                   (name (dependency-name dependency))
                   (constraint (dependency-constraint dependency))
                   (available (available-versions name))
                   (matching
                     (filter
                       (lambda (candidate)
                         (version-satisfies? (package-version candidate) constraint))
                       available))
                   (extra-version?
                     (any (lambda (item) (string=? name (package-name item)))
                          selected)))

              (define (fail reason . details)
                (apply throw 'dependency-resolution-error
                       reason (reverse (cons name (map package-name ancestors)))
                       details))

              (when (null? available)
                (fail 'missing-package))
              (when (null? matching)
                (fail 'version-conflict (map package-version available) constraint))

              (try-candidates
                (sort matching newer-package?)
                (lambda (candidate)
                  (define (visit-rest selected order remaining)
                    (visit-dependencies
                      (cdr dependencies) selected order remaining
                      (cons (make-dependency-edge
                              package candidate
                              (dependency-kind dependency)
                              (dependency-representation dependency))
                            edges)))

                  (cond
                    ((memq candidate ancestors)
                     (fail 'dependency-cycle))
                    ((memq candidate selected)
                     (visit-rest selected order remaining))
                    ((and extra-version? (zero? remaining))
                     (on-limit)
                     (fail 'version-limit))
                    (else
                      (visit-package candidate ancestors (cons candidate selected)
                                     order
                                     (if extra-version? (- remaining 1) remaining)
                                     visit-rest))))))))

        (visit-dependencies (package-dependencies package)
                            selected order remaining '())))

    (visit-package root '() (list root) '() version-budget
                   (lambda (selected order remaining)
                     (let ((entries (reverse order)))
                       (make-build-plan (map car entries) (append-map cdr entries))))))

  (unless (package-catalog? catalog)
    (error "expected a package catalog" catalog))

  (unless (package? root)
    (error "expected a root package" root))

  (let loop ((budget 0))
    (let ((limit-reached? #f))
      (catch 'dependency-resolution-error
             (lambda ()
               (search budget (lambda () (set! limit-reached? #t))))
             (lambda (key . details)
               (if limit-reached?
                 (loop (+ budget 1))
                 (apply throw key details)))))))
