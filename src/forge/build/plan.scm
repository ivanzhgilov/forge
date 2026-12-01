(define-module (forge build plan)
  #:use-module (forge build local)
  #:use-module (forge dependency)
  #:use-module (srfi srfi-1)
  #:export (build-plan))

(define (input-paths edges kind outputs)
  (filter-map
    (lambda (edge)
      (and (eq? kind (dependency-edge-kind edge))
           (or (assq-ref outputs (dependency-edge-target edge))
               (error "build plan dependency has no output"
                      (dependency-edge-target edge)))))
    edges))

(define* (build-plan plan output-root #:key (source-root (getcwd)))
  (unless (build-plan? plan)
    (error "expected a build plan" plan))
  (unless (and (string? output-root) (not (string=? output-root "")))
    (error "expected a build plan output directory path" output-root))

  (mkdir output-root)
  (let ((complete? #f))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (let ((root (canonicalize-path output-root))
              (edges (build-plan-edges plan)))
          (let loop ((remaining (build-plan-packages plan))
                     (number 1)
                     (outputs '()))
            (if (null? remaining)
              (let ((result (reverse outputs)))
                (set! complete? #t)
                result)
              (let* ((package (car remaining))
                     (package-edges
                       (filter (lambda (edge)
                                 (eq? package (dependency-edge-source edge)))
                               edges))
                     (destination (string-append root "/package-" (number->string number)))
                     (output
                       (build-package package destination
                                      #:source-root source-root
                                      #:build-inputs (input-paths package-edges 'build outputs)
                                      #:runtime-inputs (input-paths package-edges 'runtime outputs))))
                (loop (cdr remaining) (+ number 1)
                      (acons package output outputs)))))))
      (lambda ()
        (unless complete?
          (unless (zero? (system* "rm" "-rf" "--" output-root))
            (error "unable to clean build plan output" output-root)))))))
