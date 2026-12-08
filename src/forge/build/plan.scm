(define-module (forge build plan)
  #:use-module (forge build local)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge profile)
  #:use-module (forge store)
  #:use-module (forge version)
  #:use-module (srfi srfi-13)
  #:use-module (srfi srfi-1)
  #:export (build-plan))

(define (profile-input? edge)
  (eq? 'profile (dependency-edge-representation edge)))

(define (package-output outputs package)
  (or (assq-ref outputs package)
      (error "build plan dependency has no output" package)))

(define (input-digest plan outputs edge)
  (define (identity-of package)
    (list (package-name package)
          (version->string (package-version package))
          (basename (package-output outputs package))))
  (define (entry package)
    ;; Record the resolved bindings as well as the files used by each layout.
    (list (identity-of package) (package-layout package)
          (filter-map
            (lambda (binding)
              (and (eq? package (dependency-edge-source binding))
                   (eq? 'runtime (dependency-edge-kind binding))
                   (identity-of (dependency-edge-target binding))))
            (build-plan-edges plan))))
  (let ((target (dependency-edge-target edge)))
    (if (profile-input? edge)
      (profile-input-hash (map entry (runtime-packages plan (list target))))
      (basename (package-output outputs target)))))

(define (build-with-inputs plan package outputs edges source-root destination)
  (let ((temporary #f)
        (profiles '()))
    (define (input-path edge)
      (let ((target (dependency-edge-target edge)))
        (if (profile-input? edge)
          (or (assq-ref profiles target)
              (let ((path (create-profile
                            plan (list target) outputs
                            (string-append temporary "/" (number->string (length profiles))))))
                (set! profiles (acons target path profiles))
                path))
          (package-output outputs target))))
    (define (paths kind)
      (map-in-order input-path
                    (filter (lambda (edge) (eq? kind (dependency-edge-kind edge))) edges)))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (when (any profile-input? edges)
          (set! temporary (mkdtemp (string-append (dirname destination)
                                                  "/.forge-inputs-XXXXXX"))))
        (build-package package destination #:source-root source-root
                       #:build-inputs (paths 'build)
                       #:runtime-inputs (paths 'runtime)))
      (lambda ()
        (when (and temporary (not (zero? (system* "rm" "-rf" "--" temporary))))
          (error "unable to clean dependency profiles" temporary))))))

(define (absolute-destination path)
  (let ((parent (canonicalize-path (dirname path))))
    (string-append (if (string=? parent "/") "" parent) "/" (basename path))))

(define (within-directory? path directory)
  (or (string=? path directory)
      (string-prefix? (if (string=? directory "/") "/" (string-append directory "/"))
                      path)))

(define (build-package-from-store package destination source-root store-root
                                  plan outputs edges build)
  (define (digests kind)
    (filter-map (lambda (edge)
                  (and (eq? kind (dependency-edge-kind edge))
                       (input-digest plan outputs edge)))
                edges))
  (let* ((source (package-source package))
         (source-directory
           (canonicalize-path (if (string-prefix? "/" source)
                                source
                                (string-append source-root "/" source))))
         (build-digests (digests 'build))
         (runtime-digests (digests 'runtime)))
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
                       (let ((output (build (string-append temporary "/output"))))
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
                     (build (lambda (path)
                              (build-with-inputs plan package outputs package-edges
                                                 source-root path)))
                     (output
                       (if store
                         (build-package-from-store package destination source-root store
                                                   plan outputs package-edges build)
                         (build destination))))
                (loop (cdr remaining) (+ number 1)
                      (acons package output outputs)))))))
      (lambda ()
        (unless complete?
          (unless (zero? (system* "rm" "-rf" "--" output-root))
            (error "unable to clean build plan output" output-root)))))))
