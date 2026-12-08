(define-module (forge build local)
  #:use-module (forge package)
  #:use-module (forge package rules)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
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

(define (absolute-input-path? path)
  (and (string? path) (string-prefix? "/" path)))

(define (input-environment prefix paths)
  (let ((count (length paths)))
    (cons (string-append prefix "_COUNT=" (number->string count))
          (map (lambda (path index)
                 (string-append prefix "_" (number->string index) "=" path))
               paths
               (iota count 1)))))

(define (run-build-command command work result environment)
  (let ((status
          (apply system* "/bin/sh" "-c"
                 "cd \"$1\" || exit 1
                 export FORGE_OUT=\"$2\"
                 remaining=$3
                 shift 3
                 while [ \"$remaining\" -gt 0 ]; do
                 export \"$1\" || exit 1
                 shift
                 remaining=$((remaining - 1))
                 done
                 exec \"$@\""
                 "forge-build" work result
                 (number->string (length environment))
                 (append environment command))))
    (unless (zero? status)
      (error "package build command failed" command
             (or (status:exit-val status) (status:term-sig status) status)))))

(define (install-files rules work result)
  (for-each
    (match-lambda
      ((source target mode)
       (let ((input (checked-file work source))
             (output (directory-child result target)))
         (fold (lambda (part parent)
                 (let ((path (directory-child parent part)))
                   (unless (existing-path? path) (mkdir path))
                   (unless (eq? 'directory (stat:type (lstat path)))
                     (error "invalid installation directory" path))
                   path))
               result (drop-right (string-split target #\/) 1))
         (when (existing-path? output)
           (error "installation target already exists" target))
         (run-command (list "install" "-T" "-m" mode "--" input output)
                      "unable to install package file"))))
    (installation-plan rules)))

(define* (build-package package output-directory
                        #:key (source-root (getcwd))
                        (build-inputs '()) (runtime-inputs '()))
  (unless (package? package)
    (error "expected a package" package))
  (unless (and (string? output-directory)
               (not (string-null? output-directory)))
    (error "expected an output directory path" output-directory))
  (unless (and (list? build-inputs) (every absolute-input-path? build-inputs)
               (list? runtime-inputs) (every absolute-input-path? runtime-inputs))
    (error "expected lists of absolute build and runtime input paths"
           build-inputs runtime-inputs))
  (when (and (null? (package-build-commands package))
             (null? (package-install package)))
    (error "package has no build commands" (package-name package)))

  (let* ((package-path (package-source package))
         (file-name (package-source-file-name package))
         (source (canonicalize-path
                   (if (string-prefix? "/" package-path)
                     package-path
                     (directory-child source-root package-path))))
         (parent (canonicalize-path (dirname output-directory)))
         (destination (directory-child parent (basename output-directory))))
    (unless (eq? (if file-name 'regular 'directory) (stat:type (stat source)))
      (error (if file-name "package source must be a regular file"
               "package source must be a directory")
             source))
    (when (or (string=? parent source)
              (string-prefix? (directory-child source "") parent))
      (error "build output must be outside the package source directory"
             destination))
    (when (existing-path? destination)
      (error "build output already exists" destination))

    (let* ((environment (append (input-environment "FORGE_BUILD_INPUT" build-inputs)
                                (input-environment "FORGE_RUNTIME_INPUT" runtime-inputs)))
           (temporary (mkdtemp (directory-child parent ".forge-build-XXXXXX")))
           (work (directory-child temporary "work"))
           (result (directory-child temporary "result")))
      (dynamic-wind
        (lambda () #t)
        (lambda ()
          (if file-name
            (begin
              (mkdir work)
              (run-command (list "cp" "-pT" "--" source (directory-child work file-name))
                           "unable to copy package source file"))
            (run-command (list "cp" "-a" "--" source work)
                         "unable to copy package source"))
          (mkdir result)
          (for-each (lambda (command) (run-build-command command work result environment))
                    (package-build-commands package))
          (unless (eq? 'directory (stat:type (lstat result)))
            (error "build output must be a directory" result))
          (install-files (package-install package) work result)
          (run-command (list "mv" "-nT" "--" result destination)
                       "unable to publish build output")
          (when (existing-path? result)
            (error "build output already exists" destination))
          destination)
        (lambda ()
          (run-command (list "rm" "-rf" "--" temporary)
                       "unable to clean build directory"))))))
