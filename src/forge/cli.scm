(define-module (forge cli)
  #:use-module (forge cli build)
  #:use-module (forge cli initramfs)
  #:use-module (forge cli profile)
  #:export (main))

(define (show-help)
  (display "Usage: forge [OPTION] | COMMAND [ARGS]\n")
  (newline)
  (display "Commands:\n")
  (display "  build            Build a package from local sources\n")
  (display "  initramfs        Build a minimal BusyBox initramfs\n")
  (display "  profile          Create a runtime profile for a package\n")
  (newline)
  (display "Options:\n")
  (display "  -h, --help       Show this help\n")
  (display "  -V, --version    Show version\n"))

(define (show-version)
  (display "Forge 0.1.0\n"))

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

      ((string=? (car args) "initramfs")
       (run-initramfs (cdr args)))

      ((string=? (car args) "profile")
       (run-profile (cdr args)))

      (else
        (format (current-error-port)
                "forge: unknown option: ~a\n"
                (car args))
        (exit 2)))))
