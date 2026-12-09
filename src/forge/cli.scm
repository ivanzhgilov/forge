(define-module (forge cli)
  #:use-module (ice-9 rdelim)
  #:use-module (forge cli build)
  #:use-module (forge cli profile)
  #:export (main))

(define (show-help)
  (display "Usage: forge [OPTION] | COMMAND [ARGS]\n")
  (newline)
  (display "Commands:\n")
  (display "  build            Build a package from local sources\n")
  (display "  profile          Create a runtime profile for a package\n")
  (newline)
  (display "Options:\n")
  (display "  -h, --help       Show this help\n")
  (display "  -V, --version    Show version\n"))

(define (show-version)
  (let ((file (search-path (append %load-compiled-path %load-path) "forge/VERSION")))
    (format #t "Forge ~a\n" (call-with-input-file file read-line))))

(define (main argv)
  (let ((args (cdr argv)))
    (cond
      ((null? args)
       (show-help))

      ((member (car args) '("-h" "--help"))
       (show-help))

      ((member (car args) '("-V" "--version"))
       (show-version))

      ((string=? (car args) "build")
       (run-build (cdr args)))

      ((string=? (car args) "profile")
       (run-profile (cdr args)))

      (else
        (format (current-error-port)
                "forge: unknown option: ~a\n"
                (car args))
        (exit 2)))))
