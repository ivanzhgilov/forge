(define-module (forge build local)
  #:use-module (forge package)
  #:use-module (srfi srfi-13)
  #:export (build-package))

(define (directory-child directory name)
  (string-append (if (string-suffix? "/" directory)
                   directory
                   (string-append directory "/"))
                 name))

(define (existing-path? path)
  (catch 'system-error
         (lambda () (lstat path) #t)
         (lambda args
           (if (= (system-error-errno args) ENOENT)
             #f
             (apply throw args)))))

(define (run-command command message)
  (let ((status (apply system* command)))
    (unless (zero? status)
      (error message command
             (or (status:exit-val status) (status:term-sig status) status)))))

(define (run-build-command command work result)
  (let ((status
          (apply system* "/bin/sh" "-c"
                 "cd \"$1\" || exit 1
                 export FORGE_OUT=\"$2\"
                 shift 2
                 exec \"$@\""
                 "forge-build" work result command)))
    (unless (zero? status)
      (error "package build command failed" command
             (or (status:exit-val status) (status:term-sig status) status)))))

(define* (build-package package output-directory #:key (source-root (getcwd)))
  (unless (package? package)
    (error "expected a package" package))
  (unless (and (string? output-directory)
               (not (string-null? output-directory)))
    (error "expected an output directory path" output-directory))
  (when (null? (package-build-commands package))
    (error "package has no build commands" (package-name package)))

  (let* ((package-path (package-source package))
         (source (canonicalize-path
                   (if (string-prefix? "/" package-path)
                     package-path
                     (directory-child source-root package-path))))
         (parent (canonicalize-path (dirname output-directory)))
         (destination (directory-child parent (basename output-directory))))
    (unless (eq? 'directory (stat:type (stat source)))
      (error "package source must be a directory" source))
    (when (or (string=? parent source)
              (string-prefix? (directory-child source "") parent))
      (error "build output must be outside the package source directory"
             destination))
    (when (existing-path? destination)
      (error "build output already exists" destination))

    (let* ((temporary (mkdtemp (directory-child parent ".forge-build-XXXXXX")))
           (work (directory-child temporary "work"))
           (result (directory-child temporary "result")))
      (dynamic-wind
        (lambda () #t)
        (lambda ()
          (run-command (list "cp" "-a" "--" source work)
                       "unable to copy package source")
          (mkdir result)
          (for-each (lambda (command) (run-build-command command work result))
                    (package-build-commands package))
          (unless (eq? 'directory (stat:type (lstat result)))
            (error "build output must be a directory" result))
          (run-command (list "mv" "-nT" "--" result destination)
                       "unable to publish build output")
          (when (existing-path? result)
            (error "build output already exists" destination))
          destination)
        (lambda ()
          (run-command (list "rm" "-rf" "--" temporary)
                       "unable to clean build directory"))))))
