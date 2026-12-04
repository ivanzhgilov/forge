(define-module (forge cli)
  #:use-module (forge initramfs)
  #:use-module (ice-9 match)
  #:export (main))

(define (show-help)
  (display "Usage: forge [OPTION] | COMMAND [ARGS]\n")
  (newline)
  (display "Commands:\n")
  (display "  initramfs        Build a minimal BusyBox initramfs\n")
  (newline)
  (display "Options:\n")
  (display "  -h, --help       Show this help\n")
  (display "  -V, --version    Show version\n"))

(define (show-version)
  (display "Forge 0.1.0\n"))

(define (show-initramfs-help port)
  (display "Usage: forge initramfs --busybox PATH --output PATH\n" port)
  (newline port)
  (display "  --busybox PATH   Statically linked BusyBox executable\n" port)
  (display "  --output PATH    Destination for the compressed archive\n" port))

(define (initramfs-usage-error)
  (let ((port (current-error-port)))
    (display "forge initramfs: expected one --busybox and one --output path\n" port)
    (show-initramfs-help port))
  (exit 2))

(define (build-initramfs busybox output)
  (when (or (string=? busybox "") (string=? output ""))
    (initramfs-usage-error))
  (catch #t
         (lambda ()
           (let* ((work (mkdtemp "/tmp/forge-initramfs-cli-XXXXXX"))
                  (tree (string-append work "/tree")))
             (dynamic-wind
               (lambda () #t)
               (lambda ()
                 (stage-initramfs busybox tree)
                 (display (pack-initramfs tree output))
                 (newline))
               (lambda ()
                 (unless (zero? (system* "rm" "-rf" "--" work))
                   (error "unable to clean temporary directory" work))))))
         (lambda (key . args)
           (let ((port (current-error-port)))
             (display "forge initramfs: " port)
             (print-exception port #f key args))
           (exit 1))))

(define (run-initramfs args)
  (match args
         ((or ("-h") ("--help"))
          (show-initramfs-help (current-output-port)))
         ((or ("--busybox" busybox "--output" output)
              ("--output" output "--busybox" busybox))
          (build-initramfs busybox output))
         (_ (initramfs-usage-error))))

(define (main argv)
  (let ((args (cdr argv)))
    (cond
      ((null? args)
       (show-help))

      ((member (car args) '("-h" "--help"))
       (show-help))

      ((member (car args) '("-V" "--version"))
       (show-version))

      ((string=? (car args) "initramfs")
       (run-initramfs (cdr args)))

      (else
        (format (current-error-port)
                "forge: unknown option: ~a\n"
                (car args))
        (exit 2)))))
