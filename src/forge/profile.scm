(define-module (forge profile)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge package rules)
  #:use-module (forge version)
  #:use-module (ice-9 ftw)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-13)
  #:export (create-profile runtime-packages))

(define (runtime-packages plan roots)
  (let ((visited (make-hash-table))
        (edges (build-plan-edges plan)))
    (define (visit package)
      (unless (hashq-ref visited package)
        (hashq-set! visited package #t)
        (for-each
          (lambda (edge)
            (when (and (eq? package (dependency-edge-source edge))
                       (eq? 'runtime (dependency-edge-kind edge)))
              (visit (dependency-edge-target edge))))
          edges)))
    (for-each visit roots)
    (filter (lambda (package) (hashq-ref visited package))
            (build-plan-packages plan))))

(define (existing-path? path)
  (catch 'system-error
         (lambda () (lstat path) #t)
         (lambda args
           (if (= ENOENT (system-error-errno args))
             #f
             (apply throw args)))))

(define (package-label package)
  (string-append (package-name package) "@"
                 (version->string (package-version package))))

(define (layout-source package spec plan outputs)
  (match spec
         (('output path) (checked-file (assq-ref outputs package) path))
         (('dependency name path)
          (let ((edge (find (lambda (edge)
                              (and (eq? package (dependency-edge-source edge))
                                   (eq? 'runtime (dependency-edge-kind edge))
                                   (string=? name (package-name (dependency-edge-target edge)))))
                            (build-plan-edges plan))))
            (unless edge (error "missing runtime layout dependency" name))
            (checked-file (assq-ref outputs (dependency-edge-target edge)) path)))))

(define (write-launcher path name)
  (call-with-output-file path
                         (lambda (port)
                           (display "#!/bin/sh\n" port)
                           (format port "exec \"${0%/*}/../libexec/\"'~a'\"/${0##*/}\" \"$@\"\n"
                                   (string-join (string-split name #\') "'\\''"))))
  (chmod path #o755))

(define (add-output package output profile entries plan outputs)
  (define layout (package-layout package))
  (define private (string-append "libexec/" (package-name package) "/"))

  (define (add-entry relative type source create)
    (match (hash-ref entries relative)
           (#f
            (create (string-append profile "/" relative))
            (hash-set! entries relative (list type package source)))
           ((previous-type previous-package previous-source)
            (unless (or (and (eq? type 'directory) (eq? previous-type 'directory))
                        (and source (equal? source previous-source)))
              (error "profile path conflict" relative
                     (package-label previous-package) (package-label package))))))

  (define (add-private name source)
    (let ((relative (string-append private name)))
      (let loop ((parent (dirname relative)))
        (unless (string=? parent ".")
          (loop (dirname parent))
          (add-entry parent 'directory #f mkdir)))
      (add-entry relative 'symlink source (lambda (path) (symlink source path)))))

  (define (visit-directory source prefix)
    (let ((names (scandir source
                          (lambda (name) (not (member name '("." ".."))))
                          string<?)))
      (unless names
        (error "unable to list package output" source))
      (for-each
        (lambda (name)
          (visit (string-append source "/" name) (string-append prefix name)))
        names)))

  (define (visit source relative)
    (let* ((metadata (lstat source))
           (type (stat:type metadata)))
      (cond
        ((eq? type 'directory)
         (add-entry relative type #f mkdir)
         (visit-directory source (string-append relative "/")))
        ((and (pair? layout) (eq? type 'regular)
              (string=? (dirname relative) "bin")
              (not (zero? (logand #o111 (stat:perms metadata)))))
         (add-private (basename relative) source)
         (add-entry relative 'launcher #f
                    (lambda (path) (write-launcher path (package-name package)))))
        ((memq type '(regular symlink))
         (add-entry relative type source (lambda (path) (symlink source path))))
        (else (error "unsupported entry in package output" source type)))))

  (visit-directory output "")
  (for-each
    (match-lambda
      ((target spec) (add-private target (layout-source package spec plan outputs))))
    layout))

(define (create-profile plan roots outputs destination)
  (unless (build-plan? plan)
    (error "expected a build plan" plan))
  (unless (and (list? roots) (pair? roots)
               (every (lambda (package) (memq package (build-plan-packages plan)))
                      roots))
    (error "expected at least one root package from the build plan" roots))
  (unless (and (string? destination) (not (string-null? destination)))
    (error "expected a profile destination path" destination))

  (let* ((parent (canonicalize-path (dirname destination)))
         (prefix (if (string=? parent "/") "/" (string-append parent "/")))
         (destination (string-append prefix (basename destination)))
         (packages (runtime-packages plan roots))
         (selected-outputs
           (map (lambda (package)
                  (let ((path (assq-ref outputs package)))
                    (unless path
                      (error "package has no build output" (package-label package)))
                    (let ((output (canonicalize-path path)))
                      (unless (eq? 'directory (stat:type (stat output)))
                        (error "expected a package output directory" path))
                      (when (string-prefix?
                              (if (string=? output "/") "/" (string-append output "/"))
                              destination)
                        (error "profile must be outside the package output directory" output))
                      (cons package output))))
                packages)))
    (when (existing-path? destination)
      (error "profile destination already exists" destination))
    (let* ((temporary (mkdtemp (string-append prefix ".forge-profile-XXXXXX")))
           (profile (string-append temporary "/profile"))
           (entries (make-hash-table)))
      (dynamic-wind
        (lambda () #t)
        (lambda ()
          (mkdir profile)
          (for-each (lambda (output)
                      (add-output (car output) (cdr output) profile entries
                                  plan selected-outputs))
                    selected-outputs)
          (unless (and (zero? (system* "mv" "-nT" "--" profile destination))
                       (not (existing-path? profile)))
            (error "unable to publish profile" destination))
          destination)
        (lambda ()
          (unless (zero? (system* "rm" "-rf" "--" temporary))
            (error "unable to clean profile staging directory" temporary)))))))
