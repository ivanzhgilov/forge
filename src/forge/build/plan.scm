(define-module (forge build plan)
  #:use-module (forge build local)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge store)
  #:use-module (srfi srfi-13)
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

(define (absolute-destination path)
  (let ((parent (canonicalize-path (dirname path))))
    (string-append (if (string=? parent "/") "" parent) "/" (basename path))))

(define (within-directory? path directory)
  (or (string=? path directory)
      (string-prefix? (if (string=? directory "/") "/" (string-append directory "/"))
                      path)))

(define (build-package-from-store package destination source-root store-root
                                  build-inputs runtime-inputs)
  (let* ((source (package-source package))
         (source-directory
           (canonicalize-path (if (string-prefix? "/" source)
                                source
                                (string-append source-root "/" source))))
         (build-digests (map basename build-inputs))
         (runtime-digests (map basename runtime-inputs)))
    (define (package-key)
      (build-key package #:source-root source-root
                 #:build-inputs build-digests #:runtime-inputs runtime-digests))

    (when (within-directory? store-root source-directory)
      (error "store must be outside the package source directory" store-root))
    (let* ((key (package-key))
           (object
             (or (store-lookup store-root key)
                 (let ((temporary (mkdtemp
                                    (string-append (dirname destination)
                                                   "/.store-build-XXXXXX"))))
                   (dynamic-wind
                     (lambda () #t)
                     (lambda ()
                       (let ((output
                               (build-package package (string-append temporary "/output")
                                              #:source-root source-root
                                              #:build-inputs build-inputs
                                              #:runtime-inputs runtime-inputs)))
                         (unless (string=? key (package-key))
                           (error "package sources changed during build"
                                  (package-name package)))
                         (canonicalize-path (store-publish store-root key output))))
                     (lambda ()
                       (unless (zero? (system* "rm" "-rf" "--" temporary))
                         (error "unable to clean store build output" temporary))))))))
      (symlink object destination)
      object)))

(define* (build-plan plan output-root #:key (source-root (getcwd)) (store-root #f))
  (unless (build-plan? plan)
    (error "expected a build plan" plan))
  (unless (and (string? output-root) (not (string=? output-root "")))
    (error "expected a build plan output directory path" output-root))

  (unless (or (not store-root)
              (and (string? store-root) (not (string-null? store-root))))
    (error "expected a store directory path" store-root))
  (let ((store (and store-root (absolute-destination store-root)))
        (complete? #f))
    (when (and store (within-directory? store (absolute-destination output-root)))
      (error "store must be outside the build plan output directory" store))
    (mkdir output-root)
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
                     (build-inputs (input-paths package-edges 'build outputs))
                     (runtime-inputs (input-paths package-edges 'runtime outputs))
                     (output
                       (if store
                         (build-package-from-store package destination source-root store
                                                   build-inputs runtime-inputs)
                         (build-package package destination
                                        #:source-root source-root
                                        #:build-inputs build-inputs
                                        #:runtime-inputs runtime-inputs))))
                (loop (cdr remaining) (+ number 1)
                      (acons package output outputs)))))))
      (lambda ()
        (unless complete?
          (unless (zero? (system* "rm" "-rf" "--" output-root))
            (error "unable to clean build plan output" output-root)))))))
